// Built-ins are resolved by Node. Local modules come only from the snapshot.
const fixtureRoot = 'file:///aggregate-cli-snapshot/';
const {createRequire, isBuiltin, registerHooks, syncBuiltinESMExports} = require('node:module');
const entry = new URL(entryPath, fixtureRoot);
const packageRoots = graphPackages.map(name => name + '/').sort((a, b) => b.length - a.length);
const packageRootOf = name => packageRoots.find(root => name.startsWith(root)) || '';

function dependencyRoot(parent, name) {
  let ancestor = packageRootOf(parent).slice(0, -1);
  while (ancestor) {
    const nested = ancestor + '/node_modules/' + name + '/';
    if (packageRoots.includes(nested)) return nested;
    const previous = ancestor.lastIndexOf('/node_modules/');
    ancestor = previous < 0 ? '' : ancestor.slice(0, previous);
  }
  return 'node_modules/' + name + '/';
}
const hasModule = name => Object.hasOwn(fixtureFiles, name);

// The snapshot has canonical file names and contains no filesystem symlinks.
const snapshotFs = require('node:fs');
const {fileURLToPath, pathToFileURL} = require('node:url');
const snapshotPath = fileURLToPath(fixtureRoot);
const resourceFiles = typeof snapshotResources === 'undefined' ? {} : snapshotResources;
const snapshotDirectories = new Map();
for (const file of [...Object.keys(fixtureFiles), ...Object.keys(resourceFiles)]) {
  let path = file;
  while (path) {
    const separator = path.lastIndexOf('/');
    const parent = path.slice(0, Math.max(0, separator));
    let children = snapshotDirectories.get(parent);
    if (!children) snapshotDirectories.set(parent, children = new Set());
    const basename = path.slice(separator + 1);
    if (children.has(basename)) break;
    children.add(basename);
    path = parent;
  }
}
function snapshotKey(input) {
  const pathname = input instanceof URL ? fileURLToPath(input) :
    Buffer.isBuffer(input) ? input.toString() : input;
  if (typeof pathname !== 'string') return undefined;
  if (pathname === snapshotPath.slice(0, -1)) return '';
  if (pathname.startsWith(snapshotPath)) return pathname.slice(snapshotPath.length);
}
function snapshotError(code, syscall, path) {
  return Object.assign(new Error(code + ': ' + syscall + ' ' + path), {code, syscall, path});
}
function snapshotEncoding(options) {
  return typeof options === 'string' ? options : options?.encoding;
}
function snapshotText(name) {
  if (hasModule(name)) return fixtureFiles[name];
  if (Object.hasOwn(resourceFiles, name)) return resourceFiles[name];
}
function snapshotRealpath(original) {
  return function (input, options) {
    const key = snapshotKey(input);
    if (key === undefined) return original(input, options);
    if (snapshotText(key) === undefined && !snapshotDirectories.has(key)) {
      throw snapshotError('ENOENT', 'realpath', input);
    }
    const encoding = snapshotEncoding(options);
    const canonical = Buffer.from(snapshotPath + key);
    return encoding === 'buffer' ? canonical : canonical.toString(encoding || 'utf8');
  };
}
const systemRealpathSync = snapshotFs.realpathSync;
snapshotFs.realpathSync = snapshotRealpath(systemRealpathSync);
snapshotFs.realpathSync.native = snapshotRealpath(systemRealpathSync.native);
const systemReadFileSync = snapshotFs.readFileSync;
snapshotFs.readFileSync = function (input, options) {
  const key = snapshotKey(input);
  if (key === undefined) return systemReadFileSync(input, options);
  if (options?.flag !== undefined && options.flag !== 'r') throw snapshotError('EROFS', 'open', input);
  const text = snapshotText(key);
  if (text === undefined) {
    throw snapshotError(snapshotDirectories.has(key) ? 'EISDIR' : 'ENOENT', 'read', input);
  }
  const bytes = Buffer.from(text);
  const encoding = snapshotEncoding(options);
  return encoding && encoding !== 'buffer' ? bytes.toString(encoding) : bytes;
};
const systemReaddirSync = snapshotFs.readdirSync;
snapshotFs.readdirSync = function (input, options) {
  const key = snapshotKey(input);
  if (key === undefined) return systemReaddirSync(input, options);
  if (options?.withFileTypes || options?.recursive) throw snapshotError('ENOTSUP', 'scandir', input);
  const children = snapshotDirectories.get(key.replace(/\/$/, ''));
  if (!children) throw snapshotError(snapshotText(key) === undefined ? 'ENOENT' : 'ENOTDIR', 'scandir', input);
  const encoding = snapshotEncoding(options);
  return [...children].sort().map(name => {
    const bytes = Buffer.from(name);
    return encoding === 'buffer' ? bytes : bytes.toString(encoding || 'utf8');
  });
};
const systemStatSync = snapshotFs.statSync;
snapshotFs.statSync = function (input, options) {
  const key = snapshotKey(input);
  if (key === undefined) return systemStatSync(input, options);
  if (options?.bigint) throw snapshotError('ENOTSUP', 'stat', input);
  const directory = snapshotDirectories.has(key.replace(/\/$/, ''));
  const text = snapshotText(key);
  if (text === undefined && !directory) {
    if (options?.throwIfNoEntry === false) return undefined;
    throw snapshotError('ENOENT', 'stat', input);
  }
  const {S_IFDIR, S_IFREG} = snapshotFs.constants;
  return Object.assign(Object.create(snapshotFs.Stats.prototype), {
    mode: directory ? S_IFDIR | 0o555 : S_IFREG | 0o444,
    size: directory ? 0 : Buffer.byteLength(text),
  });
};
syncBuiltinESMExports();

function fileCandidate(name) {
  return [name, name + '.js', name + '.json'].find(hasModule);
}

function moduleCandidate(name, floor) {
  if (!name.startsWith(floor)) return undefined;
  const file = fileCandidate(name);
  if (file) return file;
  const directory = name && !name.endsWith('/') ? name + '/' : name;
  const manifest = directory + 'package.json';
  if (hasModule(manifest)) {
    const {main} = JSON.parse(fixtureFiles[manifest]);
    if (typeof main === 'string' && main.length > 0) {
      const target = new URL(main, fixtureRoot + directory).href;
      if (target.startsWith(fixtureRoot + floor)) {
        const path = target.slice(fixtureRoot.length);
        const candidate = fileCandidate(path) || fileCandidate(path.replace(/\/?$/, '/') + 'index');
        if (candidate) return candidate;
      }
    }
  }
  return fileCandidate(directory + 'index');
}

function moduleFormat(name) {
  if (name.endsWith('.json')) return 'json';
  if (name.endsWith('.mjs')) return 'module';
  if (name.endsWith('.cjs')) return 'commonjs';

  const root = packageRootOf(name);
  let parent = name.slice(0, name.lastIndexOf('/') + 1);
  while (parent.length >= root.length) {
    const manifest = parent + 'package.json';
    if (hasModule(manifest)) {
      return JSON.parse(fixtureFiles[manifest]).type === 'module' ? 'module' : 'commonjs';
    }
    if (parent === root) break;
    parent = parent.slice(0, parent.slice(0, -1).lastIndexOf('/') + 1);
  }
  return 'commonjs';
}

// Support exact exports. Unsupported forms never fall through
// to package main or expose an undeclared subpath.
function conditionalTarget(target, conditions) {
  if (target === null || typeof target === 'string') return target;
  if (!target || typeof target !== 'object' || Array.isArray(target)) {
    throw new Error('Unsupported snapshot export target');
  }
  for (const [condition, value] of Object.entries(target)) {
    if (condition.startsWith('.')) throw new Error('Invalid nested export condition');
    if (!conditions.has(condition)) continue;
    const match = conditionalTarget(value, conditions);
    if (match !== undefined) return match;
  }
  return undefined;
}

function exportedModule(exports, subpath, floor, context) {
  const key = subpath ? './' + subpath : '.';
  let target = exports;
  if (exports && typeof exports === 'object' && !Array.isArray(exports)) {
    const keys = Object.keys(exports);
    if (keys.some(name => name.startsWith('.'))) {
      if (keys.some(name => !name.startsWith('.'))) throw new Error('Invalid snapshot export map');
      target = Object.hasOwn(exports, key) ? exports[key] : undefined;
    } else if (key !== '.') {
      target = undefined;
    }
  } else if (key !== '.') {
    target = undefined;
  }
  const conditions = new Set(['default']);
  for (const name of ['node', 'require', 'import']) {
    if (context.conditions.includes(name)) conditions.add(name);
  }
  const selected = target === undefined ? undefined : conditionalTarget(target, conditions);
  if (typeof selected !== 'string' || !selected.startsWith('./') ||
      selected.slice(2).split('/').some(part =>
        !/^[a-zA-Z0-9._~-]+$/.test(part) || ['.', '..', 'node_modules'].includes(part))) {
    throw new Error('Module is not exported by snapshot package');
  }
  const name = floor + selected.slice(2);
  if (!hasModule(name) || packageRootOf(name) !== floor) {
    throw new Error('Snapshot export target is unavailable');
  }
  return name;
}

registerHooks({
  resolve(specifier, context, next) {
    if (specifier === entry.href && context.conditions.includes('import')) {
      return {url: entry.href, shortCircuit: true};
    }
    if (isBuiltin(specifier) || !context.parentURL?.startsWith(fixtureRoot)) {
      return next(specifier, context);
    }
    const parent = context.parentURL.slice(fixtureRoot.length);
    let name;
    let floor;
    let exported;
    let exact = context.conditions.includes('import');
    if (specifier.startsWith(snapshotPath) || specifier.startsWith(fixtureRoot) ||
        specifier.startsWith('./') || specifier.startsWith('../')) {
      floor = packageRootOf(parent);
      const target = specifier.startsWith(snapshotPath) ? pathToFileURL(specifier).href :
        new URL(specifier, context.parentURL).href;
      if (!target.startsWith(fixtureRoot + floor)) throw new Error('Import escapes snapshot package');
      name = target.slice(fixtureRoot.length);
    } else {
      const parts = specifier.split('/');
      const owner = parts.slice(0, specifier.startsWith('@') ? 2 : 1).join('/');
      floor = dependencyRoot(parent, owner);
      if (!packageRoots.includes(floor)) throw new Error('Module absent from lock snapshot');
      const subpath = parts.slice(owner.split('/').length).join('/');
      exact = exact && subpath.length > 0;
      const manifest = JSON.parse(fixtureFiles[floor + 'package.json']);
      if (manifest.exports != null) {
        exported = exportedModule(manifest.exports, subpath, floor, context);
      }
      const target = new URL(floor + subpath, fixtureRoot).href;
      if (target !== fixtureRoot + floor.slice(0, -1) && !target.startsWith(fixtureRoot + floor)) {
        throw new Error('Import escapes snapshot dependency');
      }
      name = target.slice(fixtureRoot.length);
      if (name === floor.slice(0, -1)) name = floor;
    }
    const candidate = exported ?? (exact ? (hasModule(name) ? name : undefined) : moduleCandidate(name, floor));
    if (!candidate || (floor && packageRootOf(candidate) !== floor)) {
      throw new Error('Module absent from snapshot package');
    }
    if (context.conditions.includes('require') && moduleFormat(candidate) === 'module') {
      throw new Error('Snapshot ES modules must be imported');
    }
    return {url: fixtureRoot + candidate, shortCircuit: true};
  },
  load(url, context, next) {
    if (!url.startsWith(fixtureRoot)) return next(url, context);
    const name = url.slice(fixtureRoot.length);
    if (!hasModule(name)) throw new Error('Module absent from snapshot');
    return {
      format: moduleFormat(name),
      source: fixtureFiles[name],
      shortCircuit: true,
    };
  },
});
// Embedded Node returns the fatal exit receipt without printing its default
// diagnostic. Observe unhandled failures without taking over exit handling.
const {isNativeError} = require('node:util').types;
const writeCliStderr = snapshotFs.writeSync;
process.on('uncaughtExceptionMonitor', (error) => {
  if (process.listenerCount('uncaughtException') || process.hasUncaughtExceptionCaptureCallback()) return;
  const message = isNativeError(error)
    ? Object.getOwnPropertyDescriptor(error, 'message')?.value
    : error;
  const detail = typeof message === 'string' && message.length
    ? ': ' + message.slice(0, 512).replace(/[\r\n]+/g, ' ')
    : '';
  try {
    writeCliStderr(2, 'Uncaught CLI exception' + detail + '\n');
  } catch {
    // A closed diagnostic stream must not interrupt Node's fatal exit path.
  }
});
process.argv = [process.execPath, entry.pathname, ...process.argv.slice(2)];
if (moduleFormat(entryPath) === 'module') {
  const vm = require('node:vm');
  let settled = false;
  process.once('beforeExit', () => {
    if (!settled && !process.exitCode) process.exitCode = 13;
  });
  vm.runInThisContext('import(' + JSON.stringify(entry.href) + ')', {
    importModuleDynamically: vm.constants.USE_MAIN_CONTEXT_DEFAULT_LOADER,
  }).then(() => {
    settled = true;
  }, error => {
    settled = true;
    process.stderr.write(String(error).slice(0, 2048) + '\n');
    process.exitCode = 1;
  });
} else {
  createRequire(fixtureRoot + 'loader.cjs')('./' + entryPath);
}
