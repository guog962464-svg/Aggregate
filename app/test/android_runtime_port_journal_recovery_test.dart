import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _nodeProbeChannel = MethodChannel('aggregate/node_probe');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'failed remove journal completion is recovered as unknown without replay',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-npm-remove-recovery-',
      );
      addTearDown(() => directory.delete(recursive: true));
      const packageId = NpmPackageId('semver-package');
      const packageSpec = NpmPackageSpec(name: 'semver', version: '7.8.6');
      final blockedJournal = Directory(
        '${directory.path}/npm-package-operations.json.tmp',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final probeCalls = <String>[];
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        probeCalls.add(call.method);
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': [
              InstalledNpmPackage(
                id: packageId,
                spec: packageSpec,
                bins: const ['semver'],
              ).toJson(),
            ],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          final arguments = call.arguments! as Map<Object?, Object?>;
          expect(arguments['action'], 'npmRemovePackage');
          await blockedJournal.create();
          return {
            'kind': 3,
            'exitCode': 0,
            'detail': jsonEncode({
              'removed': true,
              'packageId': packageId.value,
            }),
          };
        }
        throw MissingPluginException('Unexpected probe call: ${call.method}');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );

      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
        nodeProbeClient: const AndroidNodeProbeClient(
          channel: _nodeProbeChannel,
        ),
      );
      var runtimeDisposed = false;
      addTearDown(() async {
        if (!runtimeDisposed) await runtime.dispose();
      });

      final operationId = await runtime.removeNpmPackage(packageId);
      final currentHistory = await runtime
          .watchNpmPackageOperation(operationId)
          .toList();
      expect(currentHistory.map((event) => event.state), [
        NpmPackageOperationState.running,
        NpmPackageOperationState.succeeded,
      ]);
      expect(runtime.startupNotices, contains(contains('重启后')));
      expect(probeCalls.where((method) => method == 'runAllowlistedAction'), [
        'runAllowlistedAction',
      ]);

      await runtime.dispose();
      runtimeDisposed = true;
      await blockedJournal.delete(recursive: true);

      final reopened = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(reopened.dispose);
      final recoveredHistory = await reopened
          .watchNpmPackageOperation(operationId)
          .toList();
      expect(recoveredHistory.map((event) => event.state), [
        NpmPackageOperationState.running,
        NpmPackageOperationState.outcomeUnknown,
      ]);
      expect(
        recoveredHistory.last.failure?.code,
        RuntimeErrorCode.outcomeUnknown,
      );
      expect(reopened.startupNotices, contains(contains('结果未知')));
      expect(probeCalls.where((method) => method == 'runAllowlistedAction'), [
        'runAllowlistedAction',
      ]);
    },
  );
}

final class _MemoryCredentialStore implements AndroidCredentialStore {
  final _values = <String, String>{};

  @override
  Future<void> write(String connectionId, String token) async {
    _values[connectionId] = token;
  }

  @override
  Future<String?> read(String connectionId) async => _values[connectionId];

  @override
  Future<void> delete(String connectionId) async {
    _values.remove(connectionId);
  }

  @override
  Future<void> removeOrphans(Set<String> activeIds) async {
    _values.removeWhere((id, _) => !activeIds.contains(id));
  }
}
