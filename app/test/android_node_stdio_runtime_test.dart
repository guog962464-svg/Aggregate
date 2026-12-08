import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate/platform/android/android_node_stdio_client.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const argv = ['--mode', 'two words', '', '中文 🧪'];
  const pkg = '12345678-c2c22843';
  const reference = NpmCliReference(packageId: NpmPackageId(pkg), bin: 'echo');
  late Directory dir;
  late int opens, closes, largestWrite, terminalOpens;
  late Completer<void> openStarted, resumeOpen;
  late bool pauseOpen;
  late bool isolatedCliAvailable;
  late bool failFirstTerminalClose;
  late List<String> closedTerminals;
  Future<AndroidRuntimePort> open() => AndroidRuntimePort.open(
    dataDirectory: dir,
    credentialStore: _Credentials(),
  );

  setUp(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const probe = MethodChannel('aggregate/node_probe');
    const stdio = MethodChannel('aggregate/node_stdio');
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
    opens = closes = largestWrite = terminalOpens = 0;
    openStarted = Completer<void>();
    resumeOpen = Completer<void>();
    pauseOpen = false;
    isolatedCliAvailable = false;
    failFirstTerminalClose = false;
    closedTerminals = [];
    var starting = 0;
    final workers = <String, Process>{};
    final terminals = <String>{};
    final outputs = <String, StreamIterator<List<int>>>{};
    messenger.setMockMethodCallHandler(stdio, (call) async {
      switch (call.method) {
        case 'available':
          return true;
        case 'isolatedCliAvailable':
          return isolatedCliAvailable;
        case 'open':
          if ((call.arguments as Map)['terminal'] == true) {
            terminalOpens++;
            final session = 'terminal-${terminals.length + 1}';
            terminals.add(session);
            return session;
          }
          if (starting + workers.length >= 2) {
            throw PlatformException(code: 'stdioCapacity');
          }
          starting++;
          if (pauseOpen) {
            openStarted.complete();
            await resumeOpen.future;
          }
          expect(call.arguments, {
            'packageId': pkg,
            'bin': 'echo',
            'arguments': argv,
          });
          final process = await Process.start('node', [
            'test/fixtures/android_stdio_echo.cjs',
            ...(call.arguments['arguments'] as List).cast<String>(),
          ]);
          final session = 's-${++opens}';
          workers[session] = process;
          starting--;
          unawaited(process.stderr.drain<void>());
          outputs[session] = StreamIterator(
            process.stdout.expand((data) sync* {
              for (var i = 0; i < data.length; i += 16384) {
                yield data.sublist(i, (i + 16384).clamp(0, data.length));
              }
            }),
          );
          return session;
        case 'read':
          final iterator = outputs[(call.arguments as Map)['session']]!;
          return await iterator.moveNext()
              ? Uint8List.fromList(iterator.current)
              : null;
        case 'write':
          final worker = workers[(call.arguments as Map)['session']]!;
          final bytes = (call.arguments as Map)['bytes'] as Uint8List;
          expect(bytes.length, lessThanOrEqualTo(16384));
          if (bytes.length > largestWrite) largestWrite = bytes.length;
          worker.stdin.add(bytes);
          await worker.stdin.flush();
          return null;
        case 'close':
          final session = (call.arguments as Map)['session'];
          if (terminals.remove(session)) {
            closedTerminals.add(session as String);
            if (failFirstTerminalClose && closedTerminals.length == 1) {
              throw PlatformException(
                code: 'timeout',
                message: 'Worker exit unconfirmed',
              );
            }
            return null;
          }
          final process = workers[session]!;
          await process.stdin.close();
          expect(await process.exitCode.timeout(const Duration(seconds: 3)), 0);
          workers.remove(session);
          outputs.remove(session);
          closes++;
          return null;
        default:
          throw MissingPluginException();
      }
    });
    addTearDown(() {
      for (final process in workers.values) {
        process.kill();
      }
      messenger.setMockMethodCallHandler(probe, null);
      messenger.setMockMethodCallHandler(stdio, null);
    });
    dir = await Directory.systemTemp.createTemp('aggregate-local-stdio-');
    addTearDown(() => dir.delete(recursive: true));
  });

  test(
    'required isolation refuses ineligible CLI and MCP before starting',
    () async {
      const client = AndroidNodeProbeClient(
        integrationIsolatedCliChannel: MethodChannel('aggregate/node_stdio'),
        requireIsolatedExecution: true,
      );
      // Write an older connection under the default policy, then reopen in strict mode.
      final previous = await open();
      final connection = await previous.addConnection(
        const ConnectionSpec(
          kind: ConnectionKind.cli,
          label: 'Previous CLI',
          npmCli: reference,
        ),
      );
      await previous.dispose();

      final runtime = await AndroidRuntimePort.open(
        dataDirectory: dir,
        credentialStore: _Credentials(),
        nodeProbeClient: client,
      );
      addTearDown(runtime.dispose);
      final restored = (await runtime.listConnections()).single;
      expect(restored.id.value, connection.id.value);
      expect(restored.status, ConnectionStatus.unavailable);
      for (final (adapter, kind) in [
        ('npm-cli', ConnectionKind.cli),
        ('npm-stdio', ConnectionKind.mcpStdio),
      ]) {
        final report = await runtime.testConnectionSetup(
          ConnectionSetupDraft(
            adapterId: adapter,
            spec: ConnectionSpec(
              kind: kind,
              label: 'Required isolation',
              npmCli: reference,
            ),
          ),
        );
        expect(report.canSave, isFalse);
      }
      expect(opens, 0);
      expect(
        () => client.runInstalledCli(
          packageId: reference.packageId,
          bin: reference.bin,
          arguments: [],
        ),
        throwsFormatException,
      );
      await expectLater(
        const AndroidNodeStdioClient(requireIsolation: true)
            .openTerminal(reference),
        throwsUnsupportedError,
      );
    },
  );

  test(
    'ready isolated CLI refuses a terminal before opening a worker',
    () async {
      isolatedCliAvailable = true;
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: dir,
        credentialStore: _Credentials(),
        nodeProbeClient: const AndroidNodeProbeClient(
          integrationIsolatedCliChannel: MethodChannel('aggregate/node_stdio'),
          requireIsolatedExecution: true,
        ),
      );
      addTearDown(runtime.dispose);
      final connection = await runtime.addConnection(
        const ConnectionSpec(
          kind: ConnectionKind.cli,
          label: 'Isolated CLI',
          npmCli: reference,
        ),
      );
      final capability = (await runtime.searchCapabilities(
        const SearchQuery('echo'),
      )).single;
      expect(
        (await runtime.listConnections()).single.status,
        ConnectionStatus.ready,
      );
      expect(runtime.canOpenTerminal(capability.id), isFalse);
      await expectLater(
        runtime.openTerminal(CliCommand(connection.id, const [])),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('单次运行'),
          ),
        ),
      );
      expect(terminalOpens, 0);
    },
  );

  test('terminal backpressure stops new reads until resume or close', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var reads = 0;
    var closes = 0;
    messenger.setMockMethodCallHandler(
      const MethodChannel('aggregate/node_stdio'),
      (call) async {
        switch (call.method) {
          case 'open':
            return 'terminal-backpressure';
          case 'read':
            if (++reads > 8) return null;
            return Uint8List.fromList(utf8.encode('$reads\n'));
          case 'close':
            closes++;
            return null;
          default:
            throw MissingPluginException();
        }
      },
    );
    final worker = await const AndroidNodeStdioClient().openTerminal(reference);
    final firstPause = Completer<void>();
    final secondPause = Completer<void>();
    final done = Completer<void>();
    final received = <String>[];
    late StreamSubscription<String> subscription;
    subscription = worker.output.listen(
      (chunk) {
        received.add(chunk);
        if (received.length == 1 || received.length == 3) {
          subscription.pause();
          (received.length == 1 ? firstPause : secondPause).complete();
        }
      },
      onDone: done.complete,
      onError: done.completeError,
    );
    addTearDown(subscription.cancel);
    await firstPause.future.timeout(const Duration(seconds: 1));
    await Future<void>.delayed(Duration.zero);
    expect(reads, lessThanOrEqualTo(2));

    subscription.resume();
    await secondPause.future.timeout(const Duration(seconds: 1));
    await Future<void>.delayed(Duration.zero);
    expect(reads, lessThanOrEqualTo(4));
    await worker.close().timeout(const Duration(seconds: 1));
    final readsAtClose = reads;
    subscription.resume();
    await done.future.timeout(const Duration(seconds: 1));
    expect(reads, readsAtClose);
    expect(closes, 1);
  });

  for (final removing in [true, false]) {
    test(
      '${removing ? 'removing a connection' : 'disposing the runtime'} '
      'releases both terminals even when the first close is unconfirmed',
      () async {
        final runtime = await open();
        final connection = await runtime.addConnection(
          const ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Terminal CLI',
            npmCli: reference,
          ),
        );
        final command = CliCommand(connection.id, const []);
        await runtime.openTerminal(command);
        await runtime.openTerminal(command);
        failFirstTerminalClose = true;

        if (removing) {
          addTearDown(runtime.dispose);
          await runtime.removeConnection(connection.id);
          expect(await runtime.listConnections(), isEmpty);
          expect(runtime.startupNotices, contains('连接已删除，但有本机终端未确认关闭。'));
        } else {
          final changesClosed = runtime.changes.drain<void>();
          await runtime.dispose();
          await changesClosed.timeout(const Duration(seconds: 1));
        }
        expect(closedTerminals, unorderedEquals(['terminal-1', 'terminal-2']));
      },
    );
  }

  test('managed stdio setup, save, call, restore and remove use the registered bin', () async {
    var runtime = await open();
    final setup = await runtime.setupForTarget(ExecutionTarget.device);
    expect(setup.connectionAdapters.map((x) => x.id), contains('npm-stdio'));
    final input = [...argv];
    final spec = ConnectionSpec(
      kind: ConnectionKind.mcpStdio,
      label: 'Echo',
      arguments: input,
      npmCli: reference,
    );
    for (final invalid in [
      List.filled(33, 'x'),
      ['bad\u0000'],
      ['x' * 2049],
      ['\udc00'],
    ]) {
      final rejected = await setup.testConnectionSetup(
        ConnectionSetupDraft(
          adapterId: 'npm-stdio',
          spec: ConnectionSpec(
            label: 'invalid',
            kind: ConnectionKind.mcpStdio,
            npmCli: spec.npmCli,
            arguments: invalid,
          ),
        ),
      );
      expect(rejected.canSave, isFalse);
    }
    expect(opens, 0);
    final report = await setup.testConnectionSetup(
      ConnectionSetupDraft(adapterId: 'npm-stdio', spec: spec),
    );
    expect(report.canSave, isTrue, reason: report.checks.last.detail);
    expect(closes, 1);
    input.add('untested');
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
  const spec = ConnectionSpec(
    kind: ConnectionKind.mcpStdio,
    label: 'Local',
    arguments: argv,
    npmCli: reference,
  );

  test(
    'two saved local servers route calls independently and restore together',
    () async {
      var runtime = await open();
      try {
        final first = await runtime.addConnection(spec);
        final second = await runtime.addConnection(spec);
        expect(first.id.value, isNot(second.id.value));
        Future<void> verify(ConnectionId id, String message) async {
          final cap = (await runtime.searchCapabilities(
            const SearchQuery('echo'),
          )).singleWhere((cap) => cap.id.connection.value == id.value);
          final run = await runtime.invoke(cap.id, {
            'text': message,
          }, permissionGranted: true);
          final terminal = await runtime
              .watchRun(run.id)
              .firstWhere(
                (e) => e.state == RunState.succeeded || e.failure != null,
              );
          expect(terminal.blocks.single.value, message);
        }

        Future<void> verifyBoth() => Future.wait([
          verify(first.id, 'first server'),
          verify(second.id, 'second server'),
        ]);
        await verifyBoth();
        final third = await runtime.testConnectionSetup(
          const ConnectionSetupDraft(adapterId: 'npm-stdio', spec: spec),
        );
        expect(third.canSave, isFalse);
        expect(third.checks.last.detail, contains('同时运行'));
        expect(await runtime.listConnections(), hasLength(2));
        await runtime.dispose();
        runtime = await open();
        await verifyBoth();
        await runtime.removeConnection(first.id);
        await verify(second.id, 'survives sibling shutdown');
        final replacement = await runtime.addConnection(spec);
        await verify(replacement.id, 'new session');
        await verify(second.id, 'still independent');
      } finally {
        await runtime.dispose();
      }
      expect(closes, opens);
    },
  );

  test('concurrent refreshes share one replacement worker', () async {
    final runtime = await open();
    addTearDown(runtime.dispose);
    final saved = await runtime.addConnection(spec);
    pauseOpen = true;
    final first = runtime.refreshConnection(saved.id);
    await openStarted.future;
    final second = runtime.refreshConnection(saved.id);
    // Let the second request reach the in-progress worker startup.
    await Future<void>.delayed(Duration.zero);
    resumeOpen.complete();
    for (final refreshed in await Future.wait([first, second])) {
      expect(
        refreshed.status,
        ConnectionStatus.ready,
        reason: refreshed.diagnostic,
      );
    }
    expect(opens, 3);
    expect(closes, 2);
  });

  for (final remove in [true, false]) {
    test(
      '${remove ? "removing" : "disposing"} during refresh releases the late worker',
      () async {
        final runtime = await open();
        final saved = await runtime.addConnection(spec);
        pauseOpen = true;
        final refresh = runtime.refreshConnection(saved.id);
        await openStarted.future;
        final closed = remove
            ? runtime.removeConnection(saved.id)
            : runtime.dispose();
        if (remove) {
          // The delete is persisted before the runtime forgets this connection.
          while ((await runtime.listConnections()).isNotEmpty) {
            await Future<void>.delayed(const Duration(milliseconds: 1));
          }
        } else {
          await Future<void>.delayed(Duration.zero);
        }
        final gone = expectLater(refresh, throwsStateError);
        resumeOpen.complete();
        await closed;
        await gone;
        expect(
          closes,
          opens,
          reason: 'no process from the deleted connection survives',
        );
        if (remove) {
          expect(
            await runtime.searchCapabilities(const SearchQuery('echo')),
            isEmpty,
          );
          pauseOpen = false;
          failFirstTerminalClose = false;
          closedTerminals = [];
          expect(
            (await runtime.addConnection(spec)).status,
            ConnectionStatus.ready,
          );
          await runtime.dispose();
        }
      },
    );
  }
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
