import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:aggregate/platform/android/android_host_device_identity.dart';
import 'package:aggregate/platform/android/android_host_discovery.dart';
import 'package:aggregate/platform/android/android_host_manager.dart';
import 'package:aggregate/platform/android/android_host_pairing_client.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate/platform/android/android_runtime_store.dart';
import 'package:aggregate/platform/host/host_pairing_protocol.dart';
import 'package:aggregate/platform/macos/host/host_device_signature_verifier.dart';
import 'package:aggregate/platform/macos/host/host_operation_ledger.dart';
import 'package:aggregate/platform/macos/host/host_pairing_authority.dart';
import 'package:aggregate/platform/macos/host/host_runtime_rpc_dispatcher.dart';
import 'package:aggregate/platform/macos/host/host_setup_coordinator.dart';
import 'package:aggregate/platform/macos/host/host_setup_rpc_dispatcher.dart';
import 'package:aggregate/platform/macos/host/host_tls_identity.dart';
import 'package:aggregate/platform/macos/host/host_wss_transport.dart';
import 'package:aggregate/platform/macos/mac_runtime.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/revocable_http_mcp.dart';

void main() {
  const hostId = 'host-0123456789abcdef0123456789abcdef';
  const publicKeySpkiBase64 =
      'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEFzccygtE2fioNux4FgJ07FEIj5YlwLPF+2Dly7FntiLHhNLSRjORgAXdfE1J21cxZb+Ebce8Ub+e6oG8k5BNXQ==';

  late Directory directory;
  late HostWssTransport transport;
  late HostWssServices services;
  late _SandboxSetupPort setupPort;
  late HostSetupRpcDispatcher setupDispatcher;
  late FileHostOperationLedger ledger;
  late _NodeUnavailableRuntime nodeRuntime;
  late _FixtureAndroidIdentity fixtureIdentity;
  late AndroidHostPairingClient client;
  late String deviceId;
  late DateTime hostNow;
  _TcpTunnelProxy? proxy;
  AndroidHostManager? manager;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'aggregate-android-host-setup-e2e-',
    );
    manager = null;
    proxy = null;
    hostNow = DateTime.now().toUtc();
    final publicKey = base64Decode(publicKeySpkiBase64);
    deviceId = HostPairingProtocol.deviceIdForPublicKey(publicKey);
    final provider = _FixtureIdentityProvider(
      certificatePem: await File('test/fixtures/host_test_cert.pem')
          .readAsString(),
      privateKeyPem: await File('test/fixtures/host_test_key.pem')
          .readAsString(),
    );
    final identity = await HostTlsIdentityStore(provider: provider)
        .loadOrCreate();
    setupPort = _SandboxSetupPort();
    final coordinator = HostSetupCoordinator(
      setup: setupPort,
      random: Random(17),
    );
    final pairing = HostPairingAuthority(
      identity: identity,
      store: InMemoryHostPairingStore(),
      signatureVerifier: const _DigestSignatureVerifier(),
      setupCoordinator: coordinator,
      now: () => hostNow,
      random: Random(23),
      sessionIdleTimeout: const Duration(seconds: 30),
    );
    ledger = await FileHostOperationLedger.open(
      File('${directory.path}/operations.json'),
    );
    setupDispatcher = HostSetupRpcDispatcher(
      setup: coordinator,
      ledger: ledger,
      authorization: pairing,
    );
    nodeRuntime = _NodeUnavailableRuntime();
    final dispatcher = HostRuntimeRpcDispatcher(
      runtime: nodeRuntime,
      accounts: nodeRuntime,
      setupDispatcher: setupDispatcher,
      ledger: ledger,
      authorization: pairing,
      random: Random(41),
    );
    services = HostWssServices(
      identity: identity,
      pairing: pairing,
      dispatcher: dispatcher,
    );
    transport = _createTransport(services, 0);
    await transport.start();
    fixtureIdentity = _FixtureAndroidIdentity(
      AndroidHostPublicIdentity(deviceId: deviceId, publicKeySpki: publicKey),
    );
    client = AndroidHostPairingClient(
      identity: fixtureIdentity,
      random: Random(31),
    );
  });

  tearDown(() async {
    await manager?.dispose();
    await proxy?.close();
    await transport.stop();
    await directory.delete(recursive: true);
  });

  test('pairs over pinned WSS and completes an isolated setup save', () async {
    final issued = await transport.createInvitation();
    final invitation = AndroidHostInvitation.fromQrPayload(issued.qrPayload);
    expect(invitation.hostId, hostId);
    final receipt = await client.requestPairing(
      invitation: invitation,
      displayName: 'Android setup fixture',
    );
    expect(receipt.deviceId, deviceId);
    expect(receipt.confirmationCode, matches(RegExp(r'^\d{6}$')));

    await transport.approvePending(
      deviceId,
      scopes: const {HostGrantScope.connectionSetup},
    );
    final session = await client.authenticate(
      AndroidHostTarget.fromInvitation(invitation),
    );
    try {
      final adapters = await session.call('setup.adapters', const {});
      final adapterRows = adapters['adapters']! as List<Object?>;
      expect(
        adapterRows.cast<Map<String, Object?>>().map((row) => row['id']),
        contains('netease-music'),
      );

      final detected = await session.call('setup.detectExecutable', const {
        'adapterId': 'netease-music',
      });
      final executableRef = detected['executableRef']! as String;
      expect(detected['displayLocation'], 'Mac 主机 · ncm-cli');
      expect(jsonEncode(detected), isNot(contains(_SandboxSetupPort.path)));

      const secret = 'fixture-only-secret-value';
      final tested = await session.call('setup.test', {
        'operationId': 'android-setup-test',
        'draft': {
          'adapterId': 'netease-music',
          'label': 'Isolated music connection',
          'fieldValues': {'appId': 'fixture-app'},
          'executableRef': executableRef,
        },
        'secretValues': {'privateKey': secret},
      });
      expect(tested['canSave'], isTrue);
      expect(tested['draftHandle'], isA<String>());
      expect(jsonEncode(tested), isNot(contains(secret)));
      expect(jsonEncode(tested), isNot(contains(_SandboxSetupPort.path)));
      expect(setupPort.lastDraft?.values['privateKey'], secret);

      final saved = await session.call('setup.save', {
        'operationId': 'android-setup-save',
        'draftHandle': tested['draftHandle'],
      });
      expect(saved['connectionId'], 'fixture-connection');
      expect(saved['label'], 'Isolated music connection');
      expect(jsonEncode(saved), isNot(contains(_SandboxSetupPort.path)));
      expect(setupPort.saveCount, 1);
      expect(setupPort.discardedDrafts, isEmpty);
    } finally {
      await session.close();
    }
  });

  test(
    'reports WSS Host restart as offline and reconnects using saved endpoint',
    () async {
      final androidDirectory = Directory('${directory.path}/android-app')
        ..createSync();
      manager = AndroidHostManager(
        AndroidRuntimeStore(androidDirectory),
        pairingClient: client,
        discovery: const _NoopHostDiscovery(),
      );
      await manager!.load();
      final issued = await transport.createInvitation();
      final invitation = AndroidHostInvitation.fromQrPayload(issued.qrPayload);
      final savedPort = invitation.endpoints.single.uri.port;
      await manager!.requestPairing(
        invitation: invitation,
        displayName: 'Android WSS reconnect fixture',
      );
      await transport.approvePending(
        deviceId,
        scopes: const {HostGrantScope.readConnections},
      );
      await manager!.completePairing(
        invitation: invitation,
        displayName: 'Android WSS reconnect fixture',
      );
      expect(manager!.statusFor(hostId), AndroidHostStatus.online);

      final offlineChange = manager!.statusChanges.firstWhere(
        (change) =>
            change.hostId == hostId &&
            change.status == AndroidHostStatus.offline,
      );
      await transport.stop();
      await offlineChange.timeout(const Duration(seconds: 2));
      expect(manager!.isConnected(hostId), isFalse);
      expect(manager!.statusFor(hostId), AndroidHostStatus.offline);

      transport = _createTransport(services, savedPort);
      await transport.start();
      await manager!.connect(hostId);
      expect(manager!.statusFor(hostId), AndroidHostStatus.online);
      expect(manager!.isConnected(hostId), isTrue);
      expect(manager!.hosts.single.endpoints.single.uri.port, savedPort);
    },
  );

  test('automatically reconnects after an abrupt TCP tunnel drop', () async {
    final androidDirectory = Directory('${directory.path}/android-app')
      ..createSync();
    manager = AndroidHostManager(
      AndroidRuntimeStore(androidDirectory),
      pairingClient: client,
      discovery: const _NoopHostDiscovery(),
    );
    await manager!.load();

    final issued = await transport.createInvitation();
    final parsed = AndroidHostInvitation.fromQrPayload(issued.qrPayload);
    proxy = await _TcpTunnelProxy.start(
      targetPort: parsed.endpoints.single.uri.port,
    );
    final invitation = AndroidHostInvitation(
      hostId: parsed.hostId,
      certificateSha256: parsed.certificateSha256,
      nonce: parsed.nonce,
      expiresAt: parsed.expiresAt,
      endpoints: [
        AndroidHostEndpoint(
          Uri(
            scheme: 'wss',
            host: InternetAddress.loopbackIPv4.address,
            port: proxy!.port,
            path: '/host',
          ),
        ),
      ],
    );
    await manager!.requestPairing(
      invitation: invitation,
      displayName: 'Android abrupt disconnect fixture',
    );
    await transport.approvePending(
      deviceId,
      scopes: const {HostGrantScope.readConnections},
    );
    await manager!.completePairing(
      invitation: invitation,
      displayName: 'Android abrupt disconnect fixture',
    );
    expect(manager!.statusFor(hostId), AndroidHostStatus.online);

    final offlineChange = manager!.statusChanges.firstWhere(
      (change) =>
          change.hostId == hostId && change.status == AndroidHostStatus.offline,
    );
    final reconnected = manager!.statusChanges.firstWhere(
      (change) =>
          change.hostId == hostId && change.status == AndroidHostStatus.online,
    );
    await proxy!.dropActiveTunnels();
    await offlineChange.timeout(const Duration(seconds: 2));
    expect(manager!.isConnected(hostId), isFalse);
    expect(manager!.statusFor(hostId), AndroidHostStatus.offline);

    await reconnected.timeout(const Duration(seconds: 30));
    expect(manager!.statusFor(hostId), AndroidHostStatus.online);
    expect(manager!.isConnected(hostId), isTrue);
    expect(manager!.hosts.single.endpoints.single.uri.port, proxy!.port);
    final hello = await manager!.call(hostId, 'host.hello', const {
      'protocolVersion': 1,
    });
    expect(hello['hostId'], hostId);
  });

  test(
    'Android RuntimePort routes setup drafts through the paired Host',
    () async {
      final issued = await transport.createInvitation();
      final invitation = AndroidHostInvitation.fromQrPayload(issued.qrPayload);
      final androidDirectory = Directory('${directory.path}/android-app')
        ..createSync();
      final manager = AndroidHostManager(
        AndroidRuntimeStore(androidDirectory),
        pairingClient: client,
        discovery: const _NoopHostDiscovery(),
      );
      final runtime = await AndroidRuntimePort.open(
        dataDirectory: androidDirectory,
        hostManager: manager,
      );
      try {
        await manager.requestPairing(
          invitation: invitation,
          displayName: 'Android RuntimePort fixture',
        );
        await transport.approvePending(
          deviceId,
          scopes: const {HostGrantScope.connectionSetup},
        );
        await manager.completePairing(
          invitation: invitation,
          displayName: 'Android RuntimePort fixture',
        );

        final target = ExecutionTarget.host(hostId);
        final targets = await runtime.listSetupTargets();
        expect(targets.last.target, target);
        expect(targets.last.selectable, isTrue);
        final setup = await runtime.setupForTarget(target);
        expect(setup.connectionAdapters.map((adapter) => adapter.id), [
          'netease-music',
        ]);
        final executable =
            await (setup as ConnectionSetupExecutableSelectionPort)
                .detectExecutableSelection('netease-music');
        expect(executable?.displayLocation, 'Mac 主机 · ncm-cli');
        expect(executable?.path, isNull);

        const secret = 'runtime-port-fixture-secret';
        final report = await setup.testConnectionSetup(
          ConnectionSetupDraft(
            adapterId: 'netease-music',
            executableReference: executable!.reference,
            values: const {'appId': 'fixture-app', 'privateKey': secret},
            spec: ConnectionSpec(
              kind: ConnectionKind.cli,
              label: 'RuntimePort fixture connection',
              executionTarget: target,
            ),
          ),
        );
        expect(report.canSave, isTrue);
        expect(report.checks.map((check) => check.label), ['程序检查', '账号登录']);
        expect(setupPort.lastDraft?.values['privateKey'], secret);
        expect(
          jsonEncode({
            'canSave': report.canSave,
            'draftId': report.draftId,
            'checks': [
              for (final check in report.checks)
                {'label': check.label, 'detail': check.detail},
            ],
          }),
          isNot(contains(secret)),
        );

        final saved = await setup.saveConnectionSetup(report.draftId);
        expect(saved.id.value, 'remote:$hostId:fixture-connection');
        expect(saved.executionTarget, target);
        expect(saved.location, 'Mac Host');
        expect(setupPort.saveCount, 1);
      } finally {
        await runtime.dispose();
      }
    },
  );

  for (final status in [HttpStatus.unauthorized, HttpStatus.forbidden]) {
    test(
      'Mac HTTP MCP $status after a successful call reaches Android over WSS',
      () async {
        final mcp = await RevocableHttpMcp.start();
        addTearDown(() => mcp.server.close(force: true));
        final mac = await MacRuntime.open(
          dataDirectory: Directory('${directory.path}/mac'),
          credentialStore: TestMcpCredentials(),
        );
        addTearDown(mac.dispose);
        final conn = await mac.addConnection(
          ConnectionSpec(
            kind: ConnectionKind.mcpHttp,
            label: '本机天气测试',
            url: mcp.url,
            authToken: RevocableHttpMcp.token,
          ),
        );
        expect(conn.status, ConnectionStatus.ready, reason: conn.diagnostic);
        await transport.stop();
        services = HostWssServices(
          identity: services.identity,
          pairing: services.pairing,
          dispatcher: HostRuntimeRpcDispatcher(
            runtime: mac,
            accounts: mac,
            setupDispatcher: setupDispatcher,
            ledger: ledger,
            authorization: services.pairing,
          ),
        );
        transport = _createTransport(services, 0);
        await transport.start();
        final paired = await _pairAndroidRuntime(
          directory: directory,
          transport: transport,
          client: client,
          services: services,
          deviceId: deviceId,
          displayName: 'MCP auth fixture',
          connectionPermissions: {
            conn.id.value: {
              PermissionLevel.read,
              PermissionLevel.externalWrite,
            },
          },
        );
        addTearDown(paired.runtime.dispose);
        final android = paired.runtime;
        expect((await android.listConnections()).single.label, '本机天气测试');
        final tool = (await android.searchCapabilities(
          const SearchQuery('weather_echo'),
        )).single;
        expect(tool.inputSchema['required'], ['city']);
        Future<RunEvent> invoke() async {
          final handle = await android.invoke(tool.id, {
            'city': '杭州',
          }, permissionGranted: true);
          return android
              .watchRun(handle.id)
              .firstWhere(
                (e) => e.state == RunState.succeeded || e.failure != null,
              )
              .timeout(const Duration(seconds: 6));
        }

        final success = await invoke();
        expect(
          success.state,
          RunState.succeeded,
          reason: success.failure?.message,
        );
        expect(jsonEncode(success.toJson()), contains('杭州'));
        mcp.callStatus = status;
        final rejected = await invoke();
        expect(rejected.state, RunState.outcomeUnknown);
        expect(rejected.failure?.code, RuntimeErrorCode.outcomeUnknown);
        expect(rejected.failure?.phase, 'call');
        expect(
          rejected.failure?.message,
          contains(status == HttpStatus.unauthorized ? '认证' : '权限'),
        );
        expect(
          jsonEncode(rejected.toJson()),
          isNot(contains(RevocableHttpMcp.privateBody)),
        );
        expect(
          jsonEncode(rejected.toJson()),
          isNot(contains(RevocableHttpMcp.token)),
        );
        expect(mcp.toolCalls, 2);
      },
    );
  }

  test('maps a Node-unavailable run.event through loopback WSS', () async {
    final paired = await _pairAndroidRuntime(
      directory: directory,
      transport: transport,
      client: client,
      services: services,
      deviceId: deviceId,
      displayName: 'Android WSS Node error fixture',
    );
    try {
      final capabilities = await paired.runtime.searchCapabilities(
        const SearchQuery('Node unavailable'),
      );
      expect(capabilities, hasLength(1));

      final handle = await paired.runtime.invoke(
        capabilities.single.id,
        const {},
      );
      final failed = await paired.runtime
          .watchRun(handle.id)
          .firstWhere((event) => event.state == RunState.failed)
          .timeout(const Duration(seconds: 5));

      expect(failed.failure?.code, RuntimeErrorCode.executableMissing);
      expect(failed.failure?.phase, 'spawn');
      expect(nodeRuntime.invokeCount, 1);
    } finally {
      await paired.runtime.dispose();
    }
  });

  test(
    'WSS grant denial reaches Android without invoking Host runtime',
    () async {
      final paired = await _pairAndroidRuntime(
        directory: directory,
        transport: transport,
        client: client,
        services: services,
        deviceId: deviceId,
        displayName: 'Android WSS grant denial fixture',
      );
      try {
        final capabilities = await paired.runtime.searchCapabilities(
          const SearchQuery('External write'),
        );
        expect(capabilities, hasLength(1));
        expect(capabilities.single.permission, PermissionLevel.externalWrite);

        final handle = await paired.runtime.invoke(
          capabilities.single.id,
          const {},
          permissionGranted: true,
        );
        final failed = await paired.runtime
            .watchRun(handle.id)
            .firstWhere((event) => event.state == RunState.failed)
            .timeout(const Duration(seconds: 5));

        expect(failed.failure?.code, RuntimeErrorCode.permissionDenied);
        expect(failed.failure?.message, contains('拒绝'));
        expect(nodeRuntime.invokeCount, 0);
        expect(
          paired.manager.statusFor(hostId),
          AndroidHostStatus.permissionDenied,
        );
      } finally {
        await paired.runtime.dispose();
      }
    },
  );

  test(
    'invalid WSS device signature maps to authentication recovery',
    () async {
      final paired = await _pairAndroidRuntime(
        directory: directory,
        transport: transport,
        client: client,
        services: services,
        deviceId: deviceId,
        displayName: 'Android WSS invalid signature fixture',
      );
      try {
        final capabilities = await paired.runtime.searchCapabilities(
          const SearchQuery('Node unavailable'),
        );
        expect(capabilities, hasLength(1));

        fixtureIdentity.corruptSignatures = true;
        final handle = await paired.runtime.invoke(
          capabilities.single.id,
          const {},
        );
        final failed = await paired.runtime
            .watchRun(handle.id)
            .firstWhere((event) => event.state == RunState.failed)
            .timeout(const Duration(seconds: 5));

        expect(failed.failure?.code, RuntimeErrorCode.authenticationRequired);
        expect(failed.failure?.message, contains('认证失效'));
        expect(
          paired.manager.statusFor(hostId),
          AndroidHostStatus.authenticationInvalid,
        );
        expect(nodeRuntime.invokeCount, 0);
      } finally {
        await paired.runtime.dispose();
      }
    },
  );

  test(
    'concurrent expired-session calls retain authentication status on close',
    () async {
      final paired = await _pairAndroidRuntime(
        directory: directory,
        transport: transport,
        client: client,
        services: services,
        deviceId: deviceId,
        displayName: 'Android WSS concurrent expiry fixture',
        disableReconnect: true,
      );
      try {
        await paired.runtime.searchCapabilities(
          const SearchQuery('Node unavailable'),
        );
        hostNow = hostNow.add(const Duration(seconds: 31));

        Future<Object> capture(Future<Map<String, Object?>> request) async {
          try {
            return await request;
          } on Object catch (error) {
            return error;
          }
        }

        final results = await Future.wait([
          capture(paired.manager.call(hostId, 'host.status', const {})),
          capture(paired.manager.call(hostId, 'host.status', const {})),
        ]).timeout(const Duration(seconds: 5));

        expect(
          results.whereType<AndroidHostRpcException>().map(
            (error) => error.code,
          ),
          contains(-32013),
        );
        expect(
          paired.manager.statusFor(hostId),
          AndroidHostStatus.authenticationInvalid,
        );
        expect(paired.manager.isConnected(hostId), isFalse);
      } finally {
        await paired.runtime.dispose();
      }
    },
  );

  test(
    'expired WSS session maps to Android authentication recovery state',
    () async {
      final paired = await _pairAndroidRuntime(
        directory: directory,
        transport: transport,
        client: client,
        services: services,
        deviceId: deviceId,
        displayName: 'Android WSS expired session fixture',
      );
      try {
        final capabilities = await paired.runtime.searchCapabilities(
          const SearchQuery('Node unavailable'),
        );
        expect(capabilities, hasLength(1));

        hostNow = hostNow.add(const Duration(seconds: 31));
        final handle = await paired.runtime.invoke(
          capabilities.single.id,
          const {},
        );
        final failed = await paired.runtime
            .watchRun(handle.id)
            .firstWhere((event) => event.state == RunState.failed)
            .timeout(const Duration(seconds: 5));

        expect(failed.failure?.code, RuntimeErrorCode.authenticationRequired);
        expect(failed.failure?.message, contains('认证失效'));
        expect(
          paired.manager.statusFor(hostId),
          AndroidHostStatus.authenticationInvalid,
        );
        expect(nodeRuntime.invokeCount, 0);
      } finally {
        await paired.runtime.dispose();
      }
    },
  );

  test(
    'expired WSS session keeps an unacknowledged run outcome unknown',
    () async {
      final boundedClient = AndroidHostPairingClient(
        identity: fixtureIdentity,
        random: Random(37),
        rpcTimeout: const Duration(seconds: 2),
      );
      final paired = await _pairAndroidRuntime(
        directory: directory,
        transport: transport,
        client: boundedClient,
        services: services,
        deviceId: deviceId,
        displayName: 'Android WSS expired-session uncertainty fixture',
        disableReconnect: true,
      );
      try {
        final capabilities = await paired.runtime.searchCapabilities(
          const SearchQuery('Node unavailable'),
        );
        expect(capabilities, hasLength(1));

        hostNow = hostNow.add(const Duration(seconds: 31));
        await expectLater(
          paired.manager.call(hostId, 'host.status', const {}),
          throwsA(
            isA<AndroidHostRpcException>().having(
              (error) => error.code,
              'code',
              -32013,
            ),
          ),
        );
        expect(
          paired.manager.statusFor(hostId),
          AndroidHostStatus.authenticationInvalid,
        );

        final handle = await paired.runtime.invoke(
          capabilities.single.id,
          const {},
        );
        final terminal = await paired.runtime
            .watchRun(handle.id)
            .firstWhere(
              (event) =>
                  event.state == RunState.failed ||
                  event.state == RunState.outcomeUnknown,
            )
            .timeout(const Duration(seconds: 5));

        expect(terminal.state, RunState.outcomeUnknown);
        expect(terminal.failure?.code, RuntimeErrorCode.outcomeUnknown);
        expect(terminal.failure?.message, contains('结果未知'));
        expect(
          paired.manager.statusFor(hostId),
          AndroidHostStatus.outcomeUnknown,
        );
        expect(nodeRuntime.invokeCount, 0);
      } finally {
        await paired.runtime.dispose();
      }
    },
  );

  test('expired WSS session reconnects for a subsequent RPC', () async {
    final paired = await _pairAndroidRuntime(
      directory: directory,
      transport: transport,
      client: client,
      services: services,
      deviceId: deviceId,
      displayName: 'Android WSS expired-session reconnect fixture',
    );
    try {
      await paired.runtime.searchCapabilities(
        const SearchQuery('Node unavailable'),
      );
      final authenticationFailure = paired.manager.statusChanges.firstWhere(
        (change) =>
            change.hostId == hostId &&
            change.status == AndroidHostStatus.authenticationInvalid,
      );
      final reconnected = paired.manager.statusChanges.firstWhere(
        (change) =>
            change.hostId == hostId &&
            change.status == AndroidHostStatus.online,
      );
      hostNow = hostNow.add(const Duration(seconds: 31));

      await expectLater(
        paired.manager.call(hostId, 'host.status', const {}),
        throwsA(
          isA<AndroidHostRpcException>().having(
            (error) => error.code,
            'code',
            -32013,
          ),
        ),
      );
      await authenticationFailure.timeout(const Duration(seconds: 5));
      await reconnected.timeout(const Duration(seconds: 10));
      expect(paired.manager.statusFor(hostId), AndroidHostStatus.online);
      expect(paired.manager.isConnected(hostId), isTrue);

      final hello = await paired.manager.call(hostId, 'host.hello', const {
        'protocolVersion': 1,
      });
      expect(hello['hostId'], hostId);
      expect(nodeRuntime.invokeCount, 0);
    } finally {
      await paired.runtime.dispose();
    }
  });

  test('offline Host is rejected before remote run.invoke dispatch', () async {
    final paired = await _pairAndroidRuntime(
      directory: directory,
      transport: transport,
      client: client,
      services: services,
      deviceId: deviceId,
      displayName: 'Android WSS offline preflight fixture',
    );
    try {
      final capabilities = await paired.runtime.searchCapabilities(
        const SearchQuery('Node unavailable'),
      );
      expect(capabilities, hasLength(1));
      final offlineChange = paired.manager.statusChanges.firstWhere(
        (change) =>
            change.hostId == hostId &&
            change.status == AndroidHostStatus.offline,
      );
      await transport.stop();
      await offlineChange.timeout(const Duration(seconds: 2));

      final handle = await paired.runtime.invoke(
        capabilities.single.id,
        const {},
      );
      final failed = await paired.runtime
          .watchRun(handle.id)
          .firstWhere((event) => event.state == RunState.failed)
          .timeout(const Duration(seconds: 5));

      expect(failed.failure?.code, RuntimeErrorCode.connectionFailed);
      expect(failed.failure?.message, contains('离线'));
      expect(nodeRuntime.invokeCount, 0);
    } finally {
      await paired.runtime.dispose();
    }
  });
}

Future<({AndroidHostManager manager, AndroidRuntimePort runtime})>
_pairAndroidRuntime({
  required Directory directory,
  required HostWssTransport transport,
  required AndroidHostPairingClient client,
  required HostWssServices services,
  required String deviceId,
  required String displayName,
  bool disableReconnect = false,
  Map<String, Set<PermissionLevel>> connectionPermissions = const {},
}) async {
  final androidDirectory = Directory('${directory.path}/android-runtime')
    ..createSync();
  final manager = AndroidHostManager(
    AndroidRuntimeStore(androidDirectory),
    pairingClient: client,
    discovery: const _NoopHostDiscovery(),
    reconnectDelays: disableReconnect
        ? const []
        : const [
            Duration(seconds: 1),
            Duration(seconds: 2),
            Duration(seconds: 4),
            Duration(seconds: 8),
            Duration(seconds: 16),
          ],
  );
  await manager.load();
  final runtime = await AndroidRuntimePort.open(
    dataDirectory: androidDirectory,
    hostManager: manager,
  );
  final invitationResult = await transport.createInvitation();
  final invitation = AndroidHostInvitation.fromQrPayload(
    invitationResult.qrPayload,
  );
  await manager.requestPairing(
    invitation: invitation,
    displayName: displayName,
  );
  await services.pairing.approvePending(
    deviceId,
    scopes: const {HostGrantScope.readConnections},
    connectionPermissions: connectionPermissions,
  );
  await manager.completePairing(
    invitation: invitation,
    displayName: displayName,
  );
  return (manager: manager, runtime: runtime);
}

final class _NodeUnavailableRuntime
    implements RuntimePort, ConnectionAccountPort {
  static const _connectionId = ConnectionId('fixture-cli');
  static const _capability = Capability(
    id: CapabilityId(
      _connectionId,
      CapabilityKind.cliCommand,
      'node-unavailable',
    ),
    title: 'Node unavailable fixture',
    description: 'A deterministic test event for the remote run stream.',
    permission: PermissionLevel.read,
  );
  static const _externalWriteCapability = Capability(
    id: CapabilityId(_connectionId, CapabilityKind.cliAction, 'external-write'),
    title: 'External write fixture',
    description: 'A capability which the paired device was not granted.',
    permission: PermissionLevel.externalWrite,
  );

  var invokeCount = 0;

  @override
  bool get isPreview => false;

  @override
  RuntimeFeatures get features => RuntimeFeatures.localDesktop;

  @override
  List<String> get startupNotices => const [];

  @override
  Future<List<Connection>> listConnections() async => const [
    Connection(
      id: _connectionId,
      kind: ConnectionKind.cli,
      label: 'Node error fixture',
      location: '/fixture/bin/node',
    ),
  ];

  @override
  Future<List<Capability>> searchCapabilities(SearchQuery query) async {
    final text = query.text.trim().toLowerCase();
    return [
      for (final capability in const [_capability, _externalWriteCapability])
        if (text.isEmpty || capability.title.toLowerCase().contains(text))
          capability,
    ];
  }

  @override
  Future<RunHandle> invoke(
    CapabilityId id,
    JsonMap arguments, {
    bool permissionGranted = false,
  }) async {
    invokeCount++;
    return const RunHandle(RunId('node-unavailable-fixture-run'));
  }

  @override
  Stream<RunEvent> watchRun(RunId id) => Stream.value(
    RunEvent(
      runId: id,
      sequence: 1,
      state: RunState.failed,
      occurredAt: DateTime.utc(2026, 12, 3),
      failure: const RuntimeFailure(
        RuntimeErrorCode.executableMissing,
        '无法启动程序，请检查路径和权限',
        phase: 'spawn',
      ),
    ),
  );

  @override
  Future<List<RunSummary>> listRecentRuns() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HostWssTransport _createTransport(
  HostWssServices services,
  int requestedPort,
) => HostWssTransport(
  loadServices: () async => services,
  bindAddressProvider: const _LoopbackAddressProvider(),
  bonjourPublisher: const NoopHostBonjourPublisher(),
  requestedPort: requestedPort,
);

final class _FixtureAndroidIdentity implements AndroidHostIdentityPort {
  _FixtureAndroidIdentity(this.identity);

  final AndroidHostPublicIdentity identity;
  var corruptSignatures = false;

  @override
  Future<AndroidHostPublicIdentity> loadOrCreate() async => identity;

  @override
  Future<AndroidHostPublicIdentity> rotate() async => identity;

  @override
  Future<Uint8List> sign(Uint8List message) async {
    final signature = Uint8List.fromList(sha256.convert(message).bytes);
    if (corruptSignatures) signature[0] ^= 0xff;
    return signature;
  }
}

final class _SandboxSetupPort implements ConnectionSetupPort {
  static const path = '/isolated-host/bin/ncm-cli';

  ConnectionSetupDraft? lastDraft;
  var saveCount = 0;
  final discardedDrafts = <String>[];

  @override
  List<ConnectionAdapter> get connectionAdapters => const [
    ConnectionAdapter(
      id: 'netease-music',
      label: '网易云音乐',
      kind: ConnectionKind.cli,
      fields: [
        SetupField(key: 'appId', label: 'App ID'),
        SetupField(
          key: 'privateKey',
          label: 'Private Key',
          kind: SetupFieldKind.secret,
        ),
      ],
      autoDetectExecutable: true,
      showGenericCliFields: false,
    ),
  ];

  @override
  Future<String?> detectExecutable(String adapterId) async =>
      adapterId == 'netease-music' ? path : null;

  @override
  Future<ConnectionSetupReport> testConnectionSetup(
    ConnectionSetupDraft draft,
  ) async {
    lastDraft = draft;
    return const ConnectionSetupReport(
      draftId: 'isolated-runtime-draft',
      checks: [
        SetupCheck('程序检查', SetupCheckStatus.passed, path),
        SetupCheck(
          '账号登录',
          SetupCheckStatus.actionRequired,
          'Sign-in is a separate step.',
        ),
      ],
      canSave: true,
    );
  }

  @override
  Future<Connection> saveConnectionSetup(String draftId) async {
    saveCount++;
    return const Connection(
      id: ConnectionId('fixture-connection'),
      kind: ConnectionKind.cli,
      label: 'Isolated music connection',
      location: path,
    );
  }

  @override
  Future<void> discardConnectionSetup(String draftId) async {
    discardedDrafts.add(draftId);
  }
}

final class _LoopbackAddressProvider implements HostWssBindAddressProvider {
  const _LoopbackAddressProvider();

  @override
  Future<List<HostWssBindTarget>> addresses() async => [
    HostWssBindTarget(address: InternetAddress.loopbackIPv4, interfaceIndex: 1),
  ];
}

final class _TcpTunnelProxy {
  _TcpTunnelProxy._(this._server, this._targetPort);

  final ServerSocket _server;
  final int _targetPort;
  final List<_TcpTunnel> _tunnels = [];

  int get port => _server.port;

  static Future<_TcpTunnelProxy> start({required int targetPort}) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final proxy = _TcpTunnelProxy._(server, targetPort);
    server.listen(proxy._accept);
    return proxy;
  }

  Future<void> _accept(Socket downstream) async {
    try {
      final upstream = await Socket.connect(
        InternetAddress.loopbackIPv4,
        _targetPort,
      );
      final tunnel = _TcpTunnel(downstream, upstream);
      _tunnels.add(tunnel);
      tunnel.forward();
    } on Object {
      downstream.destroy();
    }
  }

  Future<void> dropActiveTunnels() async {
    if (_tunnels.isEmpty) {
      throw StateError('No TCP tunnel was established');
    }
    for (final tunnel in _tunnels) {
      tunnel.destroy();
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  Future<void> close() async {
    await _server.close();
    for (final tunnel in _tunnels) {
      tunnel.destroy();
    }
    _tunnels.clear();
  }
}

final class _TcpTunnel {
  _TcpTunnel(this._downstream, this._upstream);

  final Socket _downstream;
  final Socket _upstream;

  void forward() {
    _pipe(_downstream, _upstream);
    _pipe(_upstream, _downstream);
  }

  void _pipe(Socket source, Socket target) {
    source.listen(
      (data) {
        try {
          target.add(data);
        } on Object {
          destroy();
        }
      },
      onError: (Object _) => destroy(),
      onDone: target.destroy,
      cancelOnError: true,
    );
  }

  void destroy() {
    _downstream.destroy();
    _upstream.destroy();
  }
}

final class _NoopHostDiscovery implements AndroidHostDiscoveryPort {
  const _NoopHostDiscovery();

  @override
  Future<List<AndroidHostEndpoint>> discover(String hostId) async => const [];
}

final class _FixtureIdentityProvider implements HostTlsIdentityProvider {
  const _FixtureIdentityProvider({
    required this.certificatePem,
    required this.privateKeyPem,
  });

  final String certificatePem;
  final String privateKeyPem;

  @override
  Future<HostTlsIdentityMaterial> loadOrCreate() async =>
      HostTlsIdentityMaterial(
        hostId: 'host-0123456789abcdef0123456789abcdef',
        certificatePem: certificatePem,
        privateKeyPem: privateKeyPem,
      );

  @override
  Future<HostTlsIdentityMaterial> rotate() => loadOrCreate();
}

final class _DigestSignatureVerifier implements HostDeviceSignatureVerifier {
  const _DigestSignatureVerifier();

  @override
  Future<bool> verify({
    required List<int> publicKeySpki,
    required List<int> message,
    required List<int> signatureDer,
  }) async {
    final expected = sha256.convert(message).bytes;
    if (signatureDer.length != expected.length) return false;
    var difference = 0;
    for (var index = 0; index < expected.length; index++) {
      difference |= signatureDer[index] ^ expected[index];
    }
    return difference == 0;
  }
}
