'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {spawnSync} = require('node:child_process');
const {test} = require('node:test');

const probeAsset = path.resolve(__dirname, '../src/main/assets/a4-user-package-probe.js');

function createFixture() {
  const temporaryRoot = process.platform === 'win32' ? os.tmpdir() : '/tmp';
  const root = fs.mkdtempSync(path.join(temporaryRoot, 'aggregate-a4-user-package-'));
  const npmCliPath = path.join(root, 'a4-npm-cli', 'bin', 'npm-cli.js');
  fs.mkdirSync(path.dirname(npmCliPath), {recursive: true});
  fs.copyFileSync(probeAsset, path.join(root, 'a4-user-package-probe.js'));
  fs.writeFileSync(path.join(root, 'a4-npm-manifest.json'), JSON.stringify({version: '11.2.0'}));
  fs.copyFileSync(path.resolve(__dirname, '../../../test/fixtures/android_stdio_echo.cjs'),
    path.join(path.dirname(npmCliPath), 'stdio-fixture.cjs'));
  fs.writeFileSync(npmCliPath, `
    const fs = require('node:fs');
    const path = require('node:path');
    const args = process.argv.slice(2);
    const prefix = args[args.indexOf('--prefix') + 1];
    const userConfigPath = args[args.indexOf('--userconfig') + 1];
    const globalConfigPath = args[args.indexOf('--globalconfig') + 1];
    if (!args.includes('--ignore-scripts') || !args.includes('--no-audit') ||
        !args.includes('--no-fund') || !args.includes('--registry=https://registry.npmjs.org/') ||
        ['directory', 'file', 'git', 'remote'].some((source) =>
          !args.includes('--allow-' + source + '=none')) ||
        !userConfigPath || !globalConfigPath || process.cwd() !== prefix ||
        process.env.npm_config_registry !== 'https://registry.npmjs.org/') {
      throw new Error('required npm safety flags are missing');
    }
    const userConfig = fs.readFileSync(userConfigPath, 'utf8');
    const globalConfig = fs.readFileSync(globalConfigPath, 'utf8');
    fs.writeFileSync(path.join(__dirname, 'npm-config-observed.json'), JSON.stringify({
      userConfig, globalConfig, userConfigPath, globalConfigPath, prefix, cwd: process.cwd(),
    }));
    if (userConfig !== 'registry=https://registry.npmjs.org/' || globalConfig !== '') {
      throw new Error('fresh npm config was not isolated to the official registry');
    }
    const spec = args[args.length - 1];
    const interruptedFixture = path.join(__dirname, 'interrupted-install');
    if (spec === '@fixture/retry@1.0.0' && !fs.existsSync(interruptedFixture)) {
      fs.writeFileSync(interruptedFixture, 'first attempt');
      fs.writeFileSync(path.join(prefix, 'partial-download'), 'temporary bytes');
      process.kill(process.pid, 'SIGKILL');
    }
    if (spec === 'fixture-cli@9.9.9') {
      process.stderr.write('fixture registry failure');
      process.exit(7);
      fs.writeFileSync(path.join(__dirname, 'after-npm-exit.txt'), 'must not run');
    }
    const at = spec.lastIndexOf('@');
    const name = spec.slice(0, at);
    const version = spec.slice(at + 1);
    if (name === '@fixture/before-registry' || name === '@fixture/after-registry') {
      const rename = fs.renameSync;
      fs.renameSync = (from, to) => {
        rename(from, to);
        if ((name === '@fixture/before-registry' && path.basename(path.dirname(to)) === 'versions') ||
            (name === '@fixture/after-registry' && path.basename(to) === 'packages.json')) {
          process.kill(process.pid, 'SIGKILL');
        }
      };
    }
    const packageRoot = path.join(prefix, 'node_modules', name);
    if (name.startsWith('locked-peer-')) {
      const peers = {leaf: '^1.0.0'};
      const rootKey = 'node_modules/' + name;
      const leafKey = (name === 'locked-peer-child' ? rootKey + '/' : '') + 'node_modules/leaf';
      const packages = {
        [rootKey]: {name, version, bin: {[name]: 'index.js'}, peerDependencies: peers},
      };
      if (name !== 'locked-peer-missing') {
        packages[leafKey] = {name: 'leaf', version: '1.0.0'};
      }
      const lock = {'': {dependencies: {[name]: version}}};
      for (const [key, metadata] of Object.entries(packages)) {
        const directory = path.join(prefix, key);
        fs.mkdirSync(directory, {recursive: true});
        fs.writeFileSync(path.join(directory, 'package.json'), JSON.stringify(metadata));
        fs.writeFileSync(path.join(directory, 'index.js'),
          key === rootKey ? "console.log(require('leaf'));" : "module.exports = 'peer';");
        lock[key] = {
          version: metadata.version,
          resolved: 'https://registry.npmjs.org/fixture.tgz',
          integrity: 'sha512-YQ==',
        };
      }
      lock[rootKey].peerDependencies = name === 'locked-peer-mismatch' ? {leaf: '^2.0.0'} : peers;
      fs.writeFileSync(path.join(prefix, 'package-lock.json'), JSON.stringify({lockfileVersion: 3, packages: lock}));
      process.exit(0);
    }
    if (name === 'nested-cli') {
      const packages = {
        'node_modules/nested-cli': {
          name, version, bin: {'nested-cli': 'index.js'}, dependencies: {leaf: '1.0.0', middle: '1.0.0'},
          source: [
            "console.log(require('leaf') + ':' + require('middle') + ':' + require('leaf/public'));",
            "try { require('leaf/index.js'); } catch { console.log('blocked'); }",
          ].join(' '),
        },
        'node_modules/leaf': {
          name: 'leaf', version: '1.0.0',
          exports: {
            '.': {node: {import: './unused.mjs', require: './index.js'}, default: './wrong.js'},
            './public': './index.js',
            './index.js': null,
          },
          source: "module.exports = 'outer';",
        },
        'node_modules/middle': {
          name: 'middle', version: '1.0.0', dependencies: {leaf: '2.0.0'}, source: "module.exports = require('leaf');",
        },
        'node_modules/middle/node_modules/leaf': {
          name: 'leaf', version: '2.0.0', source: "module.exports = 'inner';",
        },
      };
      const lock = {'': {dependencies: {'nested-cli': version}}};
      for (const [key, {source, ...metadata}] of Object.entries(packages)) {
        const directory = path.join(prefix, key);
        fs.mkdirSync(directory, {recursive: true});
        fs.writeFileSync(path.join(directory, 'package.json'), JSON.stringify(metadata));
        fs.writeFileSync(path.join(directory, 'index.js'), source);
        lock[key] = {
          version: metadata.version,
          resolved: 'https://registry.npmjs.org/fixture.tgz',
          integrity: 'sha512-YQ==',
        };
      }
      fs.writeFileSync(path.join(prefix, 'package-lock.json'), JSON.stringify({lockfileVersion: 3, packages: lock}));
      process.exit(0);
    }
    if (name === '@fixture/link') {
      const outsideRoot = path.join(__dirname, 'linked-package-outside-install');
      fs.mkdirSync(path.join(outsideRoot, 'bin'), {recursive: true});
      fs.writeFileSync(path.join(outsideRoot, 'package.json'), JSON.stringify({
        name, version, bin: {'fixture-cli': 'bin/cli.js'},
      }));
      fs.writeFileSync(path.join(outsideRoot, 'bin', 'cli.js'), "console.log('outside');");
      fs.mkdirSync(path.dirname(packageRoot), {recursive: true});
      fs.symlinkSync(outsideRoot, packageRoot, 'dir');
      process.exit(0);
    }
    fs.mkdirSync(path.join(packageRoot, 'bin'), {recursive: true});
    const isEsm = name === '@fixture/esm-cli' || name === '@fixture/esm-failure';
    const isEsmFailure = name === '@fixture/esm-failure';
    const isOversizedMetadata = name === '@fixture/oversized-meta';
    const isLargeBinInventory = name.startsWith('@fixture/large-bins-');
    const binFile = isEsm ? 'bin/cli.mjs' : 'bin/cli.js';
    let bins = {'fixture-cli': binFile};
    if (isOversizedMetadata) {
      const target = path.join(...Array.from({length: 5}, () => 'd'.repeat(154)), 'cli.js');
      const absoluteTarget = path.join(packageRoot, target);
      fs.mkdirSync(path.dirname(absoluteTarget), {recursive: true});
      fs.writeFileSync(absoluteTarget, "console.log('oversized metadata fixture');");
      bins = Object.fromEntries(Array.from({length: 128}, (_, index) => [
        'c' + String(index).padStart(3, '0') + 'x'.repeat(124), target,
      ]));
    } else if (isLargeBinInventory) {
      bins = Object.fromEntries(Array.from({length: 128}, (_, index) => [
        'b' + String(index).padStart(3, '0') + 'x'.repeat(124), binFile,
      ]));
    }
    fs.writeFileSync(path.join(packageRoot, 'package.json'), JSON.stringify({
      name, version, ...(isEsm ? {type: 'module'} : {}), bin: bins,
    }));
    const cliSource = isEsmFailure ? [
      "await Promise.reject(new Error('esm-entry-failure'));",
    ].join('\\n') : isEsm ? [
      "import fs from 'node:fs';",
      "import path from 'node:path';",
      "import {fileURLToPath} from 'node:url';",
      "const cliPath = fileURLToPath(import.meta.url);",
      "fs.writeFileSync(path.join(path.dirname(cliPath), 'main.json'), JSON.stringify({isMain: import.meta.main, args: process.argv.slice(2)}));",
      "console.log('esm-main:' + import.meta.main);",
    ].join('\\n') : [
      "const fs = require('node:fs');",
      "const path = require('node:path');",
      "if (process.argv.includes('--large-output')) {",
      "  process.stdout.write('o'.repeat(20000));",
      "  process.stderr.write('e'.repeat(20000));",
      "  throw new Error('oversized-cli-error'.repeat(5000));",
      "}",
      "if (process.argv.includes('--multibyte-output')) {",
      "  process.stdout.write('界🙂'.repeat(10000));",
      "  return;",
      "}",
      "if (process.argv.includes('--binary-output')) {",
      "  process.stderr.write(Buffer.alloc(20000, 0xff));",
      "  return;",
      "}",
      "if (process.argv.includes('--uint8-output')) {",
      "  process.stdout.write('x'.repeat(16384));",
      "  process.stdout.write(new Uint8Array(2000000).fill(0x61));",
      "  return;",
      "}",
      "if (process.argv.includes('--handled-exception')) {",
      "  process.once('uncaughtException', (error) => {",
      "    console.log('cli-handled:' + error.message);",
      "    process.exitCode = 5;",
      "  });",
      "  setImmediate(() => { throw new Error('cli-handled-exception'); });",
      "  return;",
      "}",
      "if (process.argv.includes('--handled-exception-exit')) {",
      "  process.once('uncaughtException', (error) => {",
      "    console.log('handled-exit:' + error.message);",
      "    process.exit(0);",
      "  });",
      "  setImmediate(() => { throw new Error('cli-handled-exit-exception'); });",
      "  return;",
      "}",
      "if (process.argv.includes('--before-exit-finish')) {",
      "  process.once('beforeExit', () => {",
      "    setImmediate(() => {",
      "      process.stdout.write('late-before-exit-output\\\\n');",
      "      process.exitCode = 7;",
      "    });",
      "  });",
      "  return;",
      "}",
      "if (process.argv.includes('--exit-code-override')) {",
      "  process.once('exit', () => {",
      "    console.log('exit-listener-output');",
      "    process.exitCode = 7;",
      "  });",
      "  process.exit(3);",
      "}",
      "if (process.argv.includes('--before-exit-exit-listener')) {",
      "  process.once('beforeExit', () => {",
      "    process.once('exit', () => {",
      "      console.log('late-exit-output');",
      "      process.exitCode = 9;",
      "    });",
      "  });",
      "  return;",
      "}",
      "if (process.argv.includes('--exit-listener-throws')) {",
      "  process.once('exit', () => { throw new Error('exit-listener-failure'); });",
      "  process.exit(3);",
      "}",
      "if (process.argv.includes('--exit-listener-throws-handled')) {",
      "  process.on('uncaughtException', (error) => {",
      "    console.log('caught-exit-listener:' + error.message);",
      "    process.exitCode = 7;",
      "  });",
      "  process.on('exit', () => { throw new Error('handled-exit-listener-failure'); });",
      "  process.exit(3);",
      "}",
      "if (process.argv.includes('--nested-exit')) {",
      "  process.once('exit', () => { process.exit(8); });",
      "  process.exit(3);",
      "}",
      "fs.writeFileSync(path.join(__dirname, 'main.json'), JSON.stringify({isMain: require.main === module, args: process.argv.slice(2)}));",
      "console.log('fixture-cli-arg-count:' + process.argv.slice(2).length);",
      "process.exitCode = 4;",
      "process.exit();",
      "fs.writeFileSync(path.join(__dirname, 'after-cli-exit.txt'), 'must not run');",
    ].join('\\n');
    if (name === '@fixture/stdio') {
      fs.copyFileSync(path.join(__dirname, 'stdio-fixture.cjs'), path.join(packageRoot, binFile));
    } else {
      fs.writeFileSync(path.join(packageRoot, binFile), cliSource);
    }
    process.exit(0);
    fs.writeFileSync(path.join(__dirname, 'after-npm-exit.txt'), 'must not run');
  `);
  return {
    root,
    requestPath: path.join(root, 'a4-user-package-request.json'),
    outputPath: path.join(root, 'result.json'),
    eventsPath: path.join(root, 'events.jsonl'),
    generation: 'test-generation',
    nextRequestId: 1,
    packageStore: path.join(root, 'a4-user-packages'),
  };
}

function runProbe(fixture, request) {
  const requestId = fixture.nextRequestId++;
  fs.writeFileSync(fixture.requestPath, JSON.stringify({...request,
    requestId, generation: fixture.generation}));
  fs.rmSync(fixture.outputPath, {force: true});
  const child = spawnSync(
    process.execPath,
    [path.join(fixture.root, 'a4-user-package-probe.js'), fixture.outputPath,
      '0', fixture.eventsPath, '0', fixture.requestPath],
    {encoding: 'utf8', timeout: 10000},
  );
  assert.equal(child.error, undefined, String(child.error));
  return {
    status: child.status,
    signal: child.signal,
    stdout: child.stdout,
    stderr: child.stderr,
    result: fs.existsSync(fixture.outputPath)
      ? JSON.parse(fs.readFileSync(fixture.outputPath, 'utf8'))
      : null,
  };
}

test('seals only peers declared in the lock and resolved alongside the package', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  for (const variant of ['valid', 'missing', 'mismatch', 'child']) {
    const name = 'locked-peer-' + variant;
    const installed = runProbe(fixture, {action: 'install', packageSpec: name + '@1.0.0'});
    assert.equal(installed.result.promoted, true, JSON.stringify(installed.result));
    const directory = path.join(fixture.packageStore, 'versions', installed.result.packageId);
    const seal = JSON.parse(fs.readFileSync(path.join(directory, 'aggregate-cli.json'), 'utf8')).isolatedCliSeal;
    if (variant === 'valid') {
      assert.deepEqual(seal?.packages, {
        ['node_modules/' + name]: '1.0.0',
        'node_modules/leaf': '1.0.0',
      });
      const graphPackages = Object.keys(seal.packages);
      const fixtureFiles = {};
      for (const key of graphPackages) {
        for (const file of ['package.json', 'index.js']) {
          const relative = key + '/' + file;
          fixtureFiles[relative] = fs.readFileSync(path.join(directory, 'install', relative), 'utf8');
        }
      }
      const loader = fs.readFileSync(path.join(__dirname, '../src/main/assets/a4-isolated-cli-loader.js'), 'utf8');
      const execution = spawnSync(process.execPath, ['-e',
        `const fixtureFiles = ${JSON.stringify(fixtureFiles)};
         const graphPackages = ${JSON.stringify(graphPackages)};
         const entryPath = ${JSON.stringify('node_modules/' + name + '/index.js')};
         ${loader}`,
      ], {encoding: 'utf8', timeout: 10000});
      assert.equal(execution.status, 0, execution.stderr);
      assert.equal(execution.stdout, 'peer\n');
    } else {
      assert.equal(seal ?? null, null, variant);
    }
  }
});

test('seals and resolves two locked copies of the same CommonJS package', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const installed = runProbe(fixture, {
    action: 'install', packageSpec: 'nested-cli@1.0.0', cliArgs: [],
  });
  assert.equal(installed.result.promoted, true, JSON.stringify(installed.result));

  const directory = path.join(fixture.packageStore, 'versions', installed.result.packageId);
  const seal = JSON.parse(fs.readFileSync(path.join(directory, 'aggregate-cli.json'), 'utf8')).isolatedCliSeal;
  assert.equal(seal.schemaVersion, 3);
  assert.deepEqual(seal.packages, {
    'node_modules/nested-cli': '1.0.0',
    'node_modules/leaf': '1.0.0',
    'node_modules/middle': '1.0.0',
    'node_modules/middle/node_modules/leaf': '2.0.0',
  });
  assert.equal(seal.files, 8);
  const fixtureFiles = {};
  for (const key of Object.keys(seal.packages)) {
    for (const file of ['package.json', 'index.js']) {
      const name = key + '/' + file;
      fixtureFiles[name] = fs.readFileSync(path.join(directory, 'install', name), 'utf8');
    }
  }
  const loader = fs.readFileSync(path.join(__dirname, '../src/main/assets/a4-isolated-cli-loader.js'), 'utf8');
  const output = spawnSync(process.execPath, ['-e',
    `const fixtureFiles = ${JSON.stringify(fixtureFiles)};
     const graphPackages = ${JSON.stringify(Object.keys(seal.packages))};
     const entryPath = 'node_modules/nested-cli/index.js';
     ${loader}`,
  ], {encoding: 'utf8', timeout: 10000});
  assert.equal(output.status, 0, output.stderr);
  assert.equal(output.stdout, 'outer:inner:outer\nblocked\n');
});

test('awaits an ES module entry and selects the import condition', () => {
  const entryPath = 'node_modules/cli/main.mjs';
  const graphPackages = ['node_modules/cli', 'node_modules/branch'];
  const loader = fs.readFileSync(path.join(__dirname, '../src/main/assets/a4-isolated-cli-loader.js'), 'utf8');
  const fixtureFiles = {
    'node_modules/cli/package.json': '{"name":"cli"}',
    [entryPath]: [
      "import {setImmediate} from 'node:timers/promises';",
      "import branch from 'branch';",
      "import {readFileSync, readdirSync, realpathSync, statSync} from 'node:fs';",
      "import {createRequire} from 'node:module';",
      "import {fileURLToPath} from 'node:url';",
      "if (realpathSync(process.argv[1]) !== realpathSync(fileURLToPath(import.meta.url))) throw new Error('not the entry');",
      "if (realpathSync(new URL(import.meta.url), 'buffer').toString() !== process.argv[1]) throw new Error('wrong buffer path');",
      "try { realpathSync('/aggregate-cli-snapshot/missing'); throw new Error('unexpected path'); } catch (error) { if (error.code !== 'ENOENT') throw error; }",
      "realpathSync(process.execPath);",
      "const docs = new URL('./docs/', import.meta.url);",
      "const note = new URL('note.md', docs);",
      "if (readdirSync(docs).join() !== 'note.md' || !statSync(docs).isDirectory() || !statSync(note).isFile()) throw new Error('wrong resource metadata');",
      "if (readFileSync(note, 'utf8') !== 'café' || readFileSync(note).length !== 5) throw new Error('wrong resource bytes');",
      "try { readFileSync(note, {flag: 'w'}); throw new Error('unexpected write open'); } catch (error) { if (error.code !== 'EROFS') throw error; }",
      "try { readFileSync(new URL('missing.md', docs)); throw new Error('unexpected resource'); } catch (error) { if (error.code !== 'ENOENT') throw error; }",
      "const fromEntry = createRequire(import.meta.url);",
      "if (fromEntry(fileURLToPath(new URL('./package.json', import.meta.url))).name !== 'cli') throw new Error('wrong package');",
      "try { fromEntry('/aggregate-cli-snapshot/node_modules/branch/package.json'); throw new Error('unexpected escape'); } catch (error) { if (!error.message.includes('escapes snapshot package')) throw error; }",
      "await setImmediate();",
      "console.log(branch + ':' + process.argv[2]);",
    ].join('\n'),
    'node_modules/branch/package.json': JSON.stringify({
      name: 'branch',
      exports: {node: {require: './legacy.cjs', import: './current.mjs'}},
    }),
    'node_modules/branch/legacy.cjs': "module.exports = 'legacy';",
    'node_modules/branch/current.mjs': "export default 'module';",
  };
  function run() {
    return spawnSync(process.execPath, ['-e',
      `const fixtureFiles = ${JSON.stringify(fixtureFiles)};
       const snapshotResources = {"node_modules/cli/docs/note.md":"café"};
       const graphPackages = ${JSON.stringify(graphPackages)};
       const entryPath = ${JSON.stringify(entryPath)};
       ${loader}`, '--', 'aggregate-isolated-cli', '✓',
    ], {encoding: 'utf8', timeout: 10000});
  }
  const result = run();
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, 'module:✓\n');

  fixtureFiles[entryPath] = "await Promise.reject(new Error('async CLI failure'));";
  const failed = run();
  assert.equal(failed.status, 1, failed.stderr);
  assert.match(failed.stderr, /async CLI failure/);

  fixtureFiles[entryPath] = 'await new Promise(() => {});';
  assert.equal(run().status, 13);
});

test('installs a pinned package without scripts, promotes atomically, and runs its JS bin', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));

  const installed = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/cli@1.2.3',
    cliArgs: [],
  });
  assert.equal(installed.status, 0, JSON.stringify(installed.result));
  assert.equal(installed.result.promoted, true);
  assert.equal(installed.result.action, 'install');
  assert.equal(installed.result.requestId, 1);
  assert.equal(installed.result.generation, fixture.generation);
  assert.equal(installed.result.exitCode, 0);
  assert.equal(installed.result.packageSpec, '@fixture/cli@1.2.3');
  assert.deepEqual(installed.result.packageCliBins, ['fixture-cli']);
  const npmConfig = JSON.parse(fs.readFileSync(path.join(fixture.root, 'a4-npm-cli', 'bin', 'npm-config-observed.json'), 'utf8'));
  assert.equal(npmConfig.userConfig, 'registry=https://registry.npmjs.org/');
  assert.equal(npmConfig.globalConfig, '');
  assert.equal(npmConfig.cwd, npmConfig.prefix);
  assert.equal(npmConfig.userConfigPath.includes(path.sep + '.staging' + path.sep), true);
  assert.equal(fs.existsSync(fixture.requestPath), false);
  const registryPath = path.join(fixture.packageStore, 'packages.json');
  const firstPackageId = installed.result.packageId;
  const priorRegistry = fs.readFileSync(registryPath, 'utf8');
  assert.match(firstPackageId, /^\d+-[a-f0-9]{8}$/);
  assert.deepEqual(JSON.parse(priorRegistry), {
    schemaVersion: 1,
    packageIds: [firstPackageId],
  });

  const cli = runProbe(fixture, {
    action: 'run-cli',
    packageId: firstPackageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--token', 'private-test-token'],
  });
  assert.equal(cli.status, 4, JSON.stringify(cli));
  assert.equal(cli.result.exitCode, 4);
  assert.equal(cli.result.requestId, 2);
  assert.equal(cli.result.generation, fixture.generation);
  assert.equal(cli.result.stdout, 'fixture-cli-arg-count:2\n');
  assert.equal(cli.result.outputTruncated, false);
  assert.equal(Object.hasOwn(cli.result, 'arguments'), false);
  assert.equal(JSON.stringify(cli.result).includes('private-test-token'), false);
  assert.equal(fs.existsSync(fixture.requestPath), false);
  const packageRoot = path.join(fixture.packageStore, 'versions', firstPackageId,
    'install', 'node_modules', '@fixture', 'cli');
  const cliMain = JSON.parse(fs.readFileSync(path.join(packageRoot, 'bin', 'main.json'), 'utf8'));
  assert.equal(cliMain.isMain, true);
  assert.deepEqual(cliMain.args, ['--token', 'private-test-token']);
  assert.equal(fs.existsSync(path.join(packageRoot, 'bin', 'after-cli-exit.txt')), false);

  const oversized = runProbe(fixture, {
    action: 'run-cli',
    packageId: firstPackageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--large-output'],
  });
  assert.equal(oversized.status, 1);
  assert.equal(oversized.result.requestId, 3);
  assert.equal(oversized.result.outputTruncated, true);
  assert.ok(Buffer.byteLength(oversized.result.stdout + oversized.result.stderr) <= 16384);
  assert.ok(Buffer.byteLength(oversized.result.error) <= 1024);
  assert.match(oversized.result.error, /oversized-cli-error/);

  const multibyte = runProbe(fixture, {
    action: 'run-cli',
    packageId: firstPackageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--multibyte-output'],
  });
  assert.equal(multibyte.status, 0);
  assert.equal(Buffer.byteLength(multibyte.result.stdout, 'utf8'), 16383);
  assert.equal(multibyte.result.stdout.endsWith('界'), true);
  assert.equal(multibyte.result.outputTruncated, true);

  const binary = runProbe(fixture, {
    action: 'run-cli',
    packageId: firstPackageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--binary-output'],
  });
  assert.equal(binary.status, 0);
  assert.equal(Buffer.byteLength(binary.result.stdout + binary.result.stderr, 'utf8'), 16383);
  assert.equal(binary.result.stderr, '�'.repeat(5461));
  assert.equal(binary.result.outputTruncated, true);

  const failed = runProbe(fixture, {
    action: 'install',
    packageSpec: 'fixture-cli@9.9.9',
    cliArgs: [],
  });
  assert.equal(failed.status, 7, failed.stderr);
  assert.equal(failed.result.promoted, false);
  assert.equal(failed.result.npmExitCode, 7);
  assert.equal(failed.result.requestId, 6);
  assert.equal(fs.existsSync(fixture.requestPath), false);
  assert.equal(fs.readFileSync(registryPath, 'utf8'), priorRegistry);
  assert.deepEqual(fs.readdirSync(path.join(fixture.packageStore, '.staging')), []);
  assert.equal(fs.existsSync(path.join(fixture.root, 'a4-npm-cli', 'bin', 'after-npm-exit.txt')), false);

  const esmInstalled = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/esm-cli@1.2.3',
    cliArgs: [],
  });
  assert.equal(esmInstalled.status, 0, JSON.stringify(esmInstalled.result));
  assert.equal(esmInstalled.result.requestId, 7);
  const esmPackageId = esmInstalled.result.packageId;
  const esmCli = runProbe(fixture, {
    action: 'run-cli',
    packageId: esmPackageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--version'],
  });
  assert.equal(esmCli.status, 0, esmCli.stderr);
  assert.equal(esmCli.result.requestId, 8);
  assert.equal(esmCli.result.stdout, 'esm-main:true' + String.fromCharCode(10));
  const esmPackageRoot = path.join(
    fixture.packageStore,
    'versions',
    esmPackageId,
    'install',
    'node_modules',
    '@fixture',
    'esm-cli',
  );
  const esmMain = JSON.parse(fs.readFileSync(path.join(esmPackageRoot, 'bin', 'main.json'), 'utf8'));
  assert.equal(esmMain.isMain, true);
  assert.deepEqual(esmMain.args, ['--version']);

  const esmFailureInstalled = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/esm-failure@1.2.3',
    cliArgs: [],
  });
  assert.equal(esmFailureInstalled.status, 0, JSON.stringify(esmFailureInstalled.result));
  const esmFailure = runProbe(fixture, {
    action: 'run-cli',
    packageId: esmFailureInstalled.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: [],
  });
  assert.equal(esmFailure.status, 1, JSON.stringify(esmFailure.result));
  assert.equal(esmFailure.result.requestId, 10);
  assert.equal(esmFailure.result.action, 'run-cli');
  assert.equal(esmFailure.result.generation, fixture.generation);
  assert.equal(esmFailure.result.bin, 'fixture-cli');
  assert.equal(esmFailure.result.exitCode, 1);
  assert.match(esmFailure.result.error, /esm-entry-failure/);

  const registryBeforeOversizedMetadata = fs.readFileSync(registryPath, 'utf8');
  const oversizedMetadata = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/oversized-meta@1.2.3',
    cliArgs: [],
  });
  assert.equal(oversizedMetadata.status, 1);
  assert.equal(oversizedMetadata.result.promoted, false);
  assert.match(oversizedMetadata.result.error, /metadata exceeds the size limit/);
  assert.equal(fs.readFileSync(registryPath, 'utf8'), registryBeforeOversizedMetadata);
  assert.deepEqual(fs.readdirSync(path.join(fixture.packageStore, '.staging')), []);

  const linked = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/link@1.2.3',
    cliArgs: [],
  });
  assert.equal(linked.status, 1);
  assert.equal(linked.result.promoted, false);
  assert.match(linked.result.error, /outside the staged install directory/);
  assert.equal(linked.result.requestId, 12);
  assert.equal(fs.readFileSync(registryPath, 'utf8'), registryBeforeOversizedMetadata);
  assert.equal(
    fs.existsSync(path.join(fixture.root, 'a4-npm-cli', 'bin', 'linked-package-outside-install', 'package.json')),
    true,
  );

  const activeMetadata = path.join(
    fixture.packageStore,
    'versions',
    esmPackageId,
    'aggregate-cli.json',
  );
  fs.rmSync(activeMetadata);
  const invalidActivePackage = runProbe(fixture, {
    action: 'run-cli',
    packageId: esmPackageId,
    packageCliBin: 'fixture-cli',
    cliArgs: [],
  });
  assert.equal(invalidActivePackage.status, 1);
  assert.equal(invalidActivePackage.result.requestId, 13);
  assert.equal(invalidActivePackage.result.action, 'run-cli');
  assert.equal(invalidActivePackage.result.generation, fixture.generation);
  assert.equal(invalidActivePackage.result.bin, 'fixture-cli');
});

test('retry after a killed npm worker reclaims its staging without touching installed packages', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const installed = runProbe(fixture, {action: 'install', packageSpec: 'fixture-cli@1.0.0'});
  assert.equal(installed.result.promoted, true);
  const interrupted = runProbe(fixture, {action: 'install', packageSpec: '@fixture/retry@1.0.0'});
  assert.equal(interrupted.signal, 'SIGKILL');
  assert.equal(interrupted.result, null);
  const staging = path.join(fixture.packageStore, '.staging');
  const names = fs.readdirSync(staging);
  assert.equal(names.length, 1);
  const abandoned = path.join(staging, names[0]);
  assert.equal(fs.readFileSync(path.join(abandoned, 'install', 'partial-download'), 'utf8'), 'temporary bytes');
  const outside = path.join(fixture.root, 'outside-staging');
  fs.mkdirSync(outside);
  const sentinel = path.join(outside, 'keep');
  fs.writeFileSync(sentinel, 'untouched');
  fs.symlinkSync(outside, path.join(staging, '1000-abcd1234'), 'dir');
  fs.mkdirSync(path.join(staging, 'unrecognized'));
  const retry = runProbe(fixture, {action: 'install', packageSpec: '@fixture/retry@1.0.0'});
  assert.equal(retry.result.promoted, true);
  assert.equal(fs.existsSync(abandoned), false);
  assert.deepEqual(fs.readdirSync(staging).sort(), ['1000-abcd1234', 'unrecognized']);
  assert.equal(fs.readFileSync(sentinel, 'utf8'), 'untouched');
  const original = runProbe(fixture, {
    action: 'run-cli', packageId: installed.result.packageId, packageCliBin: 'fixture-cli', cliArgs: [],
  });
  assert.equal(original.result.exitCode, 4);
});

test('install rejects a redirected staging root without writing into it', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  fs.mkdirSync(fixture.packageStore);
  const destination = path.join(fixture.root, 'redirected-staging');
  fs.mkdirSync(destination);
  fs.symlinkSync(destination, path.join(fixture.packageStore, '.staging'), 'dir');
  const install = runProbe(fixture, {action: 'install', packageSpec: 'fixture-cli@1.0.0'});
  assert.equal(install.result.promoted, false);
  assert.match(install.result.error, /staging root is not canonical/);
  assert.deepEqual(fs.readdirSync(destination), []);
});

test('the next install rolls back a move interrupted before registry publication', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const original = runProbe(fixture, {action: 'install', packageSpec: 'fixture-cli@1.0.0'}).result;
  const versions = path.join(fixture.packageStore, 'versions');
  const untracked = '1000-aabbccdd';
  fs.mkdirSync(path.join(versions, untracked));
  const malformedMarker = path.join(
    fixture.packageStore, '.staging', `promotion-${untracked}.json`,
  );
  fs.writeFileSync(malformedMarker, 'null');
  const before = new Set(fs.readdirSync(versions));
  const interrupted = runProbe(fixture, {action: 'install', packageSpec: '@fixture/before-registry@1.0.0'});
  assert.equal(interrupted.signal, 'SIGKILL');
  assert.equal(interrupted.result, null);
  const abandoned = fs.readdirSync(versions).filter((id) => !before.has(id));
  assert.equal(abandoned.length, 1);
  const marker = path.join(fixture.packageStore, '.staging', `promotion-${abandoned[0]}.json`);
  assert.ok(fs.existsSync(marker));
  const retry = runProbe(fixture, {action: 'install', packageSpec: 'fixture-cli@2.0.0'}).result;
  assert.equal(retry.promoted, true);
  assert.equal(fs.existsSync(path.join(versions, abandoned[0])), false);
  assert.equal(fs.existsSync(marker), false);
  assert.equal(fs.readFileSync(malformedMarker, 'utf8'), 'null');
  assert.deepEqual(fs.readdirSync(versions).sort(), [original.packageId, retry.packageId, untracked].sort());
});

test('the next install preserves a package published before the worker was killed', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const interrupted = runProbe(fixture, {action: 'install', packageSpec: '@fixture/after-registry@1.0.0'});
  assert.equal(interrupted.signal, 'SIGKILL');
  assert.equal(interrupted.result, null);
  const registry = path.join(fixture.packageStore, 'packages.json');
  const [published] = JSON.parse(fs.readFileSync(registry, 'utf8')).packageIds;
  assert.ok(published);
  const staging = path.join(fixture.packageStore, '.staging');
  const marker = path.join(staging, `promotion-${published}.json`);
  assert.ok(fs.existsSync(marker));
  assert.ok(fs.statSync(path.join(fixture.packageStore, 'versions', published)).isDirectory());
  const duplicate = runProbe(fixture, {action: 'install', packageSpec: '@fixture/after-registry@1.0.0'});
  assert.equal(duplicate.result.promoted, false);
  assert.match(duplicate.result.error, /already installed/);
  assert.equal(fs.existsSync(marker), false);
  const next = runProbe(fixture, {action: 'install', packageSpec: 'fixture-cli@2.0.0'}).result;
  assert.equal(next.promoted, true);
  assert.equal(fs.existsSync(marker), false);
  assert.deepEqual(JSON.parse(fs.readFileSync(registry, 'utf8')).packageIds, [published, next.packageId]);
  const original = runProbe(fixture, {
    action: 'run-cli', packageId: published, packageCliBin: 'fixture-cli', cliArgs: [],
  });
  assert.equal(original.result.exitCode, 4);
});

test('explicit cleanup refuses registered and unsafe targets and removes only an unregistered version', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const installed = runProbe(fixture, {action:'install', packageSpec:'@fixture/esm-cli@2.0.0', cliArgs:[]});
  assert.equal(installed.status, 0, JSON.stringify(installed.result));
  const id = installed.result.packageId;
  const versions = path.join(fixture.packageStore, 'versions');
  const root = path.join(versions, id);
  const cleanup = (packageId) => runProbe(fixture, {action:'cleanup-removed', packageId, cliArgs:[]});
  assert.notEqual(cleanup(id).status, 0);
  assert.equal(fs.existsSync(root), true);
  assert.notEqual(cleanup('../outside').status, 0);
  const orphan = '1234567890123-abcdef12';
  const orphanRoot = path.join(versions, orphan);
  fs.cpSync(root, orphanRoot, {recursive:true});
  const other = '1234567890124-abcdef12';
  const otherRoot = path.join(versions, other);
  fs.cpSync(root, otherRoot, {recursive:true});
  const removed = cleanup(orphan);
  assert.equal(removed.status, 0, JSON.stringify(removed.result));
  assert.equal(removed.result.cleaned, true);
  assert.equal(fs.existsSync(orphanRoot), false);
  assert.equal(fs.existsSync(root), true);
  assert.equal(fs.existsSync(otherRoot), true);
  const registryPath = path.join(fixture.packageStore, 'packages.json');
  const registry = fs.readFileSync(registryPath);
  fs.unlinkSync(registryPath);
  assert.notEqual(cleanup(other).status, 0);
  assert.equal(fs.existsSync(otherRoot), true);
  fs.writeFileSync(registryPath, registry);
  assert.equal(cleanup(orphan).result.cleaned, true);
  const sentinel = path.join(fixture.root, 'outside');
  fs.mkdirSync(sentinel);
  fs.writeFileSync(path.join(sentinel, 'keep'), 'safe');
  const alias = '1234567890125-abcdef12';
  fs.symlinkSync(sentinel, path.join(versions, alias));
  assert.notEqual(cleanup(alias).status, 0);
  assert.equal(fs.readFileSync(path.join(sentinel, 'keep'), 'utf8'), 'safe');
});

test('a stale removal cannot remove a reinstallation of the same version', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const spec = '@fixture/esm-cli@2.0.0';
  const install = () => runProbe(fixture, {action: 'install', packageSpec: spec, cliArgs: []});
  const remove = (packageId) => runProbe(fixture, {action: 'remove', packageId, cliArgs: []});
  const ids = () => JSON.parse(fs.readFileSync(path.join(fixture.packageStore, 'packages.json'), 'utf8')).packageIds;
  const first = install();
  assert.equal(first.status, 0, JSON.stringify(first.result));
  assert.notEqual(install().status, 0);
  assert.deepEqual(ids(), [first.result.packageId]);
  assert.equal(remove(first.result.packageId).status, 0);

  const replacement = install();
  assert.equal(replacement.status, 0, JSON.stringify(replacement.result));
  assert.notEqual(first.result.packageId, replacement.result.packageId);
  const stale = remove(first.result.packageId);
  assert.notEqual(stale.status, 0, JSON.stringify(stale.result));
  assert.equal(stale.result.removed, false);
  assert.deepEqual(ids(), [replacement.result.packageId]);
  const run = runProbe(fixture, {
    action: 'run-cli', packageId: replacement.result.packageId, packageCliBin: 'fixture-cli', cliArgs: ['--version'],
  });
  assert.equal(run.status, 0, JSON.stringify(run.result));
  assert.equal(run.result.packageSpec, spec);
});

test('keeps multiple exact packages addressable and removes only the selected package', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));

  const first = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/cli@1.2.3',
    cliArgs: [],
  });
  const second = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/esm-cli@2.0.0',
    cliArgs: [],
  });
  assert.equal(first.status, 0, JSON.stringify(first.result));
  assert.equal(second.status, 0, JSON.stringify(second.result));
  assert.notEqual(first.result.packageId, second.result.packageId);
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(fixture.packageStore, 'packages.json'), 'utf8')),
    {schemaVersion: 1, packageIds: [first.result.packageId, second.result.packageId]});

  const firstRun = runProbe(fixture, {
    action: 'run-cli',
    packageId: first.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--version'],
  });
  const secondRun = runProbe(fixture, {
    action: 'run-cli',
    packageId: second.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--version'],
  });
  assert.equal(firstRun.status, 4, JSON.stringify(firstRun.result));
  assert.equal(secondRun.status, 0, JSON.stringify(secondRun.result));
  assert.equal(firstRun.result.packageSpec, '@fixture/cli@1.2.3');
  assert.equal(secondRun.result.packageSpec, '@fixture/esm-cli@2.0.0');

  const removed = runProbe(fixture, {
    action: 'remove',
    packageId: first.result.packageId,
    cliArgs: [],
  });
  assert.equal(removed.status, 0, JSON.stringify(removed.result));
  assert.deepEqual(removed.result, {
    action: 'remove',
    requestId: 5,
    generation: fixture.generation,
    packageId: first.result.packageId,
    packageSpec: '@fixture/cli@1.2.3',
    removed: true,
    cleanupPending: false,
    exitCode: 0,
    stdout: '',
    stderr: '',
    error: null,
    outputTruncated: false,
  });
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(fixture.packageStore, 'packages.json'), 'utf8')),
    {schemaVersion: 1, packageIds: [second.result.packageId]});
  assert.equal(fs.existsSync(path.join(fixture.packageStore, 'versions', first.result.packageId)), false);

  const removedRun = runProbe(fixture, {
    action: 'run-cli',
    packageId: first.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: [],
  });
  assert.equal(removedRun.status, 1);
  assert.match(removedRun.result.error, /not installed/);
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(fixture.packageStore, 'packages.json'), 'utf8')),
    {schemaVersion: 1, packageIds: [second.result.packageId]});
});

test('does not promote a package that would overflow installed-package capabilities', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const registryPath = path.join(fixture.packageStore, 'packages.json');
  let rejected;

  for (let index = 0; index < 10; index += 1) {
    const before = fs.existsSync(registryPath)
      ? fs.readFileSync(registryPath, 'utf8')
      : null;
    const installed = runProbe(fixture, {
      action: 'install',
      packageSpec: `@fixture/large-bins-${index}@1.2.3`,
      cliArgs: [],
    });
    if (installed.status !== 0) {
      rejected = installed;
      assert.equal(installed.result.promoted, false);
      assert.match(installed.result.error, /capability size limit/);
      assert.equal(fs.readFileSync(registryPath, 'utf8'), before);
      assert.deepEqual(
        fs.readdirSync(path.join(fixture.packageStore, '.staging')),
        [],
      );
      break;
    }
    assert.equal(installed.result.promoted, true);
    const registry = JSON.parse(fs.readFileSync(registryPath, 'utf8'));
    const capability = registry.packageIds.map((packageId) => {
      const metadataPath = path.join(
        fixture.packageStore,
        'versions',
        packageId,
        'aggregate-cli.json',
      );
      const metadata = JSON.parse(fs.readFileSync(metadataPath, 'utf8'));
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
    assert.ok(Buffer.byteLength(JSON.stringify(capability), 'utf8') <= 96 * 1024);
  }

  assert.ok(rejected, 'fixture must reach a package inventory size rejection');
  const registry = JSON.parse(fs.readFileSync(registryPath, 'utf8'));
  assert.ok(registry.packageIds.length > 0);
  const removed = runProbe(fixture, {
    action: 'remove',
    packageId: registry.packageIds[0],
    cliArgs: [],
  });
  assert.equal(removed.status, 0, JSON.stringify(removed.result));
  assert.equal(removed.result.removed, true);
});

test('CLI execution requires an explicit installed package ID', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));

  const installed = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/cli@1.2.3',
    cliArgs: [],
  });
  assert.equal(installed.status, 0, JSON.stringify(installed.result));

  const missingId = runProbe(fixture, {
    action: 'run-cli',
    packageCliBin: 'fixture-cli',
    cliArgs: ['--version'],
  });
  assert.equal(missingId.status, 1);
  assert.match(missingId.result.error, /package ID is required/);
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(fixture.packageStore, 'packages.json'), 'utf8')),
    {schemaVersion: 1, packageIds: [installed.result.packageId]});
});

test('migrates the legacy active package pointer into the package registry', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));

  const installed = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/cli@1.2.3',
    cliArgs: [],
  });
  assert.equal(installed.status, 0, JSON.stringify(installed.result));
  fs.rmSync(path.join(fixture.packageStore, 'packages.json'));
  fs.writeFileSync(path.join(fixture.packageStore, 'active.json'), JSON.stringify({
    versionId: installed.result.packageId,
  }));

  const cli = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--version'],
  });

  assert.equal(cli.status, 4, JSON.stringify(cli.result));
  assert.equal(cli.result.packageSpec, '@fixture/cli@1.2.3');
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(fixture.packageStore, 'packages.json'), 'utf8')),
    {schemaVersion: 1, packageIds: [installed.result.packageId]});
});

test('bounds Uint8Array output and preserves a CLI uncaught-exception handler', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));

  const installed = runProbe(fixture, {
    action: 'install',
    packageSpec: '@fixture/cli@1.2.3',
    cliArgs: [],
  });
  assert.equal(installed.status, 0, JSON.stringify(installed.result));

  const uint8Output = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--uint8-output'],
  });
  assert.equal(uint8Output.status, 0, JSON.stringify(uint8Output));
  assert.equal(uint8Output.result.stdout, 'x'.repeat(16384));
  assert.equal(Buffer.byteLength(uint8Output.result.stdout + uint8Output.result.stderr), 16384);
  assert.equal(uint8Output.result.outputTruncated, true);

  const handledException = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--handled-exception'],
  });
  assert.equal(handledException.status, 5, JSON.stringify(handledException.result));
  assert.equal(handledException.result.exitCode, 5);
  assert.equal(handledException.result.stdout, 'cli-handled:cli-handled-exception\n');
  assert.equal(handledException.result.error, null);

  const handledExceptionExit = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--handled-exception-exit'],
  });
  assert.equal(handledExceptionExit.status, 0, JSON.stringify(handledExceptionExit.result));
  assert.equal(handledExceptionExit.result.error, null);
  assert.equal(handledExceptionExit.result.stdout, 'handled-exit:cli-handled-exit-exception\n');

  const beforeExitFinish = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--before-exit-finish'],
  });
  assert.equal(beforeExitFinish.status, 7, JSON.stringify(beforeExitFinish.result));
  assert.equal(beforeExitFinish.result.exitCode, 7);
  assert.equal(beforeExitFinish.result.stdout, 'late-before-exit-output\n');
  assert.equal(beforeExitFinish.result.error, null);

  const exitCodeOverride = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--exit-code-override'],
  });
  assert.equal(exitCodeOverride.status, 7, JSON.stringify(exitCodeOverride.result));
  assert.equal(exitCodeOverride.result.exitCode, 7);
  assert.equal(exitCodeOverride.result.stdout, 'exit-listener-output\n');

  const beforeExitExitListener = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--before-exit-exit-listener'],
  });
  assert.equal(beforeExitExitListener.status, 9, JSON.stringify(beforeExitExitListener.result));
  assert.equal(beforeExitExitListener.result.exitCode, 9);
  assert.equal(beforeExitExitListener.result.stdout, 'late-exit-output\n');

  const exitListenerThrows = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--exit-listener-throws'],
  });
  assert.equal(exitListenerThrows.status, 1, JSON.stringify(exitListenerThrows.result));
  assert.equal(exitListenerThrows.result.exitCode, 1);
  assert.match(exitListenerThrows.result.error, /exit-listener-failure/);

  const nestedExit = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--nested-exit'],
  });
  assert.equal(nestedExit.status, 8, JSON.stringify(nestedExit.result));
  assert.equal(nestedExit.result.exitCode, 8);

  const handledExitListenerThrows = runProbe(fixture, {
    action: 'run-cli',
    packageId: installed.result.packageId,
    packageCliBin: 'fixture-cli',
    cliArgs: ['--exit-listener-throws-handled'],
  });
  assert.equal(handledExitListenerThrows.status, 7);
  assert.equal(handledExitListenerThrows.result, null);
});

test('stdio worker resolves only a registered bin, with separate protocol and diagnostics', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));
  const receipt = runProbe(fixture, {
    action: 'install', packageSpec: '@fixture/stdio@1.2.3', cliArgs: [],
  }).result;
  assert.equal(receipt.promoted, true);
  function run(id, bin) {
    return spawnSync(process.execPath, [path.join(fixture.root, 'a4-user-package-probe.js'),
      '--aggregate-stdio', id, bin], {
      input: JSON.stringify({jsonrpc:'2.0', id:7, method:'tools/call',
        params:{arguments:{text:'你好\nMCP'}}}) + '\n', encoding:'utf8', timeout:5000,
    });
  }
  const ok = run(receipt.packageId, 'fixture-cli');
  assert.equal(ok.status, 0, ok.stderr);
  assert.equal(JSON.parse(ok.stdout).result.content[0].text, '你好\nMCP');
  assert.match(ok.stderr, /fixture handled call/);
  for (const [id, bin] of [['0-deadbeef', 'fixture-cli'], [receipt.packageId, '/absolute/cli.js']]) {
    const rejected = run(id, bin);
    assert.equal(rejected.status, 1);
    assert.equal(rejected.stdout, '');
    assert.doesNotMatch(rejected.stderr, /fixture handled call/);
  }
});
