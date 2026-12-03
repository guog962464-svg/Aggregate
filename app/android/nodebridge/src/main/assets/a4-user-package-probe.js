'use strict';

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const {pathToFileURL} = require('url');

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
const terminateNodeProcess = process.exit.bind(process);

function emit(type, payload = {}) {
  fs.appendFileSync(eventsPath, JSON.stringify({type, ...payload}) + '\n');
}

function capture(target, chunk, encoding, callback) {
  const value = Buffer.isBuffer(chunk) ? chunk.toString() : String(chunk);
  const remaining = 16384 - outputBytes;
  if (remaining > 0) {
    const bytes = Buffer.from(value);
    const kept = bytes.length > remaining ? bytes.subarray(0, remaining).toString() : value;
    target.push(kept);
    outputBytes += Math.min(bytes.length, remaining);
    if (bytes.length > remaining) outputTruncated = true;
  } else if (value.length > 0) {
    outputTruncated = true;
  }
  if (typeof encoding === 'function') encoding();
  else if (typeof callback === 'function') callback();
  return true;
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

function resolvePackageFile(packageRoot, target) {
  if (typeof target !== 'string' || target.length === 0 || target.includes('\0')) return null;
  const root = fs.realpathSync(packageRoot);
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
  const versionRoot = path.join(versionsRoot, versionId);
  const metadata = JSON.parse(fs.readFileSync(path.join(versionRoot, 'aggregate-cli.json'), 'utf8'));
  if (!isPackageName(metadata.packageName) || typeof metadata.packageVersion !== 'string' ||
      typeof metadata.packageSpec !== 'string' || !metadata.binFiles || typeof metadata.binFiles !== 'object') {
    throw new Error('installed package metadata is invalid');
  }
  return {versionRoot, metadata};
}

function discoverBins(packageRoot, manifest) {
  let entries = manifest.bin;
  if (typeof entries === 'string') entries = {[manifest.name.split('/').pop()]: entries};
  if (!entries || typeof entries !== 'object' || Array.isArray(entries)) return {};
  const bins = {};
  for (const [name, target] of Object.entries(entries)) {
    if (!isValidBinName(name)) continue;
    const resolved = resolvePackageFile(packageRoot, target);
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

function configureNpmEnvironment() {
  const homeRoot = path.join(packageStore, 'home');
  const cacheRoot = path.join(packageStore, 'cache');
  fs.mkdirSync(cacheRoot, {recursive: true});
  configureNodeExecutionEnvironment();
  process.env.npm_config_userconfig = path.join(homeRoot, '.npmrc');
  process.env.npm_config_globalconfig = path.join(homeRoot, 'global.npmrc');
  process.env.npm_config_cache = cacheRoot;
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

  configureNpmEnvironment();
  const args = [
    'install', '--prefix', installRoot,
    '--ignore-scripts', '--save-exact', '--package-lock=true',
    '--no-audit', '--no-fund', '--no-progress', '--loglevel=notice',
    '--cache', path.join(packageStore, 'cache'),
    '--registry=https://registry.npmjs.org/',
    request.packageSpec,
  ];
  process.argv = [process.execPath, npmCliPath, ...args];
  emit('npmStarted', {version: npmManifest.version, packageSpec: request.packageSpec});
  try {
    const result = require(npmCliPath);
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
  return {name, version};
}

function promoteInstalledPackage(npmExitCode) {
  if (npmExitCode !== 0) {
    if (stagePath) fs.rmSync(stagePath, {recursive: true, force: true});
    return {
      promoted: false,
      packageSpec: request.packageSpec,
      npmExitCode,
      error: commandError ? String(commandError.stack || commandError).slice(0, 1000) : null,
    };
  }
  const {name, version} = parsePinnedSpec(request.packageSpec);
  const installRoot = path.join(stagePath, 'install');
  const packageRoot = path.join(installRoot, 'node_modules', ...name.split('/'));
  const manifest = JSON.parse(fs.readFileSync(path.join(packageRoot, 'package.json'), 'utf8'));
  if (manifest.name !== name || manifest.version !== version) {
    throw new Error('installed package name or version differs from the exact request');
  }
  const binFiles = discoverBins(packageRoot, manifest);
  const packageCliBins = Object.keys(binFiles).sort();
  fs.writeFileSync(path.join(stagePath, 'aggregate-cli.json'), JSON.stringify({
    packageSpec: request.packageSpec,
    packageName: name,
    packageVersion: version,
    packageCliBins,
    binFiles,
  }));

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
  const {versionRoot, metadata} = readActivePackage();
  const binName = request.packageCliBin;
  if (!isValidBinName(binName) || !metadata.packageCliBins.includes(binName)) {
    throw new Error('requested CLI is not advertised by the active package');
  }
  const packageRoot = path.join(versionRoot, 'install', 'node_modules', ...metadata.packageName.split('/'));
  const resolved = resolvePackageFile(packageRoot, metadata.binFiles[binName]);
  if (!resolved) throw new Error('installed CLI entry is outside its package or is not JavaScript');

  configureNodeExecutionEnvironment();
  process.argv = [process.execPath, resolved.absolute, ...request.cliArgs];
  cliResult = {packageSpec: metadata.packageSpec, packageName: metadata.packageName,
    packageVersion: metadata.packageVersion, bin: binName,
    action: request.action, requestId: request.requestId,
    generation: request.generation};
  emit('cliStarted', {packageSpec: metadata.packageSpec, bin: binName});
  import(pathToFileURL(resolved.absolute).href).catch((error) => {
    commandError = error;
    stderr.push(String(error.stack || error).slice(0, 1000));
    process.exitCode = 1;
  });
}

function interceptProcessExit() {
  process.exit = (code = 0) => {
    explicitExitCode = Number(code) || 0;
    process.exitCode = explicitExitCode;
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
      commandError = error;
      if (stagePath) fs.rmSync(stagePath, {recursive: true, force: true});
      if (promotedPath && !promotionCommitted) fs.rmSync(promotedPath, {recursive: true, force: true});
      process.exitCode = 1;
      result = {promoted: false, packageSpec: request.packageSpec,
        npmExitCode, error: String(error.stack || error).slice(0, 1000)};
    }
    result = {...result, action: request.action, requestId: request.requestId,
      generation: request.generation,
      exitCode: process.exitCode, npmExitCode,
      stdout: stdout.join(''), stderr: stderr.join(''),
      error: commandError ? String(commandError.stack || commandError).slice(0, 1000) : result.error || null,
      outputTruncated};
    fs.writeFileSync(outputPath, JSON.stringify(result));
    emit('packageInstallResult', {promoted: result.promoted, npmExitCode});
  } else {
    const exitCode = explicitExitCode ?? process.exitCode ?? (commandError ? 1 : 0);
    const result = {...cliResult, exitCode, stdout: stdout.join(''), stderr: stderr.join(''),
      error: commandError ? String(commandError.stack || commandError).slice(0, 1000) : null,
      outputTruncated};
    fs.writeFileSync(outputPath, JSON.stringify(result));
    emit('packageCliResult', {bin: result.bin, exitCode});
    process.exitCode = exitCode;
  }
}

fs.mkdirSync(packageStore, {recursive: true});
process.once('beforeExit', finalize);
try {
  if (request.action === 'install') installRequestedPackage();
  else if (request.action === 'run-cli') runInstalledCli();
  else throw new Error('unsupported package action');
} catch (error) {
  commandError = error;
  process.exitCode = 1;
}
