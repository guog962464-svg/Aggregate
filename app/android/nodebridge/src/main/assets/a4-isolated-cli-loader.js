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
function snapshotRealpath(original) {
  return function (input, options) {
    const pathname = input instanceof URL ? fileURLToPath(input) :
      Buffer.isBuffer(input) ? input.toString() : input;
    if (typeof pathname !== 'string' || !pathname.startsWith(snapshotPath)) {
      return original(input, options);
    }
    if (!hasModule(pathname.slice(snapshotPath.length))) {
      const error = new Error('File absent from snapshot');
      error.code = 'ENOENT';
      throw error;
    }
    const encoding = typeof options === 'string' ? options : options?.encoding;
    const canonical = Buffer.from(pathname);
    return encoding === 'buffer' ? canonical : canonical.toString(encoding || 'utf8');
  };
}
const systemRealpathSync = snapshotFs.realpathSync;
snapshotFs.realpathSync = snapshotRealpath(systemRealpathSync);
snapshotFs.realpathSync.native = snapshotRealpath(systemRealpathSync.native);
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
