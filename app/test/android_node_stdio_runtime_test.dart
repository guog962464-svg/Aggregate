import 'dart:async';
import 'dart:io';

import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('managed stdio setup, save, call, restore and remove use the registered bin', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const probe = MethodChannel('aggregate/node_probe');
    const stdio = MethodChannel('aggregate/node_stdio');
    const pkg = '12345678-c2c22843';
    messenger.setMockMethodCallHandler(probe, (call) async {
      expect(call.method, 'capabilities');
      return {
        'packaged': true,
        'probeActions': [
          'npmInstallPackage',
          'npmRemovePackage',
          'runInstalledCli',
        ],
        'installedPackages': [
          {
            'schemaVersion': 1,
            'id': {'value': pkg},
            'spec': {
              'schemaVersion': 1,
              'name': 'echo-fixture',
              'version': '1.0.0',
            },
            'bins': ['echo'],
          },
        ],
      };
    });
    int opens = 0, closes = 0, largestWrite = 0;
    Process? worker;
    StreamIterator<List<int>>? output;
    messenger.setMockMethodCallHandler(stdio, (call) async {
      switch (call.method) {
        case 'available':
          return true;
        case 'open':
          expect(worker, isNull);
          expect(call.arguments, {'packageId': pkg, 'bin': 'echo'});
          final process = await Process.start('node', [
            'test/fixtures/android_stdio_echo.cjs',
          ]);
          worker = process;
          unawaited(process.stderr.drain<void>());
          output = StreamIterator(
            process.stdout.expand((data) sync* {
              for (var i = 0; i < data.length; i += 16384) {
                yield data.sublist(i, (i + 16384).clamp(0, data.length));
              }
            }),
          );
          return 's-${++opens}';
        case 'read':
          expect((call.arguments as Map)['session'], 's-$opens');
          final iterator = output!;
          return await iterator.moveNext()
              ? Uint8List.fromList(iterator.current)
              : null;
        case 'write':
          expect((call.arguments as Map)['session'], 's-$opens');
          final bytes = (call.arguments as Map)['bytes'] as Uint8List;
          expect(bytes.length, lessThanOrEqualTo(16384));
          if (bytes.length > largestWrite) largestWrite = bytes.length;
          worker!.stdin.add(bytes);
          await worker!.stdin.flush();
          return null;
        case 'close':
          final process = worker!;
          await process.stdin.close();
          expect(await process.exitCode.timeout(const Duration(seconds: 3)), 0);
          worker = null;
          closes++;
          return null;
        default:
          throw MissingPluginException();
      }
    });
    addTearDown(() {
      worker?.kill();
      messenger.setMockMethodCallHandler(probe, null);
      messenger.setMockMethodCallHandler(stdio, null);
    });
    final dir = await Directory.systemTemp.createTemp('aggregate-local-stdio-');
    addTearDown(() => dir.delete(recursive: true));
    Future<AndroidRuntimePort> open() => AndroidRuntimePort.open(
      dataDirectory: dir,
      credentialStore: _Credentials(),
    );
    var runtime = await open();
    final setup = await runtime.setupForTarget(ExecutionTarget.device);
    expect(setup.connectionAdapters.map((x) => x.id), contains('npm-stdio'));
    const spec = ConnectionSpec(
      kind: ConnectionKind.mcpStdio,
      label: 'Echo',
      npmCli: NpmCliReference(packageId: NpmPackageId(pkg), bin: 'echo'),
    );
    final report = await setup.testConnectionSetup(
      const ConnectionSetupDraft(adapterId: 'npm-stdio', spec: spec),
    );
    expect(report.canSave, isTrue, reason: report.checks.last.detail);
    expect(closes, 1);
    final saved = await setup.saveConnectionSetup(report.draftId);
    expect(saved.status, ConnectionStatus.ready, reason: saved.diagnostic);
    final tool = (await runtime.searchCapabilities(const SearchQuery('echo')))
        .single;
    final denied = await runtime.invoke(tool.id, {'text': 'no'});
    expect(
      (await runtime
              .watchRun(denied.id)
              .firstWhere((e) => e.state == RunState.failed))
          .failure
          ?.code,
      RuntimeErrorCode.permissionDenied,
    );
    final text = '中文\n' * 3000;
    final handle = await runtime.invoke(tool.id, {
      'text': text,
    }, permissionGranted: true);
    final event = await runtime
        .watchRun(handle.id)
        .firstWhere((e) => e.state == RunState.succeeded || e.failure != null);
    expect(event.blocks.single.value, text);
    expect(largestWrite, 16384);
    await runtime.dispose();
    runtime = await open();
    expect(
      (await runtime.searchCapabilities(const SearchQuery('echo')))
          .single
          .id
          .key,
      tool.id.key,
    );
    await runtime.removeConnection(saved.id);
    expect(
      await runtime.searchCapabilities(const SearchQuery('echo')),
      isEmpty,
    );
    expect(opens, 3);
    expect(closes, 3);
    await runtime.dispose();
  });
}

final class _Credentials implements AndroidCredentialStore {
  @override
  Future<void> write(String connectionId, String token) async {}
  @override
  Future<String?> read(String connectionId) async => null;
  @override
  Future<void> delete(String connectionId) async {}
  @override
  Future<void> removeOrphans(Set<String> activeIds) async {}
}
