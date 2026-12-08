// Built-ins are resolved by Node. Local modules come only from the snapshot.
const fixtureRoot = 'file:///aggregate-cli-snapshot/';
const {createRequire, isBuiltin, registerHooks} = require('node:module');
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

registerHooks({
  resolve(specifier, context, next) {
    if (isBuiltin(specifier) || !context.parentURL?.startsWith(fixtureRoot)) {
      return next(specifier, context);
    }
    const parent = context.parentURL.slice(fixtureRoot.length);
    let name;
    let floor;
    if (specifier.startsWith('./') || specifier.startsWith('../')) {
      floor = packageRootOf(parent);
      const target = new URL(specifier, context.parentURL).href;
      if (!target.startsWith(fixtureRoot + floor)) throw new Error('Import escapes snapshot package');
      name = target.slice(fixtureRoot.length);
    } else {
      const parts = specifier.split('/');
      const owner = parts.slice(0, specifier.startsWith('@') ? 2 : 1).join('/');
      floor = dependencyRoot(parent, owner);
      if (!packageRoots.includes(floor)) throw new Error('Module absent from lock snapshot');
      const subpath = parts.slice(owner.split('/').length).join('/');
      const target = new URL(floor + subpath, fixtureRoot).href;
      if (target !== fixtureRoot + floor.slice(0, -1) && !target.startsWith(fixtureRoot + floor)) {
        throw new Error('Import escapes snapshot dependency');
      }
      name = target.slice(fixtureRoot.length);
      if (name === floor.slice(0, -1)) name = floor;
    }
    const candidate = moduleCandidate(name, floor);
    if (!candidate || (floor && packageRootOf(candidate) !== floor)) {
      throw new Error('Module absent from snapshot package');
    }
    return {url: fixtureRoot + candidate, shortCircuit: true};
  },
  load(url, context, next) {
    if (!url.startsWith(fixtureRoot)) return next(url, context);
    const name = url.slice(fixtureRoot.length);
    if (!hasModule(name)) throw new Error('Module absent from snapshot');
    return {
      format: name.endsWith('.json') ? 'json' : 'commonjs',
      source: fixtureFiles[name],
      shortCircuit: true,
    };
  },
});
process.argv = [process.execPath, entry.pathname, ...process.argv.slice(2)];
createRequire(fixtureRoot + 'loader.cjs')('./' + entryPath);
