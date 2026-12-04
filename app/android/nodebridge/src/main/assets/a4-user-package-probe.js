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
const activePointerPath = path.join(packageStore, 'active.json');
const npmManifest = JSON.parse(fs.readFileSync(path.join(filesRoot, 'a4-npm-manifest.json'), 'utf8'));
const npmCliPath = path.join(filesRoot, 'a4-npm-cli', 'bin', 'npm-cli.js');
const requestPath = process.argv[6];
if (typeof requestPath !== 'string' || requestPath.length === 0) {
  throw new Error('one-shot package request path is required');
}
const request = JSON.parse(fs.readFileSync(requestPath, 'utf8'));
fs.rmSync(requestPath);

const stdout = [];
const stderr = [];
let outputBytes = 0;
let outputTruncated = false;
let explicitExitCode;
let commandError;
let stagePath;
let promotedPath;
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
      !['.js', '.cjs', '.mjs'].includes(extension)) return null;
  return {absolute: realFile, relative: path.relative(root, realFile).split(path.sep).join('/')};
}

function readActivePackage() {
  const pointer = JSON.parse(fs.readFileSync(activePointerPath, 'utf8'));
  const versionId = pointer.versionId;
  if (typeof versionId !== 'string' || !/^\d+-[a-f0-9]{8}$/.test(versionId)) {
    throw new Error('active package pointer is invalid');
  }
  const packageStoreReal = fs.realpathSync(packageStore);
  if (packageStoreReal !== path.resolve(packageStore)) {
    throw new Error('package store root is not canonical');
  }
  const expectedVersionsRoot = path.join(packageStoreReal, 'versions');
  if (fs.realpathSync(versionsRoot) !== expectedVersionsRoot) {
    throw new Error('package versions root is not canonical');
  }
  const versionRoot = path.join(expectedVersionsRoot, versionId);
  if (fs.realpathSync(versionRoot) !== versionRoot) {
    throw new Error('active package version directory is not canonical');
  }
  const metadata = JSON.parse(fs.readFileSync(path.join(versionRoot, 'aggregate-cli.json'), 'utf8'));
  if (!isPackageName(metadata.packageName) || typeof metadata.packageVersion !== 'string' ||
      typeof metadata.packageSpec !== 'string' || !metadata.binFiles || typeof metadata.binFiles !== 'object') {
    throw new Error('installed package metadata is invalid');
  }
  return {versionRoot, metadata};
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

function configureNodeExecutionEnvironment() {
  const homeRoot = path.join(packageStore, 'home');
  fs.mkdirSync(homeRoot, {recursive: true});
  process.chdir(filesRoot);
  process.env.HOME = homeRoot;
  process.env.PATH = `${path.join(filesRoot, 'node-bin')}:${process.env.PATH || ''}`;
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

function installRequestedPackage() {
  const {name, version} = parsePinnedSpec(request.packageSpec);
  fs.mkdirSync(stagingRoot, {recursive: true});
  const stageId = `${Date.now()}-${crypto.randomBytes(4).toString('hex')}`;
  stagePath = path.join(stagingRoot, stageId);
  const installRoot = path.join(stagePath, 'install');
  fs.mkdirSync(installRoot, {recursive: true});
  fs.writeFileSync(path.join(installRoot, 'package.json'), JSON.stringify({
    name: 'aggregate-debug-local-cli',
    version: '1.0.0',
    private: true,
  }));

  configureNpmEnvironment(installRoot, stagePath);
  const args = [
    'install', '--prefix', installRoot,
    '--ignore-scripts', '--save-exact', '--package-lock=true',
    '--no-audit', '--no-fund', '--no-progress', '--loglevel=notice',
    '--cache', path.join(packageStore, 'cache'),
    '--userconfig', path.join(stagePath, 'npm-user.npmrc'),
    '--globalconfig', path.join(stagePath, 'npm-global.npmrc'),
    '--registry=https://registry.npmjs.org/',
    request.packageSpec,
  ];
  process.argv = [process.execPath, npmCliPath, ...args];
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
  });
  if (Buffer.byteLength(packageMetadata, 'utf8') > MAX_PACKAGE_METADATA_BYTES) {
    throw new Error('installed package metadata exceeds the size limit');
  }
  fs.writeFileSync(path.join(stagePath, 'aggregate-cli.json'), packageMetadata);

  const versionId = `${Date.now()}-${crypto.randomBytes(4).toString('hex')}`;
  promotedPath = path.join(versionsRoot, versionId);
  fs.mkdirSync(versionsRoot, {recursive: true});
  fs.renameSync(stagePath, promotedPath);
  stagePath = null;

  const nextPointer = path.join(packageStore, `active.json.next-${crypto.randomBytes(4).toString('hex')}`);
  fs.writeFileSync(nextPointer, JSON.stringify({versionId}) + '\n');
  try {
    fs.renameSync(nextPointer, activePointerPath);
    promotionCommitted = true;
  } catch (error) {
    fs.rmSync(nextPointer, {force: true});
    throw error;
  }
  return {promoted: true, versionId, packageSpec: request.packageSpec,
    packageName: name, packageVersion: version, packageCliBins};
}

function runInstalledCli() {
  cliResult = {
    action: request.action,
    requestId: request.requestId,
    generation: request.generation,
    bin: request.packageCliBin,
  };
  const {versionRoot, metadata} = readActivePackage();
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

  configureNodeExecutionEnvironment();
  process.argv = [process.execPath, resolved.absolute, ...request.cliArgs];
  cliResult = {packageSpec: metadata.packageSpec, packageName: metadata.packageName,
    packageVersion: metadata.packageVersion, bin: binName,
    action: request.action, requestId: request.requestId,
    generation: request.generation};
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
      if (promotedPath && !promotionCommitted) fs.rmSync(promotedPath, {recursive: true, force: true});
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

fs.mkdirSync(packageStore, {recursive: true});
process.on('uncaughtExceptionMonitor', handleFatalCliException);
if (request.action === 'run-cli') installCliExitHooks();
else process.once('beforeExit', finalize);
try {
  if (request.action === 'install') installRequestedPackage();
  else if (request.action === 'run-cli') runInstalledCli();
  else throw new Error('unsupported package action');
} catch (error) {
  recordError(error);
}
