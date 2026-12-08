import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const a4StdioPackageId = '1700000000000-ec401234';
const a4StdioArguments = ['--mode', 'two words', '', '中文 🧪', r'$HOME'];
const a4StdioBin = 'aggregate-echo';
const a4WaitBin = 'aggregate-wait';
const a4TerminalBin = 'aggregate-terminal';
const a4WorkerPidFile = 'a4-wait-worker.pid';
const a4StdioAppId = 'io.github.guog962464.aggregate.integration';

/// Test data in the same format as a promoted npm package. This does not test
/// downloading or installing a package. Never replace an existing registry.
Future<void> stageA4StdioFixture(
  Directory files,
  String applicationId, {
  bool sealEcho = false,
}) async {
  if (applicationId != a4StdioAppId) throw StateError('Expected isolated app');
  final root = Directory('${files.path}/a4-user-packages');
  if (await FileSystemEntity.type(root.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    throw StateError('Fixture requires an empty package store');
  }
  final stage = await files.createTemp('.a4-stdio-');
  try {
    final version = Directory('${stage.path}/versions/$a4StdioPackageId');
    final pkg = Directory(
      '${version.path}/install/node_modules/aggregate-echo',
    );
    await pkg.create(recursive: true);
    const bins = {
      a4StdioBin: 'echo.cjs',
      a4WaitBin: 'wait.cjs',
      a4TerminalBin: 'terminal.cjs',
    };
    final contents = {
      'package.json': jsonEncode({
        'name': 'aggregate-echo',
        'version': '1.0.0',
        'bin': bins,
      }),
      'wait.cjs': _waitSource,
      'terminal.cjs': _terminalSource,
      'echo.cjs': _echoSource,
    };
    for (final file in contents.entries) {
      await File('${pkg.path}/${file.key}').writeAsString(file.value);
    }
    final paths = contents.keys.toList()..sort();
    final sealedIndex = paths
        .map(
          (name) => '${sha256.convert(utf8.encode(contents[name]!))}  $name\n',
        )
        .join();
    await File('${version.path}/aggregate-cli.json').writeAsString(
      jsonEncode({
        'schemaVersion': 1,
        'packageName': 'aggregate-echo',
        'packageVersion': '1.0.0',
        'packageSpec': 'aggregate-echo@1.0.0',
        'packageCliBins': [a4StdioBin, a4WaitBin, a4TerminalBin],
        'binFiles': bins,
        if (sealEcho)
          'isolatedCliSeal': {
            'schemaVersion': 1,
            'files': contents.length,
            'bytes': contents.values.fold(
              0,
              (total, text) => total + utf8.encode(text).length,
            ),
            'sha256': sha256.convert(utf8.encode(sealedIndex)).toString(),
            'bins': {a4StdioBin: bins[a4StdioBin]},
          },
      }),
    );
    await File('${stage.path}/packages.json').writeAsString(
      jsonEncode({
        'schemaVersion': 1,
        'packageIds': [a4StdioPackageId],
      }),
    );
    await stage.rename(root.path);
  } finally {
    if (await stage.exists()) await stage.delete(recursive: true);
  }
}

const _echoSource = r'''
'use strict';
if (process.argv[2] === '--loaded-native-libraries') {
  const relevant = new Set([
    'libaggregate_node_probe.so', 'libnode.so', 'libc++_shared.so',
    'libc.so', 'libdl.so', 'liblog.so', 'libm.so',
  ]);
  const report = process.report;
  report.excludeEnv = true;
  report.excludeNetwork = true;
  const names = new Set();
  for (const path of report.getReport().sharedObjects) {
    const name = path.split('/').pop();
    if (!relevant.has(name)) continue;
    if (/^\/data\/app\//.test(path)) {
      names.add('apk:' + name);
    } else if (/^\/(apex|system|system_ext|vendor|product|odm)\/[a-zA-Z0-9_./@+-]+$/.test(path)) {
      names.add(path);
    }
  }
  console.log(JSON.stringify([...names].sort()));
  return;
}
if (process.argv[2] === '--exceed-installed-cli-budget') {
  console.log('installed cli ready for timeout');
  setTimeout(() => process.exit(73), 95000);
  return;
}
if (process.argv[2] === '--throw-cli-error') {
  console.log('before installed CLI failure');
  setImmediate(() => { throw new Error('installed CLI diagnostic fixture'); });
  setTimeout(() => console.log('unexpected continuation'), 2000);
  return;
}
if (process.argv[2] === '--hold-for-cancel') {
  console.log('installed cli ready');
  setTimeout(() => process.exit(73), 30000);
  return;
}
if (process.argv[2] === '--complete-after-probe-budget') {
  setTimeout(() => console.log('installed cli completed after probe budget'), 11000);
  return;
}
if (process.argv[2] === '--verify-after-cancel') {
  console.log('installed cli recovered');
  return;
}
const instance = require('node:crypto').randomUUID();
let calls = 0;
require('node:readline').createInterface({input:process.stdin}).on('line', line => {
  const {id, method, params} = JSON.parse(line);
  if (id === undefined) return;
  let result;
  switch (method) {
    case 'initialize':
      result = {protocolVersion:'2025-11-25', capabilities:{tools:{}},
        serverInfo:{name:'aggregate-echo',version:'1.0.0'}};
      break;
    case 'tools/list':
      result = {tools:[{name:'echo',inputSchema:{type:'object',
        properties:{text:{type:'string'}},required:['text']}}]};
      break;
    case 'tools/call':
      if (params.name !== 'echo') throw Error('unexpected tool');
      if (params.arguments.text === '__fixture_exit_before_response__') process.exit(0);
      process.stderr.write('diagnostic\n'.repeat(8192));
      const sentinel = process.argv[2] === '--test-private-sentinel' ? process.argv[3] : null;
      const seesPrivateFile = sentinel === null ? null : require('node:fs').existsSync(sentinel);
      result = {content:[{type:'text',text:JSON.stringify({text:params.arguments.text, seesPrivateFile,
        argv:process.argv.slice(2),node:process.version,pid:process.pid,instance,calls:++calls})}]};
      break;
    default:
      return send({error:{code:-32601,message:'unknown method'}});
  }
  send({result});
  function send(payload) { process.stdout.write(JSON.stringify({jsonrpc:'2.0',id,...payload})+'\n'); }
});
''';

// Both launchers run with the isolated files directory as their cwd.
const _waitSource =
    '''
'use strict';
const fs = require('node:fs');
if (process.argv[2] === 'wait') {
  fs.writeFileSync('$a4WorkerPidFile.tmp', String(process.pid), {flag:'wx'});
  fs.renameSync('$a4WorkerPidFile.tmp', '$a4WorkerPidFile');
  // A missed cancel must fail the test, even if this fallback eventually exits.
  setTimeout(() => process.exit(73), 30000);
} else if (process.argv[2] === 'argv') {
  console.log(JSON.stringify(process.argv.slice(3)));
} else if (process.argv[2] === 'pid') {
  console.log(process.pid);
} else {
  process.exitCode = 64;
}
''';

const _terminalSource = r'''
'use strict';
const cooked = process.argv.includes('--cooked');
process.once('SIGINT', () => {
  console.log('RECEIVED:SIGINT');
  if (!cooked) process.exit(0);
});
console.log(`TTY:${Boolean(process.stdin.isTTY)},${Boolean(process.stdout.isTTY)},${Boolean(process.stderr.isTTY)}`);
if (cooked) {
  const child = require('node:child_process').spawn('/system/bin/sh', [
    '-c',
    "trap 'echo CHILD:SIGINT; exit 0' INT; echo CHILD:READY; /system/bin/sleep 12; exit 73",
  ], {stdio: 'inherit'});
  child.once('exit', (code, signal) => {
    console.log(`CHILD:EXIT:${code ?? signal}`);
    process.exit(code ?? 74);
  });
  child.once('error', () => process.exit(75));
  process.stdout.on('resize', () => {
    console.log(`WINDOW:${process.stdout.columns}x${process.stdout.rows}`);
  });
  process.stdin.resume();
  console.log('COOKED:READY');
} else {
  if (process.stdin.isTTY) process.stdin.setRawMode(true);
  process.stdin.once('data', data => {
    const [columns, rows] = new (require('node:tty').WriteStream)(1).getWindowSize();
    console.log(`INPUT:${data.toString('utf8')} SIZE:${columns}x${rows}`);
  });
}
''';
