import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate/features/invocation/capability_run_page.dart';
import 'package:aggregate/platform/android/android_application_directory.dart';
import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate/widgets/result_panel.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/a4_semver_fixture.dart';
import '../test/support/npm_inventory_matcher.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('A3_PROBE_ENABLED');
  const localNodeLabEnabled = bool.fromEnvironment('A4_LOCAL_NODE_LAB');
  const liveNpmTestEnabled = bool.fromEnvironment('A4_LIVE_NPM_TEST');
  const expectedNodeVersion = String.fromEnvironment(
    'A4_EXPECTED_NODE_VERSION',
    defaultValue: 'v24.22.1',
  );
  const runGeneralProbeTests = enabled && !liveNpmTestEnabled;
  const backgroundTest = bool.fromEnvironment('A3_BACKGROUND_TEST');
  const longBackgroundTest = bool.fromEnvironment('A3_LONG_BACKGROUND_TEST');
  const repeatTest = bool.fromEnvironment('A3_REPEAT_TEST');
  const activeBackgroundTest = bool.fromEnvironment(
    'A3_ACTIVE_BACKGROUND_TEST',
  );
  const channel = MethodChannel('aggregate/node_probe');

  if (liveNpmTestEnabled) {
    if (!enabled || !localNodeLabEnabled) {
      throw StateError(
        'A4_LIVE_NPM_TEST requires A3_PROBE_ENABLED and A4_LOCAL_NODE_LAB',
      );
    }
  }

  testWidgets(
    'Flutter receives isolated Node results across process generations',
    (tester) async {
      final events = <Map<Object?, Object?>>[];
      channel.setMethodCallHandler((call) async {
        if (call.method == 'event') {
          events.add(Map<Object?, Object?>.from(call.arguments as Map));
        }
      });
      addTearDown(() => channel.setMethodCallHandler(null));

      await tester.runAsync(() async {
        Future<Map<Object?, Object?>> run() async {
          final result = await channel.invokeMethod<Map<Object?, Object?>>(
            'run',
          );
          expect(result, isNotNull);
          expect(result!['kind'], 3);
          expect(result['exitCode'], 0);
          expect(jsonDecode(result['detail'] as String), {
            'version': 'v24.22.1',
            'file': 'ok',
            'network': 'network-ok',
          });
          return result;
        }

        final first = await run();
        final second = await run();
        expect(second['requestId'], greaterThan(first['requestId'] as int));
        expect(second['generation'], isNot(first['generation']));
        expect(
          events.where((event) => event['kind'] == 2).length,
          greaterThanOrEqualTo(2),
        );
        final types = events
            .where((event) => event['kind'] == 7)
            .map((event) => jsonDecode(event['detail'] as String)['type']);
        expect(
          types,
          containsAll(['ready', 'console', 'network', 'fileWrite', 'fileRead']),
        );
      });
    },
    skip: !runGeneralProbeTests,
  );

  testWidgets(
    'capability query allows only the fixed entry and rejects stale references',
    (tester) async {
      await tester.runAsync(() async {
        final capabilityEvent = await channel
            .invokeMethod<Map<Object?, Object?>>('capabilities');
        expect(capabilityEvent?['kind'], 10);
        final advertised = jsonDecode(
          capabilityEvent?['detail'] as String,
        ) as Map<String, dynamic>;
        expect(<String>[
          'io.github.guog962464.aggregate',
          'io.github.guog962464.aggregate.integration',
        ], contains(advertised.remove('applicationId')));
        expect(advertised, {
          'packaged': true,
          'protocol': 1,
          'entrypoints': ['a3-fixed', 'a4-node-version', 'a4-user-package'],
          'headerVersion': 'v24.22.1',
          'npm': false,
          'cli': false,
          'profiles': false,
          'probeActions': [
            'nodeVersion',
            'npmVersion',
            'json5CliVersion',
            'npmInstallFixture',
            'npmInstallPackage',
            'runInstalledCli',
          ],
        });

        Future<void> rejected(
          Map<String, Object?> arguments,
          String code,
        ) async {
          await expectLater(
            channel.invokeMethod<Map<Object?, Object?>>('run', arguments),
            throwsA(
              isA<PlatformException>().having(
                (error) => error.code,
                'code',
                code,
              ),
            ),
          );
        }

        await rejected({'entrypoint': 'arbitrary-cli'}, 'invalidEntrypoint');
        await rejected({'profileRef': 'old-profile'}, 'invalidReference');
        await rejected({'draftId': 'old-draft'}, 'invalidReference');
        final previous = await channel.invokeMethod<Map<Object?, Object?>>(
          'run',
        );
        await rejected({
          'expectedGeneration': previous?['generation'] as String,
        }, 'staleGeneration');
        expect(
          (await channel.invokeMethod<Map<Object?, Object?>>('run'))?['kind'],
          3,
        );
      });
    },
    skip: !runGeneralProbeTests,
  );

  testWidgets('Flutter can run only the fixed local Node npm and CLI checks', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final capabilities = await channel.invokeMethod<Map<Object?, Object?>>(
        'capabilities',
      );
      final advertised = jsonDecode(capabilities?['detail'] as String);
      expect(advertised['probeActions'], [
        'nodeVersion',
        'npmVersion',
        'json5CliVersion',
        'npmInstallFixture',
        'npmInstallPackage',
        'runInstalledCli',
      ]);

      Future<Map<Object?, Object?>> run(String action) async {
        final result = await channel.invokeMethod<Map<Object?, Object?>>(
          'runAllowlistedAction',
          {'action': action},
        );
        expect(result?['kind'], 3);
        expect(result?['exitCode'], 0);
        return Map<Object?, Object?>.from(
          jsonDecode(result?['detail'] as String) as Map,
        );
      }

      final node = await run('nodeVersion');
      expect(node['node'], advertised['headerVersion']);

      final npm = await run('npmVersion');
      expect(npm['npmVersion'], '12.2.2');

      final json5 = await run('json5CliVersion');
      expect(json5['version'], '2.2.3');
      expect(json5['stdout'], '2.2.3\n');

      final install = await run('npmInstallFixture');
      expect(install['action'], 'script-allowed-offline');
      expect(install['npmExitCode'], 0);
      expect(install['scriptAllowedMarker'], isTrue);
      final installMarker = install['scriptAllowedMarkerData'] as Map;
      expect(installMarker['installed'], isTrue);
      expect(installMarker['nodeVersion'], node['node']);
      expect(installMarker['childStatus'], 0);
      expect(installMarker['childSignal'], isNull);

      final repeatedInstall = await run('npmInstallFixture');
      expect(repeatedInstall['npmExitCode'], 0);
      expect(repeatedInstall['scriptAllowedMarker'], isTrue);
      final repeatedMarker = repeatedInstall['scriptAllowedMarkerData'] as Map;
      expect(repeatedMarker['nodeVersion'], node['node']);
      expect(repeatedMarker['childStatus'], 0);
      expect(repeatedMarker['childSignal'], isNull);

      await expectLater(
        channel.invokeMethod<Map<Object?, Object?>>('runAllowlistedAction', {
          'action': 'arbitrary-command',
        }),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'invalidArgument',
          ),
        ),
      );
    });
  }, skip: !runGeneralProbeTests);

  testWidgets(
    'Android can install and invoke one trusted exact-version npm package',
    (tester) async {
      late RunEvent invalidResult;
      late AndroidRuntimePort uiRuntime;
      late Future<AndroidRuntimePort> Function() reopenUiRuntime;
      var uiDisposed = false;
      late Capability uiResource;
      late Capability uiPrompt;
      late ConnectionId uiConnection;
      late NpmPackageId uiPackage;
      await tester.runAsync(() async {
        final capabilities = await channel.invokeMethod<Map<Object?, Object?>>(
          'capabilities',
        );
        expect(capabilities?['kind'], 10);
        final advertised = jsonDecode(
          capabilities?['detail'] as String,
        ) as Map<String, dynamic>;
        expect(
          advertised['applicationId'],
          'io.github.guog962464.aggregate.integration',
        );
        final runtimeVersion = await channel
            .invokeMethod<Map<Object?, Object?>>('runAllowlistedAction', {
              'action': 'nodeVersion',
            });
        expect(
          runtimeVersion?['kind'],
          3,
          reason: runtimeVersion?['detail'] as String?,
        );
        final runtimeVersionDetail = jsonDecode(
          runtimeVersion?['detail'] as String,
        ) as Map<String, dynamic>;
        expect(runtimeVersionDetail['node'], expectedNodeVersion);
        expect(runtimeVersionDetail['node'], advertised['headerVersion']);
        // ignore: avoid_print
        print('A4_NODE_VERSION=${runtimeVersionDetail['node']}');

        final support = await androidApplicationSupportDirectory();
        final abandonedInstall = Directory(
          '${support.path}/a4-user-packages/.staging/1000-abad1dea',
        );
        await abandonedInstall.create(recursive: true);
        await File('${abandonedInstall.path}/partial-download')
            .writeAsString('interrupted download fixture');

        final versions = '${support.path}/a4-user-packages/versions';
        const interruptedId = '1000-abad1deb';
        final interruptedVersion = Directory('$versions/$interruptedId');
        final unmarkedVersion = Directory('$versions/1000-abad1dec');
        await interruptedVersion.create(recursive: true);
        await unmarkedVersion.create();
        const invalidMarkerId = '1000-abad1ded';
        final invalidMarkerVersion = Directory('$versions/$invalidMarkerId');
        await invalidMarkerVersion.create();
        final invalidMarker = File(
          '${abandonedInstall.parent.path}/promotion-$invalidMarkerId.json',
        );
        await invalidMarker.writeAsString('null');
        final promotionMarker = File(
          '${abandonedInstall.parent.path}/promotion-$interruptedId.json',
        );
        await promotionMarker.writeAsString(
          jsonEncode({'schemaVersion': 1, 'packageId': interruptedId}),
        );

        final directory = await Directory.systemTemp.createTemp('a4-runtime-');
        addTearDown(() => directory.delete(recursive: true));
        Future<AndroidRuntimePort> openRuntime() => AndroidRuntimePort.open(
          dataDirectory: directory,
          credentialStore: const _NoTestCredentials(),
        );

        reopenUiRuntime = openRuntime;
        final runtime = await openRuntime();
        late final NpmPackageOperationId installId;
        late final InstalledNpmPackage installed;
        late final ConnectionId connectionId;
        try {
          installId = await runtime.installNpmPackage(
            const NpmPackageSpec(name: 'semver', version: '7.8.6'),
          );
          final installedEvent =
              (await runtime.watchNpmPackageOperation(installId).toList()).last;
          expect(
            installedEvent.state,
            NpmPackageOperationState.succeeded,
            reason: installedEvent.failure?.message,
          );
          installed = installedEvent.installedPackage!;
          expect(installed.spec.name, 'semver');
          expect(installed.spec.version, '7.8.6');
          expect(installed.bins, contains('semver'));

          expect(await abandonedInstall.exists(), isFalse);
          expect(await interruptedVersion.exists(), isFalse);
          expect(await promotionMarker.exists(), isFalse);
          expect(await unmarkedVersion.exists(), isTrue);
          expect(await invalidMarkerVersion.exists(), isTrue);
          expect(await invalidMarker.readAsString(), 'null');
          await verifyA4SemverFixture(support, installed.id);
          final inventory = await runtime.listInstalledNpmPackages();
          final registered = inventory.singleWhere(
            (item) => item.id.value == installed.id.value,
          );
          expect(registered, matchesInstalledReceipt(installed));

          final connection = await runtime.addConnection(
            ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'A4 semver fixture',
              npmCli: NpmCliReference(packageId: installed.id, bin: 'semver'),
            ),
          );
          connectionId = connection.id;
        } finally {
          await runtime.dispose();
        }

        final validCli = await channel.invokeMethod<Map<Object?, Object?>>(
          'runAllowlistedAction',
          {
            'action': 'runInstalledCli',
            'packageId': installed.id.value,
            'bin': 'semver',
            'arguments': ['7.8.6'],
          },
        );
        expect(validCli?['kind'], 3, reason: validCli?['detail'] as String?);
        expect(
          validCli?['exitCode'],
          0,
          reason: validCli?['detail'] as String?,
        );
        final validCliDetail =
            jsonDecode(validCli?['detail'] as String) as Map<String, dynamic>;
        expect(validCliDetail['packageSpec'], 'semver@7.8.6');
        expect(validCliDetail['packageVersion'], '7.8.6');
        expect(validCliDetail['bin'], 'semver');
        expect(validCliDetail['stdout'], '7.8.6\n');

        final invalidCli = await channel.invokeMethod<Map<Object?, Object?>>(
          'runAllowlistedAction',
          {
            'action': 'runInstalledCli',
            'packageId': installed.id.value,
            'bin': 'semver',
            'arguments': ['not-a-semver'],
          },
        );
        expect(
          invalidCli?['kind'],
          3,
          reason: invalidCli?['detail'] as String?,
        );
        expect(
          invalidCli?['exitCode'],
          1,
          reason: invalidCli?['detail'] as String?,
        );
        expect(invalidCli?['processExitRecovered'], isTrue);
        final invalidCliDetail =
            jsonDecode(invalidCli?['detail'] as String) as Map<String, dynamic>;
        expect(invalidCliDetail['packageSpec'], 'semver@7.8.6');
        expect(invalidCliDetail['bin'], 'semver');
        expect(invalidCliDetail['exitCode'], 1);

        final reopened = await openRuntime();
        uiRuntime = reopened;
        addTearDown(() async {
          if (!uiDisposed) {
            uiDisposed = true;
            await reopened.dispose();
          }
        });
        late final NpmPackageOperationId removeId;
        try {
          final installHistory = await reopened
              .watchNpmPackageOperation(installId)
              .toList();
          expect(
            installHistory.last.installedPackage?.id.value,
            installed.id.value,
          );
          final restored = (await reopened.listConnections()).single;
          expect(restored.id.value, connectionId.value);
          expect(
            restored.status,
            ConnectionStatus.ready,
            reason: restored.diagnostic,
          );
          final capability = (await reopened.searchCapabilities(
            const SearchQuery('semver'),
          )).single;
          final run = await reopened.invoke(capability.id, const {
            'argv': ['7.8.6'],
          }, permissionGranted: true);
          final terminal = await reopened
              .watchRun(run.id)
              .firstWhere(
                (event) => {
                  RunState.succeeded,
                  RunState.failed,
                  RunState.cancelled,
                  RunState.timedOut,
                  RunState.outcomeUnknown,
                }.contains(event.state),
              )
              .timeout(const Duration(seconds: 90));
          expect(
            terminal.state,
            RunState.succeeded,
            reason: terminal.failure?.message,
          );
          expect(terminal.blocks.first.value, '7.8.6\n');
          final metadata = terminal.blocks.last.value as Map;
          expect(metadata['exitCode'], 0);
          expect(metadata['durationMs'], isA<int>());
          expect(metadata['durationMs'], greaterThanOrEqualTo(0));

          final invalidRun = await reopened.invoke(capability.id, const {
            'argv': ['not-a-semver'],
          }, permissionGranted: true);
          final invalidTerminal = await reopened
              .watchRun(invalidRun.id)
              .firstWhere(
                (event) => {
                  RunState.succeeded,
                  RunState.failed,
                  RunState.cancelled,
                  RunState.timedOut,
                  RunState.outcomeUnknown,
                }.contains(event.state),
              )
              .timeout(const Duration(seconds: 90));
          expect(invalidTerminal.state, RunState.failed);
          invalidResult = invalidTerminal;
          final invalidMetadata = invalidTerminal.blocks.last.value as Map;
          expect(invalidMetadata['exitCode'], 1);
          expect(invalidMetadata['durationMs'], isA<int>());
          expect(invalidMetadata['durationMs'], greaterThanOrEqualTo(0));

          final references = await reopened.listNpmPackageConnections(
            installed.id,
          );
          expect(references.map((item) => item.connectionId.value), [
            connectionId.value,
          ]);
          await expectLater(
            reopened.removeNpmPackage(installed.id),
            throwsStateError,
          );
          await reopened.removeConnection(connectionId);

          removeId = await reopened.removeNpmPackage(installed.id);
          final removal =
              (await reopened.watchNpmPackageOperation(removeId).toList()).last;
          expect(
            removal.state,
            NpmPackageOperationState.succeeded,
            reason: removal.failure?.message,
          );
          final remaining = await reopened.listInstalledNpmPackages();
          expect(
            remaining.map((item) => item.id.value),
            isNot(contains(installed.id.value)),
          );

          final mcpInstall = await reopened.installNpmPackage(
            const NpmPackageSpec(
              name: '@modelcontextprotocol/server-everything',
              version: '2.4.1',
            ),
          );
          final mcpReceipt =
              (await reopened.watchNpmPackageOperation(mcpInstall).toList())
                  .last;
          expect(
            mcpReceipt.state,
            NpmPackageOperationState.succeeded,
            reason: mcpReceipt.failure?.message,
          );
          final mcpPackage = mcpReceipt.installedPackage!;
          expect(mcpPackage.bins, contains('mcp-server-everything'));
          final mcpSpec = ConnectionSpec(
            kind: ConnectionKind.mcpStdio,
            label: 'Official MCP Everything',
            npmCli: NpmCliReference(
              packageId: mcpPackage.id,
              bin: 'mcp-server-everything',
            ),
            arguments: const ['stdio'],
          );
          final mcpSetup = await reopened.setupForTarget(
            ExecutionTarget.device,
          );
          final mcpReport = await mcpSetup.testConnectionSetup(
            ConnectionSetupDraft(adapterId: 'npm-stdio', spec: mcpSpec),
          );
          expect(
            mcpReport.canSave,
            isTrue,
            reason: mcpReport.checks.last.detail,
          );
          final mcpConnection = await mcpSetup.saveConnectionSetup(
            mcpReport.draftId,
          );
          final echo =
              (await reopened.searchCapabilities(const SearchQuery('echo')))
                  .singleWhere(
                    (item) =>
                        item.id.connection.value == mcpConnection.id.value &&
                        item.id.name == 'echo',
                  );
          final mcpRun = await reopened.invoke(echo.id, const {
            'message': 'Aggregate Android',
          }, permissionGranted: true);
          final mcpResult = await reopened
              .watchRun(mcpRun.id)
              .firstWhere(
                (event) =>
                    event.state == RunState.succeeded || event.failure != null,
              )
              .timeout(const Duration(seconds: 90));
          expect(
            mcpResult.state,
            RunState.succeeded,
            reason: mcpResult.failure?.message,
          );
          expect(
            mcpResult.blocks.map((block) => block.value),
            contains('Echo: Aggregate Android'),
          );
          final capabilities = await reopened.searchCapabilities(
            const SearchQuery(''),
          );
          final resource = capabilities.singleWhere(
            (item) =>
                item.id.connection.value == mcpConnection.id.value &&
                item.id.kind == CapabilityKind.mcpResource &&
                item.id.name == 'demo://resource/collection/summer-specials',
          );
          final contents = await reopened.readResource(
            ResourceRef(resource.id, Uri.parse(resource.id.name)),
          );
          expect(contents, hasLength(5));
          expect(
            jsonEncode(contents.map((item) => item.value).toList()),
            contains('Summer Hat'),
          );
          final prompt = capabilities.singleWhere(
            (item) =>
                item.id.connection.value == mcpConnection.id.value &&
                item.id.kind == CapabilityKind.mcpPrompt &&
                item.id.name == 'simple-prompt',
          );
          final messages = await reopened.getPrompt(
            PromptRef(prompt.id),
            const {},
          );
          expect(
            jsonEncode(messages.map((item) => item.value).toList()),
            contains('This is a simple prompt without arguments.'),
          );
          uiResource = resource;
          uiPrompt = prompt;
          uiConnection = mcpConnection.id;
          uiPackage = mcpPackage.id;
        } catch (_) {
          uiDisposed = true;
          await reopened.dispose();
          rethrow;
        }

        final finalRuntime = await openRuntime();
        try {
          final removalHistory = await finalRuntime
              .watchNpmPackageOperation(removeId)
              .toList();
          expect(removalHistory.map((event) => event.state), [
            NpmPackageOperationState.running,
            NpmPackageOperationState.succeeded,
          ]);
        } finally {
          await finalRuntime.dispose();
        }
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ResultPanel(
                state: invalidResult.state,
                blocks: invalidResult.blocks,
                failure: invalidResult.failure,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('运行失败'), findsOneWidget);
      expect(find.textContaining('退出码 1 · 耗时 '), findsOneWidget);
      await tester.ensureVisible(find.text('查看错误详情'));
      await tester.tap(find.text('查看错误详情'));
      await tester.pumpAndSettle();
      expect(find.text('CLI 以退出码 1 结束。'), findsOneWidget);
      Future<void> showAndRun(
        Capability capability,
        String action,
        String expected,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: CapabilityRunPage(runtime: uiRuntime, capability: capability),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(action).last);
        await tester.pump();
        for (
          var i = 0;
          i < 40 && find.textContaining(expected).evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('运行成功'), findsOneWidget);
        expect(find.textContaining(expected), findsWidgets);
      }

      await showAndRun(uiResource, '读取', 'Summer Hat');
      await showAndRun(
        uiPrompt,
        '预览提示',
        'This is a simple prompt without arguments.',
      );
      await tester.runAsync(() async {
        uiDisposed = true;
        await uiRuntime.dispose();
        final restoredRuntime = await reopenUiRuntime();
        try {
          final connection = (await restoredRuntime.listConnections())
              .singleWhere((item) => item.id.value == uiConnection.value);
          expect(
            connection.status,
            ConnectionStatus.ready,
            reason: connection.diagnostic,
          );
          final restoredEcho =
              (await restoredRuntime.searchCapabilities(
                const SearchQuery('echo'),
              )).singleWhere(
                (item) =>
                    item.id.connection.value == uiConnection.value &&
                    item.id.name == 'echo',
              );
          final run = await restoredRuntime.invoke(restoredEcho.id, const {
            'message': 'after runtime restart',
          }, permissionGranted: true);
          final result = await restoredRuntime
              .watchRun(run.id)
              .firstWhere(
                (event) =>
                    event.state == RunState.succeeded || event.failure != null,
              )
              .timeout(const Duration(seconds: 90));
          expect(
            result.state,
            RunState.succeeded,
            reason: result.failure?.message,
          );
          expect(
            result.blocks.map((item) => item.value),
            contains('Echo: after runtime restart'),
          );
          await restoredRuntime.removeConnection(uiConnection);
          final removal = await restoredRuntime.removeNpmPackage(uiPackage);
          expect(
            (await restoredRuntime.watchNpmPackageOperation(removal).toList())
                .last
                .state,
            NpmPackageOperationState.succeeded,
          );
        } finally {
          await restoredRuntime.dispose();
        }
      });
      // ignore: avoid_print
      print('A4_LIVE_NPM_TEST_COMPLETED');
    },
    skip: !enabled || !localNodeLabEnabled || !liveNpmTestEnabled,
  );

  testWidgets('Node exception is reported as an event and a failure', (
    tester,
  ) async {
    final types = <String>[];
    channel.setMethodCallHandler((call) async {
      if (call.method != 'event') return;
      final event = Map<Object?, Object?>.from(call.arguments as Map);
      if (event['kind'] == 7) {
        types.add(jsonDecode(event['detail'] as String)['type'] as String);
      }
    });
    addTearDown(() => channel.setMethodCallHandler(null));
    await tester.runAsync(() async {
      await expectLater(
        channel.invokeMethod<Map<Object?, Object?>>('run', {'fail': true}),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'nodeFailure',
          ),
        ),
      );
      expect(types, containsAll(['ready', 'exception']));
    });
  }, skip: !runGeneralProbeTests);

  testWidgets('cancel emits an event and reports unknown outcome', (
    tester,
  ) async {
    final ready = Completer<void>();
    final types = <String>[];
    channel.setMethodCallHandler((call) async {
      if (call.method != 'event') return;
      final event = Map<Object?, Object?>.from(call.arguments as Map);
      if (event['kind'] != 7) return;
      final type = jsonDecode(event['detail'] as String)['type'] as String;
      types.add(type);
      if (type == 'ready' && !ready.isCompleted) ready.complete();
    });
    addTearDown(() => channel.setMethodCallHandler(null));
    await tester.runAsync(() async {
      final pending = channel.invokeMethod<Map<Object?, Object?>>('run', {
        'delayMs': 5000,
      });
      await ready.future.timeout(const Duration(seconds: 5));
      await channel.invokeMethod<void>('cancel');
      await expectLater(
        pending,
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'outcomeUnknown',
          ),
        ),
      );
      expect(types, contains('cancelRequested'));
      expect(
        (await channel.invokeMethod<Map<Object?, Object?>>('run'))?['kind'],
        3,
      );
    });
  }, skip: !runGeneralProbeTests);

  testWidgets(
    'Node crash reports unknown outcome and next request uses a new generation',
    (tester) async {
      final started = Completer<String>();
      channel.setMethodCallHandler((call) async {
        if (call.method != 'event') return;
        final event = Map<Object?, Object?>.from(call.arguments as Map);
        if (event['kind'] == 2 && !started.isCompleted) {
          started.complete(event['generation'] as String);
        }
      });
      addTearDown(() => channel.setMethodCallHandler(null));

      await tester.runAsync(() async {
        final pending = channel.invokeMethod<Map<Object?, Object?>>('run', {
          'delayMs': 5000,
        });
        final firstGeneration = await started.future.timeout(
          const Duration(seconds: 5),
        );
        await channel.invokeMethod<void>('crash');
        await expectLater(
          pending,
          throwsA(
            isA<PlatformException>().having(
              (error) => error.code,
              'code',
              'outcomeUnknown',
            ),
          ),
        );
        final recovered = await channel.invokeMethod<Map<Object?, Object?>>(
          'run',
        );
        expect(recovered?['kind'], 3);
        expect(recovered?['generation'], isNot(firstGeneration));
      });
    },
    skip: !runGeneralProbeTests,
  );

  testWidgets('default Android APK keeps the Node probe unavailable', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final capabilities = await channel.invokeMethod<Map<Object?, Object?>>(
        'capabilities',
      );
      expect(capabilities?['packaged'], isFalse);
      await expectLater(
        channel.invokeMethod<Map<Object?, Object?>>('run'),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'unavailable',
          ),
        ),
      );
    });
  }, skip: enabled || liveNpmTestEnabled);

  testWidgets('Node request survives a temporary app background', (
    tester,
  ) async {
    final ready = Completer<void>();
    channel.setMethodCallHandler((call) async {
      if (call.method != 'event') return;
      final event = Map<Object?, Object?>.from(call.arguments as Map);
      if (event['kind'] != 7) return;
      if (jsonDecode(event['detail'] as String)['type'] == 'ready' &&
          !ready.isCompleted) {
        ready.complete();
      }
    });
    addTearDown(() => channel.setMethodCallHandler(null));
    await tester.runAsync(() async {
      final pending = channel.invokeMethod<Map<Object?, Object?>>('run', {
        'delayMs': 5000,
      });
      await ready.future.timeout(const Duration(seconds: 5));
      // The host test runner sends HOME and then returns this Activity.
      // ignore: avoid_print
      print('A3_BACKGROUND_READY');
      final result = await pending.timeout(const Duration(seconds: 12));
      expect(result?['kind'], 3);
    });
  }, skip: !runGeneralProbeTests || !backgroundTest);

  testWidgets('idle background returns to a fresh Node generation', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final first = await channel.invokeMethod<Map<Object?, Object?>>('run');
      expect(first?['kind'], 3);
      // The host runner sends HOME, waits one minute, and resumes this Activity.
      // ignore: avoid_print
      print('A3_LONG_BACKGROUND_READY');
      await Future<void>.delayed(const Duration(seconds: 70));
      final second = await channel.invokeMethod<Map<Object?, Object?>>('run');
      expect(second?['kind'], 3);
      expect(second?['generation'], isNot(first?['generation']));
    });
  }, skip: !runGeneralProbeTests || !longBackgroundTest);

  testWidgets('repeated calls use fresh Node generations', (tester) async {
    await tester.runAsync(() async {
      final generations = <String>{};
      for (var index = 0; index < 20; index++) {
        final result = await channel.invokeMethod<Map<Object?, Object?>>('run');
        expect(result?['kind'], 3);
        expect(generations.add(result?['generation'] as String), isTrue);
      }
    });
  }, skip: !runGeneralProbeTests || !repeatTest);

  testWidgets('active Node request survives a minute in the background', (
    tester,
  ) async {
    final ready = Completer<void>();
    channel.setMethodCallHandler((call) async {
      if (call.method != 'event') return;
      final event = Map<Object?, Object?>.from(call.arguments as Map);
      if (event['kind'] == 7 &&
          jsonDecode(event['detail'] as String)['type'] == 'ready' &&
          !ready.isCompleted) {
        ready.complete();
      }
    });
    addTearDown(() => channel.setMethodCallHandler(null));
    await tester.runAsync(() async {
      final pending = channel.invokeMethod<Map<Object?, Object?>>('run', {
        'delayMs': 70000,
      });
      await ready.future.timeout(const Duration(seconds: 10));
      // The host sends HOME, waits 60 seconds, then resumes the Activity.
      // ignore: avoid_print
      print('A3_ACTIVE_BACKGROUND_READY');
      final result = await pending.timeout(const Duration(seconds: 100));
      expect(result?['kind'], 3);
      expect(jsonDecode(result?['detail'] as String)['version'], 'v24.22.1');
    });
  }, skip: !runGeneralProbeTests || !activeBackgroundTest);
}

final class _NoTestCredentials implements AndroidCredentialStore {
  const _NoTestCredentials();

  @override
  Future<void> removeOrphans(Set<String> activeIds) async {}

  @override
  Future<String?> read(String connectionId) async => null;

  @override
  Future<void> delete(String connectionId) async {}

  @override
  Future<void> write(String connectionId, String token) async =>
      throw UnsupportedError('The local npm fixture does not use credentials');
}
