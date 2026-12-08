import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate/features/invocation/capability_run_page.dart';
import 'package:aggregate/platform/android/android_application_directory.dart';
import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate/platform/android/android_node_stdio_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:terminal_view/terminal_view.dart';

import 'support/a4_stdio_fixture.dart';
import 'support/a4_pty_probe.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'isolated Android stdio worker serves a saved bin through Binder',
    (tester) async {
      await tester.runAsync(() async {
        const probe = MethodChannel('aggregate/node_probe');
        final envelope = await probe.invokeMapMethod<String, dynamic>(
          'capabilities',
        );
        expect(envelope?['kind'], 10);
        final info =
            jsonDecode(envelope!['detail'] as String) as Map<String, dynamic>;
        expect(info['applicationId'], a4StdioAppId);
        expect(info['headerVersion'], 'v26.14.0');
        await verifyAndroidPty();
        final files = await androidApplicationSupportDirectory();
        await stageA4StdioFixture(files, info['applicationId'] as String);
        const terminalChannel = MethodChannel('aggregate/node_stdio');
        final ptySession = await terminalChannel.invokeMethod<String>('open', {
          'packageId': a4StdioPackageId,
          'bin': a4TerminalBin,
          'terminal': true,
        });
        expect(ptySession, isNotNull);
        Future<String> readTerminalLine() async {
          final output = <int>[];
          while (!output.contains(10)) {
            final chunk = await terminalChannel
                .invokeMethod<Uint8List>('read', {'session': ptySession})
                .timeout(const Duration(seconds: 15));
            if (chunk == null) {
              throw StateError('Terminal closed before output');
            }
            output.addAll(chunk);
          }
          return utf8.decode(output);
        }

        try {
          expect(await readTerminalLine(), contains('TTY:true,true,true'));
          await terminalChannel.invokeMethod<void>('write', {
            'session': ptySession,
            'bytes': Uint8List.fromList(utf8.encode('x')),
          });
          expect(await readTerminalLine(), contains('INPUT:x'));
        } finally {
          await terminalChannel.invokeMethod<void>('close', {
            'session': ptySession,
          });
        }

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
        Future<({String instance, int pid})> verifyTool(
          AndroidRuntimePort runtime,
          ConnectionId id, {
          int calls = 1,
        }) async {
          final tool = (await runtime.searchCapabilities(
            const SearchQuery('echo'),
          )).singleWhere((cap) => cap.id.connection.value == id.value);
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
          expect(body['calls'], calls);
          expect(body['instance'], isNotEmpty);
          return (
            instance: body['instance'] as String,
            pid: body['pid'] as int,
          );
        }

        // Seed only the isolated test directory with a completed removal
        // receipt and a separate unregistered orphan. The registered stdio
        // package must remain usable after the explicit cleanup.
        const orphanId = NpmPackageId('1700000000001-ec401234');
        const removalId = NpmPackageOperationId('fixture-removal');
        final orphan = Directory(
          '${files.path}/a4-user-packages/versions/${orphanId.value}',
        );
        await orphan.create();
        await File('${orphan.path}/orphan-marker').writeAsString('fixture');
        final start = NpmPackageOperationEvent(
          id: removalId,
          kind: NpmPackageOperationKind.remove,
          sequence: 0,
          state: NpmPackageOperationState.running,
          occurredAt: DateTime.utc(2026),
        );
        final terminal = NpmPackageOperationEvent(
          id: removalId,
          kind: NpmPackageOperationKind.remove,
          sequence: 1,
          state: NpmPackageOperationState.succeeded,
          occurredAt: DateTime.utc(2026),
          cleanupPending: true,
        );
        await File('${dir.path}/npm-package-operations.json').writeAsString(
          jsonEncode({
            'schemaVersion': 1,
            'operations': [
              [
                {...start.toJson(), 'target': orphanId.toJson()},
                terminal.toJson(),
              ],
            ],
          }),
        );
        final first = await open();
        expect(
          (await first.listPendingNpmCleanups()).single.packageId.value,
          orphanId.value,
        );
        await first.retryNpmCleanup(removalId);
        expect(await orphan.exists(), isFalse);
        expect(await first.listPendingNpmCleanups(), isEmpty);
        expect(
          (await first.listInstalledNpmPackages()).single.id.value,
          a4StdioPackageId,
        );
        final cli = await first.addConnection(
          const ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Terminal fixture',
            npmCli: NpmCliReference(
              packageId: NpmPackageId(a4StdioPackageId),
              bin: a4TerminalBin,
            ),
          ),
        );
        final cliAction = (await first.searchCapabilities(
          const SearchQuery('', kind: CapabilityKind.cliAction),
        )).singleWhere((item) => item.id.connection.value == cli.id.value);
        expect(cliAction.id.kind, CapabilityKind.cliAction);
        expect(first.canOpenTerminal(cliAction.id), isTrue);
        final session = await first.openTerminal(CliCommand(cli.id, const []));
        final terminalOutput = StreamIterator(first.watchTerminal(session));
        expect(
          await terminalOutput.moveNext().timeout(const Duration(seconds: 15)),
          isTrue,
        );
        expect(terminalOutput.current, contains('TTY:true,true,true'));
        await expectLater(
          first.resizeTerminal(session, 0, 27),
          throwsFormatException,
        );
        await first.resizeTerminal(session, 93, 27);
        await first.writeTerminal(session, 'x');
        expect(
          await terminalOutput.moveNext().timeout(const Duration(seconds: 15)),
          isTrue,
        );
        expect(terminalOutput.current, contains('INPUT:x SIZE:93x27'));
        await first
            .interruptTerminal(session)
            .timeout(const Duration(seconds: 5));
        expect(
          await terminalOutput.moveNext().timeout(const Duration(seconds: 15)),
          isTrue,
        );
        expect(terminalOutput.current, contains('RECEIVED:SIGINT'));
        await first.closeTerminal(session);
        await terminalOutput.cancel();
        await _verifyTerminalPage(tester, first, cliAction);
        final isolatedMcp = await first.addConnection(spec);
        try {
          final before = await verifyTool(first, isolatedMcp.id);
          await _verifyForegroundSignals(first, cli.id, fromKeyboard: true);
          expect(await verifyTool(first, isolatedMcp.id, calls: 2), before);
          await _verifyForegroundSignals(first, cli.id, fromKeyboard: false);
          expect(await verifyTool(first, isolatedMcp.id, calls: 3), before);
        } finally {
          await first.removeConnection(isolatedMcp.id);
        }
        final removedSession = await first.openTerminal(
          CliCommand(cli.id, const []),
        );
        final removedOutput = StreamIterator(
          first.watchTerminal(removedSession),
        );
        expect(
          await removedOutput.moveNext().timeout(const Duration(seconds: 15)),
          isTrue,
        );
        await first.removeConnection(cli.id);
        await expectLater(
          first.writeTerminal(removedSession, 'x'),
          throwsA(isA<ArgumentError>()),
        );
        await removedOutput.cancel();

        late ConnectionId id;
        late ConnectionId otherId;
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
          final other = await first.addConnection(spec);
          expect(
            other.status,
            ConnectionStatus.ready,
            reason: other.diagnostic,
          );
          otherId = other.id;
          final pair = await Future.wait([
            verifyTool(first, id),
            verifyTool(first, otherId),
          ]);
          expect(pair.first.pid, isNot(pair.last.pid));
          expect(pair.first.instance, isNot(pair.last.instance));
          firstInstance = pair.first.instance;
          await expectLater(
            const AndroidNodeStdioClient().connect('busy', ref),
            throwsA(
              isA<PlatformException>().having(
                (e) => e.code,
                'code',
                'stdioCapacity',
              ),
            ),
          );
          expect(
            (await verifyTool(first, id, calls: 2)).instance,
            firstInstance,
          );
          final tool = (await first.searchCapabilities(
            const SearchQuery('echo'),
          )).singleWhere((cap) => cap.id.connection.value == id.value);
          final interrupted = await first.invoke(tool.id, const {
            'text': '__fixture_exit_before_response__',
          }, permissionGranted: true);
          final lost = await first
              .watchRun(interrupted.id)
              .firstWhere((event) => event.state == RunState.outcomeUnknown)
              .timeout(const Duration(seconds: 15));
          expect(lost.failure?.code, RuntimeErrorCode.outcomeUnknown);
          final deadline = DateTime.now().add(const Duration(seconds: 10));
          while ((await first.listConnections())
                      .singleWhere(
                        (connection) => connection.id.value == id.value,
                      )
                      .status ==
                  ConnectionStatus.ready &&
              DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          expect(
            (await first.listConnections())
                .singleWhere((connection) => connection.id.value == id.value)
                .status,
            ConnectionStatus.unavailable,
          );
          expect(await verifyTool(first, otherId, calls: 2), pair.last);
          final recovered = await first.refreshConnection(id);
          expect(
            recovered.status,
            ConnectionStatus.ready,
            reason: recovered.diagnostic,
          );
          final replacement = await verifyTool(first, id);
          expect(replacement.pid, isNot(pair.first.pid));
          firstInstance = replacement.instance;
        } finally {
          await first.dispose();
        }
        final restored = await open();
        try {
          expect(
            (await restored.listConnections()).map((c) => c.id.value),
            unorderedEquals([id.value, otherId.value]),
          );
          final restoredInstance = (await verifyTool(restored, id)).instance;
          final other = await verifyTool(restored, otherId);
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
          expect(
            (await verifyTool(restored, id)).instance,
            isNot(restoredInstance),
          );
          await restored.removeConnection(id);
          expect(await verifyTool(restored, otherId, calls: 2), other);
          await _verifyCliCancellation(restored, files, other.pid);
          expect(await verifyTool(restored, otherId, calls: 3), other);
          await restored.removeConnection(otherId);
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

Future<void> _verifyForegroundSignals(
  AndroidRuntimePort runtime,
  ConnectionId connection, {
  required bool fromKeyboard,
}) async {
  final session = await runtime.openTerminal(
    CliCommand(connection, const ['--cooked']),
  );
  final output = StreamIterator(runtime.watchTerminal(session));
  final buffer = StringBuffer();
  Future<void> expectOutput(List<String> markers) async {
    while (true) {
      final text = buffer.toString();
      final missing = markers
          .where((marker) => !text.contains(marker))
          .toList();
      if (missing.isEmpty) return;
      if (!await output.moveNext()) fail('Terminal closed before $missing');
      buffer.write(output.current);
    }
  }

  try {
    await expectOutput(['COOKED:READY', 'CHILD:READY'])
        .timeout(const Duration(seconds: 15));
    await runtime.resizeTerminal(session, 91, 23);
    await expectOutput(['WINDOW:91x23']).timeout(const Duration(seconds: 5));
    if (fromKeyboard) {
      await runtime.writeTerminal(session, '\x03');
    } else {
      await runtime.interruptTerminal(session);
    }
    await expectOutput(['RECEIVED:SIGINT', 'CHILD:SIGINT', 'CHILD:EXIT:0'])
        .timeout(const Duration(seconds: 5));
  } finally {
    await runtime.closeTerminal(session);
    await output.cancel();
  }
}

Future<void> _verifyTerminalPage(
  WidgetTester tester,
  AndroidRuntimePort runtime,
  Capability capability,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: CapabilityRunPage(runtime: runtime, capability: capability),
    ),
  );
  await tester.pumpAndSettle();
  final launch = find.byIcon(Icons.terminal);
  await tester.ensureVisible(launch);
  await tester.tap(launch);
  await tester.pumpAndSettle();
  await tester.tap(find.text('确认执行').last);

  final surface = find.byType(TerminalView);
  Terminal terminal() => tester.widget<TerminalView>(surface).terminal;
  Future<bool> outputContains(String text) async {
    await tester.pump();
    return surface.evaluate().length == 1 &&
        terminal().buffer.getText().contains(text);
  }

  await _waitFor(
    () => outputContains('TTY:true,true,true'),
    'Opening the terminal page did not start the CLI',
  );
  await tester.tap(surface);
  await tester.pumpAndSettle();
  await const MethodChannel('aggregate/node_stdio')
      .invokeMethod<void>('testImeComposition');
  await _waitFor(
    () => outputContains('INPUT:你好 SIZE:'),
    'Committed Android IME text did not reach the CLI',
  );
  expect(terminal().buffer.getText(), isNot(contains('INPUT:nihao')));
  await tester.tap(find.byTooltip('中断程序'));
  await _waitFor(
    () => outputContains('RECEIVED:SIGINT'),
    'The interrupt control did not reach the CLI',
  );
  await _waitFor(() async {
    await tester.pump();
    final failure = find.textContaining(RegExp(r'终端.*失败|终端连接中断'));
    if (failure.evaluate().isNotEmpty) {
      fail(
        'Terminal reported an error after SIGINT: '
        '${tester.widget<Text>(failure.first).data}',
      );
    }
    return find.text('终端会话已结束，输出仍可查看。').evaluate().isNotEmpty;
  }, 'The terminal did not report a normal session end');
  await tester.pageBack();
  await tester.pumpAndSettle();
  expect(surface, findsNothing);
  expect(launch, findsOneWidget);
  await tester.pumpWidget(const SizedBox.shrink());
}

Future<void> _verifyCliCancellation(
  AndroidRuntimePort runtime,
  Directory files,
  int stdioPid,
) async {
  final cli = await runtime.addConnection(
    const ConnectionSpec(
      kind: ConnectionKind.cli,
      label: 'cancellation fixture',
      npmCli: NpmCliReference(
        packageId: NpmPackageId(a4StdioPackageId),
        bin: a4WaitBin,
      ),
    ),
  );
  final cap = (await runtime.searchCapabilities(const SearchQuery(a4WaitBin)))
      .singleWhere((item) => item.id.connection.value == cli.id.value);
  Future<RunHandle> invoke(String arg) => runtime.invoke(cap.id, {
    'argv': [arg],
  }, permissionGranted: true);
  Future<RunEvent> terminal(RunId id) => runtime
      .watchRun(id)
      .firstWhere(
        (event) => event.failure != null || event.state == RunState.succeeded,
      )
      .timeout(const Duration(seconds: 10));
  final invalid = await invoke(String.fromCharCode(0xd800));
  final invalidEvents = await runtime
      .watchRun(invalid.id)
      .takeWhile((event) => event.failure == null)
      .toList()
      .timeout(const Duration(seconds: 10));
  final rejected = await terminal(invalid.id);
  expect(rejected.failure?.code, RuntimeErrorCode.invalidArguments);
  expect(
    invalidEvents.map((event) => event.state),
    isNot(contains(RunState.running)),
  );

  const unicode = ['中文', '😀', '𝄞'];
  final echo = await runtime.invoke(cap.id, {
    'argv': ['argv', ...unicode],
  }, permissionGranted: true);
  final echoed = await terminal(echo.id);
  expect(echoed.state, RunState.succeeded, reason: echoed.failure?.message);
  expect(jsonDecode(echoed.blocks.first.value! as String), unicode);

  final marker = File('${files.path}/$a4WorkerPidFile');
  expect(await marker.exists(), isFalse);
  final waiting = await invoke('wait');
  await _waitFor(marker.exists, 'JS bin did not publish its PID');
  final workerPid = int.parse(await marker.readAsString());
  expect(workerPid, greaterThan(0));
  expect({pid, stdioPid}, isNot(contains(workerPid)));
  final process = Directory('/proc/$workerPid');
  expect(await process.exists(), isTrue);
  final active = (await runtime.listRecentRuns()).singleWhere(
    (r) => r.id.value == waiting.id.value,
  );
  expect(active.latest.state, RunState.running);
  // Even an identical ID string from the package-operation API must not
  // cancel a live CLI run. Only the CLI owner can terminate this worker.
  await expectLater(
    const AndroidNodeProbeClient().cancelPackageOperation(
      NpmPackageOperationId(waiting.id.value),
    ),
    throwsA(
      isA<PlatformException>().having((e) => e.code, 'code', 'unavailable'),
    ),
  );
  await runtime.cancel(waiting.id);
  final result = await terminal(waiting.id);
  expect(result.state, RunState.outcomeUnknown);
  expect(result.failure?.code, RuntimeErrorCode.outcomeUnknown);
  await _waitFor(
    () async => !await process.exists(),
    'cancelled worker is still present',
  );
  final subsequent = await terminal((await invoke('pid')).id);
  expect(
    subsequent.state,
    RunState.succeeded,
    reason: subsequent.failure?.message,
  );
  final nextPid = int.parse((subsequent.blocks.first.value as String).trim());
  expect(nextPid, greaterThan(0));
  expect(nextPid, isNot(workerPid));
  await runtime.removeConnection(cli.id);
}

Future<void> _waitFor(Future<bool> Function() ready, String message) async {
  final elapsed = Stopwatch()..start();
  while (!await ready()) {
    if (elapsed.elapsed > const Duration(seconds: 10)) fail(message);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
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
