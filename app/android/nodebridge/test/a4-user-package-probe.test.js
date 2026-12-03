'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {spawnSync} = require('node:child_process');
const {test} = require('node:test');

const probeAsset = path.resolve(__dirname, '../src/main/assets/a4-user-package-probe.js');

function createFixture() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'aggregate-a4-user-package-'));
  const npmCliPath = path.join(root, 'a4-npm-cli', 'bin', 'npm-cli.js');
  fs.mkdirSync(path.dirname(npmCliPath), {recursive: true});
  fs.copyFileSync(probeAsset, path.join(root, 'a4-user-package-probe.js'));
  fs.writeFileSync(path.join(root, 'a4-npm-manifest.json'), JSON.stringify({version: '11.2.0'}));
  fs.writeFileSync(npmCliPath, `
    const fs = require('node:fs');
    const path = require('node:path');
    const args = process.argv.slice(2);
    if (!args.includes('--ignore-scripts') || !args.includes('--no-audit') ||
        !args.includes('--no-fund') || !args.includes('--registry=https://registry.npmjs.org/')) {
      throw new Error('required npm safety flags are missing');
    }
    const prefix = args[args.indexOf('--prefix') + 1];
    const spec = args[args.length - 1];
    if (spec === 'fixture-cli@9.9.9') {
      process.stderr.write('fixture registry failure');
      process.exit(7);
      fs.writeFileSync(path.join(__dirname, 'after-npm-exit.txt'), 'must not run');
    }
    const at = spec.lastIndexOf('@');
    const name = spec.slice(0, at);
    const version = spec.slice(at + 1);
    const packageRoot = path.join(prefix, 'node_modules', name);
    fs.mkdirSync(path.join(packageRoot, 'bin'), {recursive: true});
    fs.writeFileSync(path.join(packageRoot, 'package.json'), JSON.stringify({
      name, version, bin: {'fixture-cli': 'bin/cli.js'},
    }));
    fs.writeFileSync(path.join(packageRoot, 'bin', 'cli.js'), [
      "console.log('fixture-cli-arg-count:' + process.argv.slice(2).length);",
      "process.exit(4);",
      "require('node:fs').writeFileSync(require('node:path').join(__dirname, 'after-cli-exit.txt'), 'must not run');",
      '',
    ].join('\\n'));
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
  const child = spawnSync(
    process.execPath,
    [path.join(fixture.root, 'a4-user-package-probe.js'), fixture.outputPath,
      '0', fixture.eventsPath, '0', fixture.requestPath],
    {encoding: 'utf8', timeout: 10000},
  );
  assert.equal(child.error, undefined, String(child.error));
  return {
    status: child.status,
    stdout: child.stdout,
    stderr: child.stderr,
    result: JSON.parse(fs.readFileSync(fixture.outputPath, 'utf8')),
  };
}

test('installs a pinned package without scripts, promotes atomically, and runs its JS bin', (t) => {
  const fixture = createFixture();
  t.after(() => fs.rmSync(fixture.root, {recursive: true, force: true}));

  const installed = runProbe(fixture, {
    action: 'install',
    packageSpec: 'fixture-cli@1.2.3',
    cliArgs: [],
  });
  assert.equal(installed.status, 0, JSON.stringify(installed.result));
  assert.equal(installed.result.promoted, true);
  assert.equal(installed.result.action, 'install');
  assert.equal(installed.result.requestId, 1);
  assert.equal(installed.result.generation, fixture.generation);
  assert.equal(installed.result.exitCode, 0);
  assert.equal(installed.result.packageSpec, 'fixture-cli@1.2.3');
  assert.deepEqual(installed.result.packageCliBins, ['fixture-cli']);
  assert.equal(fs.existsSync(fixture.requestPath), false);
  const activePath = path.join(fixture.packageStore, 'active.json');
  const priorActivePointer = fs.readFileSync(activePath, 'utf8');

  const cli = runProbe(fixture, {
    action: 'run-cli',
    packageCliBin: 'fixture-cli',
    cliArgs: ['--token', 'private-test-token'],
  });
  assert.equal(cli.status, 4, cli.stderr);
  assert.equal(cli.result.exitCode, 4);
  assert.equal(cli.result.requestId, 2);
  assert.equal(cli.result.generation, fixture.generation);
  assert.equal(cli.result.stdout, 'fixture-cli-arg-count:2\n');
  assert.equal(cli.result.outputTruncated, false);
  assert.equal(Object.hasOwn(cli.result, 'arguments'), false);
  assert.equal(JSON.stringify(cli.result).includes('private-test-token'), false);
  assert.equal(fs.existsSync(fixture.requestPath), false);
  const packageRoot = path.join(fixture.packageStore, 'versions', JSON.parse(priorActivePointer).versionId,
    'install', 'node_modules', 'fixture-cli');
  assert.equal(fs.existsSync(path.join(packageRoot, 'bin', 'after-cli-exit.txt')), false);

  const failed = runProbe(fixture, {
    action: 'install',
    packageSpec: 'fixture-cli@9.9.9',
    cliArgs: [],
  });
  assert.equal(failed.status, 7, failed.stderr);
  assert.equal(failed.result.promoted, false);
  assert.equal(failed.result.npmExitCode, 7);
  assert.equal(failed.result.requestId, 3);
  assert.equal(fs.existsSync(fixture.requestPath), false);
  assert.equal(fs.readFileSync(activePath, 'utf8'), priorActivePointer);
  assert.deepEqual(fs.readdirSync(path.join(fixture.packageStore, '.staging')), []);
  assert.equal(fs.existsSync(path.join(fixture.root, 'a4-npm-cli', 'bin', 'after-npm-exit.txt')), false);
});
