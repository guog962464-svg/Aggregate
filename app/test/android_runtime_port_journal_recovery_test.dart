import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate/features/catalog/workspace_page.dart';
import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _nodeProbeChannel = MethodChannel('aggregate/node_probe');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cleanup requires confirmation and retains a failed attempt', (
    tester,
  ) async {
    final runtime = _CleanupRuntime();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspacePage(
            runtime: runtime,
            onOpen: (_) {},
            onAddConnection: (_) {},
            favoriteKeys: const [],
            onFavoriteChanged: (_, _) {},
            autofocusSearch: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> open() async {
      await tester.ensureVisible(find.text('重试清理'));
      await tester.tap(find.text('重试清理'));
      await tester.pumpAndSettle();
    }

    await open();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(runtime.calls, 0);
    await open();
    await tester.tap(find.byKey(const Key('npm-cleanup-confirm')));
    await tester.pumpAndSettle();
    expect(runtime.calls, 1);
    expect(find.text('清理结果未确认。记录仍保留，请稍后核对并重试。'), findsOneWidget);
    runtime.reject = false;
    await open();
    await tester.tap(find.byKey(const Key('npm-cleanup-confirm')));
    await tester.pumpAndSettle();
    expect(runtime.calls, 2);
    expect(find.text('重试清理'), findsNothing);
    expect(find.text('遗留文件已清理。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cleanup cancellation waits for the actual result', (
    tester,
  ) async {
    final runtime = _CleanupRuntime()..waiting = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspacePage(
            runtime: runtime,
            onOpen: (_) {},
            onAddConnection: (_) {},
            favoriteKeys: const [],
            onFavoriteChanged: (_, _) {},
            autofocusSearch: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('重试清理'));
    await tester.tap(find.text('重试清理'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('npm-cleanup-confirm')));
    await tester.pump();
    expect(find.byKey(const Key('npm-cleanup-cancel')), findsOneWidget);
    await tester.tap(find.byKey(const Key('npm-cleanup-cancel')));
    await tester.pump();
    expect(runtime.cancelCalls, 1);
    expect(runtime.pending, isTrue);
    runtime.waiting!.complete();
    await tester.pumpAndSettle();
    expect(find.text('清理结果未确认。记录仍保留，请稍后核对并重试。'), findsOneWidget);
    expect(runtime.pending, isTrue);
  });

  test(
    'disposing waits for cleanup persistence before another runtime opens',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'npm-cleanup-dispose-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final started = Completer<void>();
      final finish = Completer<void>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': <Object>[],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          final args = call.arguments as Map;
          if (args['action'] == 'npmCleanupRemovedPackage') {
            started.complete();
            await finish.future;
            return {
              'kind': 3,
              'exitCode': 0,
              'detail': jsonEncode({
                'cleaned': true,
                'packageId': '1234567890123-abcdef12',
              }),
            };
          }
          return {
            'kind': 3,
            'exitCode': 0,
            'detail': jsonEncode({
              'removed': true,
              'packageId': '1234567890123-abcdef12',
              'cleanupPending': true,
            }),
          };
        }
        throw MissingPluginException();
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      final id = await runtime.removeNpmPackage(
        const NpmPackageId('1234567890123-abcdef12'),
      );
      await runtime.watchNpmPackageOperation(id).last;
      final cleanup = runtime.retryNpmCleanup(id);
      await started.future;
      var disposed = false;
      final disposal = runtime.dispose().then((_) => disposed = true);
      await Future<void>.delayed(Duration.zero);
      expect(disposed, isFalse);
      await expectLater(runtime.retryNpmCleanup(id), throwsStateError);
      finish.complete();
      await cleanup;
      await disposal;
      final reopened = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(reopened.dispose);
      expect(await reopened.listPendingNpmCleanups(), isEmpty);
    },
  );

  test(
    'cleanup serializes retries and retains the receipt if persistence fails',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'npm-cleanup-failure-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final blockedJournal = Directory(
        '${directory.path}/npm-package-operations.json.tmp',
      );
      final cleanupStarted = Completer<void>();
      final continueCleanup = Completer<void>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var calls = 0;
      final cancelOwners = <Object?>[];
      final cleanupOwners = <Object?>[];
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': <Object>[],
          };
        }
        if (call.method == 'cancel') {
          cancelOwners.add((call.arguments as Map)['operationId']);
          return null;
        }
        if (call.method == 'runAllowlistedAction') {
          final args = call.arguments as Map;
          if (args['action'] == 'npmCleanupRemovedPackage') {
            calls++;
            cleanupOwners.add(args['operationId']);
            if (calls == 1) {
              cleanupStarted.complete();
              await continueCleanup.future;
            }
            return {
              'kind': 3,
              'exitCode': 0,
              'detail': jsonEncode({
                'cleaned': true,
                'packageId': '1234567890123-abcdef12',
              }),
            };
          }
          return {
            'kind': 3,
            'exitCode': 0,
            'detail': jsonEncode({
              'removed': true,
              'packageId': '1234567890123-abcdef12',
              'cleanupPending': true,
            }),
          };
        }
        throw MissingPluginException();
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(runtime.dispose);
      final id = await runtime.removeNpmPackage(
        const NpmPackageId('1234567890123-abcdef12'),
      );
      await runtime.watchNpmPackageOperation(id).last;
      await blockedJournal.create();
      final first = runtime.retryNpmCleanup(id);
      await cleanupStarted.future;
      await expectLater(runtime.retryNpmCleanup(id), throwsStateError);
      await expectLater(
        runtime.cancelNpmCleanup(const NpmPackageOperationId('other')),
        throwsStateError,
      );
      await runtime.cancelNpmCleanup(id);
      expect(cancelOwners, [cleanupOwners.single]);
      expect(cleanupOwners.single, isNot(id.value));
      expect(
        (await runtime.listPendingNpmCleanups()).single.operationId.value,
        id.value,
      );
      continueCleanup.complete();
      await expectLater(first, throwsA(isA<FileSystemException>()));
      expect(
        (await runtime.watchNpmPackageOperation(id).last).cleanupPending,
        isTrue,
      );
      expect(await runtime.listPendingNpmCleanups(), hasLength(1));
      await blockedJournal.delete();
      await runtime.retryNpmCleanup(id);
      expect(calls, 2);
      expect(cleanupOwners[1], isNot(cleanupOwners[0]));
      expect(await runtime.listPendingNpmCleanups(), isEmpty);
    },
  );

  test('pending cleanup records cannot be pruned to make room for another operation', () async {
    final directory = await Directory.systemTemp.createTemp(
      'npm-pending-full-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final journal = File('${directory.path}/npm-package-operations.json');
    final histories = <List<Object?>>[];
    for (var i = 0; i < 32; i++) {
      final id = NpmPackageOperationId('remove-$i');
      final start = NpmPackageOperationEvent(
        id: id,
        kind: NpmPackageOperationKind.remove,
        sequence: 0,
        state: NpmPackageOperationState.running,
        occurredAt: DateTime.utc(2026),
      );
      final terminal = NpmPackageOperationEvent(
        id: id,
        kind: NpmPackageOperationKind.remove,
        sequence: 1,
        state: NpmPackageOperationState.succeeded,
        occurredAt: DateTime.utc(2026),
        cleanupPending: true,
      );
      histories.add([
        {
          ...start.toJson(),
          'target': NpmPackageId(
            '1234567890${i.toString().padLeft(3, '0')}-abcdef12',
          ).toJson(),
        },
        terminal.toJson(),
      ]);
    }
    await journal.writeAsString(
      jsonEncode({'schemaVersion': 1, 'operations': histories}),
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var actions = 0;
    messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
      if (call.method == 'capabilities') {
        return {
          'packaged': true,
          'probeActions': [
            'npmInstallPackage',
            'npmRemovePackage',
            'runInstalledCli',
          ],
          'installedPackages': <Object>[],
        };
      }
      actions++;
      throw MissingPluginException();
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
    );
    final runtime = await AndroidRuntimePort.open(
      dataDirectory: directory,
      credentialStore: _MemoryCredentialStore(),
    );
    addTearDown(runtime.dispose);
    expect(await runtime.listPendingNpmCleanups(), hasLength(32));
    await expectLater(
      runtime.installNpmPackage(
        const NpmPackageSpec(name: 'semver', version: '7.8.6'),
      ),
      throwsStateError,
    );
    expect(actions, 0);
    expect(await runtime.listPendingNpmCleanups(), hasLength(32));
  });

  test(
    'legacy cleanup warnings without IDs do not overflow the journal',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'npm-legacy-full-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final journal = File('${directory.path}/npm-package-operations.json');
      final histories = <List<Object?>>[];
      for (var i = 0; i < 32; i++) {
        final id = NpmPackageOperationId('legacy-$i');
        histories.add([
          NpmPackageOperationEvent(
            id: id,
            kind: NpmPackageOperationKind.remove,
            sequence: 0,
            state: NpmPackageOperationState.running,
            occurredAt: DateTime.utc(2026),
          ).toJson(),
          NpmPackageOperationEvent(
            id: id,
            kind: NpmPackageOperationKind.remove,
            sequence: 1,
            state: NpmPackageOperationState.succeeded,
            occurredAt: DateTime.utc(2026),
            cleanupPending: true,
          ).toJson(),
        ]);
      }
      await journal.writeAsString(
        jsonEncode({'schemaVersion': 1, 'operations': histories}),
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': <Object>[],
          };
        }
        return {
          'kind': 3,
          'exitCode': 0,
          'detail': jsonEncode({
            'removed': true,
            'packageId': '1234567890123-abcdef12',
            'cleanupPending': false,
          }),
        };
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      final id = await runtime.removeNpmPackage(
        const NpmPackageId('1234567890123-abcdef12'),
      );
      expect(
        (await runtime.watchNpmPackageOperation(id).last).state,
        NpmPackageOperationState.succeeded,
      );
      await runtime.dispose();
      final data = jsonDecode(await journal.readAsString()) as Map;
      expect(data['operations'], hasLength(32));
      final reopened = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(reopened.dispose);
      expect(
        (await reopened.watchNpmPackageOperation(id).last).state,
        NpmPackageOperationState.succeeded,
      );
    },
  );

  test(
    'cleanup survives restart and only a matching receipt clears it',
    () async {
      final directory = await Directory.systemTemp.createTemp('npm-cleanup-');
      addTearDown(() => directory.delete(recursive: true));
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var cleanupCalls = 0;
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': <Object>[],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          final args = call.arguments as Map;
          if (args['action'] == 'npmCleanupRemovedPackage') {
            cleanupCalls++;
            expect(args['packageId'], 'test-pkg');
            return {
              'kind': 3,
              'exitCode': 0,
              'detail': jsonEncode({
                'cleaned': true,
                'packageId': cleanupCalls == 1 ? 'different-pkg' : 'test-pkg',
              }),
            };
          }
          return {
            'kind': 3,
            'exitCode': 0,
            'detail': jsonEncode({
              'removed': true,
              'packageId': 'test-pkg',
              'cleanupPending': true,
            }),
          };
        }
        throw MissingPluginException();
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      final id = await runtime.removeNpmPackage(const NpmPackageId('test-pkg'));
      final last = await runtime.watchNpmPackageOperation(id).last;
      expect(last.state, NpmPackageOperationState.succeeded);
      expect(last.toJson()['cleanupPending'], true);
      await runtime.dispose();
      final reopened = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(reopened.dispose);
      expect(reopened.startupNotices, contains(contains('test-pkg')));
      expect(reopened.startupNotices, contains(contains('文件清理未完成')));
      final cleanup = reopened as LocalNpmCleanupPort;
      final pending = await cleanup.listPendingNpmCleanups();
      expect(pending.single.operationId.value, id.value);
      expect(pending.single.packageId.value, 'test-pkg');
      await expectLater(
        cleanup.retryNpmCleanup(const NpmPackageOperationId('other')),
        throwsStateError,
      );
      expect(cleanupCalls, 0);
      final journal = File('${directory.path}/npm-package-operations.json');
      final pendingJournal = await journal.readAsString();
      await expectLater(cleanup.retryNpmCleanup(id), throwsStateError);
      expect(cleanupCalls, 1);
      expect(await cleanup.listPendingNpmCleanups(), hasLength(1));
      expect(await journal.readAsString(), pendingJournal);

      await cleanup.retryNpmCleanup(id);
      expect(cleanupCalls, 2);
      expect(await cleanup.listPendingNpmCleanups(), isEmpty);
      expect(reopened.startupNotices, isNot(contains(contains('文件清理未完成'))));

      expect(
        (await reopened.watchNpmPackageOperation(id).last).cleanupPending,
        false,
      );
    },
  );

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
      expect(
        reopened.startupNotices,
        contains(contains('移除安装 ID semver-package')),
      );
      expect(recoveredHistory.last.failure?.message, contains(packageId.value));
      expect(probeCalls.where((method) => method == 'runAllowlistedAction'), [
        'runAllowlistedAction',
      ]);
    },
  );
  test('invalid optional target does not hide another interrupted operation or expose paths', () async {
    final directory = await Directory.systemTemp.createTemp('npm-target-hint-');
    addTearDown(() => directory.delete(recursive: true));
    final journal = File('${directory.path}/npm-package-operations.json');
    Map<String, Object?> start(
      String id,
      NpmPackageOperationKind kind,
      Object target,
    ) => {
      ...NpmPackageOperationEvent(
        id: NpmPackageOperationId(id),
        kind: kind,
        sequence: 0,
        state: NpmPackageOperationState.running,
        occurredAt: DateTime.utc(2026),
      ).toJson(),
      'target': target,
    };
    await journal.writeAsString(
      jsonEncode({
        'schemaVersion': 1,
        'operations': [
          [
            start('broken', NpmPackageOperationKind.remove, {
              'value': '/data/private/secret',
            }),
          ],
          [
            start(
              'valid',
              NpmPackageOperationKind.install,
              const NpmPackageSpec(
                name: '@scope/tool',
                version: '1.2.3',
              ).toJson(),
            ),
          ],
        ],
      }),
    );
    final runtime = await AndroidRuntimePort.open(
      dataDirectory: directory,
      credentialStore: _MemoryCredentialStore(),
    );
    addTearDown(runtime.dispose);
    for (final id in ['broken', 'valid']) {
      final result = await runtime
          .watchNpmPackageOperation(NpmPackageOperationId(id))
          .last;
      expect(result.state, NpmPackageOperationState.outcomeUnknown);
    }
    expect(runtime.startupNotices, contains(contains('npm 移除')));
    expect(runtime.startupNotices, contains(contains('安装 @scope/tool@1.2.3')));
    expect(runtime.startupNotices.join(), isNot(contains('/data/private')));
    expect(await journal.readAsString(), isNot(contains('/data/private')));
  });
}

final class _CleanupRuntime implements RuntimePort, LocalNpmCleanupPort {
  bool reject = true;
  int calls = 0;
  bool pending = true;
  Completer<void>? waiting;
  int cancelCalls = 0;
  @override
  RuntimeFeatures get features => RuntimeFeatures.httpOnly;
  @override
  bool get isPreview => false;
  @override
  List<String> get startupNotices => const [];
  @override
  Future<List<Connection>> listConnections() async => [];
  @override
  Future<List<Capability>> searchCapabilities(SearchQuery query) async => [];
  @override
  Future<List<RunSummary>> listRecentRuns() async => [];
  @override
  Future<List<NpmPendingCleanup>> listPendingNpmCleanups() async => pending
      ? [
          const NpmPendingCleanup(
            operationId: NpmPackageOperationId('remove-1'),
            packageId: NpmPackageId('1234567890123-abcdef12'),
          ),
        ]
      : [];
  @override
  Future<void> retryNpmCleanup(NpmPackageOperationId id) async {
    expect(id.value, 'remove-1');
    calls++;
    if (waiting != null) await waiting!.future;
    if (reject) throw StateError('fixture');
    pending = false;
  }

  @override
  Future<void> cancelNpmCleanup(NpmPackageOperationId id) async {
    expect(id.value, 'remove-1');
    cancelCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
