'use strict';

const fs = require('fs');
const path = require('path');

const outputPath = process.argv[2];
const eventsPath = process.argv[4];
const filesRoot = __dirname;
const manifest = JSON.parse(fs.readFileSync(path.join(filesRoot, 'a4-npm-manifest.json'), 'utf8'));
const action = fs.readFileSync(path.join(filesRoot, 'a4-npm-action.txt'), 'utf8').trim();
const cliPath = path.join(filesRoot, 'a4-npm-cli', 'bin', 'npm-cli.js');
const cacheRoot = path.join(filesRoot, 'a4-npm-cache');
const homeRoot = path.join(filesRoot, 'a4-npm-home');
const baseArgs = [
  '--cache', cacheRoot,
  '--registry=https://registry.npmjs.org/',
  '--no-audit', '--no-fund', '--no-progress', '--loglevel=notice',
];
const roots = {
  install: path.join(filesRoot, 'a4-npm-workspace', 'install'),
  offline: path.join(filesRoot, 'a4-npm-workspace', 'offline'),
  upgrade: path.join(filesRoot, 'a4-npm-workspace', 'upgrade'),
  scriptIgnored: path.join(filesRoot, 'a4-npm-workspace', 'script-ignored'),
  scriptDefault: path.join(filesRoot, 'a4-npm-workspace', 'script-default'),
  integrityBad: path.join(filesRoot, 'a4-npm-workspace', 'integrity-bad'),
  integrityTransaction: path.join(filesRoot, 'a4-npm-workspace', 'integrity-transaction'),
  integrityStage: path.join(filesRoot, 'a4-npm-workspace', 'integrity-transaction', '.staging'),
  integrityTarget: path.join(filesRoot, 'a4-npm-workspace', 'integrity-transaction',
    'node_modules', 'aggregate-a4-integrity-fixture'),
  promotionTransaction: path.join(filesRoot, 'a4-npm-workspace', 'promotion-transaction'),
  promotionStage: path.join(filesRoot, 'a4-npm-workspace', 'promotion-transaction', '.staging'),
  promotionVersions: path.join(filesRoot, 'a4-npm-workspace', 'promotion-transaction', 'versions'),
  promotionOldVersion: path.join(filesRoot, 'a4-npm-workspace', 'promotion-transaction',
    'versions', '0.9.0'),
  promotionNextVersion: path.join(filesRoot, 'a4-npm-workspace', 'promotion-transaction',
    'versions', '1.0.0'),
  promotionActivePointer: path.join(filesRoot, 'a4-npm-workspace', 'promotion-transaction', 'active.json'),
  promotionNextPointer: path.join(filesRoot, 'a4-npm-workspace', 'promotion-transaction', 'active.json.next'),
  scriptAllowed: path.join(filesRoot, 'a4-npm-global', 'script-allowed'),
};
const fixture = path.join(filesRoot, 'a4-npm-install-script.tgz');
const npmArgs = (() => {
  switch (action) {
    case 'version':
      return ['--version'];
    case 'install':
      return ['install', '--prefix', roots.install, ...baseArgs, '--ignore-scripts', 'supports-color@7.2.0'];
    case 'offline':
      return ['install', '--prefix', roots.offline, ...baseArgs, '--ignore-scripts', '--offline', 'supports-color@7.2.0'];
    case 'cache-verify':
      return ['cache', 'verify', '--cache', cacheRoot];
    case 'script-ignored':
      return ['install', '--prefix', roots.scriptIgnored, ...baseArgs, '--ignore-scripts', fixture];
    case 'script-default':
      return ['install', '--prefix', roots.scriptDefault, ...baseArgs, '--foreground-scripts', fixture];
    case 'script-allowed':
      return ['install', '--global', '--prefix', roots.scriptAllowed, ...baseArgs,
        `--allow-scripts=file:${fixture}`, '--foreground-scripts', fixture];
    case 'script-allowed-offline':
      return ['install', '--global', '--prefix', roots.scriptAllowed, ...baseArgs,
        '--offline', `--allow-scripts=file:${fixture}`, '--foreground-scripts', fixture];
    case 'integrity-bad':
      return ['ci', '--prefix', roots.integrityBad, ...baseArgs, '--ignore-scripts'];
    case 'integrity-transaction': {
      const fixtureUrl = writeIntegrityTransactionFixture();
      return ['ci', '--prefix', roots.integrityStage, ...baseArgs,
        `--registry=http://127.0.0.1:${fixtureUrl.port}/`, '--fetch-retries=0', '--ignore-scripts'];
    }
    case 'promotion-transaction': {
      const fixtureUrl = writePromotionFixture();
      return ['ci', '--prefix', roots.promotionStage, ...baseArgs,
        `--registry=http://127.0.0.1:${fixtureUrl.port}/`, '--fetch-retries=0', '--ignore-scripts'];
    }
    case 'upgrade-old':
      return ['install', '--prefix', roots.upgrade, ...baseArgs, '--ignore-scripts', 'json5@2.2.2'];
    case 'upgrade-new':
      return ['install', '--prefix', roots.upgrade, ...baseArgs, '--ignore-scripts', 'json5@2.2.3'];
    case 'uninstall':
      return ['uninstall', '--prefix', roots.upgrade, ...baseArgs, 'json5'];
    default:
      throw new Error(`Unsupported fixed npm action: ${action}`);
  }
})();

if (action === 'script-allowed-offline') {
  fs.rmSync(roots.scriptAllowed, {recursive: true, force: true});
}

const nodeBin = path.join(filesRoot, 'node-bin');
process.env.PATH = `${nodeBin}:${process.env.PATH || ''}`;

const stdout = [];
const stderr = [];
let outputBytes = 0;
let explicitExitCode;
let commandError;
let finalized = false;

function emit(type, payload = {}) {
  fs.appendFileSync(eventsPath, JSON.stringify({type, ...payload}) + '\n');
}

function capture(target, chunk, encoding, callback) {
  const value = Buffer.isBuffer(chunk) ? chunk.toString() : String(chunk);
  if (outputBytes < 16384) {
    const remaining = 16384 - outputBytes;
    target.push(value.slice(0, remaining));
    outputBytes += Math.min(value.length, remaining);
  }
  if (typeof encoding === 'function') encoding();
  else if (typeof callback === 'function') callback();
  return true;
}

function packageState(root) {
  const lockPath = path.join(root, 'package-lock.json');
  let lockPackages = [];
  if (fs.existsSync(lockPath)) {
    try {
      const lock = JSON.parse(fs.readFileSync(lockPath, 'utf8'));
      lockPackages = Object.entries(lock.packages || {}).map(([name, value]) => ({
        name,
        version: value.version || null,
        resolved: value.resolved || null,
        integrity: value.integrity || null,
      }));
    } catch (error) {
      lockPackages = [{error: String(error)}];
    }
  }
  return lockPackages;
}

function packageLoad(root) {
  try {
    const loaded = require(path.join(root, 'node_modules', 'supports-color'));
    return {loaded: true, exportType: typeof loaded};
  } catch (error) {
    return {loaded: false, error: String(error).slice(0, 500)};
  }
}

function markerData(markerPath) {
  try {
    return JSON.parse(fs.readFileSync(markerPath, 'utf8'));
  } catch (_) {
    return null;
  }
}

function writeBadIntegrityFixture() {
  const root = roots.integrityBad;
  fs.mkdirSync(root, {recursive: true});
  fs.writeFileSync(path.join(root, 'package.json'), JSON.stringify({
    name: 'aggregate-a4-integrity-fixture',
    version: '1.0.0',
    private: true,
    dependencies: {json5: '2.2.3'},
  }, null, 2));
  fs.writeFileSync(path.join(root, 'package-lock.json'), JSON.stringify({
    name: 'aggregate-a4-integrity-fixture',
    version: '1.0.0',
    lockfileVersion: 3,
    requires: true,
    packages: {
      '': {name: 'aggregate-a4-integrity-fixture', version: '1.0.0',
        dependencies: {json5: '2.2.3'}},
      'node_modules/json5': {
        version: '2.2.3',
        resolved: 'https://registry.npmjs.org/json5/-/json5-2.2.3.tgz',
        integrity: `sha512-${Buffer.alloc(64).toString('base64')}`,
      },
    },
  }, null, 2));
}

function writeIntegrityTransactionFixture() {
  const portFile = path.join(filesRoot, 'a4-npm-fixture-port.txt');
  const port = Number(fs.readFileSync(portFile, 'utf8'));
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('Invalid local integrity fixture port');
  }
  fs.rmSync(roots.integrityTransaction, {recursive: true, force: true});
  fs.rmSync(cacheRoot, {recursive: true, force: true});

  fs.mkdirSync(path.join(roots.integrityTarget, 'lib'), {recursive: true});
  fs.writeFileSync(path.join(roots.integrityTarget, 'package.json'), JSON.stringify({
    name: 'aggregate-a4-integrity-fixture',
    version: '0.9.0',
    main: 'lib/index.js',
  }, null, 2));
  fs.writeFileSync(path.join(roots.integrityTarget, 'lib', 'index.js'),
    "module.exports = 'preexisting-package';\n");
  fs.writeFileSync(path.join(roots.integrityTarget, 'preserved-install.txt'), 'old-install-preserved');

  fs.mkdirSync(roots.integrityStage, {recursive: true});
  const name = 'aggregate-a4-integrity-transaction';
  const version = '1.0.0';
  const dependency = 'aggregate-a4-integrity-fixture';
  fs.writeFileSync(path.join(roots.integrityStage, 'package.json'), JSON.stringify({
    name,
    version,
    private: true,
    dependencies: {[dependency]: '1.0.0'},
  }, null, 2));
  fs.writeFileSync(path.join(roots.integrityStage, 'package-lock.json'), JSON.stringify({
    name,
    version,
    lockfileVersion: 3,
    requires: true,
    packages: {
      '': {name, version, dependencies: {[dependency]: '1.0.0'}},
      [`node_modules/${dependency}`]: {
        version: '1.0.0',
        resolved: `http://127.0.0.1:${port}/integrity-fixture.tgz`,
        integrity: `sha512-${Buffer.alloc(64).toString('base64')}`,
      },
    },
  }, null, 2));
  return {port};
}

function readFixtureOptions() {
  const port = Number(fs.readFileSync(path.join(filesRoot, 'a4-npm-fixture-port.txt'), 'utf8'));
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('Invalid local integrity fixture port');
  }
  const integrity = fs.readFileSync(path.join(filesRoot, 'a4-npm-fixture-integrity.txt'), 'utf8').trim();
  if (!/^sha512-[A-Za-z0-9+/]{86}==$/.test(integrity)) {
    throw new Error('Invalid local fixture SHA-512 integrity');
  }
  return {port, integrity};
}

function writePromotionFixture() {
  const {port, integrity} = readFixtureOptions();
  fs.rmSync(roots.promotionTransaction, {recursive: true, force: true});
  fs.rmSync(cacheRoot, {recursive: true, force: true});

  const dependency = 'aggregate-a4-integrity-fixture';
  const oldPackage = path.join(roots.promotionOldVersion, 'node_modules', dependency);
  fs.mkdirSync(path.join(oldPackage, 'lib'), {recursive: true});
  fs.writeFileSync(path.join(oldPackage, 'package.json'), JSON.stringify({
    name: dependency,
    version: '0.9.0',
    main: 'lib/index.js',
  }, null, 2));
  fs.writeFileSync(path.join(oldPackage, 'lib', 'index.js'),
    "module.exports = 'preexisting-package';\n");
  fs.writeFileSync(path.join(oldPackage, 'preserved-install.txt'), 'old-install-preserved');
  fs.writeFileSync(roots.promotionActivePointer, JSON.stringify({version: '0.9.0'}) + '\n');

  const name = 'aggregate-a4-promotion-transaction';
  const version = '1.0.0';
  fs.mkdirSync(roots.promotionStage, {recursive: true});
  fs.writeFileSync(path.join(roots.promotionStage, 'package.json'), JSON.stringify({
    name,
    version,
    private: true,
    dependencies: {[dependency]: '1.0.0'},
  }, null, 2));
  fs.writeFileSync(path.join(roots.promotionStage, 'package-lock.json'), JSON.stringify({
    name,
    version,
    lockfileVersion: 3,
    requires: true,
    packages: {
      '': {name, version, dependencies: {[dependency]: '1.0.0'}},
      [`node_modules/${dependency}`]: {
        version: '1.0.0',
        resolved: `http://127.0.0.1:${port}/integrity-fixture.tgz`,
        integrity,
      },
    },
  }, null, 2));
  return {port};
}

function directoryBytes(root) {
  if (!fs.existsSync(root)) return 0;
  const entries = fs.readdirSync(root, {withFileTypes: true});
  return entries.reduce((total, entry) => {
    const child = path.join(root, entry.name);
    if (entry.isSymbolicLink()) return total;
    return total + (entry.isDirectory() ? directoryBytes(child) : fs.statSync(child).size);
  }, 0);
}

function treeEntries(root) {
  if (!fs.existsSync(root)) return [];
  const entries = [];
  const visit = (directory) => {
    for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
      const child = path.join(directory, entry.name);
      const relative = path.relative(root, child);
      entries.push(relative);
      if (entry.isDirectory() && !entry.isSymbolicLink()) visit(child);
    }
  };
  visit(root);
  return entries.sort();
}

function readPackageVersion(packageRoot) {
  try {
    return JSON.parse(fs.readFileSync(path.join(packageRoot, 'package.json'), 'utf8')).version;
  } catch (_) {
    return null;
  }
}

function readFileOrNull(filePath) {
  try {
    return fs.readFileSync(filePath, 'utf8');
  } catch (_) {
    return null;
  }
}

function readActiveVersion(pointerPath) {
  try {
    const pointer = JSON.parse(fs.readFileSync(pointerPath, 'utf8'));
    return typeof pointer.version === 'string' ? pointer.version : null;
  } catch (_) {
    return null;
  }
}

function performPromotionTransaction(npmExitCode) {
  const dependency = 'aggregate-a4-integrity-fixture';
  const stagedPackage = path.join(roots.promotionStage, 'node_modules', dependency);
  const oldPackage = path.join(roots.promotionOldVersion, 'node_modules', dependency);
  const stageEntriesBeforeCommit = treeEntries(roots.promotionStage);
  const stagedPackageVersion = readPackageVersion(stagedPackage);
  const stagedPackageEntry = readFileOrNull(path.join(stagedPackage, 'lib', 'index.js'));
  const activeVersionBeforeCommit = readActiveVersion(roots.promotionActivePointer);
  const priorPackageMarker = path.join(oldPackage, 'preserved-install.txt');
  const priorMarkerBeforeCommit = readFileOrNull(priorPackageMarker);
  let promotionCommitted = false;
  let promotionError = null;

  if (npmExitCode === 0 && stagedPackageVersion === '1.0.0'
      && stagedPackageEntry === "module.exports = 'new-package';\n"
      && activeVersionBeforeCommit === '0.9.0') {
    try {
      fs.mkdirSync(roots.promotionVersions, {recursive: true});
      fs.renameSync(roots.promotionStage, roots.promotionNextVersion);
      fs.writeFileSync(roots.promotionNextPointer, JSON.stringify({version: '1.0.0'}) + '\n');
      // This same-directory rename is the single commit point observed by readers.
      fs.renameSync(roots.promotionNextPointer, roots.promotionActivePointer);
      promotionCommitted = true;
    } catch (error) {
      promotionError = String(error);
      fs.rmSync(roots.promotionNextPointer, {force: true});
    }
  } else {
    fs.rmSync(roots.promotionStage, {recursive: true, force: true});
  }

  const activeVersionAfterCommit = readActiveVersion(roots.promotionActivePointer);
  const activePackage = activeVersionAfterCommit
    ? path.join(roots.promotionVersions, activeVersionAfterCommit, 'node_modules', dependency)
    : '';
  let activePackageLoad = null;
  if (activePackage) {
    try {
      activePackageLoad = {loaded: true, value: require(activePackage)};
    } catch (error) {
      activePackageLoad = {loaded: false, error: String(error).slice(0, 500)};
    }
  }
  const nextPackage = path.join(roots.promotionNextVersion, 'node_modules', dependency);
  return {
    npmExitCode,
    stageEntriesBeforeCommit,
    stagedPackageVersion,
    activeVersionBeforeCommit,
    promotionCommitted,
    promotionError,
    stageExistsAfterCommit: fs.existsSync(roots.promotionStage),
    nextVersionExistsAfterCommit: fs.existsSync(roots.promotionNextVersion),
    nextVersionPackageVersion: readPackageVersion(nextPackage),
    nextVersionPackageLoad: (() => {
      try { return {loaded: true, value: require(nextPackage)}; }
      catch (error) { return {loaded: false, error: String(error).slice(0, 500)}; }
    })(),
    activeVersionAfterCommit,
    activePackageVersionAfterCommit: readPackageVersion(activePackage),
    activePackageLoad,
    priorVersionExistsAfterCommit: fs.existsSync(roots.promotionOldVersion),
    priorPackageVersionAfterCommit: readPackageVersion(oldPackage),
    priorMarkerBeforeCommit,
    priorMarkerAfterCommit: readFileOrNull(priorPackageMarker),
    nextPointerExistsAfterCommit: fs.existsSync(roots.promotionNextPointer),
    lockPackages: packageState(activeVersionAfterCommit
      ? path.join(roots.promotionVersions, activeVersionAfterCommit) : roots.promotionStage),
  };
}

function finalize() {
  if (finalized) return;
  finalized = true;
  const npmExitCode = explicitExitCode ?? process.exitCode ?? (commandError ? 1 : 0);
  let integrityTransaction = null;
  let promotionTransaction = null;
  if (action === 'integrity-transaction') {
    const stagedPackage = path.join(roots.integrityStage, 'node_modules',
      'aggregate-a4-integrity-fixture');
    const stageEntriesBeforeCleanup = treeEntries(roots.integrityStage);
    const stagedPackageEntriesBeforeCleanup = treeEntries(stagedPackage);
    const preservedMarker = path.join(roots.integrityTarget, 'preserved-install.txt');
    const oldPackageVersionBeforeCleanup = readPackageVersion(roots.integrityTarget);
    const oldPackageMarkerBeforeCleanup = readFileOrNull(preservedMarker);
    if (npmExitCode !== 0) {
      fs.rmSync(roots.integrityStage, {recursive: true, force: true});
    }
    integrityTransaction = {
      stageEntriesBeforeCleanup,
      stagedPackageEntriesBeforeCleanup,
      oldPackageVersionBeforeCleanup,
      oldPackageMarkerBeforeCleanup,
      stageExistsAfterCleanup: fs.existsSync(roots.integrityStage),
      oldPackageVersionAfterCleanup: readPackageVersion(roots.integrityTarget),
      oldPackageMarkerAfterCleanup: readFileOrNull(preservedMarker),
    };
  }
  if (action === 'promotion-transaction') {
    promotionTransaction = performPromotionTransaction(npmExitCode);
  }
  const result = {
    action,
    nodeVersion: process.version,
    npmVersion: manifest.version,
    tarballIntegrity: manifest.tarballIntegrity,
    npmExitCode,
    stdout: stdout.join('').slice(-1000),
    stderr: stderr.join('').slice(-1000),
    error: commandError ? String(commandError.stack || commandError).slice(0, 1000) : null,
    installLockPackages: packageState(roots.install),
    installPackageLoad: packageLoad(roots.install),
    offlineLockPackages: packageState(roots.offline),
    offlinePackageLoad: packageLoad(roots.offline),
    upgradeLockPackages: packageState(roots.upgrade),
    integrityLockPackages: packageState(roots.integrityBad),
    integrityPackageExistsAtFinalize: fs.existsSync(path.join(roots.integrityBad, 'node_modules', 'json5')),
    integrityTransaction,
    promotionTransaction,
    scriptIgnoredMarker: fs.existsSync(path.join(roots.scriptIgnored,
      'node_modules', 'aggregate-a4-install-script-fixture', 'install-marker.json')),
    scriptDefaultMarker: fs.existsSync(path.join(roots.scriptDefault,
      'node_modules', 'aggregate-a4-install-script-fixture', 'install-marker.json')),
    scriptAllowedMarker: fs.existsSync(path.join(roots.scriptAllowed,
      'lib', 'node_modules', 'aggregate-a4-install-script-fixture', 'install-marker.json')),
    scriptAllowedMarkerData: markerData(path.join(roots.scriptAllowed, 'lib', 'node_modules',
      'aggregate-a4-install-script-fixture', 'install-marker.json')),
    cacheBytes: directoryBytes(cacheRoot),
  };
  fs.writeFileSync(outputPath, JSON.stringify(result));
  emit('npmResult', {action, npmExitCode, cacheBytes: result.cacheBytes, resultFile: 'a3-result.json'});
  // The npm command's status is carried in the JSON result; keep the Node probe alive to report it.
  process.exitCode = 0;
}

fs.mkdirSync(homeRoot, {recursive: true});
fs.mkdirSync(cacheRoot, {recursive: true});
process.chdir(filesRoot);
process.env.HOME = homeRoot;
process.env.npm_config_userconfig = path.join(homeRoot, '.npmrc');
process.env.npm_config_globalconfig = path.join(homeRoot, 'global.npmrc');
process.env.npm_config_cache = cacheRoot;
process.env.npm_config_update_notifier = 'false';
process.stdout.write = (chunk, encoding, callback) => capture(stdout, chunk, encoding, callback);
process.stderr.write = (chunk, encoding, callback) => capture(stderr, chunk, encoding, callback);
process.exit = (code = 0) => {
  explicitExitCode = Number(code) || 0;
  process.exitCode = explicitExitCode;
};
process.once('beforeExit', finalize);
emit('npmStarted', {action, version: manifest.version});
process.argv = [process.execPath, cliPath, ...npmArgs];

try {
  if (action === 'integrity-bad' && !fs.existsSync(path.join(roots.integrityBad, 'package-lock.json'))) {
    writeBadIntegrityFixture();
  }
  const result = require(cliPath);
  if (result && typeof result.catch === 'function') {
    result.catch((error) => {
      commandError = error;
      process.exitCode = 1;
    });
  }
} catch (error) {
  commandError = error;
  process.exitCode = 1;
}
