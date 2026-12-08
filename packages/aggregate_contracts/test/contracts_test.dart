import 'dart:convert';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:test/test.dart';

void main() {
  test('execution target preserves host identity and migrates old records', () {
    final host = ExecutionTarget.host('paired-mac-1');
    final spec = ConnectionSpec(
      kind: ConnectionKind.cli,
      label: 'Host CLI',
      executable: '/usr/bin/git',
      executionTarget: host,
    );
    final restored = ConnectionSpec.fromJson(
      jsonDecode(jsonEncode(spec.toJson())),
    );
    expect(restored.executionTarget.kind, ExecutionTargetKind.host);
    expect(restored.executionTarget.hostId, 'paired-mac-1');
    expect(
      ConnectionSpec.fromJson({
        'kind': 'mcpHttp',
        'label': 'Old connection',
        'url': 'https://example.invalid/mcp',
      }).executionTarget.kind,
      ExecutionTargetKind.device,
    );
    expect(
      () => ExecutionTarget.fromJson({'kind': 'host'}),
      throwsFormatException,
    );
    expect(
      () => ExecutionTarget.fromJson({'kind': 'device', 'hostId': 'mac'}),
      throwsFormatException,
    );
    expect(() => ExecutionTarget.host('../mac'), throwsFormatException);
  });

  test('npm package contract only accepts exact registry package versions', () {
    const spec = NpmPackageSpec(
      name: '@music163/ncm-cli',
      version: '0.2.0-beta.1+build.5',
    );
    final restored = NpmPackageSpec.fromJson(
      jsonDecode(jsonEncode(spec.toJson())),
    );
    expect(restored.name, spec.name);
    expect(restored.version, spec.version);

    for (final version in ['latest', '^1.2.3', '1.2', '01.2.3', '1.2.3-01']) {
      expect(
        () => NpmPackageSpec(name: 'package', version: version).toJson(),
        throwsFormatException,
        reason: 'reject non-exact or invalid npm version $version',
      );
    }
    for (final name in ['../package', 'Package', '@scope/', 'https://x/y']) {
      expect(
        () => NpmPackageSpec(name: name, version: '1.2.3').toJson(),
        throwsFormatException,
        reason: 'reject non-registry package name $name',
      );
    }
  });

  test(
    'installed npm bins use opaque ids and pathless connection references',
    () {
      const installed = InstalledNpmPackage(
        id: NpmPackageId('pkg_4fd9'),
        spec: NpmPackageSpec(name: 'semver', version: '7.8.6'),
        bins: ['semver'],
      );
      final restoredPackage = InstalledNpmPackage.fromJson(
        jsonDecode(jsonEncode(installed.toJson())),
      );
      expect(restoredPackage.id.value, 'pkg_4fd9');
      expect(restoredPackage.bins, ['semver']);

      final spec = ConnectionSpec(
        kind: ConnectionKind.mcpStdio,
        label: 'Local package server',
        arguments: const ['--stdio'],
        npmCli: const NpmCliReference(
          packageId: NpmPackageId('pkg_4fd9'),
          bin: 'semver',
        ),
      );
      final encoded = spec.toJson();
      expect(encoded.containsKey('executable'), isFalse);
      expect(encoded.containsKey('workingDirectory'), isFalse);
      final restoredSpec = ConnectionSpec.fromJson(
        jsonDecode(jsonEncode(encoded)),
      );
      expect(restoredSpec.npmCli?.packageId.value, 'pkg_4fd9');
      expect(restoredSpec.npmCli?.bin, 'semver');
      expect(restoredSpec.arguments, ['--stdio']);

      expect(
        () => NpmCliReference(
          packageId: const NpmPackageId('pkg_4fd9'),
          bin: '../semver',
        ).toJson(),
        throwsFormatException,
      );
      expect(
        () => ConnectionSpec(
          kind: ConnectionKind.cli,
          label: 'Mixed path and package',
          executable: '/tmp/semver',
          npmCli: const NpmCliReference(
            packageId: NpmPackageId('pkg_4fd9'),
            bin: 'semver',
          ),
        ).toJson(),
        throwsFormatException,
      );
      expect(
        () => ConnectionSpec.fromJson({
          'kind': 'cli',
          'label': 'Persisted mixed path and package',
          'executable': '/tmp/semver',
          'npmCli': {
            'schemaVersion': 1,
            'packageId': {'value': 'pkg_4fd9'},
            'bin': 'semver',
          },
        }),
        throwsFormatException,
      );
      expect(
        () => ConnectionSpec(
          kind: ConnectionKind.cli,
          label: 'Remote managed package',
          executionTarget: ExecutionTarget.host('paired-mac-1'),
          npmCli: const NpmCliReference(
            packageId: NpmPackageId('pkg_4fd9'),
            bin: 'semver',
          ),
        ).toJson(),
        throwsFormatException,
      );
      expect(
        ConnectionSpec.fromJson({
          'kind': 'cli',
          'label': 'Existing executable',
          'executable': '/usr/bin/git',
        }).npmCli,
        isNull,
      );
    },
  );

  test('npm cleanup warning round-trips and rejects invalid contexts', () {
    final event = NpmPackageOperationEvent(
      id: const NpmPackageOperationId('remove-1'),
      kind: NpmPackageOperationKind.remove,
      sequence: 1,
      state: NpmPackageOperationState.succeeded,
      occurredAt: DateTime.utc(2026),
      cleanupPending: true,
    );
    expect(
      NpmPackageOperationEvent.fromJson(event.toJson()).cleanupPending,
      isTrue,
    );
    final legacy = {...event.toJson()}..remove('cleanupPending');
    expect(NpmPackageOperationEvent.fromJson(legacy).cleanupPending, isFalse);
    expect(
      () => NpmPackageOperationEvent.fromJson({
        ...legacy,
        'cleanupPending': 'true',
      }),
      throwsFormatException,
    );
    expect(
      () => NpmPackageOperationEvent.fromJson({
        ...event.toJson(),
        'state': 'running',
      }),
      throwsFormatException,
    );
  });

  test(
    'npm package operations preserve cancelable terminal state and receipt',
    () {
      const installed = InstalledNpmPackage(
        id: NpmPackageId('pkg_4fd9'),
        spec: NpmPackageSpec(name: 'semver', version: '7.8.6'),
        bins: ['semver'],
      );
      final event = NpmPackageOperationEvent(
        id: const NpmPackageOperationId('op-1'),
        kind: NpmPackageOperationKind.install,
        sequence: 2,
        state: NpmPackageOperationState.succeeded,
        occurredAt: DateTime.utc(2026, 12, 4),
        phase: 'promoted',
        installedPackage: installed,
      );
      final restored = NpmPackageOperationEvent.fromJson(
        jsonDecode(jsonEncode(event.toJson())),
      );
      expect(restored.state, NpmPackageOperationState.succeeded);
      expect(restored.installedPackage?.spec.version, '7.8.6');

      expect(
        () => NpmPackageOperationEvent.fromJson({
          'id': {'value': 'op-2'},
          'kind': 'install',
          'sequence': 0,
          'state': 'succeeded',
          'occurredAt': '2026-12-04T00:00:00.000Z',
        }),
        throwsFormatException,
      );
      expect(
        () => NpmPackageOperationEvent.fromJson({
          'id': {'value': 'op-3'},
          'kind': 'install',
          'sequence': 1,
          'state': 'outcomeUnknown',
          'occurredAt': '2026-12-04T00:00:00.000Z',
        }),
        throwsFormatException,
      );
    },
  );

  test('runtime features describe an HTTP-only execution surface', () {
    final restored = RuntimeFeatures.fromJson(
      jsonDecode(jsonEncode(RuntimeFeatures.httpOnly.toJson())),
    );
    expect(restored.canAdd(ConnectionKind.mcpHttp), isTrue);
    expect(restored.canAdd(ConnectionKind.cli), isFalse);
    expect(restored.canAdd(ConnectionKind.mcpStdio), isFalse);
    expect(restored.terminal, isFalse);
    expect(restored.localFilePreview, isFalse);
    expect(restored.localFileReveal, isFalse);
    expect(
      () => RuntimeFeatures.fromJson({
        ...RuntimeFeatures.httpOnly.toJson(),
        'connectionKinds': ['futureKind'],
      }),
      throwsFormatException,
    );
  });

  test('connection, capability and event survive JSON round trip', () {
    const connection = Connection(
      id: ConnectionId('76aaf452-0d77-4cda-a492-c2ebf037b81b'),
      kind: ConnectionKind.mcpHttp,
      label: 'Project MCP',
      location: 'https://example.invalid/mcp',
      protocolVersion: '2026-07-28',
    );
    final restoredConnection = Connection.fromJson(
      jsonDecode(jsonEncode(connection.toJson())),
    );
    expect(restoredConnection.id.value, connection.id.value);
    expect(restoredConnection.protocolVersion, '2026-07-28');

    final capability = Capability(
      id: CapabilityId(connection.id, CapabilityKind.mcpTool, 'add'),
      title: 'Add',
      description: 'Add integers',
      permission: PermissionLevel.read,
      inputSchema: {'type': 'object', 'properties': {}},
    );
    final restoredCapability = Capability.fromJson(
      jsonDecode(jsonEncode(capability.toJson())),
    );
    expect(restoredCapability.id.key, capability.id.key);
    expect(restoredCapability.permission, PermissionLevel.read);

    final event = RunEvent(
      runId: const RunId('run-1'),
      sequence: 3,
      state: RunState.succeeded,
      occurredAt: DateTime.utc(2026, 11, 9),
      blocks: const [
        ResultBlock(ResultKind.json, {'sum': 12}),
      ],
    );
    final restored = RunEvent.fromJson(jsonDecode(jsonEncode(event.toJson())));
    expect(restored.state, RunState.succeeded);
    expect(restored.blocks.single.value, {'sum': 12});
  });

  test('unknown enum and malformed event fail closed', () {
    final connection = {
      'id': {'value': 'one'},
      'kind': 'futureKind',
      'label': 'Unknown',
      'location': 'local',
      'status': 'ready',
    };
    expect(() => Connection.fromJson(connection), throwsFormatException);
    expect(
      () => RunEvent.fromJson({'state': 'running'}),
      throwsFormatException,
    );
  });

  test('resource, prompt, command and terminal contracts serialize', () {
    const connection = ConnectionId('source-one');
    const resourceId = CapabilityId(
      connection,
      CapabilityKind.mcpResource,
      'readme',
    );
    const promptId = CapabilityId(
      connection,
      CapabilityKind.mcpPrompt,
      'summary',
    );
    final resource = ResourceRef(
      resourceId,
      Uri.parse('memo://fixture/readme'),
    );
    expect(
      ResourceRef.fromJson(jsonDecode(jsonEncode(resource.toJson()))).uri,
      resource.uri,
    );
    expect(
      PromptRef.fromJson(
        jsonDecode(jsonEncode(const PromptRef(promptId).toJson())),
      ).capability.key,
      promptId.key,
    );
    const command = CliCommand(connection, ['status', '--short']);
    expect(
      CliCommand.fromJson(jsonDecode(jsonEncode(command.toJson()))).arguments,
      command.arguments,
    );
    expect(
      TerminalSession.fromJson(
        jsonDecode(jsonEncode(const TerminalSession('term-1').toJson())),
      ).id,
      'term-1',
    );
    expect(
      RunHandle.fromJson(
        jsonDecode(jsonEncode(const RunHandle(RunId('run-1')).toJson())),
      ).id.value,
      'run-1',
    );
    expect(
      SearchQuery.fromJson(
        jsonDecode(jsonEncode(const SearchQuery('').toJson())),
      ).text,
      '',
    );
  });

  test('preferences and music presentation survive serialization', () {
    const preferences = UserPreferences(
      appearance: AppearancePreference.dark,
      activityRetentionDays: 7,
      favoriteCapabilityKeys: ['source:cliAction:play'],
      preferredConnectionId: 'source',
    );
    final restored = UserPreferences.fromJson(
      jsonDecode(jsonEncode(preferences.toJson())),
    );
    expect(restored.appearance, AppearancePreference.dark);
    expect(restored.activityRetentionDays, 7);
    expect(restored.favoriteCapabilityKeys, ['source:cliAction:play']);
    expect(restored.preferredConnectionId, 'source');
    expect(
      UserPreferences.fromJson({
        'schemaVersion': 1,
        'appearance': 'system',
        'activityRetentionDays': 30,
        'favoriteCapabilityKeys': <String>[],
      }).preferredConnectionId,
      isNull,
    );
    const capability = Capability(
      id: CapabilityId(
        ConnectionId('source'),
        CapabilityKind.cliAction,
        'play',
      ),
      title: '播放歌曲',
      description: '音乐示例',
      permission: PermissionLevel.localControl,
      presentation: 'music.play',
    );
    expect(
      Capability.fromJson(jsonDecode(jsonEncode(capability.toJson())))
          .presentation,
      'music.play',
    );
  });
}
