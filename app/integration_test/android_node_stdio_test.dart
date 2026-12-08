import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_application_directory.dart';
import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_node_stdio_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/a4_stdio_fixture.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'isolated Android stdio worker serves a saved bin through Binder',
    (tester) async {
      await tester.runAsync(() async {
        const probe = MethodChannel('aggregate/node_probe');
        final info = await probe.invokeMapMethod<String, dynamic>(
          'capabilities',
        );
        expect(info?['applicationId'], a4StdioAppId);
        expect(info?['headerVersion'], 'v26.14.0');
        final files = await androidApplicationSupportDirectory();
        await stageA4StdioFixture(files, info!['applicationId'] as String);
        final dir = await Directory.systemTemp.createTemp('a4-stdio-runtime-');
        addTearDown(() => dir.delete(recursive: true));
        Future<AndroidRuntimePort> open() => AndroidRuntimePort.open(
          dataDirectory: dir,
          credentialStore: const _NoCredentials(),
        );
        const ref = NpmCliReference(
          packageId: NpmPackageId(a4StdioPackageId),
          bin: a4StdioBin,
        );
        const spec = ConnectionSpec(
          kind: ConnectionKind.mcpStdio,
          label: 'Android fixture',
          npmCli: ref,
          arguments: a4StdioArguments,
        );
        final text = '设备 MCP\n' * 4096;
        Future<String> verifyTool(AndroidRuntimePort runtime) async {
          final tool = (await runtime.searchCapabilities(
            const SearchQuery('echo'),
          )).single;
          final denied = await runtime.invoke(tool.id, {'text': 'denied'});
          expect(
            (await runtime
                    .watchRun(denied.id)
                    .firstWhere(
                      (e) => e.failure != null || e.state == RunState.succeeded,
                    ))
                .failure
                ?.code,
            RuntimeErrorCode.permissionDenied,
          );
          final handle = await runtime.invoke(tool.id, {
            'text': text,
          }, permissionGranted: true);
          final terminal = await runtime
              .watchRun(handle.id)
              .firstWhere(
                (e) => e.state == RunState.succeeded || e.failure != null,
              );
          expect(
            terminal.state,
            RunState.succeeded,
            reason: terminal.failure?.message,
          );
          final body =
              jsonDecode(terminal.blocks.single.value! as String) as Map;
          expect(body['node'], 'v26.14.0');
          expect(
            body['pid'],
            isA<int>().having((p) => p, 'worker PID', isNot(pid)),
          );
          expect(body['text'], text);
          expect(body['argv'], a4StdioArguments);
          expect(body['calls'], 1);
          expect(body['instance'], isNotEmpty);
          return body['instance'] as String;
        }

        final first = await open();
        late ConnectionId id;
        late String firstInstance;
        try {
          final setup = await first.setupForTarget(ExecutionTarget.device);
          expect(
            setup.connectionAdapters.map((a) => a.id),
            contains('npm-stdio'),
          );
          final report = await setup.testConnectionSetup(
            const ConnectionSetupDraft(adapterId: 'npm-stdio', spec: spec),
          );
          expect(report.canSave, isTrue, reason: report.checks.last.detail);
          final saved = await setup.saveConnectionSetup(report.draftId);
          expect(
            saved.status,
            ConnectionStatus.ready,
            reason: saved.diagnostic,
          );
          id = saved.id;
          await expectLater(
            const AndroidNodeStdioClient().connect('busy', ref),
            throwsA(
              isA<PlatformException>().having((e) => e.code, 'code', 'busy'),
            ),
          );
          firstInstance = await verifyTool(first);
        } finally {
          await first.dispose();
        }
        final restored = await open();
        try {
          expect((await restored.listConnections()).single.id.value, id.value);
          final restoredInstance = await verifyTool(restored);
          expect(restoredInstance, isNot(firstInstance));
          final refreshed = await Future.wait([
            restored.refreshConnection(id),
            restored.refreshConnection(id),
          ]);
          for (final connection in refreshed) {
            expect(
              connection.status,
              ConnectionStatus.ready,
              reason: connection.diagnostic,
            );
          }
          expect(await verifyTool(restored), isNot(restoredInstance));
          await restored.removeConnection(id);
          expect(await restored.listConnections(), isEmpty);
          expect(
            await restored.searchCapabilities(const SearchQuery('echo')),
            isEmpty,
          );
        } finally {
          await restored.dispose();
        }
        // ignore: avoid_print
        print('A4_STDIO_BINDER_TEST_COMPLETED');
      });
    },
    skip: !const bool.fromEnvironment('A4_STDIO_BINDER_TEST'),
  );
}

final class _NoCredentials implements AndroidCredentialStore {
  const _NoCredentials();
  @override
  Future<String?> read(String connectionId) async => null;
  @override
  Future<void> removeOrphans(Set<String> activeIds) async {}
  @override
  Future<void> delete(String connectionId) async {}
  @override
  Future<void> write(String connectionId, String token) async =>
      throw UnsupportedError('unused');
}
