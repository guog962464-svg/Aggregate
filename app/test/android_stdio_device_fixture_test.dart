import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_mcp_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../integration_test/support/a4_stdio_fixture.dart';

void main() {
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('a4-stdio-fixture-test-');
  });
  tearDown(() => root.delete(recursive: true));

  test('ordinary app and existing registry are left untouched', () async {
    await expectLater(
      stageA4StdioFixture(root, 'io.github.guog962464.aggregate'),
      throwsStateError,
    );
    expect(await root.list().toList(), isEmpty);
    final store = await Directory('${root.path}/a4-user-packages').create();
    final existing = await File('${store.path}/packages.json')
        .writeAsString('original');
    await expectLater(
      stageA4StdioFixture(root, a4StdioAppId),
      throwsStateError,
    );
    expect(await existing.readAsString(), 'original');
    expect(await store.list().length, 1);
  });

  test(
    'stopping the waiting CLI leaves no exit receipt and a new worker can run',
    () async {
      await stageA4StdioFixture(root, a4StdioAppId);
      final launcher = await File(
        'android/nodebridge/src/main/assets/a4-user-package-probe.js',
      ).copy('${root.path}/worker.cjs');
      final marker = File('${root.path}/$a4WorkerPidFile');
      File receipt(int id) => File('${root.path}/receipt-$id.json');

      Future<Process> start(int id, String arg) async {
        final request = File('${root.path}/request-$id.json');
        await request.writeAsString(
          jsonEncode({
            'action': 'run-cli',
            'packageId': a4StdioPackageId,
            'packageCliBin': a4WaitBin,
            'cliArgs': [arg],
            'requestId': id,
            'generation': 'test-$id',
          }),
        );
        return Process.start('node', [
          launcher.path,
          receipt(id).path,
          '0',
          '${root.path}/events.jsonl',
          '0',
          request.path,
        ]);
      }

      final waiting = await start(1, 'wait');
      try {
        final elapsed = Stopwatch()..start();
        while (!await marker.exists()) {
          if (elapsed.elapsed > const Duration(seconds: 5)) {
            fail('worker never started');
          }
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
        expect(await marker.readAsString(), waiting.pid.toString());
        expect(waiting.kill(ProcessSignal.sigkill), isTrue);
        expect(
          await waiting.exitCode.timeout(const Duration(seconds: 5)),
          -ProcessSignal.sigkill.signalNumber,
        );
        expect(await receipt(1).exists(), isFalse);
      } finally {
        waiting.kill();
        await waiting.exitCode;
      }
      final next = await start(2, 'pid');
      try {
        expect(await next.exitCode.timeout(const Duration(seconds: 5)), 0);
        final result = jsonDecode(await receipt(2).readAsString()) as Map;
        expect(result['requestId'], 2);
        expect(result['stdout'], '${next.pid}\n');
        expect(next.pid, isNot(waiting.pid));
        expect(await receipt(1).exists(), isFalse);
      } finally {
        next.kill();
        await next.exitCode;
      }
    },
  );

  test('device fixture resolves through the production JS launcher and answers over stdio', () async {
    await stageA4StdioFixture(root, a4StdioAppId);
    final entry = await File(
      'android/nodebridge/src/main/assets/a4-user-package-probe.js',
    ).copy('${root.path}/worker.cjs');
    final text = '设备 MCP\n' * 4096;
    Future<String> run() async {
      final p = await Process.start('node', [
        entry.path,
        '--aggregate-stdio',
        a4StdioPackageId,
        a4StdioBin,
        ...a4StdioArguments,
      ]);
      final err = p.stderr.transform(utf8.decoder).join();
      try {
        final session = await AndroidMcpSession.connectStdio(
          'fixture',
          stdout: p.stdout,
          stdin: p.stdin,
          closeWorker: () async {
            await p.stdin.close();
            expect(await p.exitCode.timeout(const Duration(seconds: 5)), 0);
          },
        );
        try {
          expect(session.capabilities.single.id.name, 'echo');
          final result = await session.call('echo', {'text': text});
          final value =
              jsonDecode(result.blocks.single.value! as String) as Map;
          expect(value['argv'], a4StdioArguments);
          expect(value['calls'], 1);
          expect(value['pid'], p.pid);
          expect(value['text'], text);
          expect(
            value['node'],
            (await Process.run('node', ['--version'])).stdout.toString().trim(),
          );
          return value['instance'] as String;
        } finally {
          await session.close();
        }
      } finally {
        p.kill();
        await p.exitCode;
        expect(await err, startsWith('diagnostic\n'));
      }
    }

    expect(await run(), isNot(await run()));
  });
}
