import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_application_directory.dart';
import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'isolated CLI returns an exit receipt and keeps standard streams separate',
    (tester) async {
      await tester.runAsync(() async {
        Future<Map<String, dynamic>> run(String mode) async {
          final result = await const MethodChannel('aggregate/node_stdio')
              .invokeMapMethod<String, dynamic>('testIsolatedCli', {
                'mode': mode,
              })
              .timeout(const Duration(seconds: 30));
          expect(result, isNotNull);
          expect(result!['workerUid'], isA<int>());
          expect(result['workerUid'], isNot(result['appUid']));
          return result;
        }

        final result = await run('normal');
        expect(result['exitCode'], 23, reason: result.toString());
        expect(result['stderr'], 'isolated diagnostic\n');
        final output = jsonDecode(result['stdout'] as String) as List<dynamic>;
        expect(result['workerPid'], isA<int>());
        expect(output, [result['workerPid'], 'v26.14.0', '中文', '😀', '--help']);
        final exited = await run('exit');
        expect(exited['exitCode'], 17, reason: exited.toString());
        expect(exited['stdout'], 'before exit\n');
        expect(exited['stderr'], isEmpty);

        final threw = await run('throw');
        expect(threw['exitCode'], 1, reason: threw.toString());
        expect(threw['stdout'], 'before exception\n');
        expect({
          result['workerPid'],
          exited['workerPid'],
          threw['workerPid'],
        }, hasLength(3));

        const isolatedChannel = MethodChannel('aggregate/node_stdio');
        const isolatedClient = AndroidNodeProbeClient(
          integrationIsolatedCliChannel: isolatedChannel,
        );
        const waitingId = RunId('a4-isolated-wait');
        final waiting = isolatedChannel.invokeMapMethod<String, dynamic>(
          'testIsolatedCli',
          {'mode': 'wait', 'runId': waitingId.value},
        );

        Future<bool> waitingHasOutput() async =>
            await isolatedChannel.invokeMethod<bool>('testIsolatedCliReady', {
              'runId': waitingId.value,
            }) ??
            false;
        final readyDeadline = Stopwatch()..start();
        while (!await waitingHasOutput()) {
          if (readyDeadline.elapsed > const Duration(seconds: 5)) {
            throw StateError('Isolated CLI did not produce its ready marker');
          }
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
        await expectLater(
          isolatedClient.cancel(
            runId: const RunId('a4-isolated-other'),
            isolate: true,
          ),
          throwsA(
            isA<PlatformException>().having(
              (error) => error.code,
              'code',
              'unavailable',
            ),
          ),
        );
        expect(await waitingHasOutput(), isTrue);
        await isolatedClient.cancel(runId: waitingId, isolate: true);
        final stopped = await waiting.timeout(const Duration(seconds: 8));
        expect(stopped?['stdout'], 'ready\n');
        expect(stopped?['exitCode'], isNull);
        expect(
          stopped?['error'],
          'DeadObjectException',
          reason: stopped.toString(),
        );

        expect(const bool.fromEnvironment('A4_ISOLATED_NPM_CLI'), isTrue);
        final directory = await Directory.systemTemp.createTemp(
          'a4-isolated-runtime-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final runtime = await AndroidRuntimePort.open(
          dataDirectory: directory,
          credentialStore: const _NoCredentials(),
        );
        try {
          final installation = await runtime.installNpmPackage(
            const NpmPackageSpec(name: 'semver', version: '7.8.6'),
          );
          final installed =
              (await runtime
                      .watchNpmPackageOperation(installation)
                      .toList()
                      .timeout(const Duration(minutes: 3)))
                  .last;
          expect(
            installed.state,
            NpmPackageOperationState.succeeded,
            reason: installed.failure?.message,
          );
          await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Isolated semver',
              npmCli: NpmCliReference(
                packageId: installed.installedPackage!.id,
                bin: 'semver',
              ),
            ),
          );
          final capability = (await runtime.searchCapabilities(
            const SearchQuery('semver'),
          )).single;

          Future<RunEvent> invoke(
            String value, {
            CapabilityId? id,
            List<String>? arguments,
          }) async {
            final handle = await runtime.invoke(id ?? capability.id, {
              'argv': arguments ?? [value],
            }, permissionGranted: true);
            return runtime
                .watchRun(handle.id)
                .firstWhere(
                  (event) =>
                      event.state == RunState.succeeded ||
                      event.failure != null,
                )
                .timeout(const Duration(seconds: 30));
          }

          final valid = await invoke('7.8.6');
          expect(
            valid.state,
            RunState.succeeded,
            reason: valid.failure?.message,
          );
          expect(valid.blocks.first.value, '7.8.6\n');
          expect((valid.blocks.last.value as Map)['exitCode'], 0);
          final invalid = await invoke('not-a-semver');
          expect(
            invalid.state,
            RunState.failed,
            reason: invalid.failure?.message,
          );
          expect((invalid.blocks.last.value as Map)['exitCode'], 1);
          final support = await androidApplicationSupportDirectory();
          final id = installed.installedPackage!.id.value;
          final entry = File(
            '${support.path}/a4-user-packages/versions/$id/install/node_modules/semver/bin/semver.js',
          );
          final original = await entry.readAsBytes();
          try {
            await entry.writeAsString(
              '\n// changed fixture\n',
              mode: FileMode.append,
            );
            final rejected = await invoke('7.8.6');
            expect(rejected.state, RunState.failed);
            expect(rejected.failure?.code, RuntimeErrorCode.invalidArguments);
            expect(rejected.blocks, isEmpty);
          } finally {
            await entry.writeAsBytes(original, flush: true);
          }
          final json5Operation = await runtime.installNpmPackage(
            const NpmPackageSpec(name: 'json5', version: '2.2.3'),
          );
          final json5Result =
              (await runtime
                      .watchNpmPackageOperation(json5Operation)
                      .toList()
                      .timeout(const Duration(minutes: 3)))
                  .last;
          expect(
            json5Result.state,
            NpmPackageOperationState.succeeded,
            reason: json5Result.failure?.message,
          );
          final json5Id = json5Result.installedPackage!.id;
          expect(
            await isolatedClient.supportsIsolatedCli(json5Id, 'json5'),
            isTrue,
          );
          await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Isolated json5',
              npmCli: NpmCliReference(packageId: json5Id, bin: 'json5'),
            ),
          );
          final json5 = (await runtime.searchCapabilities(
            const SearchQuery('json5'),
          )).single;
          final json5Version = await invoke('--version', id: json5.id);
          expect(
            json5Version.state,
            RunState.succeeded,
            reason: json5Version.failure?.message,
          );
          expect(json5Version.blocks.first.value, '2.2.3\n');
          expect((json5Version.blocks.last.value as Map)['exitCode'], 0);
          final json5Entry = File(
            '${support.path}/a4-user-packages/versions/${json5Id.value}/install/node_modules/json5/lib/cli.js',
          );
          final json5Bytes = await json5Entry.readAsBytes();
          try {
            await json5Entry.writeAsString(
              '\n// changed fixture\n',
              mode: FileMode.append,
            );
            final rejected = await invoke('--version', id: json5.id);
            expect(rejected.failure?.code, RuntimeErrorCode.invalidArguments);
          } finally {
            await json5Entry.writeAsBytes(json5Bytes, flush: true);
          }
          final withDepsId = await runtime.installNpmPackage(
            const NpmPackageSpec(name: 'semver', version: '7.5.4'),
          );
          final withDeps =
              (await runtime
                      .watchNpmPackageOperation(withDepsId)
                      .toList()
                      .timeout(const Duration(minutes: 3)))
                  .last;
          expect(
            withDeps.state,
            NpmPackageOperationState.succeeded,
            reason: withDeps.failure?.message,
          );
          final graphId = withDeps.installedPackage!.id;
          expect(
            await isolatedClient.supportsIsolatedCli(graphId, 'semver'),
            isTrue,
          );
          final graphConnection = await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Isolated semver with dependencies',
              npmCli: NpmCliReference(packageId: graphId, bin: 'semver'),
            ),
          );
          final graph =
              (await runtime.searchCapabilities(const SearchQuery('semver')))
                  .singleWhere(
                    (item) =>
                        item.id.connection.value == graphConnection.id.value,
                  );
          final range = await invoke(
            '1.2.3',
            id: graph.id,
            arguments: ['-r', '^1', '1.2.3'],
          );
          expect(
            range.state,
            RunState.succeeded,
            reason: range.failure?.message,
          );
          expect(range.blocks.first.value, '1.2.3\n');
          expect((range.blocks.last.value as Map)['exitCode'], 0);
          final dependency = File(
            '${support.path}/a4-user-packages/versions/${graphId.value}/install/node_modules/yallist/yallist.js',
          );
          final dependencyBytes = await dependency.readAsBytes();
          try {
            await dependency.writeAsString(
              '\n// changed dependency\n',
              mode: FileMode.append,
            );
            final rejected = await invoke('1.2.3', id: graph.id);
            expect(rejected.failure?.code, RuntimeErrorCode.invalidArguments);
          } finally {
            await dependency.writeAsBytes(dependencyBytes, flush: true);
          }
        } finally {
          await runtime.dispose();
        }

        // The protected runner checks the marker as well as Flutter's exit.
        // ignore: avoid_print
        print('A4_ISOLATED_CLI_TEST_COMPLETED');
      });
    },
    skip: !const bool.fromEnvironment('A4_ISOLATED_CLI_TEST'),
  );
}

final class _NoCredentials implements AndroidCredentialStore {
  const _NoCredentials();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(
    'Unexpected credential access: ${invocation.memberName}',
  );

  @override
  Future<void> removeOrphans(Set<String> activeRefs) async {}
}
