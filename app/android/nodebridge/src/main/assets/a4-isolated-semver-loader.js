// This fixture resolves only the fixed in-memory semver tree.
// Built-ins are resolved by Node. No app-private directories are passed in.
const fixtureRoot = 'file:///aggregate-semver-fixture/';
const {createRequire, isBuiltin, registerHooks} = require('node:module');
const entry = new URL('bin/semver.js', fixtureRoot);
registerHooks({
  resolve(specifier, context, next) {
    if (isBuiltin(specifier) || !context.parentURL?.startsWith(fixtureRoot)) {
      return next(specifier, context);
    }
    if (!(specifier.startsWith('./') || specifier.startsWith('../'))) {
      throw new Error('Unsupported fixture import: ' + specifier);
    }
    const resolved = new URL(specifier, context.parentURL).href;
    if (!resolved.startsWith(fixtureRoot)) {
      throw new Error('Fixture import escapes root');
    }
    const name = resolved.slice(fixtureRoot.length);
    const index = !name || name.endsWith('/') ? name + 'index.js' : name + '/index.js';
    for (const candidate of [name, name + '.js', name + '.json', index]) {
      if (Object.hasOwn(fixtureFiles, candidate)) {
        return {url: fixtureRoot + candidate, shortCircuit: true};
      }
    }
    throw new Error('Unknown fixture import: ' + specifier);
  },
  load(url, context, next) {
    if (!url.startsWith(fixtureRoot)) return next(url, context);
    const name = url.slice(fixtureRoot.length);
    return {
      format: name.endsWith('.json') ? 'json' : 'commonjs',
      source: fixtureFiles[name],
      shortCircuit: true,
    };
  },
});
process.argv = [process.execPath, entry.pathname, ...process.argv.slice(2)];
createRequire(fixtureRoot + 'loader.cjs')('./bin/semver.js');
