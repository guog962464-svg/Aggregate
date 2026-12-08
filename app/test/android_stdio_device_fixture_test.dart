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
