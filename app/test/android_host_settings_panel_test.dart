import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/android/android_host_manager.dart';
import 'package:aggregate/platform/android/android_host_pairing_client.dart';
import 'package:aggregate/platform/android/android_runtime_store.dart';
import 'package:aggregate/platform/host/host_pairing_protocol.dart';
import 'package:aggregate/platform/host/host_wss_protocol.dart';
import 'package:aggregate/features/settings/android_host_settings_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _hostId = 'host-0123456789abcdef0123456789abcdef';
final _pin = List<String>.filled(64, 'b').join();
final _expires = DateTime.now().toUtc().add(const Duration(minutes: 5));
final _payload = jsonEncode({
  'version': HostPairingProtocol.version,
  'hostId': _hostId,
  'certificateSha256': _pin,
  'nonce': 'AAAAAAAAAAAAAAAAAAAAAA',
  'expiresAt': _expires.toIso8601String(),
  'serviceType': hostBonjourServiceType,
  'endpoints': [
    {'uri': 'wss://127.0.0.1:47321/host'},
  ],
});

void main() {
  testWidgets('hydrates a saved Host from the real runtime store', (
    tester,
  ) async {
    Directory? root;
    AndroidHostManager? manager;
    addTearDown(() async {
      await tester.runAsync(() async {
        final activeManager = manager;
        if (activeManager != null) await activeManager.dispose();
        final directory = root;
        if (directory != null && await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });
    });

    final setupCompleted = await tester.runAsync(() async {
      root = await Directory.systemTemp
          .createTemp('aggregate-host-panel-store-')
          .timeout(const Duration(seconds: 3));
      final store = AndroidRuntimeStore(root!);
      final host = AndroidPairedHost(
        hostId: _hostId,
        displayName: '家庭 Mac',
        certificateSha256: _pin,
        endpoints: [
          AndroidHostEndpoint(Uri.parse('wss://192.168.8.4:47321/host')),
        ],
        pairedAt: DateTime.utc(2026, 12, 2),
        lastConnectedAt: DateTime.utc(2026, 12, 2, 10),
      );
      await store
          .write('hosts', {
            'schemaVersion': 1,
            'hosts': [host.toJson()],
          })
          .timeout(const Duration(seconds: 3));
      manager = AndroidHostManager(store);
      await manager!.load().timeout(const Duration(seconds: 3));
      return true;
    });
    expect(setupCompleted, isTrue);

    final loadedManager = manager!;
    expect(loadedManager.hosts, hasLength(1));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AndroidHostSettingsPanel(hostManager: loadedManager),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('家庭 Mac'), findsOneWidget);
    expect(find.text('离线 · 1 个局域网地址'), findsOneWidget);
  });

  testWidgets('renders a saved offline Host without attempting to connect', (
    tester,
  ) async {
    final manager = _FakeHostManager(
      initialHosts: [
        AndroidPairedHost(
          hostId: _hostId,
          displayName: '家庭 Mac',
          certificateSha256: _pin,
          endpoints: [
            AndroidHostEndpoint(Uri.parse('wss://192.168.8.4:47321/host')),
          ],
          pairedAt: DateTime.utc(2026, 12, 2),
          lastConnectedAt: DateTime.utc(2026, 12, 2, 10),
        ),
      ],
    );
    addTearDown(manager.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AndroidHostSettingsPanel(hostManager: manager),
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.text('已保存的 Mac'));
    expect(find.text('家庭 Mac'), findsOneWidget);
    expect(find.text('离线 · 1 个局域网地址'), findsOneWidget);
    expect(manager.isConnected(_hostId), isFalse);

    await tester.tap(find.byTooltip('Host 操作'));
    await tester.pumpAndSettle();
    expect(find.text('连接 Mac Host'), findsOneWidget);
    expect(find.text('移除此手机上的记录'), findsOneWidget);
    expect(manager.isConnected(_hostId), isFalse);
  });

  testWidgets(
    'shows a failed saved Host reconnection without losing the record',
    (tester) async {
      final manager = _FakeHostManager(
        initialHosts: [
          AndroidPairedHost(
            hostId: _hostId,
            displayName: '家庭 Mac',
            certificateSha256: _pin,
            endpoints: [
              AndroidHostEndpoint(Uri.parse('wss://192.168.8.4:47321/host')),
            ],
            pairedAt: DateTime.utc(2026, 12, 2),
            lastConnectedAt: DateTime.utc(2026, 12, 2, 10),
          ),
        ],
        connectError: StateError('Host unavailable'),
      );
      addTearDown(manager.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AndroidHostSettingsPanel(hostManager: manager),
            ),
          ),
        ),
      );

      await tester.ensureVisible(find.text('已保存的 Mac'));
      await tester.tap(find.byTooltip('Host 操作'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('连接 Mac Host'));
      await tester.pumpAndSettle();

      expect(find.text('连接 Mac Host 失败，请检查局域网和 Host 状态。'), findsOneWidget);
      expect(find.text('家庭 Mac'), findsOneWidget);
      expect(find.text('离线 · 1 个局域网地址'), findsOneWidget);
      expect(manager.connectAttempts, 1);
      expect(manager.isConnected(_hostId), isFalse);
    },
  );

  testWidgets('scans a loopback invitation and completes pairing', (
    tester,
  ) async {
    final manager = _FakeHostManager();
    addTearDown(manager.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AndroidHostSettingsPanel(
              hostManager: manager,
              scanQr: (_) async => _payload,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('扫描二维码'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      _payload,
    );

    await tester.tap(find.text('请求配对'));
    await tester.pumpAndSettle();
    expect(find.text('123456'), findsOneWidget);
    expect(manager.requestedDisplayName, '这台手机');

    await tester.tap(find.text('已批准，连接'));
    await tester.pumpAndSettle();
    expect(find.text('Mac Host 已配对并连接'), findsOneWidget);
    expect(find.text('家庭 Mac'), findsOneWidget);
    expect(manager.isConnected(_hostId), isTrue);
    expect(manager.hosts.single.endpoints.single.uri.host, '127.0.0.1');
    expect(manager.hosts.single.endpoints.single.uri.port, 47321);
    manager.statusOverride = AndroidHostStatus.permissionDenied;
    manager.statusChangesController.add(
      AndroidHostStatusChange(_hostId, AndroidHostStatus.permissionDenied),
    );
    await tester.pumpAndSettle();
    expect(find.text('权限拒绝 · 1 个局域网地址'), findsOneWidget);
  });

  testWidgets('requires confirmation before rotating the phone identity', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final manager = _FakeHostManager();
    addTearDown(manager.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: AndroidHostSettingsPanel(hostManager: manager),
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('轮换手机身份密钥'));
    await tester.tap(find.text('轮换手机身份密钥'));
    await tester.pumpAndSettle();
    expect(find.text('轮换手机身份密钥？'), findsOneWidget);
    expect(manager.identityRotations, 0);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(manager.identityRotations, 0);

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('轮换手机身份密钥'));
    await tester.tap(find.text('轮换手机身份密钥'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('轮换并清除记录'));
    await tester.pumpAndSettle();
    expect(manager.identityRotations, 1);
    expect(find.text('手机身份已轮换。请在各 Mac 上撤销旧授权，再重新配对。'), findsOneWidget);
  });
}

final class _FakeHostManager implements AndroidHostManagerPort {
  _FakeHostManager({
    List<AndroidPairedHost> initialHosts = const [],
    this.connectError,
  }) {
    _hosts.addAll(initialHosts);
  }

  final _hosts = <AndroidPairedHost>[];
  final _connected = <String>{};
  final _statusChanges = StreamController<AndroidHostStatusChange>.broadcast();
  final Object? connectError;
  String? requestedDisplayName;
  AndroidHostStatus? statusOverride;
  int connectAttempts = 0;
  int identityRotations = 0;

  StreamController<AndroidHostStatusChange> get statusChangesController =>
      _statusChanges;

  @override
  List<AndroidPairedHost> get hosts => List.unmodifiable(_hosts);

  @override
  bool isConnected(String hostId) => _connected.contains(hostId);

  @override
  AndroidHostStatus statusFor(String hostId) =>
      statusOverride ??
      (_connected.contains(hostId)
          ? AndroidHostStatus.online
          : AndroidHostStatus.offline);

  @override
  Stream<AndroidHostStatusChange> get statusChanges => _statusChanges.stream;

  @override
  Future<Map<String, Object?>> call(
    String hostId,
    String method,
    Map<String, Object?> params, {
    bool sideEffect = false,
  }) async => throw UnimplementedError();

  @override
  Stream<Map<String, Object?>> watchNotifications(String hostId) =>
      const Stream.empty();

  @override
  Future<AndroidHostPairingReceipt> requestPairing({
    required AndroidHostInvitation invitation,
    required String displayName,
  }) async {
    requestedDisplayName = displayName;
    return AndroidHostPairingReceipt(
      hostId: invitation.hostId,
      deviceId: 'device-0123456789abcdef0123456789abcdef',
      confirmationCode: '123456',
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 2)),
    );
  }

  @override
  Future<AndroidPairedHost> completePairing({
    required AndroidHostInvitation invitation,
    required String displayName,
  }) async {
    final host = AndroidPairedHost(
      hostId: invitation.hostId,
      displayName: '家庭 Mac',
      certificateSha256: invitation.certificateSha256,
      endpoints: invitation.endpoints,
      pairedAt: DateTime.now().toUtc(),
      lastConnectedAt: DateTime.now().toUtc(),
    );
    _hosts.add(host);
    _connected.add(host.hostId);
    return host;
  }

  @override
  Future<AndroidPairedHost> connect(String hostId) async {
    connectAttempts++;
    if (connectError case final error?) throw error;
    return _hosts.single;
  }

  @override
  Future<void> disconnect(String hostId) async => _connected.remove(hostId);

  @override
  Future<void> remove(String hostId) async {
    _hosts.removeWhere((host) => host.hostId == hostId);
    _connected.remove(hostId);
  }

  @override
  Future<AndroidHostIdentityRotationResult> rotateDeviceIdentity() async {
    identityRotations++;
    _hosts.clear();
    _connected.clear();
    return const AndroidHostIdentityRotationResult(
      deviceId: 'device-abcdefabcdefabcdefabcdefabcdefab',
      localHostRecordsCleared: true,
    );
  }

  @override
  Future<void> dispose() => _statusChanges.close();
}
