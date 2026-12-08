import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_credential_store.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate/platform/android/android_runtime_store.dart';
import 'package:aggregate/platform/android/android_host_manager.dart';
import 'package:aggregate/platform/android/android_host_pairing_client.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _nodeProbeChannel = MethodChannel('aggregate/node_probe');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Android runtime exposes managed npm install, list, and remove',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var installed = false;
      var removeCalls = 0;
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': installed
                ? [
                    {
                      'schemaVersion': 1,
                      'id': {'value': '1796356075794-c2c22843'},
                      'spec': {
                        'schemaVersion': 1,
                        'name': 'semver',
                        'version': '7.8.6',
                      },
                      'bins': ['semver'],
                    },
                  ]
                : <Object?>[],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          final arguments = call.arguments! as Map<Object?, Object?>;
          if (arguments['action'] == 'npmInstallPackage') {
            installed = true;
            return {
              'kind': 3,
              'exitCode': 0,
              'detail': jsonEncode({
                'promoted': true,
                'packageId': '1796356075794-c2c22843',
                'packageSpec': 'semver@7.8.6',
                'packageName': 'semver',
                'packageVersion': '7.8.6',
                'packageCliBins': ['semver'],
              }),
            };
          }
          if (arguments['action'] == 'npmRemovePackage') {
            removeCalls++;
            installed = false;
            return {
              'kind': 3,
              'exitCode': 0,
              'detail': jsonEncode({
                'removed': true,
                'packageId': arguments['packageId'],
                'packageSpec': 'semver@7.8.6',
              }),
            };
          }
        }
        throw MissingPluginException('Unexpected probe call: ${call.method}');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );

      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-local-npm-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
        nodeProbeClient: const AndroidNodeProbeClient(
          channel: _nodeProbeChannel,
        ),
      );
      addTearDown(runtime.dispose);

      expect(await runtime.isLocalNpmPackageManagementAvailable(), isTrue);
      expect(await runtime.listInstalledNpmPackages(), isEmpty);

      await expectLater(
        runtime.addConnection(
          const ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Missing bin',
            npmCli: NpmCliReference(
              packageId: NpmPackageId('absent'),
              bin: 'semver',
            ),
          ),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'npm setup guidance',
            '所选 npm CLI 已不存在，请重新选择',
          ),
        ),
      );

      final blockedJournal = Directory(
        '${directory.path}/npm-package-operations.json.tmp',
      );
      await blockedJournal.create();
      await expectLater(
        runtime.installNpmPackage(
          const NpmPackageSpec(name: 'semver', version: '7.8.6'),
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(installed, isFalse);
      await blockedJournal.delete();

      final installId = await runtime.installNpmPackage(
        const NpmPackageSpec(name: 'semver', version: '7.8.6'),
      );
      final installEvents = await runtime
          .watchNpmPackageOperation(installId)
          .toList();
      expect(installEvents.map((event) => event.state), [
        NpmPackageOperationState.running,
        NpmPackageOperationState.succeeded,
      ]);
      expect(installEvents.last.installedPackage?.spec.name, 'semver');
      final packages = await runtime.listInstalledNpmPackages();
      expect(packages, hasLength(1));
      expect(packages.single.id.value, '1796356075794-c2c22843');

      final connection = await runtime.addConnection(
        const ConnectionSpec(
          kind: ConnectionKind.cli,
          label: 'Semver CLI',
          npmCli: NpmCliReference(
            packageId: NpmPackageId('1796356075794-c2c22843'),
            bin: 'semver',
          ),
        ),
      );
      final references = await runtime.listNpmPackageConnections(
        packages.single.id,
      );
      expect(references, hasLength(1));
      expect(references.single.connectionId.value, connection.id.value);
      expect(references.single.label, 'Semver CLI');
      await expectLater(
        runtime.removeNpmPackage(packages.single.id),
        throwsA(isA<StateError>()),
      );
      expect(removeCalls, 0);

      await runtime.removeConnection(connection.id);
      expect(
        await runtime.listNpmPackageConnections(packages.single.id),
        isEmpty,
      );

      final removeId = await runtime.removeNpmPackage(packages.single.id);
      final removeEvents = await runtime
          .watchNpmPackageOperation(removeId)
          .toList();
      expect(removeEvents.map((event) => event.state), [
        NpmPackageOperationState.running,
        NpmPackageOperationState.succeeded,
      ]);
      expect(removeCalls, 1);
      expect(await runtime.listInstalledNpmPackages(), isEmpty);
      final reopened = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(reopened.dispose);
      for (final history in [installEvents, removeEvents]) {
        final replay = await reopened
            .watchNpmPackageOperation(history.first.id)
            .toList();
        expect(
          replay.map((event) => event.toJson()),
          history.map((event) => event.toJson()),
        );
      }
      expect(removeCalls, 1);
    },
  );

  test(
    'Android npm start journal write failure preserves terminal history',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-npm-journal-write-',
      );
      addTearDown(() => directory.delete(recursive: true));

      final priorHistories = <List<Map<String, Object?>>>[];
      for (var index = 0; index < 32; index++) {
        final id = NpmPackageOperationId('previous-operation-$index');
        priorHistories.add([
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
          ).toJson(),
        ]);
      }
      await File('${directory.path}/npm-package-operations.json').writeAsString(
        jsonEncode({'schemaVersion': 1, 'operations': priorHistories}),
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
            'installedPackages': <Object?>[],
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
      addTearDown(runtime.dispose);

      await Directory('${directory.path}/npm-package-operations.json.tmp')
          .create();
      await expectLater(
        runtime.installNpmPackage(
          const NpmPackageSpec(name: 'semver', version: '7.8.6'),
        ),
        throwsA(isA<FileSystemException>()),
      );

      final priorId = const NpmPackageOperationId('previous-operation-0');
      final priorHistory = await runtime
          .watchNpmPackageOperation(priorId)
          .toList();
      expect(priorHistory.map((event) => event.state), [
        NpmPackageOperationState.running,
        NpmPackageOperationState.succeeded,
      ]);
      expect(probeCalls, ['capabilities']);
    },
  );

  test(
    'Android npm terminal journal failure is visible and recovers as unknown',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-npm-terminal-write-',
      );
      addTearDown(() => directory.delete(recursive: true));

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final probeCalls = <String>[];
      final blockedJournal = Directory(
        '${directory.path}/npm-package-operations.json.tmp',
      );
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
            'installedPackages': <Object?>[],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          await blockedJournal.create();
          return {
            'kind': 3,
            'exitCode': 0,
            'detail': jsonEncode({
              'promoted': true,
              'packageId': 'semver-package',
              'packageSpec': 'semver@7.8.6',
              'packageName': 'semver',
              'packageVersion': '7.8.6',
              'packageCliBins': ['semver'],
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

      final change = runtime.changes.first;
      final operationId = await runtime.installNpmPackage(
        const NpmPackageSpec(name: 'semver', version: '7.8.6'),
      );
      final currentHistory = await runtime
          .watchNpmPackageOperation(operationId)
          .toList();
      await change;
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
      if (await blockedJournal.exists()) {
        await blockedJournal.delete(recursive: true);
      }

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
      expect(reopened.startupNotices, contains(contains('安装 semver@7.8.6')));
      expect(recoveredHistory.last.failure?.message, contains('semver@7.8.6'));
      expect(probeCalls.where((method) => method == 'runAllowlistedAction'), [
        'runAllowlistedAction',
      ]);
    },
  );

  test('remove journal errors do not silently replay a deletion', () async {
    final directory = await Directory.systemTemp.createTemp(
      'aggregate-remove-journal-',
    );
    addTearDown(() => directory.delete(recursive: true));
    const packageId = NpmPackageId('installed-package');
    final blocked = Directory(
      '${directory.path}/npm-package-operations.json.tmp',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var removals = 0;
    messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
      if (call.method == 'capabilities') {
        return {
          'packaged': true,
          'probeActions': [
            'npmInstallPackage',
            'npmRemovePackage',
            'runInstalledCli',
          ],
          'installedPackages': [],
        };
      }
      final args = call.arguments as Map;
      expect(call.method, 'runAllowlistedAction');
      expect(args['action'], 'npmRemovePackage');
      expect(args['packageId'], packageId.value);
      removals++;
      // The native side has acknowledged deletion, but terminal persistence fails.
      await blocked.create();
      return {
        'kind': 3,
        'exitCode': 0,
        'detail': jsonEncode({'removed': true, 'packageId': packageId.value}),
      };
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
    );
    Future<AndroidRuntimePort> open() => AndroidRuntimePort.open(
      dataDirectory: directory,
      credentialStore: _MemoryCredentialStore(),
    );
    final first = await open();
    late final NpmPackageOperationId op;
    try {
      await blocked.create();
      await expectLater(
        first.removeNpmPackage(packageId),
        throwsA(isA<FileSystemException>()),
      );
      expect(removals, 0);
      await blocked.delete();
      op = await first.removeNpmPackage(packageId);
      final events = await first.watchNpmPackageOperation(op).toList();
      expect(events.last.state, NpmPackageOperationState.succeeded);
      expect(first.startupNotices, contains(contains('重启后')));
      expect(removals, 1);
    } finally {
      await first.dispose();
    }
    await blocked.delete();
    final reopened = await open();
    addTearDown(reopened.dispose);
    final events = await reopened.watchNpmPackageOperation(op).toList();
    expect(
      events.map((e) => e.kind),
      everyElement(NpmPackageOperationKind.remove),
    );
    expect(events.map((e) => e.state), [
      NpmPackageOperationState.running,
      NpmPackageOperationState.outcomeUnknown,
    ]);
    expect(events.last.failure?.code, RuntimeErrorCode.outcomeUnknown);
    expect(removals, 1);
  });

  test(
    'Android npm restart reports interrupted operations without replay',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-npm-recovery-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final journal = File('${directory.path}/npm-package-operations.json');
      final running = NpmPackageOperationEvent(
        id: const NpmPackageOperationId('interrupted-remove'),
        kind: NpmPackageOperationKind.remove,
        sequence: 0,
        state: NpmPackageOperationState.running,
        occurredAt: DateTime.utc(2026),
      );
      await journal.writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'operations': [
            [running.toJson()],
          ],
        }),
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final probeCalls = <String>[];
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        probeCalls.add(call.method);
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
      final history = await runtime
          .watchNpmPackageOperation(running.id)
          .toList();
      expect(history.map((event) => event.state), [
        NpmPackageOperationState.running,
        NpmPackageOperationState.outcomeUnknown,
      ]);
      expect(history.last.failure?.code, RuntimeErrorCode.outcomeUnknown);
      expect(runtime.startupNotices, contains(contains('结果未知')));
      expect(probeCalls, isEmpty);
      final persisted = jsonDecode(await journal.readAsString()) as Map;
      expect(persisted['operations'], [
        [for (final event in history) event.toJson()],
      ]);
    },
  );

  test(
    'Android npm removal blocks a connection draft tested before removal',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var installed = true;
      final removeStarted = Completer<void>();
      final removeResponse = Completer<Object?>();
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': installed
                ? [
                    {
                      'schemaVersion': 1,
                      'id': {'value': 'semver-package'},
                      'spec': {
                        'schemaVersion': 1,
                        'name': 'semver',
                        'version': '7.8.6',
                      },
                      'bins': ['semver'],
                    },
                  ]
                : <Object?>[],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          final arguments = (call.arguments! as Map).cast<Object?, Object?>();
          if (arguments['action'] == 'npmRemovePackage') {
            removeStarted.complete();
            return removeResponse.future;
          }
        }
        throw MissingPluginException('Unexpected probe call: ${call.method}');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );

      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-npm-removal-race-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
        nodeProbeClient: const AndroidNodeProbeClient(
          channel: _nodeProbeChannel,
        ),
      );
      addTearDown(runtime.dispose);
      final setup = await runtime.setupForTarget(ExecutionTarget.device);
      final npm = setup as LocalNpmPackagePort;
      const packageId = NpmPackageId('semver-package');
      final report = await setup.testConnectionSetup(
        const ConnectionSetupDraft(
          adapterId: 'npm-cli',
          spec: ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Semver CLI',
            npmCli: NpmCliReference(packageId: packageId, bin: 'semver'),
          ),
        ),
      );
      expect(report.canSave, isTrue);

      final operationId = await npm.removeNpmPackage(packageId);
      await removeStarted.future;
      await expectLater(
        setup.saveConnectionSetup(report.draftId),
        throwsA(isA<StateError>()),
      );

      installed = false;
      removeResponse.complete({
        'kind': 3,
        'exitCode': 0,
        'detail': jsonEncode({'removed': true, 'packageId': packageId.value}),
      });
      final terminal = await npm
          .watchNpmPackageOperation(operationId)
          .firstWhere(
            (event) => event.state == NpmPackageOperationState.succeeded,
          );
      expect(terminal.state, NpmPackageOperationState.succeeded);
      await expectLater(
        setup.saveConnectionSetup(report.draftId),
        throwsA(isA<StateError>()),
      );
    },
  );

  test(
    'npm CLI setup reports local inventory failures without exposing details',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? code;
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (code != null) {
          throw PlatformException(code: code, message: '/private/app/example');
        }
        return {
          'packaged': true,
          'probeActions': [
            'npmInstallPackage',
            'npmRemovePackage',
            'runInstalledCli',
          ],
        };
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-npm-setup-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(runtime.dispose);
      expect(await runtime.isLocalNpmPackageManagementAvailable(), isTrue);
      for (final item in {
        'busy': '本机 npm 运行时正在处理其他请求，请稍后重试。',
        'unavailable': '未能验证本机 npm CLI，请刷新已安装包列表后重试。',
      }.entries) {
        code = item.key;
        final report = await runtime.testConnectionSetup(
          const ConnectionSetupDraft(
            adapterId: 'npm-cli',
            spec: ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Semver',
              npmCli: NpmCliReference(
                packageId: NpmPackageId('example'),
                bin: 'semver',
              ),
            ),
          ),
        );
        expect(report.canSave, isFalse);
        expect(report.checks.single.detail, item.value);
      }
    },
  );

  test(
    'saved npm connections remain pinned across versions and reinstallations',
    () async {
      final dir = await Directory.systemTemp.createTemp('a4-npm-version-');
      addTearDown(() => dir.delete(recursive: true));
      const one = NpmPackageId('old-install');
      const two = NpmPackageId('second-install');
      const replacement = NpmPackageId('replacement-install');
      InstalledNpmPackage installed(NpmPackageId id, String version) =>
          InstalledNpmPackage(
            id: id,
            spec: NpmPackageSpec(name: 'example', version: version),
            bins: const ['tool'],
          );
      var inventory = [installed(one, '1.0.0'), installed(two, '2.0.0')];
      await AndroidRuntimeStore(dir).saveConnections([
        for (final id in [one, two])
          (
            id: id.value,
            spec: ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'Example',
              npmCli: NpmCliReference(packageId: id, bin: 'tool'),
            ),
          ),
      ]);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        expect(call.method, 'capabilities');
        return {
          'packaged': true,
          'probeActions': [
            'npmInstallPackage',
            'npmRemovePackage',
            'runInstalledCli',
          ],
          'installedPackages': [for (final p in inventory) p.toJson()],
        };
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: dir,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(runtime.dispose);
      final original = await runtime.listConnections();
      expect(
        original.map((c) => c.location),
        unorderedEquals([
          '本机 npm · example@1.0.0 · tool',
          '本机 npm · example@2.0.0 · tool',
        ]),
      );
      inventory = [installed(replacement, '1.0.0'), installed(two, '2.0.0')];
      final missing = await runtime.refreshConnection(ConnectionId(one.value));
      expect(missing.status, ConnectionStatus.unavailable);
      expect(missing.diagnostic, contains('新建连接'));
      expect(missing.location, isNot(contains('1.0.0')));
      final caps = await runtime.searchCapabilities(const SearchQuery('tool'));
      expect(caps.map((c) => c.id.connection.value), [two.value]);
      expect(await runtime.listNpmPackageConnections(replacement), isEmpty);
      expect(
        (await runtime.listNpmPackageConnections(one))
            .single
            .connectionId
            .value,
        one.value,
      );
    },
  );

  test(
    'restoring saved npm connections shares one in-flight inventory',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-multiple-cli-',
      );
      addTearDown(() => directory.delete(recursive: true));
      const id = NpmPackageId('installed-package');
      final store = AndroidRuntimeStore(directory);
      await store.saveConnections([
        for (final bin in ['first', 'second', 'missing'])
          (
            id: bin,
            spec: ConnectionSpec(
              kind: ConnectionKind.cli,
              label: bin,
              npmCli: NpmCliReference(packageId: id, bin: bin),
            ),
          ),
      ]);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var reading = false;
      var reads = 0;
      var rejected = 0;
      var bins = ['first', 'second'];
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        expect(call.method, 'capabilities');
        if (reading) {
          rejected++;
          throw PlatformException(code: 'busy');
        }
        reading = true;
        reads++;
        try {
          await Future<void>.delayed(Duration.zero);
          return {
            'packaged': true,
            'probeActions': [
              'npmInstallPackage',
              'npmRemovePackage',
              'runInstalledCli',
            ],
            'installedPackages': [
              InstalledNpmPackage(
                id: id,
                spec: const NpmPackageSpec(name: 'example', version: '1.0.0'),
                bins: bins,
              ).toJson(),
            ],
          };
        } finally {
          reading = false;
        }
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(runtime.dispose);
      final connections = await runtime.listConnections();
      expect(
        {for (final c in connections) c.id.value: c.status},
        {
          'first': ConnectionStatus.ready,
          'second': ConnectionStatus.ready,
          'missing': ConnectionStatus.unavailable,
        },
      );
      expect(rejected, 0);
      final before = reads;
      bins = ['second', 'missing'];
      final refreshed = await Future.wait([
        runtime.refreshConnection(const ConnectionId('first')),
        runtime.refreshConnection(const ConnectionId('missing')),
      ]);
      expect(refreshed.map((c) => c.status), [
        ConnectionStatus.unavailable,
        ConnectionStatus.ready,
      ]);
      expect(reads - before, 1);
      expect(rejected, 0);
    },
  );

  test(
    'npm setup retries the initial busy capability query and a busy save',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var busy = true;
      const pkg = InstalledNpmPackage(
        id: NpmPackageId('installed-package'),
        spec: NpmPackageSpec(name: 'semver', version: '7.8.6'),
        bins: ['semver'],
      );
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (busy) {
          throw PlatformException(code: 'busy', message: '/private/example');
        }
        return {
          'packaged': true,
          'probeActions': [
            'npmInstallPackage',
            'npmRemovePackage',
            'runInstalledCli',
          ],
          'installedPackages': [pkg.toJson()],
        };
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );
      final dir = await Directory.systemTemp.createTemp('aggregate-npm-busy-');
      addTearDown(() => dir.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: dir,
        credentialStore: _MemoryCredentialStore(),
      );
      addTearDown(runtime.dispose);
      const draft = ConnectionSetupDraft(
        adapterId: 'npm-cli',
        spec: ConnectionSpec(
          kind: ConnectionKind.cli,
          label: 'Semver',
          npmCli: NpmCliReference(
            packageId: NpmPackageId('installed-package'),
            bin: 'semver',
          ),
        ),
      );
      const guidance = '本机 npm 运行时正在处理其他请求，请稍后重试。';
      final first = await runtime.testConnectionSetup(draft);
      expect(first.canSave, isFalse);
      expect(first.checks.single.detail, guidance);
      busy = false;
      final good = await runtime.testConnectionSetup(draft);
      expect(good.canSave, isTrue);
      busy = true;
      await expectLater(
        runtime.saveConnectionSetup(good.draftId),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'safe retry guidance',
            guidance,
          ),
        ),
      );
      expect(await runtime.listConnections(), isEmpty);
      busy = false;
      expect(
        (await runtime.saveConnectionSetup(good.draftId)).status,
        ConnectionStatus.ready,
      );
    },
  );

  test('local CLI activity survives navigation and restores unfinished metadata without replay', () async {
    const pkg = InstalledNpmPackage(
      id: NpmPackageId('1796356075794-c2c22843'),
      spec: NpmPackageSpec(name: 'semver', version: '7.8.6'),
      bins: ['semver'],
    );
    final temp = await Directory.systemTemp.createTemp('cli-activity-');
    addTearDown(() => temp.delete(recursive: true));
    final liveDir = Directory('${temp.path}/live');
    final recoveredDir = await Directory('${temp.path}/restart').create();
    await AndroidRuntimeStore(liveDir).saveConnections([
      (
        id: 'cli',
        spec: const ConnectionSpec(
          kind: ConnectionKind.cli,
          label: 'semver',
          npmCli: NpmCliReference(
            packageId: NpmPackageId('1796356075794-c2c22843'),
            bin: 'semver',
          ),
        ),
      ),
    ]);
    var finish = Completer<void>();
    var dispatched = Completer<void>();
    var dispatches = 0;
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
          'installedPackages': [pkg.toJson()],
        };
      }
      expect(call.method, 'runAllowlistedAction');
      dispatches++;
      dispatched.complete();
      await finish.future;
      return {
        'kind': 3,
        'exitCode': 0,
        'detail': jsonEncode({
          'action': 'run-cli',
          'packageId': pkg.id.value,
          'bin': 'semver',
          'stdout': 'private command result',
          'stderr': '',
          'outputTruncated': false,
          'exitCode': 0,
        }),
      };
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
    );
    Future<AndroidRuntimePort> open(Directory dir) => AndroidRuntimePort.open(
      dataDirectory: dir,
      credentialStore: _MemoryCredentialStore(),
    );
    final runtime = await open(liveDir);
    var disposed = false;
    addTearDown(() async {
      if (!disposed) await runtime.dispose();
    });
    final cap = (await runtime.searchCapabilities(const SearchQuery('')))
        .single;
    final handle = await runtime.invoke(cap.id, {
      'argv': ['private command argument'],
    }, permissionGranted: true);
    await dispatched.future;
    final active = (await runtime.listRecentRuns()).single;
    expect(active.id.value, handle.id.value);
    expect(active.latest.state, RunState.running);
    expect(active.latest.blocks, isEmpty);
    // Open a copy of the dispatched command checkpoint without a native receipt.
    final journal = File('${liveDir.path}/activity.json');
    final saved = await journal.readAsString();
    expect(
      RunSummary.fromJson((jsonDecode(saved) as List).single).latest.state,
      RunState.running,
    );
    expect(saved, isNot(contains('private command argument')));
    await journal.copy('${recoveredDir.path}/activity.json');
    final restarted = await open(recoveredDir);
    addTearDown(restarted.dispose);
    final unresolved = (await restarted.listRecentRuns()).single;
    expect(unresolved.id.value, handle.id.value);
    expect(unresolved.latest.failure?.code, RuntimeErrorCode.outcomeUnknown);
    expect(unresolved.latest.state, RunState.outcomeUnknown);
    expect(dispatches, 1);
    await runtime.clearActivity();
    expect(jsonDecode(await journal.readAsString()), isEmpty);
    expect((await runtime.listRecentRuns()).single.id.value, handle.id.value);
    finish.complete();
    final done = await runtime
        .watchRun(active.id)
        .firstWhere((e) => e.state == RunState.succeeded);
    expect(done.blocks.first.value, 'private command result');
    final completed = (await runtime.listRecentRuns()).single;
    expect(completed.id.value, handle.id.value);
    expect(completed.latest.state, RunState.succeeded);
    expect(completed.latest.blocks, isEmpty);
    await runtime.savePreferences(await runtime.loadPreferences());
    expect(await journal.readAsString(), isNot(contains('private command')));
    expect(dispatches, 1);

    // Model Flutter engine teardown. A late response from its old channel
    // must not publish to a closed stream or overwrite the recovered journal.
    finish = Completer<void>();
    dispatched = Completer<void>();
    final abandoned = await runtime.invoke(
      cap.id,
      const {},
      permissionGranted: true,
    );
    await dispatched.future;
    await runtime.dispose();
    disposed = true;
    final reopened = await open(liveDir);
    addTearDown(reopened.dispose);
    finish.complete();
    await Future<void>.delayed(Duration.zero);
    final previous = (await reopened.listRecentRuns()).firstWhere(
      (r) => r.id.value == abandoned.id.value,
    );
    expect(previous.latest.state, RunState.outcomeUnknown);
    expect(dispatches, 2);
  });

  for (final (exitCode, rejectCancel) in [
    (0, false),
    (7, false),
    (null, false),
    (0, true),
  ]) {
    test(
      'local CLI cancel keeps receipt exit=$exitCode rejected=$rejectCancel',
      () async {
        const package = InstalledNpmPackage(
          id: NpmPackageId('1796356075794-c2c22843'),
          spec: NpmPackageSpec(name: 'semver', version: '7.8.6'),
          bins: ['semver'],
        );
        final directory = await Directory.systemTemp.createTemp('cli-cancel-');
        addTearDown(() => directory.delete(recursive: true));
        await AndroidRuntimeStore(directory).saveConnections([
          (
            id: 'cli',
            spec: const ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'semver',
              npmCli: NpmCliReference(
                packageId: NpmPackageId('1796356075794-c2c22843'),
                bin: 'semver',
              ),
            ),
          ),
        ]);
        final dispatched = Completer<void>();
        final finish = Completer<void>();
        final owners = <Object?>[];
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
              'installedPackages': [package.toJson()],
            };
          }
          owners.add((call.arguments as Map?)?['runId']);
          if (call.method == 'cancel') {
            if (rejectCancel) throw PlatformException(code: 'unavailable');
            return null;
          }
          expect(call.method, 'runAllowlistedAction');
          dispatched.complete();
          await finish.future;
          if (exitCode == null) throw PlatformException(code: 'outcomeUnknown');
          return {
            'kind': 3,
            'exitCode': exitCode,
            'detail': jsonEncode({
              'action': 'run-cli',
              'packageId': package.id.value,
              'bin': 'semver',
              'exitCode': exitCode,
              'stdout': 'final output',
              'stderr': '',
              'outputTruncated': false,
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
        addTearDown(runtime.dispose);
        final capability = (await runtime.searchCapabilities(
          const SearchQuery(''),
        )).single;
        final handle = await runtime.invoke(
          capability.id,
          const {},
          permissionGranted: true,
        );
        await dispatched.future;
        if (rejectCancel) {
          await expectLater(
            runtime.cancel(handle.id),
            throwsA(isA<PlatformException>()),
          );
        } else {
          await runtime.cancel(handle.id);
        }
        finish.complete();
        final terminal = await runtime
            .watchRun(handle.id)
            .firstWhere(
              (event) => [
                RunState.succeeded,
                RunState.failed,
                RunState.outcomeUnknown,
              ].contains(event.state),
            )
            .timeout(const Duration(seconds: 3));
        expect(
          terminal.state,
          exitCode == null
              ? RunState.outcomeUnknown
              : exitCode == 0
              ? RunState.succeeded
              : RunState.failed,
        );
        if (exitCode != null) {
          expect(terminal.blocks.first.value, 'final output');
        }
        expect(owners, [handle.id.value, handle.id.value]);
      },
    );
  }

  test('local CLI reports validation and native refusals separately from lost receipts', () async {
    final directory = await Directory.systemTemp.createTemp(
      'aggregate-cli-arguments-',
    );
    addTearDown(() => directory.delete(recursive: true));
    const id = NpmPackageId('installed-package');
    await AndroidRuntimeStore(directory).saveConnections([
      (
        id: 'example',
        spec: const ConnectionSpec(
          label: 'Example',
          kind: ConnectionKind.cli,
          npmCli: NpmCliReference(packageId: id, bin: 'example'),
        ),
      ),
    ]);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <List<Object?>>[];
    String? error;
    messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
      if (call.method == 'capabilities') {
        return {
          'packaged': true,
          'probeActions': [
            'npmInstallPackage',
            'npmRemovePackage',
            'runInstalledCli',
          ],
          'installedPackages': [
            const InstalledNpmPackage(
              id: id,
              spec: NpmPackageSpec(name: 'example', version: '1.0.0'),
              bins: ['example'],
            ).toJson(),
          ],
        };
      }
      expect(call.method, 'runAllowlistedAction');
      final args = call.arguments as Map;
      calls.add(List<Object?>.from(args['arguments'] as List));
      if (error != null) {
        throw PlatformException(code: error, message: '/private/probe');
      }
      return {
        'kind': 3,
        'exitCode': 0,
        'detail': jsonEncode({
          'action': 'run-cli',
          'packageId': id.value,
          'bin': 'example',
          'stdout': '',
          'stderr': '',
          'outputTruncated': false,
          'exitCode': 0,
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
    addTearDown(runtime.dispose);
    final capability = (await runtime.searchCapabilities(const SearchQuery('')))
        .single;
    Future<List<RunEvent>> invoke(JsonMap input) async {
      final handle = await runtime.invoke(
        capability.id,
        input,
        permissionGranted: true,
      );
      final events = <RunEvent>[];
      await runtime
          .watchRun(handle.id)
          .firstWhere((e) {
            events.add(e);
            return {
              RunState.succeeded,
              RunState.failed,
              RunState.outcomeUnknown,
            }.contains(e.state);
          })
          .timeout(const Duration(seconds: 3));
      return events;
    }

    for (final argv in <Object?>[
      ['a\u0000b'],
      List.filled(5, 'x' * 2048),
      ['x' * 2049],
      List.filled(33, ''),
      [42],
      'not-an-array',
      null,
    ]) {
      final events = await invoke({'argv': argv});
      expect(events.last.state, RunState.failed);
      expect(events.last.failure?.code, RuntimeErrorCode.invalidArguments);
      expect(events.map((e) => e.state), isNot(contains(RunState.running)));
    }
    expect(calls, isEmpty);
    final misspelled = (await invoke({
      'args': ['--version'],
    })).last;
    expect(misspelled.failure?.code, RuntimeErrorCode.invalidArguments);
    expect(calls, isEmpty);
    final valid = List.generate(4, (_) => 'x' * 2048);
    expect((await invoke({'argv': valid})).last.state, RunState.succeeded);
    expect(calls.single, valid);
    expect((await invoke({})).last.state, RunState.succeeded);
    expect(calls.last, isEmpty);
    for (final entry in [
      ('busy', RunState.failed, RuntimeErrorCode.connectionFailed),
      ('invalidArgument', RunState.failed, RuntimeErrorCode.invalidArguments),
      ('transport', RunState.outcomeUnknown, RuntimeErrorCode.outcomeUnknown),
    ]) {
      error = entry.$1;
      final result = (await invoke({})).last;
      expect(result.state, entry.$2);
      expect(result.failure?.code, entry.$3);
      expect(result.failure?.message, isNot(contains('/private/probe')));
    }
  });

  test(
    'Android npm bin connection persists and runs through RuntimePort',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        if (call.method == 'capabilities') {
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
                'id': {'value': '1796356075794-c2c22843'},
                'spec': {
                  'schemaVersion': 1,
                  'name': 'semver',
                  'version': '7.8.6',
                },
                'bins': ['semver'],
              },
            ],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          final arguments = (call.arguments! as Map).cast<Object?, Object?>();
          calls.add(arguments);
          return {
            'kind': 3,
            'exitCode': 0,
            'detail': jsonEncode({
              'action': 'run-cli',
              'packageId': '1796356075794-c2c22843',
              'bin': 'semver',
              'exitCode': 0,
              'stdout': '7.8.6\n',
              'stderr': '',
              'outputTruncated': false,
            }),
          };
        }
        throw MissingPluginException('Unexpected probe call: ${call.method}');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );

      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-npm-cli-connection-',
      );
      addTearDown(() => directory.delete(recursive: true));
      Future<AndroidRuntimePort> createRuntime() => AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
        nodeProbeClient: const AndroidNodeProbeClient(
          channel: _nodeProbeChannel,
        ),
      );

      var runtime = await createRuntime();
      final setup = await runtime.setupForTarget(ExecutionTarget.device);
      expect(setup.connectionAdapters.map((adapter) => adapter.id), [
        'mcp-http',
        'npm-cli',
      ]);
      final report = await setup.testConnectionSetup(
        const ConnectionSetupDraft(
          adapterId: 'npm-cli',
          spec: ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Semver',
            npmCli: NpmCliReference(
              packageId: NpmPackageId('1796356075794-c2c22843'),
              bin: 'semver',
            ),
          ),
        ),
      );
      expect(report.canSave, isTrue);
      final connection = await setup.saveConnectionSetup(report.draftId);
      expect(connection.kind, ConnectionKind.cli);
      expect(connection.status, ConnectionStatus.ready);
      expect(connection.location, isNot(contains('/')));
      expect(await runtime.listConnections(), hasLength(1));
      await runtime.dispose();

      runtime = await createRuntime();
      addTearDown(runtime.dispose);
      final restored = (await runtime.listConnections()).single;
      expect(restored.id.value, connection.id.value);
      expect(restored.status, ConnectionStatus.ready);
      final capability = (await runtime.searchCapabilities(
        const SearchQuery('semver'),
      )).single;
      expect(capability.id.kind, CapabilityKind.cliAction);

      final denied = await runtime.invoke(capability.id, const {
        'argv': ['--version'],
      });
      final deniedEvent = await runtime
          .watchRun(denied.id)
          .firstWhere((event) => event.state == RunState.failed);
      expect(deniedEvent.failure?.code, RuntimeErrorCode.permissionDenied);
      expect(calls, isEmpty);

      final handle = await runtime.invoke(capability.id, const {
        'argv': ['--version'],
      }, permissionGranted: true);
      final completed = await runtime
          .watchRun(handle.id)
          .firstWhere((event) => event.state == RunState.succeeded);
      expect(completed.blocks.first.value, '7.8.6\n');
      final metadata = completed.blocks.last.value as Map;
      expect(metadata['durationMs'], isA<int>());
      expect(metadata['durationMs'], greaterThanOrEqualTo(0));
      expect(calls.single['action'], 'runInstalledCli');
      expect(calls.single['packageId'], '1796356075794-c2c22843');
      expect(calls.single['bin'], 'semver');
      expect(calls.single['arguments'], ['--version']);
      final persisted = jsonObject(
        jsonDecode(
          await File('${directory.path}/connections.json').readAsString(),
        ),
        'connections',
      );
      final persistedConnection = jsonObject(
        (persisted['connections'] as List).single,
        'connection',
      );
      final persistedSpec = jsonObject(
        persistedConnection['spec'],
        'connectionSpec',
      );
      expect(
        persistedSpec.keys,
        unorderedEquals(['kind', 'label', 'arguments', 'npmCli']),
      );
      expect(persistedSpec['npmCli'], {
        'schemaVersion': 1,
        'packageId': {'value': '1796356075794-c2c22843'},
        'bin': 'semver',
      });
      expect(jsonEncode(persistedSpec), isNot(contains('/')));
    },
  );

  test(
    'malformed npm install receipt is reported as an unknown outcome',
    () async {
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
            'installedPackages': <Object?>[],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          return {'kind': 3, 'exitCode': 0, 'detail': '{"promoted":true}'};
        }
        throw MissingPluginException('Unexpected probe call: ${call.method}');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );

      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-local-npm-unknown-receipt-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
        nodeProbeClient: const AndroidNodeProbeClient(
          channel: _nodeProbeChannel,
        ),
      );
      addTearDown(runtime.dispose);

      final operationId = await runtime.installNpmPackage(
        const NpmPackageSpec(name: 'semver', version: '7.8.6'),
      );
      final events = await runtime
          .watchNpmPackageOperation(operationId)
          .toList();

      expect(events.last.state, NpmPackageOperationState.outcomeUnknown);
      expect(events.last.failure?.code, RuntimeErrorCode.outcomeUnknown);
    },
  );

  test(
    'malformed npm removal receipt is reported as an unknown outcome',
    () async {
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
            'installedPackages': [
              {
                'schemaVersion': 1,
                'id': {'value': '1796356075794-c2c22843'},
                'spec': {
                  'schemaVersion': 1,
                  'name': 'semver',
                  'version': '7.8.6',
                },
                'bins': ['semver'],
              },
            ],
          };
        }
        if (call.method == 'runAllowlistedAction') {
          return {'kind': 3, 'exitCode': 0, 'detail': '{"removed":true}'};
        }
        throw MissingPluginException('Unexpected probe call: ${call.method}');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );

      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-local-npm-unknown-remove-receipt-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
        nodeProbeClient: const AndroidNodeProbeClient(
          channel: _nodeProbeChannel,
        ),
      );
      addTearDown(runtime.dispose);

      final operationId = await runtime.removeNpmPackage(
        const NpmPackageId('1796356075794-c2c22843'),
      );
      final events = await runtime
          .watchNpmPackageOperation(operationId)
          .toList();

      expect(events.last.state, NpmPackageOperationState.outcomeUnknown);
      expect(events.last.failure?.code, RuntimeErrorCode.outcomeUnknown);
    },
  );

  test('npm operation failure redacts the private package-store path', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final directory = await Directory.systemTemp.createTemp(
      'aggregate-android-local-npm-redacted-',
    );
    addTearDown(() => directory.delete(recursive: true));
    messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
      if (call.method == 'capabilities') {
        return {
          'packaged': true,
          'probeActions': [
            'npmInstallPackage',
            'npmRemovePackage',
            'runInstalledCli',
          ],
          'installedPackages': <Object?>[],
        };
      }
      if (call.method == 'runAllowlistedAction') {
        return {
          'kind': 3,
          'exitCode': 1,
          'detail': jsonEncode({
            'promoted': false,
            'error':
                'rename failed ${directory.path}/a4-user-packages/.staging/tmp; also saw /data/user/0/io.example/files/a4-user-packages/versions/tmp',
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
      nodeProbeClient: const AndroidNodeProbeClient(channel: _nodeProbeChannel),
    );
    addTearDown(runtime.dispose);

    final operationId = await runtime.installNpmPackage(
      const NpmPackageSpec(name: 'semver', version: '7.8.6'),
    );
    final events = await runtime.watchNpmPackageOperation(operationId).toList();
    final message = events.last.failure!.message;

    expect(events.last.state, NpmPackageOperationState.failed);
    expect(message, isNot(contains(directory.path)));
    expect(message, isNot(contains('/data/user/0/io.example')));
    expect(message, contains('<private path>'));
  });

  test(
    'Android runtime gates npm management when the worker is absent',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
        expect(call.method, 'capabilities');
        return {'packaged': false, 'entrypoints': <String>[]};
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
      );

      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-local-npm-unavailable-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        credentialStore: _MemoryCredentialStore(),
        nodeProbeClient: const AndroidNodeProbeClient(
          channel: _nodeProbeChannel,
        ),
      );
      addTearDown(runtime.dispose);

      expect(await runtime.isLocalNpmPackageManagementAvailable(), isFalse);
      await expectLater(
        runtime.installNpmPackage(
          const NpmPackageSpec(name: 'semver', version: '7.8.6'),
        ),
        throwsUnsupportedError,
      );
    },
  );

  for (final removal in [false, true]) {
    test(
      'Android npm cancel targets its operation and preserves unknown (remove=$removal)',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final runStarted = Completer<void>();
        final dispatched = <MethodCall>[];
        final runResponse = Completer<Map<String, Object?>>();
        messenger.setMockMethodCallHandler(_nodeProbeChannel, (call) async {
          if (call.method == 'capabilities') {
            return {
              'packaged': true,
              'probeActions': [
                'npmInstallPackage',
                'npmRemovePackage',
                'runInstalledCli',
              ],
              'installedPackages': <Object?>[],
            };
          }
          if (call.method == 'runAllowlistedAction') {
            dispatched.add(call);
            runStarted.complete();
            return runResponse.future;
          }
          if (call.method == 'cancel') {
            dispatched.add(call);
            return null;
          }
          throw MissingPluginException('Unexpected probe call: ${call.method}');
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(_nodeProbeChannel, null),
        );

        final directory = await Directory.systemTemp.createTemp(
          'aggregate-android-local-npm-cancel-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final runtime = await AndroidRuntimePort.open(
          dataDirectory: directory,
          credentialStore: _MemoryCredentialStore(),
          nodeProbeClient: const AndroidNodeProbeClient(
            channel: _nodeProbeChannel,
          ),
        );
        addTearDown(runtime.dispose);

        final operationId = removal
            ? await runtime.removeNpmPackage(
                const NpmPackageId('1796356075794-c2c22843'),
              )
            : await runtime.installNpmPackage(
                const NpmPackageSpec(name: 'semver', version: '7.8.6'),
              );
        await runStarted.future;
        await runtime.cancelNpmPackageOperation(operationId);

        runResponse.completeError(
          PlatformException(
            code: 'outcomeUnknown',
            message: 'Node worker exited before reporting its final state',
          ),
        );

        final events = await runtime
            .watchNpmPackageOperation(operationId)
            .toList();
        expect(events.map((event) => event.state), [
          NpmPackageOperationState.running,
          NpmPackageOperationState.outcomeUnknown,
        ]);
        expect(events.last.failure?.code, RuntimeErrorCode.outcomeUnknown);
        expect(dispatched.map((call) => call.method), [
          'runAllowlistedAction',
          'cancel',
        ]);
        expect(dispatched.first.arguments['operationId'], operationId.value);
        expect(dispatched.last.arguments, {'operationId': operationId.value});
      },
    );
  }

  test(
    'Android runtime keeps local HTTP MCP and Host terminal separate',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runtime = await AndroidRuntimePort.open(dataDirectory: directory);
      addTearDown(runtime.dispose);
      expect(runtime.isPreview, isFalse);
      expect(runtime.features.connectionKinds, {ConnectionKind.mcpHttp});
      expect(runtime.connectionAdapters.map((item) => item.id), ['mcp-http']);
      expect(runtime.features.terminal, isTrue);
      expect(runtime.features.localFilePreview, isFalse);
      expect(runtime.features.localFileReveal, isFalse);
      expect(await runtime.listConnections(), isEmpty);
      expect(await runtime.searchCapabilities(const SearchQuery('')), isEmpty);
      expect(await runtime.listRecentRuns(), isEmpty);
      await expectLater(
        runtime.addConnection(
          const ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Unavailable',
            executable: '/bin/sh',
          ),
        ),
        throwsStateError,
      );
      await expectLater(
        runtime.readActionManifestFile('/Users/guo/Desktop/actions.json'),
        throwsUnsupportedError,
      );
      await expectLater(
        runtime.previewLocalFile('/Users/guo/Desktop/output.txt'),
        throwsUnsupportedError,
      );
      await expectLater(
        runtime.revealLocalFile('/Users/guo/Desktop/output.txt'),
        throwsUnsupportedError,
      );
    },
  );

  test(
    'routes paired Host capabilities and streams remote run events',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-host-runtime-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager();
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);

      final connections = await runtime.listConnections();
      expect(connections, hasLength(1));
      expect(connections.single.executionTarget, ExecutionTarget.host(_hostId));
      expect(connections.single.id.value, 'remote:$_hostId:mac-cli');

      final capabilities = await runtime.searchCapabilities(
        const SearchQuery('search'),
      );
      expect(capabilities, hasLength(1));
      expect(
        capabilities.single.id.connection.value,
        connections.single.id.value,
      );
      expect(
        manager.methods,
        containsAll(['connection.list', 'capability.search']),
      );

      final handle = await runtime.invoke(capabilities.single.id, const {});
      final completed = await runtime
          .watchRun(handle.id)
          .firstWhere((event) => event.state == RunState.succeeded);
      expect(completed.runId, handle.id);
      expect(completed.blocks.single.value, 'done on Mac');
      expect(manager.methods, containsAll(['run.invoke', 'run.subscribe']));
      expect(
        manager.lastInvocationCapability,
        manager.hostCapability.id.toJson(),
      );
      expect(
        (await runtime.listRecentRuns()).single.latest.state,
        RunState.succeeded,
      );

      final runtimeChanged = runtime.changes.first;
      await manager.disconnect(_hostId);
      await runtimeChanged;
      final offlineConnection = (await runtime.listConnections()).single;
      expect(offlineConnection.status, ConnectionStatus.unavailable);
      expect(offlineConnection.diagnostic, contains('离线'));
      expect(
        await runtime.searchCapabilities(const SearchQuery('search')),
        isEmpty,
      );
      final offlineRun = await runtime.invoke(capabilities.single.id, const {});
      final offlineResult = await runtime
          .watchRun(offlineRun.id)
          .firstWhere((event) => event.state == RunState.failed);
      expect(offlineResult.failure?.code, RuntimeErrorCode.connectionFailed);
      expect(
        manager.methods.where((method) => method == 'run.invoke'),
        hasLength(1),
      );
    },
  );

  test(
    'expired Host session before invoke reports authentication failure',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-host-expired-before-invoke-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager();
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);

      final capability = (await runtime.searchCapabilities(
        const SearchQuery('search'),
      )).single;
      manager.rpcFailureMethod = 'run.invoke';
      manager.rpcFailureCode = -32013;
      manager.rpcFailureStatus = AndroidHostStatus.authenticationInvalid;

      final handle = await runtime.invoke(capability.id, const {});
      final result = await runtime
          .watchRun(handle.id)
          .firstWhere(
            (event) =>
                event.state == RunState.failed ||
                event.state == RunState.outcomeUnknown,
          );

      expect(result.state, RunState.failed);
      expect(result.failure?.code, RuntimeErrorCode.authenticationRequired);
      expect(result.failure?.message, contains('认证失效'));
      expect(manager.methods, contains('run.invoke'));
      expect(manager.methods, isNot(contains('run.subscribe')));
    },
  );

  test('expired Host session after invoke keeps outcome unknown', () async {
    final directory = await Directory.systemTemp.createTemp(
      'aggregate-android-host-expired-after-invoke-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final manager = _FakeRemoteHostManager();
    final runtime = await AndroidRuntimePort.open(
      dataDirectory: directory,
      hostManager: manager,
    );
    addTearDown(runtime.dispose);

    final capability = (await runtime.searchCapabilities(
      const SearchQuery('search'),
    )).single;
    manager.rpcFailureMethod = 'run.subscribe';
    manager.rpcFailureCode = -32013;
    manager.rpcFailureStatus = AndroidHostStatus.authenticationInvalid;

    final handle = await runtime.invoke(capability.id, const {});
    final result = await runtime
        .watchRun(handle.id)
        .firstWhere(
          (event) =>
              event.state == RunState.failed ||
              event.state == RunState.outcomeUnknown,
        );

    expect(result.state, RunState.outcomeUnknown);
    expect(result.failure?.code, RuntimeErrorCode.outcomeUnknown);
    expect(result.failure?.message, contains('执行结果未知'));
    expect(manager.methods, containsAll(['run.invoke', 'run.subscribe']));
  });

  test(
    'checks remote activity by acknowledged run ID without replaying',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-remote-activity-recovery-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager()
        ..rpcFailureMethod = 'run.subscribe'
        ..rpcFailureCode = -32013;
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);
      final capability = (await runtime.searchCapabilities(
        const SearchQuery('search'),
      )).single;
      final handle = await runtime.invoke(capability.id, const {});
      await runtime
          .watchRun(handle.id)
          .firstWhere((event) => event.state == RunState.outcomeUnknown);
      manager.rpcFailureMethod = null;

      RunSummary summary(String handle, RunState state) {
        final id = RunId(handle);
        return RunSummary(
          id,
          manager.hostCapability.id,
          RunEvent(
            runId: id,
            sequence: 4,
            state: state,
            occurredAt: DateTime.now().toUtc(),
          ),
        );
      }

      manager.recentRuns = [
        summary('different-run', RunState.succeeded),
        summary('mac-run-1', RunState.running),
      ];
      expect(
        (await runtime.lookupRunActivity(handle.id))?.latest.state,
        RunState.outcomeUnknown,
      );
      manager.recentRuns = [summary('mac-run-1', RunState.succeeded)];
      final resolved = await runtime.lookupRunActivity(handle.id);
      expect(resolved?.id.value, 'remote-run:$_hostId:mac-run-1');
      expect(resolved?.latest.state, RunState.succeeded);
      expect(
        (await runtime.listRecentRuns()).where(
          (run) => run.id.value == resolved?.id.value,
        ),
        hasLength(1),
      );
      final offlineManager = _FakeRemoteHostManager()..connected = false;
      final reopened = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: offlineManager,
      );
      addTearDown(reopened.dispose);
      final offlineActivity = await reopened.listRecentRuns();
      expect(offlineActivity, hasLength(1));
      expect(offlineActivity.single.id.value, resolved?.id.value);
      expect(offlineActivity.single.latest.state, RunState.succeeded);
      expect(offlineActivity.single.latest.blocks, isEmpty);
      expect(offlineManager.methods, isEmpty);
      expect(
        manager.methods.where((method) => method == 'run.invoke'),
        hasLength(1),
      );
    },
  );

  test(
    'lost invoke receipt is recovered through read-only operation lookup',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-lost-receipt-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager()
        ..rpcFailureMethod = 'run.invoke'
        ..rpcFailureCode = -32004;
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);
      final capability = (await runtime.searchCapabilities(
        const SearchQuery('search'),
      )).single;
      final handle = await runtime.invoke(capability.id, const {});
      await runtime
          .watchRun(handle.id)
          .firstWhere((event) => event.state == RunState.outcomeUnknown);
      manager.rpcFailureMethod = 'run.lookupOperation';
      manager.rpcFailureCode = -32007;
      expect(
        (await runtime.lookupRunActivity(handle.id))?.latest.state,
        RunState.outcomeUnknown,
      );
      manager.rpcFailureMethod = null;
      const remoteId = RunId('mac-run-1');
      manager.recentRuns = [
        RunSummary(
          remoteId,
          manager.hostCapability.id,
          RunEvent(
            runId: remoteId,
            sequence: 4,
            state: RunState.succeeded,
            occurredAt: DateTime.now().toUtc(),
          ),
        ),
      ];
      expect(
        (await runtime.lookupRunActivity(handle.id))?.latest.state,
        RunState.succeeded,
      );
      expect(
        manager.methods.where((method) => method == 'run.invoke'),
        hasLength(1),
      );
      expect(manager.sideEffectCalls, contains('run.invoke'));
      expect(manager.sideEffectCalls, isNot(contains('run.lookupOperation')));
      expect(manager.lookupOperationId, manager.invokeOperationId);
    },
  );

  test(
    'revoked Host authorization never reroutes a connection to Android',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-host-revoked-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager();
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);

      final connection = (await runtime.listConnections()).single;
      final capability = (await runtime.searchCapabilities(
        const SearchQuery('search'),
      )).single;
      expect(connection.executionTarget, ExecutionTarget.host(_hostId));

      final changed = runtime.changes.first;
      manager.revokeAuthorization();
      await changed;

      final unavailable = (await runtime.listConnections()).single;
      expect(unavailable.id.value, connection.id.value);
      expect(unavailable.executionTarget, ExecutionTarget.host(_hostId));
      expect(unavailable.status, ConnectionStatus.unavailable);
      expect(unavailable.diagnostic, contains('认证'));
      expect(
        await runtime.searchCapabilities(const SearchQuery('search')),
        isEmpty,
      );

      final run = await runtime.invoke(capability.id, const {});
      final result = await runtime
          .watchRun(run.id)
          .firstWhere((event) => event.state == RunState.failed);
      expect(result.failure?.code, RuntimeErrorCode.authenticationRequired);
      expect(manager.methods, isNot(contains('run.invoke')));
      expect(await runtime.listConnections(), hasLength(1));
    },
  );

  test(
    'routes Host activity, account, and terminal APIs by source ID',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-host-target-runtime-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager();
      final remoteRunId = const RunId('mac-history-1');
      final occurredAt = DateTime.utc(2026, 11, 14, 1, 2, 3);
      manager.recentRuns = [
        RunSummary(
          remoteRunId,
          manager.hostCapability.id,
          RunEvent(
            runId: remoteRunId,
            sequence: 4,
            state: RunState.succeeded,
            occurredAt: occurredAt,
          ),
        ),
      ];
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);

      final connection = (await runtime.listConnections()).single;
      final activity = await runtime.listRecentRuns();
      expect(activity, hasLength(1));
      expect(activity.single.id.value, 'remote-run:$_hostId:mac-history-1');
      expect(activity.single.capability.connection.value, connection.id.value);
      expect(activity.single.latest.occurredAt, occurredAt);
      expect(
        runtime.capabilityDisplayName(activity.single.capability),
        'search',
      );
      expect(runtime.connectionDisplayName(connection.id), 'Music CLI');
      expect(manager.methods, contains('run.listRecent'));

      final account = await runtime.readAccount(connection.id);
      expect(account?.state, AccountState.signedIn);
      expect(account?.nickname, 'listener');
      await expectLater(
        runtime.logoutAccount(connection.id, confirmed: false),
        throwsStateError,
      );
      expect(manager.methods, isNot(contains('account.logout')));
      expect(
        (await runtime.logoutAccount(connection.id, confirmed: true)).state,
        AccountState.signedOut,
      );
      final login = await runtime.beginAccountLogin(connection.id);
      expect(await runtime.waitAccountLogin(login), 0);
      expect(manager.lastAccountConnectionId, 'mac-cli');
      expect(manager.lastAccountSessionId, 'terminal-account-1');

      final loginOutput = await runtime.watchTerminal(login).first;
      expect(loginOutput, 'ready:terminal-account-1');
      await runtime.closeTerminal(login);

      manager.rpcFailureMethod = 'terminal.open';
      manager.rpcFailureCode = -32002;
      await expectLater(
        runtime.openTerminal(CliCommand(connection.id, const [])),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('终端授权'),
          ),
        ),
      );
      manager.rpcFailureMethod = null;
      final terminal = await runtime.openTerminal(
        CliCommand(connection.id, const ['search', '--format', 'json']),
      );
      final terminalOutput = await runtime.watchTerminal(terminal).first;
      expect(terminalOutput, 'ready:terminal-cli-1');
      expect(manager.lastTerminalOpen?['connectionId'], 'mac-cli');
      expect(manager.lastTerminalOpen?['arguments'], [
        'search',
        '--format',
        'json',
      ]);
      await runtime.writeTerminal(terminal, 'query');
      await runtime.resizeTerminal(terminal, 101, 37);
      await runtime.interruptTerminal(terminal);
      await runtime.closeTerminal(terminal);
      expect(
        manager.methods,
        containsAll([
          'terminal.open',
          'terminal.subscribe',
          'terminal.write',
          'terminal.resize',
          'terminal.interrupt',
          'terminal.close',
        ]),
      );
      expect(
        manager.sideEffectCalls,
        containsAll([
          'account.beginLogin',
          'account.logout',
          'terminal.open',
          'terminal.write',
          'terminal.resize',
          'terminal.interrupt',
          'terminal.close',
        ]),
      );
      expect(manager.sideEffectCalls, isNot(contains('terminal.subscribe')));
      await runtime.clearActivity();
      expect(manager.methods, isNot(contains('activity.clear')));
      expect(await runtime.listRecentRuns(), hasLength(1));

      final interrupted = await runtime.openTerminal(
        CliCommand(connection.id, const []),
      );
      final interruptedOutput = <String>[];
      final terminalSubscription = runtime
          .watchTerminal(interrupted)
          .listen(interruptedOutput.add);
      await Future<void>.delayed(Duration.zero);
      final changed = runtime.changes.first;
      await manager.disconnect(_hostId);
      await changed;
      await Future<void>.delayed(Duration.zero);
      expect(interruptedOutput.join(), contains('Mac Host 连接已断开'));
      await expectLater(
        runtime.writeTerminal(interrupted, 'must not route'),
        throwsStateError,
      );
      await terminalSubscription.cancel();
    },
  );

  test(
    'loads Host setup fields and keeps executable paths on the Host',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-host-setup-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager();
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);

      final targets = await runtime.listSetupTargets();
      expect(targets, hasLength(2));
      expect(targets.first.target, ExecutionTarget.device);
      expect(targets.last.target, ExecutionTarget.host(_hostId));
      final localSetup = await runtime.setupForTarget(ExecutionTarget.device);
      expect(localSetup.connectionAdapters.map((item) => item.id), [
        'mcp-http',
      ]);

      final hostSetup = await runtime.setupForTarget(
        ExecutionTarget.host(_hostId),
      );
      expect(hostSetup.connectionAdapters.map((item) => item.id), [
        'netease-music',
        'cli',
        'mcp-stdio',
        'mcp-http',
      ]);
      final executable =
          await (hostSetup as ConnectionSetupExecutableSelectionPort)
              .detectExecutableSelection('cli', executableName: 'custom-cli');
      expect(executable?.reference, 'opaque-executable-ref');
      expect(executable?.path, isNull);

      final report = await hostSetup.testConnectionSetup(
        ConnectionSetupDraft(
          adapterId: 'cli',
          executableReference: executable!.reference,
          spec: ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Custom CLI',
            executionTarget: ExecutionTarget.host(_hostId),
            arguments: const ['--version'],
          ),
        ),
      );
      expect(report.canSave, isTrue);
      expect(
        manager.lastSetupTestDraft?['executableRef'],
        executable.reference,
      );
      expect(manager.lastSetupTestDraft.toString(), isNot(contains('/Users/')));

      final connection = await hostSetup.saveConnectionSetup(report.draftId);
      expect(connection.id.value, 'remote:$_hostId:mac-custom-cli');
      expect(connection.executionTarget, ExecutionTarget.host(_hostId));
      expect(connection.location, 'Mac Host');

      manager.failSetupSave = true;
      final unknownReport = await hostSetup.testConnectionSetup(
        ConnectionSetupDraft(
          adapterId: 'cli',
          executableReference: executable.reference,
          spec: ConnectionSpec(
            kind: ConnectionKind.cli,
            label: 'Uncertain CLI',
            executionTarget: ExecutionTarget.host(_hostId),
          ),
        ),
      );
      await expectLater(
        hostSetup.saveConnectionSetup(unknownReport.draftId),
        throwsA(isA<ConnectionSetupOutcomeUnknown>()),
      );
      await expectLater(
        hostSetup.saveConnectionSetup(unknownReport.draftId),
        throwsA(isA<ConnectionSetupOutcomeUnknown>()),
      );
      expect(
        manager.methods.where((method) => method == 'setup.save'),
        hasLength(2),
      );
    },
  );

  test(
    'a scoped Host permission denial does not disable other Host scopes',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'aggregate-android-host-scoped-permission-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final manager = _FakeRemoteHostManager()
        ..status = AndroidHostStatus.permissionDenied;
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: directory,
        hostManager: manager,
      );
      addTearDown(runtime.dispose);

      final hostTarget = (await runtime.listSetupTargets()).last;
      expect(hostTarget.selectable, isTrue);
      expect(
        (await runtime.setupForTarget(hostTarget.target)).connectionAdapters,
        hasLength(4),
      );
    },
  );

  test('rejects malformed optional Host adapter metadata', () async {
    final directory = await Directory.systemTemp.createTemp(
      'aggregate-android-host-invalid-adapter-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final manager = _FakeRemoteHostManager()
      ..invalidAdapterOptionalField = true;
    final runtime = await AndroidRuntimePort.open(
      dataDirectory: directory,
      hostManager: manager,
    );
    addTearDown(runtime.dispose);

    await expectLater(
      runtime.setupForTarget(ExecutionTarget.host(_hostId)),
      throwsFormatException,
    );
  });
}

const _hostId = 'host-0123456789abcdef0123456789abcdef';

final class _MemoryCredentialStore implements AndroidCredentialStore {
  @override
  Future<void> write(String connectionId, String token) async {}

  @override
  Future<String?> read(String connectionId) async => null;

  @override
  Future<void> delete(String connectionId) async {}

  @override
  Future<void> removeOrphans(Set<String> activeIds) async {}
}

final class _FakeRemoteHostManager implements AndroidHostManagerPort {
  final _notifications = StreamController<Map<String, Object?>>.broadcast(
    sync: true,
  );
  final _statusChanges = StreamController<AndroidHostStatusChange>.broadcast();
  final hostCapability = const Capability(
    id: CapabilityId(
      ConnectionId('mac-cli'),
      CapabilityKind.mcpTool,
      'cap-opaque-token',
    ),
    title: 'search',
    description: 'Search on Mac',
    permission: PermissionLevel.read,
  );
  final methods = <String>[];
  final sideEffectCalls = <String>[];
  var connected = true;
  var authorizationRevoked = false;
  var failSetupSave = false;
  var invalidAdapterOptionalField = false;
  AndroidHostStatus status = AndroidHostStatus.online;
  String? rpcFailureMethod;
  String? invokeOperationId;
  String? lookupOperationId;
  int? rpcFailureCode;
  AndroidHostStatus? rpcFailureStatus;
  Map<String, Object?>? lastInvocationCapability;
  Map<String, Object?>? lastSetupTestDraft;
  Map<String, Object?>? lastTerminalOpen;
  String? lastAccountConnectionId;
  String? lastAccountSessionId;
  List<RunSummary> recentRuns = const [];

  @override
  List<AndroidPairedHost> get hosts => [
    AndroidPairedHost(
      hostId: _hostId,
      displayName: 'Office Mac',
      certificateSha256: List.filled(64, 'a').join(),
      endpoints: [
        AndroidHostEndpoint(Uri.parse('wss://192.168.1.10:47321/host')),
      ],
      pairedAt: DateTime.utc(2026),
      lastConnectedAt: DateTime.utc(2026),
    ),
  ];

  @override
  bool isConnected(String hostId) => connected && hostId == _hostId;

  @override
  AndroidHostStatus statusFor(String hostId) => hostId == _hostId
      ? authorizationRevoked
            ? AndroidHostStatus.authenticationInvalid
            : connected
            ? status
            : AndroidHostStatus.offline
      : AndroidHostStatus.offline;

  @override
  Stream<AndroidHostStatusChange> get statusChanges => _statusChanges.stream;

  @override
  Future<Map<String, Object?>> call(
    String hostId,
    String method,
    Map<String, Object?> params, {
    bool sideEffect = false,
  }) async {
    expect(hostId, _hostId);
    methods.add(method);
    if (sideEffect) sideEffectCalls.add(method);
    if (method == 'run.invoke') {
      invokeOperationId = params['operationId'] as String;
    }
    if (method == 'run.lookupOperation') {
      lookupOperationId = params['operationId'] as String;
    }
    if (rpcFailureMethod == method) {
      status = rpcFailureStatus ?? status;
      throw AndroidHostRpcException(rpcFailureCode);
    }
    switch (method) {
      case 'connection.list':
        return {
          'connections': [
            const Connection(
              id: ConnectionId('mac-cli'),
              kind: ConnectionKind.cli,
              label: 'Music CLI',
              location: 'Mac 本机 CLI',
            ).toJson(),
          ],
        };
      case 'capability.search':
        return {
          'capabilities': [hostCapability.toJson()],
        };
      case 'run.invoke':
        lastInvocationCapability = (params['capability']! as Map)
            .cast<String, Object?>();
        return {'run': const RunHandle(RunId('mac-run-1')).toJson()};
      case 'run.lookupOperation':
        return {'run': const RunHandle(RunId('mac-run-1')).toJson()};
      case 'run.subscribe':
        _notifications.add({
          'jsonrpc': '2.0',
          'method': 'run.event',
          'params': {
            'subscriptionId': 'sub-opaque',
            'sequence': 3,
            'event': RunEvent(
              runId: const RunId('mac-run-1'),
              sequence: 3,
              state: RunState.succeeded,
              occurredAt: DateTime.now().toUtc(),
              blocks: const [ResultBlock(ResultKind.text, 'done on Mac')],
            ).toJson(),
          },
        });
        return {
          'subscriptionId': 'sub-opaque',
          'runId': {'value': 'mac-run-1'},
        };
      case 'run.listRecent':
        return {
          'runs': [for (final run in recentRuns) run.toJson()],
        };
      case 'account.read':
        lastAccountConnectionId = params['connectionId']! as String;
        return {
          'snapshot': {'state': 'signedIn', 'nickname': 'listener'},
        };
      case 'account.beginLogin':
        lastAccountConnectionId = params['connectionId']! as String;
        return {
          'terminalId': 'terminal-account-1',
          'sessionId': 'terminal-account-1',
        };
      case 'account.waitLogin':
        lastAccountSessionId = params['sessionId']! as String;
        return {'exitCode': 0};
      case 'account.logout':
        return {
          'snapshot': {'state': 'signedOut'},
        };
      case 'terminal.open':
        lastTerminalOpen = Map.unmodifiable(params);
        return {'terminalId': 'terminal-cli-1', 'sessionId': 'terminal-cli-1'};
      case 'terminal.subscribe':
        final terminalId = params['terminalId']! as String;
        final subscriptionId = 'sub-$terminalId';
        _notifications.add({
          'jsonrpc': '2.0',
          'method': 'terminal.event',
          'params': {
            'subscriptionId': subscriptionId,
            'sequence': 0,
            'event': {
              'terminalId': terminalId,
              'sequence': 0,
              'kind': 'output',
              'text': 'ready:$terminalId',
            },
          },
        });
        return {'subscriptionId': subscriptionId, 'terminalId': terminalId};
      case 'setup.adapters':
        return {
          'adapters': [
            {
              'id': 'netease-music',
              'label': '网易云音乐',
              'kind': 'cli',
              'fields': [
                {
                  'key': 'appId',
                  'label': 'App ID',
                  'kind': 'text',
                  'required': true,
                  'readFileContent': false,
                },
                {
                  'key': 'privateKey',
                  'label': 'Private Key',
                  'kind': 'secret',
                  'required': true,
                  'readFileContent': true,
                },
              ],
              'defaultLabel': invalidAdapterOptionalField ? 42 : '网易云音乐',
              'description': '在 Mac Host 配置',
              'showGenericCliFields': false,
              'autoDetectExecutable': true,
            },
            for (final adapter in [
              ('cli', '自定义 CLI', 'cli', true),
              ('mcp-stdio', 'stdio MCP', 'mcpStdio', true),
              ('mcp-http', 'HTTP MCP', 'mcpHttp', false),
            ])
              {
                'id': adapter.$1,
                'label': adapter.$2,
                'kind': adapter.$3,
                'fields': <Object?>[],
                'showGenericCliFields': adapter.$4,
                'autoDetectExecutable': false,
              },
          ],
        };
      case 'setup.resolveExecutable':
        return {
          'detected': true,
          'executableRef': 'opaque-executable-ref',
          'displayLocation': 'Mac 主机 · CLI 程序',
          'expiresAt': DateTime.now()
              .add(const Duration(minutes: 10))
              .toUtc()
              .toIso8601String(),
        };
      case 'setup.test':
        lastSetupTestDraft = (params['draft']! as Map).cast<String, Object?>();
        return {
          'canSave': true,
          'draftHandle': 'opaque-setup-draft',
          'checks': [
            {'label': '程序检查', 'status': 'passed', 'detail': '检查通过。'},
          ],
        };
      case 'setup.save':
        if (failSetupSave) throw const AndroidHostRpcException(-32004);
        return {
          'connectionId': 'mac-custom-cli',
          'kind': 'cli',
          'label': 'Custom CLI',
          'status': 'ready',
          'executionLocation': 'Mac 主机',
        };
      case 'setup.discard':
        return const {'discarded': true};
      default:
        return const {};
    }
  }

  @override
  Stream<Map<String, Object?>> watchNotifications(String hostId) =>
      _notifications.stream;

  @override
  Future<AndroidHostPairingReceipt> requestPairing({
    required AndroidHostInvitation invitation,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<AndroidPairedHost> completePairing({
    required AndroidHostInvitation invitation,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<AndroidPairedHost> connect(String hostId) =>
      throw UnimplementedError();

  @override
  Future<void> disconnect(String hostId) async {
    connected = false;
    status = AndroidHostStatus.offline;
    _statusChanges.add(
      AndroidHostStatusChange(hostId, AndroidHostStatus.offline),
    );
  }

  void revokeAuthorization() {
    connected = false;
    authorizationRevoked = true;
    _statusChanges.add(
      AndroidHostStatusChange(_hostId, AndroidHostStatus.authenticationInvalid),
    );
  }

  @override
  Future<void> remove(String hostId) async => disconnect(hostId);

  @override
  Future<AndroidHostIdentityRotationResult> rotateDeviceIdentity() async =>
      const AndroidHostIdentityRotationResult(
        deviceId: 'device-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        localHostRecordsCleared: true,
      );

  @override
  Future<void> dispose() async {
    await _notifications.close();
    await _statusChanges.close();
  }
}
