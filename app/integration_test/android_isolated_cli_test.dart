import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_application_directory.dart';
import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:crypto/crypto.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/a4_stdio_fixture.dart';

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
        final snapshot = await run('snapshot-data');
        expect(snapshot['exitCode'], 0, reason: snapshot.toString());
        expect(snapshot['stdout'], '786432\n');
        expect(snapshot['stderr'], isEmpty);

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
        expect(const bool.fromEnvironment('A4_REQUIRE_ISOLATED_NPM'), isTrue);
        final directory = await Directory.systemTemp.createTemp(
          'a4-isolated-runtime-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final runtime = await AndroidRuntimePort.open(
          dataDirectory: directory,
          credentialStore: const _NoCredentials(),
        );
        try {
          final files = await androidApplicationSupportDirectory();
          final appInfo = await const MethodChannel('aggregate/node_probe')
              .invokeMapMethod<String, dynamic>('capabilities');
          final info = jsonDecode(appInfo!['detail'] as String) as Map;
          await stageA4StdioFixture(
            files,
            info['applicationId'] as String,
            sealEcho: true,
          );
          await verifyIsolatedMcp(runtime, files);
          final cancellableConnection = await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Isolated cancellable fixture',
              npmCli: NpmCliReference(
                packageId: NpmPackageId(a4StdioPackageId),
                bin: a4StdioBin,
              ),
            ),
          );
          final cancellable =
              (await runtime.searchCapabilities(
                const SearchQuery(a4StdioBin),
              )).singleWhere(
                (item) =>
                    item.id.connection.value == cancellableConnection.id.value,
              );
          final throwing = await runtime.invoke(cancellable.id, const {
            'argv': ['--throw-cli-error'],
          }, permissionGranted: true);
          final thrown = await runtime
              .watchRun(throwing.id)
              .firstWhere((event) => event.failure != null)
              .timeout(const Duration(seconds: 8));
          expect(thrown.state, RunState.failed);
          expect(thrown.blocks.first.value, 'before installed CLI failure\n');
          expect(
            thrown.blocks.map((block) => block.value),
            contains(
              'stderr:\nUncaught CLI exception: installed CLI diagnostic fixture\n',
            ),
          );
          expect((thrown.blocks.last.value as Map)['exitCode'], 1);
          final activeRun = await runtime.invoke(cancellable.id, const {
            'argv': ['--hold-for-cancel'],
          }, permissionGranted: true);
          Future<void> waitForInstalledOutput(RunId id) async {
            final readiness = Stopwatch()..start();
            while (readiness.elapsed < const Duration(seconds: 8)) {
              try {
                final ready = await isolatedChannel.invokeMethod<bool>(
                  'testIsolatedCliReady',
                  {'runId': id.value},
                );
                if (ready == true) return;
              } on PlatformException catch (error) {
                if (error.code != 'unavailable') rethrow;
              }
              await Future<void>.delayed(const Duration(milliseconds: 30));
            }
            fail('Installed CLI never produced output');
          }

          await waitForInstalledOutput(activeRun.id);
          final terminatedWorker = isolatedChannel.invokeMethod<int>(
            'testAwaitIsolatedCliDeath',
            {'runId': activeRun.id.value},
          );
          await runtime.cancel(activeRun.id);
          final terminatedPid = await terminatedWorker.timeout(
            const Duration(seconds: 8),
          );
          expect(terminatedPid, greaterThan(0));
          debugPrint(
            'A4 cancelled installed CLI worker Binder died: pid=$terminatedPid',
          );
          final cancelled = await runtime
              .watchRun(activeRun.id)
              .firstWhere(
                (event) =>
                    event.failure != null || event.state == RunState.succeeded,
              )
              .timeout(const Duration(seconds: 8));
          expect(cancelled.state, RunState.outcomeUnknown);
          expect(cancelled.failure?.code, RuntimeErrorCode.outcomeUnknown);
          final recovery = await runtime.invoke(cancellable.id, const {
            'argv': ['--verify-after-cancel'],
          }, permissionGranted: true);
          final recovered = await runtime
              .watchRun(recovery.id)
              .firstWhere(
                (event) =>
                    event.failure != null || event.state == RunState.succeeded,
              )
              .timeout(const Duration(seconds: 8));
          expect(
            recovered.state,
            RunState.succeeded,
            reason: recovered.failure?.message,
          );
          expect(recovered.blocks.first.value, 'installed cli recovered\n');
          final longer = await runtime.invoke(cancellable.id, const {
            'argv': ['--complete-after-probe-budget'],
          }, permissionGranted: true);
          final longResult = await runtime
              .watchRun(longer.id)
              .firstWhere(
                (event) =>
                    event.failure != null || event.state == RunState.succeeded,
              )
              .timeout(const Duration(seconds: 25));
          expect(
            longResult.state,
            RunState.succeeded,
            reason: longResult.failure?.message,
          );
          expect(
            longResult.blocks.first.value,
            'installed cli completed after probe budget\n',
          );
          final overrunClock = Stopwatch()..start();
          final overrun = await runtime.invoke(cancellable.id, const {
            'argv': ['--exceed-installed-cli-budget'],
          }, permissionGranted: true);
          await waitForInstalledOutput(overrun.id);
          final timedOutWorker = isolatedChannel.invokeMethod<int>(
            'testAwaitIsolatedCliDeath',
            {'runId': overrun.id.value, 'timeoutMs': 70000},
          );
          final exitedPid = await timedOutWorker.timeout(
            const Duration(seconds: 72),
          );
          expect(exitedPid, greaterThan(0));
          expect(
            overrunClock.elapsed,
            greaterThanOrEqualTo(const Duration(seconds: 59)),
          );
          final overrunResult = await runtime
              .watchRun(overrun.id)
              .firstWhere(
                (event) =>
                    event.failure != null || event.state == RunState.succeeded,
              )
              .timeout(const Duration(seconds: 8));
          expect(overrunResult.state, RunState.outcomeUnknown);
          expect(overrunResult.failure?.code, RuntimeErrorCode.outcomeUnknown);
          debugPrint(
            'A4 installed CLI deadline released worker: pid=$exitedPid elapsedMs=${overrunClock.elapsedMilliseconds}',
          );

          final afterTimeout = await runtime.invoke(cancellable.id, const {
            'argv': ['--verify-after-cancel'],
          }, permissionGranted: true);
          final reused = await runtime
              .watchRun(afterTimeout.id)
              .firstWhere(
                (event) =>
                    event.failure != null || event.state == RunState.succeeded,
              )
              .timeout(const Duration(seconds: 8));
          expect(reused.state, RunState.succeeded);
          expect(reused.blocks.first.value, 'installed cli recovered\n');
          final inventoryRun = await runtime.invoke(cancellable.id, const {
            'argv': ['--loaded-native-libraries'],
          }, permissionGranted: true);
          final inventory = await runtime
              .watchRun(inventoryRun.id)
              .firstWhere(
                (event) =>
                    event.failure != null || event.state == RunState.succeeded,
              )
              .timeout(const Duration(seconds: 12));
          expect(
            inventory.state,
            RunState.succeeded,
            reason: inventory.failure?.message,
          );
          final libraryPaths = (jsonDecode(
            inventory.blocks.first.value! as String,
          ) as List).cast<String>();
          expect(
            libraryPaths,
            containsAll([
              'apk:libnode.so',
              'apk:libaggregate_node_probe.so',
              'apk:libc++_shared.so',
            ]),
          );
          for (final name in ['libc.so', 'libdl.so', 'liblog.so', 'libm.so']) {
            expect(
              libraryPaths.any(
                (path) => path.startsWith('/') && path.endsWith('/$name'),
              ),
              isTrue,
              reason: 'Expected an Android load path for $name: $libraryPaths',
            );
          }
          debugPrint(
            'A3 isolated Node loaded libraries: ${jsonEncode(libraryPaths)}',
          );
          await runtime.removeConnection(cancellableConnection.id);
          await verifyRegistryMcp(runtime);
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
          expect(runtime.canOpenTerminal(capability.id), isFalse);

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
          final nestedId = await stageNestedSnapshot(support);
          expect(
            await isolatedClient.supportsIsolatedCli(nestedId, 'nested-cli'),
            isTrue,
          );
          final nestedConnection = await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Nested CommonJS fixture',
              npmCli: NpmCliReference(packageId: nestedId, bin: 'nested-cli'),
            ),
          );
          final nested =
              (await runtime.searchCapabilities(
                const SearchQuery('nested-cli'),
              )).singleWhere(
                (item) => item.id.connection.value == nestedConnection.id.value,
              );
          final nestedResult = await invoke('', id: nested.id, arguments: []);
          expect(
            nestedResult.state,
            RunState.succeeded,
            reason: nestedResult.failure?.message,
          );
          expect(
            nestedResult.blocks.first.value,
            'outer:inner:outer\nblocked\n',
          );
          expect((nestedResult.blocks.last.value as Map)['exitCode'], 0);
          final uuidOperation = await runtime.installNpmPackage(
            const NpmPackageSpec(name: 'uuid', version: '8.3.2'),
          );
          final uuidInstalled =
              (await runtime
                      .watchNpmPackageOperation(uuidOperation)
                      .toList()
                      .timeout(const Duration(minutes: 3)))
                  .last;
          expect(
            uuidInstalled.state,
            NpmPackageOperationState.succeeded,
            reason: uuidInstalled.failure?.message,
          );
          final uuidId = uuidInstalled.installedPackage!.id;
          expect(
            await isolatedClient.supportsIsolatedCli(uuidId, 'uuid'),
            isTrue,
          );
          final uuidConnection = await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Isolated UUID',
              npmCli: NpmCliReference(packageId: uuidId, bin: 'uuid'),
            ),
          );
          final uuid =
              (await runtime.searchCapabilities(const SearchQuery('uuid')))
                  .singleWhere(
                    (item) =>
                        item.id.connection.value == uuidConnection.id.value,
                  );
          final uuidResult = await invoke('v4', id: uuid.id);
          expect(
            uuidResult.state,
            RunState.succeeded,
            reason: uuidResult.failure?.message,
          );
          expect(
            uuidResult.blocks.first.value,
            matches(
              RegExp(
                r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\n$',
              ),
            ),
          );
          expect((uuidResult.blocks.last.value as Map)['exitCode'], 0);
          final nanoOperation = await runtime.installNpmPackage(
            const NpmPackageSpec(name: 'nanoid', version: '5.1.6'),
          );
          final nanoInstalled =
              (await runtime
                      .watchNpmPackageOperation(nanoOperation)
                      .toList()
                      .timeout(const Duration(minutes: 3)))
                  .last;
          expect(
            nanoInstalled.state,
            NpmPackageOperationState.succeeded,
            reason: nanoInstalled.failure?.message,
          );
          final nanoId = nanoInstalled.installedPackage!.id;
          expect(
            await isolatedClient.supportsIsolatedCli(nanoId, 'nanoid'),
            isTrue,
          );
          final nanoConnection = await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Isolated ESM Nano ID',
              npmCli: NpmCliReference(packageId: nanoId, bin: 'nanoid'),
            ),
          );
          final nano =
              (await runtime.searchCapabilities(const SearchQuery('nanoid')))
                  .singleWhere(
                    (item) =>
                        item.id.connection.value == nanoConnection.id.value,
                  );
          final generated = await invoke(
            '',
            id: nano.id,
            arguments: ['--size', '12'],
          );
          expect(
            generated.state,
            RunState.succeeded,
            reason: generated.failure?.message,
          );
          expect(
            generated.blocks.first.value,
            matches(RegExp(r'^[a-zA-Z0-9_-]{12}\n$')),
          );
          expect((generated.blocks.last.value as Map)['exitCode'], 0);
          final rejectedSize = await invoke(
            '',
            id: nano.id,
            arguments: ['--size', '0'],
          );
          expect(rejectedSize.state, RunState.failed);
          expect((rejectedSize.blocks.last.value as Map)['exitCode'], 1);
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

Future<void> verifyRegistryMcp(AndroidRuntimePort runtime) async {
  const bin = 'mcp-server-everything';
  final installation = await runtime.installNpmPackage(
    const NpmPackageSpec(
      name: '@modelcontextprotocol/server-everything',
      version: '2.4.1',
    ),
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
  final packageId = installed.installedPackage!.id;
  const channel = MethodChannel('aggregate/node_stdio');
  expect(
    await channel.invokeMethod<bool>('isolatedMcpAvailable', {
      'packageId': packageId.value,
      'bin': bin,
    }),
    isTrue,
  );
  final connection = await runtime
      .addConnection(
        ConnectionSpec(
          kind: ConnectionKind.mcpStdio,
          label: 'Registry Everything',
          npmCli: NpmCliReference(packageId: packageId, bin: bin),
          arguments: ['stdio'],
        ),
      )
      .timeout(const Duration(seconds: 30));
  try {
    final echo = (await runtime.searchCapabilities(const SearchQuery('echo')))
        .singleWhere(
          (candidate) => candidate.id.connection.value == connection.id.value,
        );
    final run = await runtime.invoke(echo.id, {
      'message': 'aggregate-large-registry',
    }, permissionGranted: true);
    final terminal = await runtime
        .watchRun(run.id)
        .firstWhere(
          (event) => event.state == RunState.succeeded || event.failure != null,
        )
        .timeout(const Duration(seconds: 20));
    expect(
      terminal.state,
      RunState.succeeded,
      reason: terminal.failure?.message,
    );
    expect(
      terminal.blocks.map((block) => block.value).join(' '),
      contains('Echo: aggregate-large-registry'),
    );
    const uri = 'demo://resource/static/document/architecture.md';
    final document = (await runtime.searchCapabilities(const SearchQuery('')))
        .singleWhere(
          (capability) =>
              capability.id.connection.value == connection.id.value &&
              capability.id.kind == CapabilityKind.mcpResource &&
              capability.id.name == uri,
        );
    final contents = await runtime
        .readResource(ResourceRef(document.id, Uri.parse(uri)))
        .timeout(const Duration(seconds: 20));
    final content = contents.single.value as Map;
    expect(content['uri'], uri);
    expect(content['mimeType'], 'text/markdown');
    expect(content['text'], startsWith('# Everything Server'));
  } finally {
    await runtime.removeConnection(connection.id);
  }
  final removal = await runtime.removeNpmPackage(packageId);
  final removed =
      (await runtime
              .watchNpmPackageOperation(removal)
              .toList()
              .timeout(const Duration(seconds: 30)))
          .last;
  expect(
    removed.state,
    NpmPackageOperationState.succeeded,
    reason: removed.failure?.message,
  );
}

Future<void> verifyIsolatedMcp(
  AndroidRuntimePort runtime,
  Directory files,
) async {
  expect(const bool.fromEnvironment('A4_ISOLATED_NPM_MCP'), isTrue);
  final sentinel = await File('${files.path}/a4-mcp-private-sentinel')
      .writeAsString('isolated MCP test');
  final spec = ConnectionSpec(
    kind: ConnectionKind.mcpStdio,
    label: 'Isolated MCP fixture',
    npmCli: const NpmCliReference(
      packageId: NpmPackageId(a4StdioPackageId),
      bin: a4StdioBin,
    ),
    arguments: ['--test-private-sentinel', sentinel.path],
  );
  Future<RunEvent> call(ConnectionId id, String text) async {
    final capability = (await runtime.searchCapabilities(
      const SearchQuery('echo'),
    )).singleWhere((candidate) => candidate.id.connection.value == id.value);
    final run = await runtime.invoke(capability.id, {
      'text': text,
    }, permissionGranted: true);
    return runtime
        .watchRun(run.id)
        .firstWhere(
          (event) => event.state == RunState.succeeded || event.failure != null,
        )
        .timeout(const Duration(seconds: 15));
  }

  Map<String, dynamic> result(RunEvent event) {
    expect(event.state, RunState.succeeded, reason: event.failure?.message);
    return jsonDecode(event.blocks.single.value! as String)
        as Map<String, dynamic>;
  }

  final first = await runtime
      .addConnection(spec)
      .timeout(const Duration(seconds: 20));
  final one = result(await call(first.id, 'one'));
  final two = result(await call(first.id, 'two'));
  expect(one['text'], 'one');
  expect(two['text'], 'two');
  expect(one['seesPrivateFile'], isFalse);
  expect(two['seesPrivateFile'], isFalse);
  expect(two['pid'], one['pid']);
  expect(two['calls'], 2);
  await runtime.removeConnection(first.id).timeout(const Duration(seconds: 10));

  final second = await runtime
      .addConnection(spec)
      .timeout(const Duration(seconds: 20));
  final next = result(await call(second.id, 'next'));
  expect(next['pid'], isNot(one['pid']));
  expect(next['seesPrivateFile'], isFalse);
  final lost = await call(second.id, '__fixture_exit_before_response__');
  expect(lost.state, RunState.outcomeUnknown);
  await runtime
      .removeConnection(second.id)
      .timeout(const Duration(seconds: 10));
}

// The host installer test exercises promotion. This independent fixture
// exercises Android's snapshot reader and Binder with two installed versions.
Future<NpmPackageId> stageNestedSnapshot(Directory files) async {
  const id = NpmPackageId('8800-fedcba98');
  final store = Directory('${files.path}/a4-user-packages');
  final version = Directory('${store.path}/versions/${id.value}');
  expect(await version.exists(), isFalse);
  const packages = <String, ({String name, String version, String source})>{
    'node_modules/nested-cli': (
      name: 'nested-cli',
      version: '1.0.0',
      source:
          "console.log(require('leaf') + ':' + require('middle') + ':' + require('leaf/public'));"
          "try { require('leaf/index.js'); } catch { console.log('blocked'); }",
    ),
    'node_modules/leaf': (
      name: 'leaf',
      version: '1.0.0',
      source: "module.exports = 'outer';",
    ),
    'node_modules/middle': (
      name: 'middle',
      version: '1.0.0',
      source: "module.exports = require('leaf');",
    ),
    'node_modules/middle/node_modules/leaf': (
      name: 'leaf',
      version: '2.0.0',
      source: "module.exports = 'inner';",
    ),
  };
  const bins = {'nested-cli': 'index.js'};
  final rows = <String, Digest>{};
  var total = 0;
  for (final package in packages.entries) {
    final item = package.value;
    final content = {
      'package.json': jsonEncode({
        'name': item.name,
        'version': item.version,
        if (item.name == 'nested-cli') 'bin': bins,
        if (package.key == 'node_modules/leaf')
          'exports': {
            '.': {
              'node': {'import': './unused.mjs', 'require': './index.js'},
              'default': './wrong.js',
            },
            './public': './index.js',
            './index.js': null,
          },
      }),
      'index.js': item.source,
    };
    for (final entry in content.entries) {
      final relative = '${package.key}/${entry.key}';
      final data = utf8.encode(entry.value);
      final file = File('${version.path}/install/$relative');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data, flush: true);
      rows[relative] = sha256.convert(data);
      total += data.length;
    }
  }
  final paths = rows.keys.toList()..sort();
  final identity = paths.map((name) => '${rows[name]}  $name\n').join();
  await File('${version.path}/aggregate-cli.json').writeAsString(
    jsonEncode({
      'schemaVersion': 1,
      'packageSpec': 'nested-cli@1.0.0',
      'packageName': 'nested-cli',
      'packageVersion': '1.0.0',
      'packageCliBins': ['nested-cli'],
      'binFiles': bins,
      'isolatedCliSeal': {
        'schemaVersion': 3,
        'packages': packages.map((key, value) => MapEntry(key, value.version)),
        'files': rows.length,
        'bytes': total,
        'sha256': sha256.convert(utf8.encode(identity)).toString(),
        'bins': bins,
      },
    }),
    flush: true,
  );

  final registry = File('${store.path}/packages.json');
  final contents =
      jsonDecode(await registry.readAsString()) as Map<String, dynamic>;
  final ids = contents['packageIds'] as List<dynamic>;
  expect(ids, isNot(contains(id.value)));
  ids.add(id.value);
  final next = File('${registry.path}.nested-fixture');
  await next.writeAsString(jsonEncode(contents), flush: true);
  await next.rename(registry.path);
  return id;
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
