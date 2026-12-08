'use strict';

const crypto = require('crypto');
const fs = require('fs');
const Module = require('module');
const path = require('path');

const outputPath = process.argv[2];
const eventsPath = process.argv[4];
const filesRoot = __dirname;
const packageStore = path.join(filesRoot, 'a4-user-packages');
const stagingRoot = path.join(packageStore, '.staging');
const versionsRoot = path.join(packageStore, 'versions');
const packageRegistryPath = path.join(packageStore, 'packages.json');
const legacyActivePointerPath = path.join(packageStore, 'active.json');
const npmCliPath = path.join(filesRoot, 'a4-npm-cli', 'bin', 'npm-cli.js');
const stdioWorker = process.argv[2] === '--aggregate-stdio';
function readRequest() {
  if (stdioWorker) {
    if (process.argv.length < 5) throw new Error('expected package ID and bin');
    return {packageId: process.argv[3], packageCliBin: process.argv[4], cliArgs: process.argv.slice(5)};
  }
  const requestPath = process.argv[6];
  if (!requestPath) throw new Error('one-shot package request path is required');
  const value = JSON.parse(fs.readFileSync(requestPath, 'utf8'));
  fs.rmSync(requestPath);
  return value;
}
const request = readRequest();

const stdout = [];
const stderr = [];
let outputBytes = 0;
let outputTruncated = false;
let explicitExitCode;
let commandError;
let stagePath;
let promotedPath;
let promotionMarkerPath;
let promotionCommitted = false;
let cliResult;
let finalized = false;
let pendingFatalCliError;
let inExitDispatch = false;
const terminateNodeProcess = process.exit.bind(process);
const MAX_CAPTURED_OUTPUT_BYTES = 16384;
const MAX_ERROR_SUMMARY_BYTES = 1024;
const MAX_PACKAGE_BINS = 128;
const MAX_PACKAGE_METADATA_BYTES = 128 * 1024;
const MAX_PACKAGE_CAPABILITY_BYTES = 96 * 1024;
const MAX_INSTALLED_PACKAGES = 128;

function emit(type, payload = {}) {
  fs.appendFileSync(eventsPath, JSON.stringify({type, ...payload}) + '\n');
}

function appendOutput(target, chunk) {
  const remaining = MAX_CAPTURED_OUTPUT_BYTES - outputBytes;
  const isByteView = Buffer.isBuffer(chunk) || chunk instanceof Uint8Array;
  if (remaining <= 0) {
    if (isByteView ? chunk.byteLength > 0 : typeof chunk === 'string' && chunk.length > 0) {
      outputTruncated = true;
    }
    return;
  }
  let value;
  if (isByteView) {
    const selected = chunk.subarray(0, Math.min(chunk.byteLength, remaining));
    value = Buffer.from(selected.buffer, selected.byteOffset, selected.byteLength).toString('utf8');
    if (chunk.byteLength > remaining) outputTruncated = true;
  } else {
    if (typeof chunk !== 'string') throw new TypeError('output chunk must be a string or Uint8Array');
    const source = String(chunk);
    const kept = [];
    let used = 0;
    let end = 0;
    for (const character of source) {
      const normalized = character.length === 1 &&
          character.charCodeAt(0) >= 0xd800 && character.charCodeAt(0) <= 0xdfff
        ? '\ufffd'
        : character;
      const bytes = Buffer.byteLength(normalized, 'utf8');
      if (used + bytes > remaining) {
        outputTruncated = true;
        break;
      }
      kept.push(normalized);
      used += bytes;
      end += character.length;
    }
    if (end < source.length) outputTruncated = true;
    value = kept.join('');
  }

  const kept = [];
  let used = 0;
  let end = 0;
  for (const character of value) {
    const bytes = Buffer.byteLength(character, 'utf8');
    if (used + bytes > remaining) {
      outputTruncated = true;
      break;
    }
    kept.push(character);
    used += bytes;
    end += character.length;
  }
  if (end < value.length) outputTruncated = true;
  if (used > 0) {
    target.push(kept.join(''));
    outputBytes += used;
  }
}

function capture(target, chunk, encoding, callback) {
  appendOutput(target, chunk);
  if (typeof encoding === 'function') encoding();
  else if (typeof callback === 'function') callback();
  return true;
}

function errorSummary(error) {
  const text = String(error && error.message ? error.message : error);
  let summary = '';
  let used = 0;
  for (const character of text) {
    const bytes = Buffer.byteLength(character, 'utf8');
    if (used + bytes > MAX_ERROR_SUMMARY_BYTES) break;
    summary += character;
    used += bytes;
  }
  return summary;
}

function recordError(error) {
  commandError = error;
  appendOutput(stderr, String(error && error.stack ? error.stack : error));
  process.exitCode = 1;
}

function isPackageName(value) {
  return typeof value === 'string' &&
      /^(?:@[a-z0-9][a-z0-9._~-]*\/)?[a-z0-9][a-z0-9._~-]*$/.test(value);
}

function parsePinnedSpec(spec) {
  if (typeof spec !== 'string' || spec.length > 256) throw new Error('exact package version is required');
  const separator = spec.lastIndexOf('@');
  if (separator <= 0) throw new Error('exact package version is required');
  const name = spec.slice(0, separator);
  const version = spec.slice(separator + 1);
  if (!isPackageName(name) || !/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$/.test(version)) {
    throw new Error('exact package version is required');
  }
  return {name, version};
}

function isValidBinName(value) {
  return typeof value === 'string' && /^[a-z0-9][a-z0-9._-]{0,127}$/.test(value);
}

function isWithin(root, target) {
  const relative = path.relative(root, target);
  return relative === '' ||
      (relative !== '..' && !relative.startsWith(`..${path.sep}`) && !path.isAbsolute(relative));
}

function resolvePackageRoot(installRoot, packageName) {
  const installReal = fs.realpathSync(installRoot);
  if (installReal !== path.resolve(installRoot)) return null;
  const expectedNodeModules = path.join(installReal, 'node_modules');
  if (fs.realpathSync(expectedNodeModules) !== expectedNodeModules) return null;
  let expectedRoot = expectedNodeModules;
  for (const segment of packageName.split('/')) {
    expectedRoot = path.join(expectedRoot, segment);
    if (fs.realpathSync(expectedRoot) !== expectedRoot) return null;
  }
  return expectedRoot;
}

function hasNodeShebang(file) {
  const fd = fs.openSync(file, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW | fs.constants.O_NONBLOCK);
  try {
    if (!fs.fstatSync(fd).isFile()) return false;
    const head = Buffer.alloc(32);
    const bytes = fs.readSync(fd, head, 0, head.length, 0);
    return /^#!(?:\/usr\/bin\/env node|\/usr\/bin\/node)\r?\n/.test(head.toString('latin1', 0, bytes));
  } finally {
    fs.closeSync(fd);
  }
}

function resolvePackageFile(packageRoot, target, expectedRoot) {
  if (typeof target !== 'string' || target.length === 0 || target.includes('\0')) return null;
  const root = fs.realpathSync(packageRoot);
  if (root !== expectedRoot) return null;
  const candidate = path.resolve(root, target);
  if (!isWithin(root, candidate)) return null;
  let realFile;
  try {
    realFile = fs.realpathSync(candidate);
  } catch (_) {
    return null;
  }
  if (!isWithin(root, realFile)) return null;
  const stat = fs.statSync(realFile);
  const extension = path.extname(realFile).toLowerCase();
  if (!stat.isFile() || stat.size > 8 * 1024 * 1024 ||
      (!['.js', '.cjs', '.mjs'].includes(extension) &&
       (extension !== '' || !hasNodeShebang(realFile)))) return null;
  return {absolute: realFile, relative: path.relative(root, realFile).split(path.sep).join('/')};
}

function packageStoreRoots() {
  if (fs.realpathSync(packageStore) !== path.resolve(packageStore)) {
    throw new Error('package store root is not canonical');
  }
  if (fs.realpathSync(versionsRoot) !== path.join(path.resolve(packageStore), 'versions')) {
    throw new Error('package versions root is not canonical');
  }
  return {store: path.resolve(packageStore), versions: path.join(path.resolve(packageStore), 'versions')};
}

function isValidPackageId(value) {
  return typeof value === 'string' && /^\d+-[a-f0-9]{8}$/.test(value);
}

function readPackageRegistry() {
  packageStoreRoots();
  if (fs.existsSync(packageRegistryPath)) {
    if (fs.realpathSync(packageRegistryPath) !== path.resolve(packageRegistryPath)) {
      throw new Error('package registry is not a regular canonical file');
    }
    const stat = fs.statSync(packageRegistryPath);
    if (!stat.isFile() || stat.size > MAX_PACKAGE_METADATA_BYTES) {
      throw new Error('package registry exceeds the size limit');
    }
    const registry = JSON.parse(fs.readFileSync(packageRegistryPath, 'utf8'));
    if (registry.schemaVersion !== 1 || !Array.isArray(registry.packageIds) ||
        registry.packageIds.length > MAX_INSTALLED_PACKAGES ||
        registry.packageIds.some((id) => !isValidPackageId(id)) ||
        new Set(registry.packageIds).size !== registry.packageIds.length) {
      throw new Error('package registry is invalid');
    }
    return registry.packageIds;
  }

  if (!fs.existsSync(legacyActivePointerPath)) return [];
  const legacy = JSON.parse(fs.readFileSync(legacyActivePointerPath, 'utf8'));
  const legacyId = legacy.versionId;
  if (!isValidPackageId(legacyId)) throw new Error('legacy package pointer is invalid');
  readPackageMetadata(legacyId);
  const packageIds = [legacyId];
  writePackageRegistry(packageIds);
  return packageIds;
}

function writePackageRegistry(packageIds) {
  if (packageIds.length > MAX_INSTALLED_PACKAGES ||
      packageIds.some((id) => !isValidPackageId(id)) ||
      new Set(packageIds).size !== packageIds.length) {
    throw new Error('package registry entries are invalid');
  }
  packageStoreRoots();
  const temporary = path.join(packageStore, `packages.json.next-${crypto.randomBytes(4).toString('hex')}`);
  try {
    fs.writeFileSync(temporary, JSON.stringify({schemaVersion: 1, packageIds}) + '\n', {flag: 'wx'});
    fs.renameSync(temporary, packageRegistryPath);
  } catch (error) {
    fs.rmSync(temporary, {force: true});
    throw error;
  }
}

function readPackageMetadata(packageId) {
  if (!isValidPackageId(packageId)) throw new Error('package ID is invalid');
  const roots = packageStoreRoots();
  const versionRoot = path.join(roots.versions, packageId);
  if (fs.realpathSync(versionRoot) !== versionRoot) {
    throw new Error('installed package directory is not canonical');
  }
  const metadataPath = path.join(versionRoot, 'aggregate-cli.json');
  if (fs.realpathSync(metadataPath) !== metadataPath) {
    throw new Error('installed package metadata is not canonical');
  }
  const stat = fs.statSync(metadataPath);
  if (!stat.isFile() || stat.size > MAX_PACKAGE_METADATA_BYTES) {
    throw new Error('installed package metadata exceeds the size limit');
  }
  const metadata = JSON.parse(fs.readFileSync(metadataPath, 'utf8'));
  if ((metadata.schemaVersion !== undefined && metadata.schemaVersion !== 1) ||
      !isPackageName(metadata.packageName) ||
      typeof metadata.packageVersion !== 'string' ||
      metadata.packageSpec !== `${metadata.packageName}@${metadata.packageVersion}` ||
      !Array.isArray(metadata.packageCliBins) || !metadata.binFiles ||
      typeof metadata.binFiles !== 'object' || Array.isArray(metadata.binFiles)) {
    throw new Error('installed package metadata is invalid');
  }
  return {versionRoot, metadata};
}

function readActivePackage(requestedPackageId) {
  const packageId = requestedPackageId;
  if (!isValidPackageId(packageId)) {
    throw new Error('an installed npm package ID is required');
  }
  const packageIds = readPackageRegistry();
  if (!packageIds.includes(packageId)) {
    throw new Error('requested npm package is not installed');
  }
  return {packageId, ...readPackageMetadata(packageId)};
}

function readInstalledPackages() {
  return readPackageRegistry().map((packageId) => {
    const {metadata} = readPackageMetadata(packageId);
    return {
      id: packageId,
      packageSpec: metadata.packageSpec,
      packageName: metadata.packageName,
      packageVersion: metadata.packageVersion,
      packageCliBins: metadata.packageCliBins,
    };
  });
}

function installedPackageCapability(packageIds) {
  return packageIds.map((packageId) => {
    const {metadata} = readPackageMetadata(packageId);
    return {
      schemaVersion: 1,
      id: {value: packageId},
      spec: {
        schemaVersion: 1,
        name: metadata.packageName,
        version: metadata.packageVersion,
      },
      bins: metadata.packageCliBins,
    };
  });
}

function installedPackageCapabilityBytes(packageIds) {
  return Buffer.byteLength(JSON.stringify(installedPackageCapability(packageIds)), 'utf8');
}

function writePackageMetadata(versionRoot, packageMetadata) {
  const payload = JSON.stringify({schemaVersion: 1, ...packageMetadata});
  if (Buffer.byteLength(payload, 'utf8') > MAX_PACKAGE_METADATA_BYTES) {
    throw new Error('installed package metadata exceeds the size limit');
  }
  fs.writeFileSync(path.join(versionRoot, 'aggregate-cli.json'), payload);
}

function removeInstalledPackage() {
  const packageId = request.packageId;
  if (!isValidPackageId(packageId)) throw new Error('package ID is invalid');
  const packageIds = readPackageRegistry();
  if (!packageIds.includes(packageId)) throw new Error('requested npm package is not installed');
  const {versionRoot, metadata} = readPackageMetadata(packageId);
  writePackageRegistry(packageIds.filter((id) => id !== packageId));
  let cleanupPending = false;
  try {
    fs.rmSync(versionRoot, {recursive: true, force: true});
  } catch (_) {
    cleanupPending = true;
  }
  return {packageId, packageSpec: metadata.packageSpec, removed: true, cleanupPending};
}

// The caller must first establish that a completed removal left this exact ID
// pending. Never infer cleanup candidates by scanning the versions directory.
function cleanupRemovedPackage() {
  const packageId = request.packageId;
  if (!isValidPackageId(packageId)) throw new Error('package ID is invalid');
  const roots = packageStoreRoots();
  if (!fs.existsSync(packageRegistryPath)) throw new Error('package registry is missing');
  if (readPackageRegistry().includes(packageId)) throw new Error('package is still registered');
  const target = path.join(roots.versions, packageId);
  let stat;
  try { stat = fs.lstatSync(target); }
  catch (error) {
    if (error.code === 'ENOENT') return {packageId, cleaned: true};
    throw error;
  }
  if (!stat.isDirectory() || stat.isSymbolicLink() || fs.realpathSync(target) !== target) {
    throw new Error('package cleanup target is not a canonical directory');
  }
  fs.rmSync(target, {recursive: true, force: false});
  return {packageId, cleaned: true};
}

function installedPackageForResult(versionId, metadata) {
  return {
    packageId: versionId,
    packageSpec: metadata.packageSpec,
    packageName: metadata.packageName,
    packageVersion: metadata.packageVersion,
    packageCliBins: metadata.packageCliBins,
  };
}

function discoverBins(packageRoot, manifest, expectedRoot) {
  let entries = manifest.bin;
  if (typeof entries === 'string') entries = {[manifest.name.split('/').pop()]: entries};
  if (!entries || typeof entries !== 'object' || Array.isArray(entries)) return {};
  const bins = {};
  for (const [name, target] of Object.entries(entries)) {
    if (Object.keys(bins).length >= MAX_PACKAGE_BINS) break;
    if (!isValidBinName(name)) continue;
    const resolved = resolvePackageFile(packageRoot, target, expectedRoot);
    if (resolved) bins[name] = resolved.relative;
  }
  return bins;
}

function configureNodeDirectories() {
  const homeRoot = path.join(packageStore, 'home');
  fs.mkdirSync(homeRoot, {recursive: true});
  process.chdir(filesRoot);
  process.env.HOME = homeRoot;
  process.env.PATH = `${path.join(filesRoot, 'node-bin')}:${process.env.PATH || ''}`;
}

function configureNodeExecutionEnvironment() {
  configureNodeDirectories();
  process.stdout.write = (chunk, encoding, callback) => capture(stdout, chunk, encoding, callback);
  process.stderr.write = (chunk, encoding, callback) => capture(stderr, chunk, encoding, callback);
  interceptProcessExit();
}

function configureNpmEnvironment(installRoot, stagePath) {
  const homeRoot = path.join(packageStore, 'home');
  const cacheRoot = path.join(packageStore, 'cache');
  fs.mkdirSync(cacheRoot, {recursive: true});
  configureNodeExecutionEnvironment();
  const userConfig = path.join(stagePath, 'npm-user.npmrc');
  const globalConfig = path.join(stagePath, 'npm-global.npmrc');
  fs.writeFileSync(userConfig, 'registry=https://registry.npmjs.org/');
  fs.writeFileSync(globalConfig, '');
  process.chdir(installRoot);
  process.env.npm_config_userconfig = userConfig;
  process.env.npm_config_globalconfig = globalConfig;
  process.env.npm_config_cache = cacheRoot;
  process.env.npm_config_registry = 'https://registry.npmjs.org/';
  process.env.npm_config_update_notifier = 'false';
}

function lstatOrNull(candidate) {
  try {
    return fs.lstatSync(candidate);
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
}

function reclaimInterruptedPromotions(registeredPackageIds) {
  const registered = new Set(registeredPackageIds);
  const entries = fs.opendirSync(stagingRoot);
  try {
    for (let entry = entries.readSync(); entry !== null; entry = entries.readSync()) {
      const match = /^promotion-(\d+-[a-f0-9]{8})\.json$/.exec(entry.name);
      if (!match || !entry.isFile()) continue;

      const markerPath = path.join(stagingRoot, entry.name);
      if (fs.realpathSync(markerPath) !== markerPath) continue;
      const markerStat = fs.lstatSync(markerPath);
      if (!markerStat.isFile() || markerStat.size > 1024) continue;
      let marker;
      try {
        marker = JSON.parse(fs.readFileSync(markerPath, 'utf8'));
      } catch {
        continue;
      }
      const packageId = match[1];
      if (marker?.schemaVersion !== 1 || marker.packageId !== packageId) continue;

      // The registry is authoritative: never remove a package already published there.
      // Only an exact recovery marker authorizes rollback of an unregistered version.
      if (!registered.has(packageId)) {
        const versionPath = path.join(versionsRoot, packageId);
        const versionStat = lstatOrNull(versionPath);
        if (versionStat) {
          if (!versionStat.isDirectory() || fs.realpathSync(versionPath) !== versionPath) continue;
          fs.rmSync(versionPath, {recursive: true, force: true});
        }
      }
      fs.rmSync(markerPath, {force: true});
    }
  } finally {
    entries.closeSync();
  }
}

function reclaimInstallStaging(registeredPackageIds) {
  fs.mkdirSync(stagingRoot, {recursive: true});
  if (fs.realpathSync(stagingRoot) !== stagingRoot) {
    throw new Error('package staging root is not canonical');
  }
  // The Android package service serializes these requests and starts a new
  // Node worker only after its predecessor exits. Installed versions and
  // registries live outside this scratch directory.
  const entries = fs.opendirSync(stagingRoot);
  try {
    for (let entry = entries.readSync(); entry !== null; entry = entries.readSync()) {
      if (entry.isDirectory() && isValidPackageId(entry.name)) {
        fs.rmSync(path.join(stagingRoot, entry.name), {recursive: true, force: true});
      }
    }
  } finally {
    entries.closeSync();
  }
  reclaimInterruptedPromotions(registeredPackageIds);
}

function installRequestedPackage() {
  const {name, version} = parsePinnedSpec(request.packageSpec);
  const existingPackages = readInstalledPackages();
  reclaimInstallStaging(existingPackages.map((item) => item.id));
  if (existingPackages.some((item) => item.packageSpec === request.packageSpec)) {
    throw new Error('exact npm package version is already installed');
  }
  if (installedPackageCapabilityBytes(existingPackages.map((item) => item.id)) >
      MAX_PACKAGE_CAPABILITY_BYTES) {
    throw new Error('installed package inventory exceeds the capability size limit');
  }
  if (existingPackages.length >= MAX_INSTALLED_PACKAGES) {
    throw new Error('installed npm package limit reached');
  }
  const stageId = `${Date.now()}-${crypto.randomBytes(4).toString('hex')}`;
  const nextStage = path.join(stagingRoot, stageId);
  fs.mkdirSync(nextStage);
  stagePath = nextStage;
  const installRoot = path.join(nextStage, 'install');
  fs.mkdirSync(installRoot);
  fs.writeFileSync(path.join(installRoot, 'package.json'), JSON.stringify({
    name: 'aggregate-debug-local-cli',
    version: '1.0.0',
    private: true,
  }));

  configureNpmEnvironment(installRoot, stagePath);
  const args = [
    'install', '--prefix', installRoot,
    '--ignore-scripts', '--save-exact', '--package-lock=true',
    '--allow-directory=none', '--allow-file=none',
    '--allow-git=none', '--allow-remote=none',
    '--no-audit', '--no-fund', '--no-progress', '--loglevel=notice',
    '--cache', path.join(packageStore, 'cache'),
    '--userconfig', path.join(stagePath, 'npm-user.npmrc'),
    '--globalconfig', path.join(stagePath, 'npm-global.npmrc'),
    '--registry=https://registry.npmjs.org/',
    request.packageSpec,
  ];
  process.argv = [process.execPath, npmCliPath, ...args];
  const npmManifest = JSON.parse(fs.readFileSync(path.join(filesRoot, 'a4-npm-manifest.json'), 'utf8'));
  emit('npmStarted', {version: npmManifest.version, packageSpec: request.packageSpec});
  try {
    const result = require(npmCliPath);
    if (result && typeof result.catch === 'function') {
      result.catch((error) => {
        recordError(error);
      });
    }
  } catch (error) {
    recordError(error);
  }
  return {name, version};
}

// Seal a JavaScript lockfile closure into one bounded snapshot.
function isolatedCliSeal(installRoot, packageRoot, name, version, binFiles) {
  const maxPackages = 96;
  const maxFiles = 3072;
  const maxBytes = 24 * 1024 * 1024;
  const segments = /^[a-zA-Z0-9._~-]+$/;
  try {
    const lockFile = path.join(installRoot, 'package-lock.json');
    const lockStat = fs.lstatSync(lockFile);
    if (!lockStat.isFile() || lockStat.size > MAX_PACKAGE_METADATA_BYTES) return null;
    const lock = JSON.parse(fs.readFileSync(lockFile, 'utf8'));
    const lockedPackages = lock.packages;
    if (lock.lockfileVersion !== 3 ||
        lockedPackages['']?.dependencies?.[name] !== version ||
        lockedPackages['node_modules/' + name]?.version !== version) return null;

    const candidates = new Map();
    const rootKey = 'node_modules/' + name;
    for (const [key, locked] of Object.entries(lockedPackages)) {
      if (key === '') continue;
      if (!key.startsWith('node_modules/')) return null;
      const relative = key.slice('node_modules/'.length);
      const chain = relative.split('/node_modules/');
      const packageName = chain.at(-1);
      if (chain.length > 8 || !chain.every(isPackageName) || candidates.size >= maxPackages ||
          !/^sha512-[A-Za-z0-9+/]+={0,2}$/.test(locked.integrity ?? '') ||
          new URL(locked.resolved).origin !== 'https://registry.npmjs.org') return null;
      const root = resolvePackageRoot(installRoot, relative);
      if (!root) return null;
      const packageFile = path.join(root, 'package.json');
      const packageStat = fs.lstatSync(packageFile);
      if (!packageStat.isFile() || packageStat.size > MAX_PACKAGE_METADATA_BYTES) return null;
      const manifest = JSON.parse(fs.readFileSync(packageFile, 'utf8'));
      if (manifest.name !== packageName || manifest.version !== locked.version ||
          (manifest.type !== undefined && !['commonjs', 'module'].includes(manifest.type)) ||
          manifest.imports !== undefined ||
          Object.keys(manifest.optionalDependencies ?? {}).length !== 0) return null;
      const peers = Object.entries(manifest.peerDependencies ?? {});
      const lockedPeers = locked.peerDependencies ?? {};
      if (peers.length !== Object.keys(lockedPeers).length ||
          peers.some(([peer, range]) => typeof range !== 'string' || lockedPeers[peer] !== range)) return null;
      candidates.set(key, {
        root, version: locked.version, dependencies: Object.keys(manifest.dependencies ?? {}),
        peers: peers.map(([peer]) => peer),
      });
    }
    function resolveDependency(key, dependency) {
      if (!isPackageName(dependency)) return null;
      let ancestor = key;
      while (ancestor) {
        const nested = ancestor + '/node_modules/' + dependency;
        if (candidates.has(nested)) return nested;
        const parent = ancestor.lastIndexOf('/node_modules/');
        ancestor = parent < 0 ? '' : ancestor.slice(0, parent);
      }
      return 'node_modules/' + dependency;
    }

    const reachable = new Set();
    const pending = [rootKey];
    while (pending.length > 0) {
      const current = pending.pop();
      if (reachable.has(current)) continue;
      const item = candidates.get(current);
      if (!item) return null;
      reachable.add(current);
      pending.push(...item.dependencies.map(dependency => resolveDependency(current, dependency)));
      for (const peer of item.peers) {
        // npm places required peers alongside the dependent or above it.
        // Use the same search as the runtime and reject a nested shadow.
        const target = resolveDependency(current, peer);
        if (!target || target.startsWith(current + '/node_modules/')) return null;
        pending.push(target);
      }
    }
    if (reachable.size !== candidates.size || candidates.get(rootKey)?.root !== packageRoot) return null;
    const bins = Object.entries(binFiles).filter(([, entry]) =>
      /\.(?:cjs|mjs|js)$/.test(entry) ||
      (path.extname(entry) === '' && hasNodeShebang(path.join(packageRoot, entry))));
    if (bins.length === 0) return null;

    let bytes = 0;
    const rows = [];
    function visit(directory, relative, depth) {
      if (depth > 8) throw new Error('package depth limit');
      for (const item of fs.readdirSync(directory, {withFileTypes: true})) {
        if (!segments.test(item.name)) throw new Error('unsupported package path');
        if (item.name === 'node_modules' && item.isDirectory()) continue;
        const file = path.join(directory, item.name);
        const nameInTree = relative + item.name;
        if (item.isDirectory()) {
          visit(file, nameInTree + '/', depth + 1);
          continue;
        }
        if (!item.isFile() || rows.length >= maxFiles || /\.(?:node|so)$/.test(item.name)) {
          throw new Error('unsupported package file');
        }
        const fd = fs.openSync(file, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW | fs.constants.O_NONBLOCK);
        try {
          const stat = fs.fstatSync(fd);
          if (!stat.isFile() || stat.size > maxBytes - bytes) throw new Error('package size limit');
          const content = Buffer.alloc(stat.size + 1);
          let offset = 0;
          while (offset < content.length) {
            const count = fs.readSync(fd, content, offset, content.length - offset, offset);
            if (count === 0) break;
            offset += count;
          }
          if (offset !== stat.size) throw new Error('installed module changed');
          bytes += offset;
          const digest = crypto.createHash('sha256').update(content.subarray(0, offset)).digest('hex');
          rows.push([nameInTree, digest]);
        } finally {
          fs.closeSync(fd);
        }
      }
    }
    for (const [key, item] of candidates) {
      visit(item.root, key + '/', 1);
    }
    rows.sort(([a], [b]) => a < b ? -1 : a > b ? 1 : 0);
    const index = rows.map(([file, digest]) => `${digest}  ${file}\n`).join('');
    return {
      schemaVersion: 3,
      packages: Object.fromEntries([...candidates].map(([dependency, item]) => [dependency, item.version])),
      sha256: crypto.createHash('sha256').update(index).digest('hex'),
      files: rows.length,
      bytes,
      bins: Object.fromEntries(bins),
    };
  } catch {
    return null;
  }
}

function promoteInstalledPackage(npmExitCode) {
  if (npmExitCode !== 0) {
    if (stagePath) fs.rmSync(stagePath, {recursive: true, force: true});
    return {
      promoted: false,
      packageSpec: request.packageSpec,
      npmExitCode,
      error: commandError ? errorSummary(commandError) : null,
    };
  }
  const {name, version} = parsePinnedSpec(request.packageSpec);
  const installRoot = path.join(stagePath, 'install');
  const packageRoot = path.join(installRoot, 'node_modules', ...name.split('/'));
  const expectedPackageRoot = resolvePackageRoot(installRoot, name);
  if (!expectedPackageRoot || fs.realpathSync(packageRoot) !== expectedPackageRoot) {
    throw new Error('installed package root is outside the staged install directory');
  }
  const manifest = JSON.parse(fs.readFileSync(path.join(packageRoot, 'package.json'), 'utf8'));
  if (manifest.name !== name || manifest.version !== version) {
    throw new Error('installed package name or version differs from the exact request');
  }
  const binFiles = discoverBins(packageRoot, manifest, expectedPackageRoot);
  const packageCliBins = Object.keys(binFiles).sort();
  const packageMetadata = JSON.stringify({
    packageSpec: request.packageSpec,
    packageName: name,
    packageVersion: version,
    packageCliBins,
    binFiles,
    isolatedCliSeal: isolatedCliSeal(installRoot, packageRoot, name, version, binFiles),
  });
  if (Buffer.byteLength(packageMetadata, 'utf8') > MAX_PACKAGE_METADATA_BYTES) {
    throw new Error('installed package metadata exceeds the size limit');
  }
  const metadata = JSON.parse(packageMetadata);

  const versionId = `${Date.now()}-${crypto.randomBytes(4).toString('hex')}`;
  const nextPromotedPath = path.join(versionsRoot, versionId);
  if (lstatOrNull(nextPromotedPath)) throw new Error('generated package ID already exists');
  const nextPromotionMarkerPath = path.join(stagingRoot, `promotion-${versionId}.json`);
  fs.writeFileSync(nextPromotionMarkerPath,
    JSON.stringify({schemaVersion: 1, packageId: versionId}) + '\n', {flag: 'wx', mode: 0o600});
  promotionMarkerPath = nextPromotionMarkerPath;
  fs.mkdirSync(versionsRoot, {recursive: true});
  fs.renameSync(stagePath, nextPromotedPath);
  stagePath = null;
  promotedPath = nextPromotedPath;
  writePackageMetadata(promotedPath, metadata);
  const nextPackageIds = [...readPackageRegistry(), versionId];
  if (installedPackageCapabilityBytes(nextPackageIds) > MAX_PACKAGE_CAPABILITY_BYTES) {
    throw new Error('installed package inventory exceeds the capability size limit');
  }
  writePackageRegistry(nextPackageIds);
  promotionCommitted = true;
  try {
    fs.rmSync(promotionMarkerPath, {force: true});
    promotionMarkerPath = undefined;
  } catch {
    // The registry is authoritative; a later install removes this committed marker.
  }
  return {promoted: true, ...installedPackageForResult(versionId, metadata)};
}

function installedBin() {
  const {packageId, versionRoot, metadata} = readActivePackage(request.packageId);
  const binName = request.packageCliBin;
  if (!isValidBinName(binName) || !metadata.packageCliBins.includes(binName)) {
    throw new Error('requested CLI is not advertised by the active package');
  }
  const packageRoot = path.join(versionRoot, 'install', 'node_modules', ...metadata.packageName.split('/'));
  const installRoot = path.join(versionRoot, 'install');
  const expectedPackageRoot = resolvePackageRoot(installRoot, metadata.packageName);
  if (!expectedPackageRoot || fs.realpathSync(packageRoot) !== expectedPackageRoot) {
    throw new Error('active package root is outside its version directory');
  }
  const resolved = resolvePackageFile(packageRoot, metadata.binFiles[binName], expectedPackageRoot);
  if (!resolved) throw new Error('installed CLI entry is outside its package or is not JavaScript');

  return {packageId, metadata, binName, resolved};
}

function runInstalledCli() {
  cliResult = {
    action: request.action,
    requestId: request.requestId,
    generation: request.generation,
    bin: request.packageCliBin,
  };
  const {packageId, metadata, binName, resolved} = installedBin();
  configureNodeExecutionEnvironment();
  process.argv = [process.execPath, resolved.absolute, ...request.cliArgs];
  cliResult = {packageSpec: metadata.packageSpec, packageName: metadata.packageName,
    packageVersion: metadata.packageVersion, bin: binName,
    action: request.action, requestId: request.requestId,
    generation: request.generation, packageId};
  emit('cliStarted', {packageSpec: metadata.packageSpec, bin: binName});
  Module.runMain();
}

function handleFatalCliException(error) {
  if (request.action === 'run-cli' && !finalized) {
    pendingFatalCliError = error;
  }
}

function installCliExitHooks() {
  const originalEmit = process.emit;
  process.emit = function(event, ...args) {
    if (event === 'beforeExit') {
      const result = originalEmit.call(this, event, ...args);
      pendingFatalCliError = undefined;
      return result;
    }
    if (event === 'exit') {
      inExitDispatch = true;
      try {
        const result = originalEmit.call(this, event, ...args);
        finalizeCliAtExit(args[0]);
        return result;
      } catch (failure) {
        const hasCliExceptionHandler = process.listenerCount('uncaughtException') > 0 ||
            process.hasUncaughtExceptionCaptureCallback() ||
            process.listenerCount('uncaughtExceptionMonitor') > 1;
        if (hasCliExceptionHandler) throw failure;
        if (!finalized) {
          pendingFatalCliError = undefined;
          commandError = failure;
          appendOutput(stderr, String(failure && failure.stack ? failure.stack : failure));
          process.exitCode = 1;
          finalizeCliAtExit(1);
        }
        throw failure;
      } finally {
        inExitDispatch = false;
      }
    }
    return originalEmit.apply(this, [event, ...args]);
  };
}

function interceptProcessExit() {
  process.exit = (code) => {
    const requestedCode = code === undefined ? process.exitCode : code;
    const numericCode = requestedCode === undefined || requestedCode === null
      ? 0
      : Number(requestedCode);
    explicitExitCode = Number.isFinite(numericCode) ? Math.trunc(numericCode) : 1;
    process.exitCode = explicitExitCode;
    if (request.action === 'run-cli') {
      pendingFatalCliError = undefined;
      if (inExitDispatch) finalizeCliAtExit(process.exitCode ?? explicitExitCode);
      return terminateNodeProcess(process.exitCode ?? explicitExitCode);
    }
    try {
      finalize();
    } finally {
      terminateNodeProcess(process.exitCode ?? explicitExitCode);
    }
  };
}

function finalize() {
  if (finalized) return;
  finalized = true;
  if (request.action === 'install') {
    const npmExitCode = explicitExitCode ?? process.exitCode ?? (commandError ? 1 : 0);
    let result;
    try {
      result = promoteInstalledPackage(npmExitCode);
      process.exitCode = result.promoted ? 0 : (npmExitCode || 1);
    } catch (error) {
      recordError(error);
      if (stagePath) fs.rmSync(stagePath, {recursive: true, force: true});
      if (promotedPath && !promotionCommitted) {
        fs.rmSync(promotedPath, {recursive: true, force: true});
        promotedPath = undefined;
      }
      if (promotionMarkerPath && !promotionCommitted && !promotedPath) {
        fs.rmSync(promotionMarkerPath, {force: true});
        promotionMarkerPath = undefined;
      }
      result = {promoted: false, packageSpec: request.packageSpec,
        npmExitCode, error: errorSummary(error)};
    }
    result = {...result, action: request.action, requestId: request.requestId,
      generation: request.generation,
      exitCode: process.exitCode, npmExitCode,
      stdout: stdout.join(''), stderr: stderr.join(''),
      error: commandError ? errorSummary(commandError) : result.error || null,
      outputTruncated};
    fs.writeFileSync(outputPath, JSON.stringify(result));
    emit('packageInstallResult', {promoted: result.promoted, npmExitCode});
  } else if (request.action === 'remove' || request.action === 'cleanup-removed') {
    let result;
    try {
      result = request.action === 'remove' ? removeInstalledPackage() : cleanupRemovedPackage();
      process.exitCode = 0;
    } catch (error) {
      recordError(error);
      result = request.action === 'remove'
        ? {packageId: request.packageId, removed: false, error: errorSummary(error)}
        : {packageId: request.packageId, cleaned: false, error: errorSummary(error)};
    }
    result = {...result, action: request.action, requestId: request.requestId,
      generation: request.generation, exitCode: process.exitCode ?? 1,
      stdout: stdout.join(''), stderr: stderr.join(''),
      error: commandError ? errorSummary(commandError) : result.error || null,
      outputTruncated};
    fs.writeFileSync(outputPath, JSON.stringify(result));
    if (request.action === 'remove') {
      emit('packageRemoveResult', {removed: result.removed, packageId: result.packageId});
    } else {
      emit('packageCleanupResult', {cleaned: result.cleaned, packageId: result.packageId});
    }
  } else {
    const exitCode = process.exitCode ?? explicitExitCode ?? (commandError ? 1 : 0);
    const result = {...cliResult, exitCode, stdout: stdout.join(''), stderr: stderr.join(''),
      error: commandError ? errorSummary(commandError) : null,
      outputTruncated};
    fs.writeFileSync(outputPath, JSON.stringify(result));
    emit('packageCliResult', {bin: result.bin, exitCode});
    process.exitCode = exitCode;
  }
}

function finalizeCliAtExit(exitCode) {
  if (request.action !== 'run-cli' || finalized) return;
  if (pendingFatalCliError) {
    commandError = pendingFatalCliError;
    appendOutput(stderr, String(commandError.stack || commandError));
  }
  if (process.exitCode === undefined || process.exitCode === null) {
    process.exitCode = exitCode;
  }
  finalize();
}

if (stdioWorker) {
  // Leave the three streams and Node's exit behavior intact for MCP.
  const {resolved} = installedBin();
  configureNodeDirectories();
  process.argv = [process.execPath, resolved.absolute, ...request.cliArgs];
  Module.runMain();
} else {
  fs.mkdirSync(versionsRoot, {recursive: true});
  process.on('uncaughtExceptionMonitor', handleFatalCliException);
  if (request.action === 'run-cli') installCliExitHooks();
  else process.once('beforeExit', finalize);
  try {
    if (request.action === 'install') installRequestedPackage();
    else if (request.action === 'run-cli') runInstalledCli();
    else if (request.action === 'remove' || request.action === 'cleanup-removed') {
      // Defer the registry mutation to the bounded beforeExit finalizer.
    }
    else throw new Error('unsupported package action');
  } catch (error) {
    recordError(error);
  }
}
