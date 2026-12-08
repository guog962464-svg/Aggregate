import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_mcp_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mcp_dart/mcp_dart.dart' as mcp;

void main() {
  Future<_Peer> launch(String mode) async {
    final peer = _Peer(
      await Process.start('node', [
        'test/fixtures/android_stdio_echo.cjs',
        mode,
      ]),
    );
    addTearDown(() async {
      peer.process.kill();
      await peer.exit;
    });
    return peer;
  }

  test(
    'one stdio worker supports discovery and repeated calls until close',
    () async {
      final peer = await launch('echo');
      final session = await peer.connect();
      addTearDown(session.close);
      expect(session.capabilities.single.id.name, 'echo');
      for (final text in ['你好\nMCP', 'second call']) {
        final result = await session.call('echo', {'text': text});
        expect(result.isError, isFalse);
        expect(result.blocks.single.value, text);
      }
      await session.close();
      await session.close();
      expect(await peer.exit, 0);
      expect(peer.stops, 1);
      expect(await peer.diagnostics, contains('fixture handled call'));
    },
  );

  test('failed catalog discovery releases the worker', () async {
    final peer = await launch('reject-list');
    await expectLater(peer.connect(), throwsA(isA<mcp.McpError>()));
    expect(await peer.exit, 0);
    expect(peer.stops, 1);
  });

  test('a call deadline closes the silent worker', () async {
    final peer = await launch('silent');
    final session = await peer.connect();
    await expectLater(
      session.call('echo', {}, timeout: const Duration(milliseconds: 150)),
      throwsA(isA<TimeoutException>()),
    );
    expect(await peer.exit, 0);
    expect(peer.stops, 1);
  });

  test('explicit close observes cleanup failure after EOF', () async {
    final peer = await launch('drop');
    final session = await peer.connect(failCleanup: true);
    await expectLater(session.call('echo', {}), throwsA(isA<mcp.McpError>()));
    await expectLater(session.close(), throwsStateError);
    expect(peer.stops, 1);
  });

  test('worker EOF fails the in-flight call and releases once', () async {
    final peer = await launch('drop');
    final session = await peer.connect();
    await expectLater(
      session.call('echo', {'text': 'test'}),
      throwsA(isA<mcp.McpError>()),
    );
    await session.close();
    expect(await peer.exit, 7);
    expect(peer.stops, 1);
  });
}

final class _Peer {
  _Peer(this.process)
    : exit = process.exitCode.timeout(const Duration(seconds: 8)),
      diagnostics = process.stderr.transform(utf8.decoder).join();

  final Process process;
  final Future<int> exit;
  final Future<String> diagnostics;
  int stops = 0;

  Future<AndroidMcpSession> connect({bool failCleanup = false}) =>
      AndroidMcpSession.connectStdio(
        'local-fixture',
        stdout: process.stdout,
        stdin: process.stdin,
        closeWorker: () async {
          stops++;
          await process.stdin.close();
          await exit;
          if (failCleanup) throw StateError('cleanup failed');
        },
      );
}
