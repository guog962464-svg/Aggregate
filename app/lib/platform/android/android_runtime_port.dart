import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mcp_dart/mcp_dart.dart' as mcp;
// The pinned SDK keeps schema validation internal; isolate this in the adapter.
// ignore: implementation_imports
import 'package:mcp_dart/src/shared/json_schema/json_schema_validator.dart';

import 'android_application_directory.dart';
import 'android_credential_store.dart';
import 'android_host_manager.dart';
import 'android_host_pairing_client.dart';
import 'android_mcp_http_client.dart';
import 'android_mcp_session.dart';
import 'android_node_probe_client.dart';
import 'android_node_stdio_client.dart';
import 'android_runtime_store.dart';

/// Android runtime combining local HTTP MCP and paired Mac Host execution.
final class AndroidRuntimePort
    with WidgetsBindingObserver
    implements
        RuntimePort,
        RunActivityLookupPort,
        ConnectionAccountPort,
        ConnectionSetupPort,
        ConnectionSetupTargetPort,
        LocalNpmPackagePort,
        LocalNpmCleanupPort,
        TerminalCapabilityPort,
        RuntimeChangeSource,
        RuntimePresentationPort {
  AndroidRuntimePort._(
    AndroidRuntimeStore store,
    this._credentials,
    this._draftTtl,
    this.hostManager,
    this._nodeProbeClient,
  ) : _store = store {
    _hostStatusSubscription = hostManager.statusChanges.listen(
      _onHostStatusChange,
    );
  }

  void _onHostStatusChange(AndroidHostStatusChange change) {
    if (!hostManager.hosts.any((host) => host.hostId == change.hostId)) {
      _closeRemoteTerminalsForHost(change.hostId, 'Mac Host 配对已移除，终端会话已结束。');
      _remoteConnectionsByHost.remove(change.hostId);
      _remoteConnections.removeWhere((_, item) => item.hostId == change.hostId);
      _remoteCapabilities.removeWhere(
        (_, capability) => capability.hostId == change.hostId,
      );
    } else if (!hostManager.isConnected(change.hostId)) {
      _closeRemoteTerminalsForHost(change.hostId, 'Mac Host 连接已断开，终端会话已结束。');
    }
    if (!_changes.isClosed) _changes.add(null);
  }

  static Future<AndroidRuntimePort> open({
    Directory? dataDirectory,
    AndroidCredentialStore? credentialStore,
    AndroidHostManagerPort? hostManager,
    AndroidNodeProbeClient? nodeProbeClient,
    Duration draftTtl = const Duration(minutes: 10),
  }) async {
    WidgetsFlutterBinding.ensureInitialized();
    final directory =
        dataDirectory ?? await androidApplicationSupportDirectory();
    final store = AndroidRuntimeStore(directory);
    final manager = hostManager ?? AndroidHostManager(store);
    final runtime = AndroidRuntimePort._(
      store,
      credentialStore ?? const SecureAndroidCredentialStore(),
      draftTtl,
      manager,
      nodeProbeClient ?? const AndroidNodeProbeClient.forRuntime(),
    );
    if (manager case final AndroidHostManager concrete) await concrete.load();
    await runtime._load();
    WidgetsBinding.instance.addObserver(runtime);
    if (manager case final AndroidHostManager concrete) {
      unawaited(concrete.restoreStartupConnections());
    }
    return runtime;
  }

  final AndroidRuntimeStore _store;
  final AndroidCredentialStore _credentials;
  final Duration _draftTtl;
  final AndroidHostManagerPort hostManager;
  final AndroidNodeProbeClient _nodeProbeClient;
  late final _stdio = AndroidNodeStdioClient(
    requireIsolation: _nodeProbeClient.requireIsolatedExecution,
  );
  final _entries = <String, _AndroidEntry>{};
  final _drafts = <String, _AndroidDraft>{};
  final _savingDrafts = <String>{};
  final _runs = <String, _AndroidRun>{};
  final _activity = <RunSummary>[];
  final _events = StreamController<RunEvent>.broadcast(sync: true);
  final _changes = StreamController<void>.broadcast(sync: true);
  late final StreamSubscription<AndroidHostStatusChange>
  _hostStatusSubscription;
  final _remoteConnections = <String, _AndroidRemoteConnection>{};
  final _remoteConnectionsByHost =
      <String, Map<String, _AndroidRemoteConnection>>{};
  final _remoteCapabilities = <String, _AndroidRemoteCapability>{};
  final _remoteTerminals = <String, _AndroidRemoteTerminal>{};
  final _localTerminals = <String, _AndroidLocalTerminal>{};
  final _npmOperations = <String, _AndroidNpmPackageOperation>{};
  String? _activeNpmCleanupId;
  NpmPackageOperationId? _activeNpmCleanupOwner;
  Completer<void>? _activeNpmCleanupDone;
  static const _npmJournal = 'npm-package-operations';
  static const _npmHistoryLimit = 32;
  final _removingNpmPackageIds = <String>{};
  final _notices = <String>[];
  UserPreferences _preferences = const UserPreferences();
  int _serial = 0;
  bool _disposing = false;
  String? _activeNpmOperationId;
  String? _activeNpmCliRunId;
  Future<bool>? _npmPackageAvailability;
  Future<AndroidNodeProbeCapabilities>? _pendingNpmInventory;
  Future<void> _mutationTail = Future<void>.value();

  Future<T> _mutate<T>(Future<T> Function() action) async {
    final previous = _mutationTail;
    final done = Completer<void>();
    _mutationTail = done.future;
    await previous;
    try {
      return await action();
    } finally {
      done.complete();
    }
  }

  Future<void> dispose() async {
    _disposing = true;
    WidgetsBinding.instance.removeObserver(this);
    _clearDrafts();
    await _mutationTail;
    await _activeNpmCleanupDone?.future;
    for (final run in _runs.values) {
      await run.remoteNotifications?.cancel();
    }
    await _closeLocalTerminals();
    for (final terminal in _remoteTerminals.values.toList()) {
      await _closeRemoteTerminal(terminal);
    }
    _remoteTerminals.clear();
    await Future.wait(_entries.values.map(_retireEntry));
    await _hostStatusSubscription.cancel();
    await hostManager.dispose();
    await _store.flush();
    await _events.close();
    await _changes.close();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _clearDrafts();
    }
  }

  void _clearDrafts() {
    for (final draft in _drafts.values) {
      draft.discarded = true;
      draft.timer.cancel();
    }
    _drafts.clear();
  }

  Never _unavailable() => throw UnsupportedError('此功能尚未在 Android 上开放');

  @override
  bool get isPreview => false;

  @override
  RuntimeFeatures get features => const RuntimeFeatures(
    connectionKinds: {ConnectionKind.mcpHttp},
    terminal: true,
    localFilePreview: false,
    localFileReveal: false,
  );

  @override
  List<String> get startupNotices => List.unmodifiable(_notices);

  @override
  Stream<void> get changes => _changes.stream;

  @override
  List<ConnectionAdapter> get connectionAdapters => const [
    ConnectionAdapter(
      id: 'mcp-http',
      label: 'HTTP MCP',
      kind: ConnectionKind.mcpHttp,
    ),
  ];

  @override
  Future<List<ConnectionSetupTargetOption>> listSetupTargets() async => [
    const ConnectionSetupTargetOption(
      target: ExecutionTarget.device,
      label: '此 Android 设备',
      detail: '本机 HTTP MCP 连接',
    ),
    for (final host in hostManager.hosts) _hostSetupTargetOption(host),
  ];

  ConnectionSetupTargetOption _hostSetupTargetOption(AndroidPairedHost host) {
    final status = hostManager.statusFor(host.hostId);
    final selectable =
        hostManager.isConnected(host.hostId) &&
        !{
          AndroidHostStatus.authenticationInvalid,
          AndroidHostStatus.versionIncompatible,
          AndroidHostStatus.outcomeUnknown,
        }.contains(status);
    final detail = switch (status) {
      AndroidHostStatus.online => 'Mac Host 在线 · 由 Mac 执行配置检查',
      AndroidHostStatus.connecting => '正在连接 Mac Host',
      AndroidHostStatus.authenticationInvalid => '认证失效 · 请重新连接或配对',
      AndroidHostStatus.versionIncompatible => '版本不兼容 · 请升级两端应用',
      AndroidHostStatus.permissionDenied => '部分 Host 权限受限 · 可尝试仍获准的功能',
      AndroidHostStatus.timedOut => '上次请求超时 · 请重新连接后使用',
      AndroidHostStatus.outcomeUnknown => '上次保存结果未知 · 请先检查 Mac',
      AndroidHostStatus.offline => 'Mac Host 离线 · 请先连接',
    };
    return ConnectionSetupTargetOption(
      target: ExecutionTarget.host(host.hostId),
      label: host.displayName,
      detail: detail,
      selectable: selectable,
    );
  }

  @override
  Future<ConnectionSetupPort> setupForTarget(ExecutionTarget target) async {
    if (target.kind == ExecutionTargetKind.device) {
      try {
        final npmAvailable = await isLocalNpmPackageManagementAvailable();
        return _AndroidDeviceConnectionSetupPort(
          this,
          npmAvailable,
          npmAvailable && await _stdio.available(),
        );
      } on PlatformException catch (cause) {
        throw StateError(_npmSetupFailure(cause));
      }
    }
    final hostId = target.hostId!;
    final host = hostManager.hosts
        .where((item) => item.hostId == hostId)
        .firstOrNull;
    if (host == null) throw StateError('配对的 Mac Host 不存在');
    if (!hostManager.isConnected(hostId)) {
      throw StateError(_hostStatusDiagnostic(hostManager.statusFor(hostId)));
    }
    try {
      final response = await hostManager.call(
        hostId,
        'setup.adapters',
        const {},
      );
      final rawAdapters = response['adapters'];
      if (rawAdapters is! List) {
        throw const FormatException('Mac Host 适配器目录无效');
      }
      final adapters = rawAdapters
          .map((raw) => _decodeHostConnectionAdapter(raw, hostId))
          .toList(growable: false);
      if (adapters.isEmpty) throw StateError('Mac Host 没有可用的连接适配器');
      return _AndroidHostConnectionSetupPort(this, host, adapters);
    } on AndroidHostRpcException catch (error) {
      if (error.code == -32002) {
        throw StateError('Mac Host 尚未授权“连接向导”，请在 Mac 上更新此设备的权限。');
      }
      rethrow;
    }
  }

  Future<void> _load() async {
    await _store.directory.create(recursive: true);
    var connectionsValid = true;
    try {
      final preferences = await _store.read('preferences');
      if (preferences != null) {
        _preferences = UserPreferences.fromJson(preferences);
      }
    } on FormatException {
      await _store.backupDamaged('preferences');
      _notices.add('偏好设置无法读取，已恢复默认值。');
    } on TypeError {
      await _store.backupDamaged('preferences');
      _notices.add('偏好设置无法读取，已恢复默认值。');
    }
    try {
      for (final row in await _store.loadConnections()) {
        _validateSpec(row.spec, saved: true);
        _entries[row.id] = _AndroidEntry(row.id, row.spec);
      }
    } on FormatException {
      connectionsValid = false;
      _entries.clear();
      await _store.backupDamaged('connections');
      _notices.add('连接配置无法读取，已备份原文件，请检查数据后重新添加。');
    } on TypeError {
      connectionsValid = false;
      _entries.clear();
      await _store.backupDamaged('connections');
      _notices.add('连接配置无法读取，请检查数据后重新添加。');
    }
    if (connectionsValid) {
      try {
        await _credentials.removeOrphans(_entries.keys.toSet());
      } catch (_) {
        _notices.add('连接凭证清理失败，请检查设备安全存储。');
      }
    }
    var recoveredActivity = false;
    try {
      final raw = await _store.read('activity');
      if (raw is List) {
        for (final stored in raw.map(RunSummary.fromJson)) {
          if (stored.latest.state == RunState.running &&
              stored.capability.kind == CapabilityKind.cliAction &&
              stored.id.value.startsWith('run-')) {
            recoveredActivity = true;
            _activity.add(
              RunSummary(
                stored.id,
                stored.capability,
                RunEvent(
                  runId: stored.id,
                  sequence: stored.latest.sequence + 1,
                  occurredAt: stored.latest.occurredAt,
                  state: RunState.outcomeUnknown,
                  failure: const RuntimeFailure(
                    RuntimeErrorCode.outcomeUnknown,
                    '应用重新打开时没有此命令的退出回执。请检查命令的实际影响，避免重复执行。',
                    phase: 'cli',
                  ),
                ),
              ),
            );
          } else {
            _activity.add(stored);
          }
        }
      }
    } on FormatException {
      await _store.backupDamaged('activity');
      _notices.add('活动记录无法读取，已备份原文件。');
    } on TypeError {
      await _store.backupDamaged('activity');
      _notices.add('活动记录无法读取。');
    }
    _pruneActivity();
    if (recoveredActivity) {
      try {
        await _persistActivity();
      } on Object {
        _notices.add('已恢复本机 CLI 活动状态，但未能保存恢复记录。');
      }
    }
    await _loadNpmOperations();
    await Future.wait(_entries.values.map(_refresh));
  }

  @override
  Future<UserPreferences> loadPreferences() async => _preferences;

  @override
  Future<void> savePreferences(UserPreferences preferences) async {
    await _store.write('preferences', preferences.toJson());
    _preferences = preferences;
    _pruneActivity();
    await _persistActivity();
  }

  @override
  Future<void> clearActivity() async {
    final previous = [..._activity];
    _activity.clear();
    try {
      await _store.write('activity', const []);
    } on Object {
      _activity.addAll(previous);
      _pruneActivity();
      rethrow;
    }
  }

  @override
  Future<bool> isLocalNpmPackageManagementAvailable() =>
      _npmPackageAvailability ??= _probeNpmPackageAvailability();

  Future<bool> _probeNpmPackageAvailability() async {
    try {
      return await _nodeProbeClient.supportsLocalPackageManagement();
    } catch (_) {
      _npmPackageAvailability = null;
      rethrow;
    }
  }

  // The Android channel accepts one request at a time. Concurrent readers may
  // share a snapshot, but later reads must see installs and removals.
  Future<AndroidNodeProbeCapabilities> _readNpmInventory() =>
      _pendingNpmInventory ??= _nodeProbeClient.capabilities().whenComplete(() {
        _pendingNpmInventory = null;
      });

  @override
  Future<List<InstalledNpmPackage>> listInstalledNpmPackages() async {
    _ensureNpmOperationIdle();
    if (!await isLocalNpmPackageManagementAvailable()) return const [];
    final capabilities = await _readNpmInventory();
    return capabilities.installedPackages;
  }

  @override
  Future<List<NpmPackageConnectionReference>> listNpmPackageConnections(
    NpmPackageId id,
  ) async {
    id.validate();
    return _localNpmPackageConnections(id);
  }

  @override
  Future<List<NpmPendingCleanup>> listPendingNpmCleanups() async => [
    for (final operation in _npmOperations.values)
      if (operation.isTerminal &&
          operation.history.last.cleanupPending &&
          operation.packageId != null)
        NpmPendingCleanup(
          operationId: operation.id,
          packageId: operation.packageId!,
        ),
  ];

  @override
  Future<void> retryNpmCleanup(NpmPackageOperationId id) async {
    id.validate();
    if (_disposing) throw StateError('Android runtime is disposing');
    _ensureNpmOperationIdle();
    final operation = _npmOperations[id.value];
    if (operation == null ||
        !operation.isTerminal ||
        !operation.history.last.cleanupPending ||
        operation.packageId == null) {
      throw StateError(
        'npm package cleanup does not have a pending removal receipt',
      );
    }
    final owner = NpmPackageOperationId(_newId('npm-cleanup'))..validate();
    _activeNpmOperationId = id.value;
    _activeNpmCleanupId = id.value;
    _activeNpmCleanupOwner = owner;
    final done = Completer<void>();
    _activeNpmCleanupDone = done;
    try {
      final result = await _nodeProbeClient.cleanupRemovedPackage(
        operation.packageId!,
        operationId: owner,
      );
      final payload = _packageActionPayload(result);
      if (result.exitCode != 0 ||
          payload['cleaned'] != true ||
          payload['packageId'] != operation.packageId!.value) {
        throw StateError('npm package cleanup was not confirmed');
      }
      final previous = operation.history.last;
      final resolved = NpmPackageOperationEvent(
        id: previous.id,
        kind: previous.kind,
        sequence: previous.sequence,
        state: previous.state,
        occurredAt: previous.occurredAt,
        phase: previous.phase,
        installedPackage: previous.installedPackage,
        failure: previous.failure,
      );
      // Keep the pending state visible until durable persistence succeeds.
      await _writeNpmOperations(replacement: resolved);
      operation.history[operation.history.length - 1] = resolved;
      _notices.remove(_npmCleanupNotice(operation.packageId));
      if (!_changes.isClosed) _changes.add(null);
    } finally {
      _activeNpmCleanupId = null;
      _activeNpmCleanupOwner = null;
      _releaseNpmOperation(operation);
      _activeNpmCleanupDone = null;
      done.complete();
    }
  }

  @override
  Future<void> cancelNpmCleanup(NpmPackageOperationId id) async {
    id.validate();
    final owner = _activeNpmCleanupOwner;
    if (_activeNpmCleanupId != id.value || owner == null) {
      throw StateError('npm cleanup is not active');
    }
    await _nodeProbeClient.cancelPackageOperation(owner);
  }

  String _npmCleanupNotice(NpmPackageId? packageId) => packageId == null
      ? '此前移除 npm 包时文件清理未完成，可能仍占用空间。'
      : '此前移除安装 ID ${packageId.value} 时文件清理未完成，可能仍占用空间。';

  @override
  Future<NpmPackageOperationId> installNpmPackage(NpmPackageSpec spec) async {
    spec.validate();
    _ensureNpmOperationIdle();
    if (!await isLocalNpmPackageManagementAvailable()) {
      throw UnsupportedError('当前 Android 构建未包含本地 npm 运行时');
    }
    _ensureNpmOperationIdle();
    final operation = await _startNpmOperation(
      NpmPackageOperationKind.install,
      spec: spec,
    );
    unawaited(_finishNpmInstall(operation, spec));
    return operation.id;
  }

  @override
  Future<NpmPackageOperationId> removeNpmPackage(NpmPackageId packageId) async {
    packageId.validate();
    _ensureNpmOperationIdle();
    if (!await isLocalNpmPackageManagementAvailable()) {
      throw UnsupportedError('当前 Android 构建未包含本地 npm 运行时');
    }
    return _mutate(() async {
      _ensureNpmOperationIdle();
      if (_localNpmPackageConnections(packageId).isNotEmpty) {
        throw StateError(
          'npm package is still referenced by saved connections',
        );
      }
      if (!_removingNpmPackageIds.add(packageId.value)) {
        throw StateError('npm package removal is already running');
      }
      try {
        final operation = await _startNpmOperation(
          NpmPackageOperationKind.remove,
          packageId: packageId,
        );
        unawaited(_finishNpmRemove(operation, packageId));
        return operation.id;
      } on Object {
        _removingNpmPackageIds.remove(packageId.value);
        rethrow;
      }
    });
  }

  List<NpmPackageConnectionReference> _localNpmPackageConnections(
    NpmPackageId id,
  ) => [
    for (final entry in _entries.values)
      if (entry.spec.npmCli?.packageId.value == id.value)
        NpmPackageConnectionReference(
          connectionId: ConnectionId(entry.id),
          label: entry.spec.label,
        ),
  ];

  @override
  Stream<NpmPackageOperationEvent> watchNpmPackageOperation(
    NpmPackageOperationId id,
  ) {
    id.validate();
    final operation = _npmOperations[id.value];
    if (operation == null) {
      return Stream.error(
        ArgumentError('npm package operation does not exist'),
      );
    }
    return Stream.multi((controller) {
      for (final event in operation.history) {
        controller.add(event);
      }
      if (operation.isTerminal) {
        controller.close();
        return;
      }
      final subscription = operation.events.stream.listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> cancelNpmPackageOperation(NpmPackageOperationId id) async {
    id.validate();
    final operation = _npmOperations[id.value];
    if (operation == null) {
      throw ArgumentError('npm package operation does not exist');
    }
    if (operation.isTerminal) return;
    if (_activeNpmOperationId != id.value) {
      throw StateError('npm package operation is not active');
    }
    // NodeProbe reports an unknown outcome if cancellation races with promotion.
    // The terminal event is derived from the operation result, never guessed here.
    await _nodeProbeClient.cancelPackageOperation(id);
  }

  Future<_AndroidNpmPackageOperation> _startNpmOperation(
    NpmPackageOperationKind kind, {
    NpmPackageSpec? spec,
    NpmPackageId? packageId,
  }) async {
    if (_npmOperations.length >= _npmHistoryLimit &&
        _npmOperations.values.every(
          (item) =>
              !item.isTerminal ||
              (item.history.last.cleanupPending && item.packageId != null),
        )) {
      throw StateError(
        'pending npm cleanup records must be resolved before starting another operation',
      );
    }
    final previousOperations = Map<String, _AndroidNpmPackageOperation>.of(
      _npmOperations,
    );
    final id = NpmPackageOperationId(_newId('npm-op'))..validate();
    final operation = _AndroidNpmPackageOperation(
      id,
      kind,
      spec: spec,
      packageId: packageId,
    );
    _npmOperations[id.value] = operation;
    _activeNpmOperationId = id.value;
    operation.emit(
      NpmPackageOperationEvent(
        id: id,
        kind: kind,
        sequence: 0,
        state: NpmPackageOperationState.running,
        occurredAt: DateTime.now(),
        phase: kind == NpmPackageOperationKind.install ? 'install' : 'remove',
      ),
    );
    _pruneNpmOperations();
    try {
      await _persistNpmOperations();
    } on Object {
      _npmOperations
        ..clear()
        ..addAll(previousOperations);
      _releaseNpmOperation(operation);
      await operation.events.close();
      rethrow;
    }
    return operation;
  }

  Future<void> _loadNpmOperations() async {
    final restored = <String, _AndroidNpmPackageOperation>{};
    try {
      final raw = await _store.read(_npmJournal);
      if (raw == null) return;
      final journal = jsonObject(raw, _npmJournal);
      final histories = journal['operations'];
      if (journal['schemaVersion'] != 1 ||
          histories is! List ||
          histories.length > _npmHistoryLimit) {
        throw const FormatException('invalid npm operation journal');
      }
      for (final history in histories) {
        if (history is! List || history.isEmpty || history.length > 2) {
          throw const FormatException('invalid npm operation history');
        }
        final first = NpmPackageOperationEvent.fromJson(history.first);
        if (first.sequence != 0 ||
            first.state != NpmPackageOperationState.running ||
            restored.containsKey(first.id.value)) {
          throw const FormatException('invalid npm operation start');
        }
        final operation = _AndroidNpmPackageOperation.restore(
          first,
          jsonObject(history.first, 'npm operation start')['target'],
        );
        if (history.length == 2) {
          final terminal = NpmPackageOperationEvent.fromJson(history.last);
          if (terminal.id.value != first.id.value ||
              terminal.kind != first.kind ||
              terminal.sequence != 1 ||
              terminal.state == NpmPackageOperationState.running) {
            throw const FormatException('invalid npm operation terminal');
          }
          operation.emit(first);
          operation.emit(terminal);
        } else {
          operation.emit(first);
        }
        restored[first.id.value] = operation;
      }
    } on Object {
      _notices.add('无法读取 npm 操作记录。请检查已安装包清单。');
      return;
    }
    _npmOperations.addAll(restored);
    for (final operation in restored.values) {
      if (operation.isTerminal && operation.history.last.cleanupPending) {
        _notices.add(_npmCleanupNotice(operation.packageId));
      }
    }
    final interrupted = restored.values.where((item) => !item.isTerminal);
    if (interrupted.isEmpty) return;
    for (final operation in interrupted.toList()) {
      final message = operation.interruptedMessage;
      _notices.add(message);
      operation.emit(
        operation.terminalEvent(
          state: NpmPackageOperationState.outcomeUnknown,
          failure: RuntimeFailure(RuntimeErrorCode.outcomeUnknown, message),
        ),
      );
    }
    try {
      await _persistNpmOperations();
    } on Object {
      _notices.add('无法保存恢复后的 npm 操作记录。');
    }
  }

  Future<void> _persistNpmOperations([NpmPackageOperationEvent? terminal]) =>
      _writeNpmOperations(terminal: terminal);

  Future<void> _writeNpmOperations({
    NpmPackageOperationEvent? terminal,
    NpmPackageOperationEvent? replacement,
  }) => _store.write(_npmJournal, {
    'schemaVersion': 1,
    'operations': [
      for (final operation in _npmOperations.values)
        [
          for (final event in operation.history)
            {
              ...(replacement != null &&
                      event.id.value == replacement.id.value &&
                      event.sequence == replacement.sequence
                  ? replacement.toJson()
                  : event.toJson()),
              if (event.sequence == 0) 'target': ?operation.targetJson,
            },
          if (terminal != null && terminal.id.value == operation.id.value)
            terminal.toJson(),
        ],
    ],
  });

  Future<void> _finishNpmOperation(
    _AndroidNpmPackageOperation operation, {
    required NpmPackageOperationState state,
    InstalledNpmPackage? installedPackage,
    RuntimeFailure? failure,
    bool cleanupPending = false,
  }) async {
    final terminal = operation.terminalEvent(
      state: state,
      installedPackage: installedPackage,
      failure: failure,
      cleanupPending: cleanupPending,
    );
    try {
      await _persistNpmOperations(terminal);
    } on Object {
      _notices.add('当前会话已收到 npm 操作终态，但无法保存到持久记录。重启后将按旧记录显示结果未知，请检查已安装包清单。');
    }
    _releaseNpmOperation(operation);
    operation.emit(terminal);
  }

  void _ensureNpmOperationIdle() {
    if (_activeNpmOperationId != null || _activeNpmCliRunId != null) {
      throw StateError('another local npm package operation is running');
    }
  }

  Future<void> _finishNpmInstall(
    _AndroidNpmPackageOperation operation,
    NpmPackageSpec spec,
  ) async {
    try {
      final result = await _nodeProbeClient.installPackage(
        '${spec.name}@${spec.version}',
        operationId: operation.id,
      );
      final payload = _packageActionPayload(result);
      if (payload['promoted'] is! bool) {
        throw const _AndroidNpmOutcomeUnknownFailure();
      }
      if (payload['promoted'] == false) {
        if (result.exitCode == 0) {
          throw const _AndroidNpmOutcomeUnknownFailure();
        }
        throw _AndroidNpmPackageFailure(
          _packageActionError(payload, 'npm install failed'),
        );
      }
      if (result.exitCode != 0) {
        throw const _AndroidNpmOutcomeUnknownFailure();
      }
      final returnedSpec = payload['packageSpec'];
      final packageId = payload['packageId'];
      final bins = payload['packageCliBins'];
      if (returnedSpec != '${spec.name}@${spec.version}' ||
          packageId is! String ||
          bins is! List ||
          bins.any((bin) => bin is! String)) {
        throw const _AndroidNpmOutcomeUnknownFailure();
      }
      final installed = InstalledNpmPackage(
        id: NpmPackageId(packageId),
        spec: spec,
        bins: bins.cast<String>(),
      )..validate();
      await _finishNpmOperation(
        operation,
        state: NpmPackageOperationState.succeeded,
        installedPackage: installed,
      );
      unawaited(_refreshNpmCliConnections());
      if (!_changes.isClosed) _changes.add(null);
    } on Object catch (error) {
      await _finishNpmOperation(
        operation,
        state: _npmFailureState(error),
        failure: _npmFailure(error, 'install'),
      );
    } finally {
      _releaseNpmOperation(operation);
    }
  }

  Future<void> _finishNpmRemove(
    _AndroidNpmPackageOperation operation,
    NpmPackageId packageId,
  ) async {
    try {
      final result = await _nodeProbeClient.removePackage(
        packageId,
        operationId: operation.id,
      );
      final payload = _packageActionPayload(result);
      if (payload['removed'] is! bool) {
        throw const _AndroidNpmOutcomeUnknownFailure();
      }
      if (payload['removed'] == false && result.exitCode != 0) {
        throw _AndroidNpmPackageFailure(
          _packageActionError(payload, 'npm package removal failed'),
        );
      }
      if (result.exitCode != 0 ||
          payload['removed'] != true ||
          payload['packageId'] != packageId.value) {
        throw const _AndroidNpmOutcomeUnknownFailure();
      }
      if (payload['cleanupPending'] != null &&
          payload['cleanupPending'] is! bool) {
        throw const _AndroidNpmOutcomeUnknownFailure();
      }
      await _finishNpmOperation(
        operation,
        state: NpmPackageOperationState.succeeded,
        cleanupPending: payload['cleanupPending'] == true,
      );
      unawaited(_refreshNpmCliConnections());
      if (!_changes.isClosed) _changes.add(null);
    } on Object catch (error) {
      await _finishNpmOperation(
        operation,
        state: _npmFailureState(error),
        failure: _npmFailure(error, 'remove'),
      );
    } finally {
      _removingNpmPackageIds.remove(packageId.value);
      _releaseNpmOperation(operation);
    }
  }

  JsonMap _packageActionPayload(AndroidNodeProbeResult result) {
    try {
      final decoded = jsonDecode(result.detail);
      if (decoded is! Map) {
        throw const FormatException('Android npm result must be a JSON object');
      }
      return jsonObject(decoded, 'androidNpmResult');
    } on Object {
      throw const _AndroidNpmOutcomeUnknownFailure();
    }
  }

  String _packageActionError(JsonMap payload, String fallback) {
    final error = payload['error'] ?? payload['stderr'];
    if (error is! String || error.isEmpty) return fallback;
    return _boundedNpmMessage(error);
  }

  NpmPackageOperationState _npmFailureState(Object error) => switch (error) {
    _AndroidNpmOutcomeUnknownFailure() =>
      NpmPackageOperationState.outcomeUnknown,
    PlatformException(code: 'outcomeUnknown') =>
      NpmPackageOperationState.outcomeUnknown,
    PlatformException(code: 'transport') =>
      NpmPackageOperationState.outcomeUnknown,
    FormatException() => NpmPackageOperationState.outcomeUnknown,
    _ => NpmPackageOperationState.failed,
  };

  RuntimeFailure _npmFailure(Object error, String phase) {
    final code = switch (error) {
      _AndroidNpmOutcomeUnknownFailure() => RuntimeErrorCode.outcomeUnknown,
      PlatformException(code: 'outcomeUnknown') =>
        RuntimeErrorCode.outcomeUnknown,
      PlatformException(code: 'transport') => RuntimeErrorCode.outcomeUnknown,
      FormatException() => RuntimeErrorCode.outcomeUnknown,
      PlatformException(code: 'timeout') => RuntimeErrorCode.timedOut,
      PlatformException(code: 'invalidArgument') =>
        RuntimeErrorCode.invalidArguments,
      PlatformException(code: 'unavailable') => RuntimeErrorCode.unsupported,
      _ => RuntimeErrorCode.internal,
    };
    final message = switch (error) {
      _AndroidNpmOutcomeUnknownFailure() => '本地 npm 操作结果未确认，请刷新已安装包列表后再继续。',
      PlatformException() => error.message ?? error.code,
      _AndroidNpmPackageFailure() => error.message,
      _ => '本地 npm 操作失败。',
    };
    return RuntimeFailure(code, _boundedNpmMessage(message), phase: phase);
  }

  String _boundedNpmMessage(String value) {
    var safe = value;
    final privateRoot = _store.directory.path;
    if (privateRoot.isNotEmpty) {
      safe = safe.replaceAll(privateRoot, '<private path>');
    }
    safe = safe.replaceAll(
      RegExp(
        r'''/(?:data/(?:user(?:_de)?/\d+|data)/|storage/emulated/\d+/Android/data/)[^\s"'(),;]+''',
      ),
      '<private path>',
    );
    if (safe.length <= 512) return safe;
    return '${safe.substring(0, 511)}…';
  }

  void _releaseNpmOperation(_AndroidNpmPackageOperation operation) {
    if (_activeNpmOperationId == operation.id.value) {
      _activeNpmOperationId = null;
    }
    _pruneNpmOperations();
  }

  void _pruneNpmOperations() {
    while (_npmOperations.length > _npmHistoryLimit) {
      final removable = _npmOperations.entries
          .where(
            (entry) =>
                entry.value.isTerminal &&
                (!entry.value.history.last.cleanupPending ||
                    entry.value.packageId == null),
          )
          .firstOrNull;
      if (removable == null) return;
      _npmOperations.remove(removable.key);
    }
  }

  @override
  Future<List<Connection>> listConnections() async {
    final remoteByHost = await Future.wait(
      hostManager.hosts.map(_loadRemoteConnections),
    );
    return [
      for (final entry in _entries.values) entry.toConnection(),
      for (final hostConnections in remoteByHost)
        for (final remote in hostConnections) remote.connection,
    ];
  }

  @override
  Future<List<Capability>> searchCapabilities(SearchQuery query) async {
    final text = query.text.trim().toLowerCase();
    final results = <Capability>[
      for (final entry in _entries.values)
        if (entry.status == ConnectionStatus.ready)
          for (final capability in entry.capabilities)
            if ((query.kind == null || capability.id.kind == query.kind) &&
                (text.isEmpty ||
                    capability.title.toLowerCase().contains(text) ||
                    capability.description.toLowerCase().contains(text) ||
                    capability.id.name.toLowerCase().contains(text)))
              capability,
    ];
    final remoteByHost = await Future.wait(
      hostManager.hosts
          .where((host) => hostManager.isConnected(host.hostId))
          .map((host) => _searchRemoteCapabilities(host, query)),
    );
    for (final capabilities in remoteByHost) {
      results.addAll(capabilities);
    }
    return results;
  }

  Future<List<_AndroidRemoteConnection>> _loadRemoteConnections(
    AndroidPairedHost host,
  ) async {
    final cache = _remoteConnectionsByHost[host.hostId];
    if (!hostManager.isConnected(host.hostId)) {
      if (cache == null) return const [];
      final diagnostic = _hostStatusDiagnostic(
        hostManager.statusFor(host.hostId),
      );
      for (final item in cache.values) {
        item.setAvailability(ConnectionStatus.unavailable, diagnostic);
      }
      return cache.values.toList(growable: false);
    }
    try {
      final response = await hostManager.call(
        host.hostId,
        'connection.list',
        const {},
      );
      final rawConnections = response['connections'];
      if (rawConnections is! List) {
        throw const FormatException('Host connection list is invalid');
      }
      final next = <String, _AndroidRemoteConnection>{};
      for (final raw in rawConnections) {
        final remote = Connection.fromJson(raw);
        final mapped = _AndroidRemoteConnection(
          hostId: host.hostId,
          remoteId: remote.id.value,
          connection: _mapRemoteConnection(host, remote),
        );
        next[remote.id.value] = mapped;
        _remoteConnections[mapped.connection.id.value] = mapped;
      }
      if (cache != null) {
        for (final previous in cache.values) {
          if (!next.containsKey(previous.remoteId)) {
            _remoteConnections.remove(previous.connection.id.value);
            _remoteCapabilities.removeWhere(
              (_, capability) =>
                  capability.hostId == host.hostId &&
                  capability.remoteId.connection.value == previous.remoteId,
            );
          }
        }
      }
      _remoteConnectionsByHost[host.hostId] = next;
      return next.values.toList(growable: false);
    } on Object {
      if (cache == null) return const [];
      final diagnostic = _hostStatusDiagnostic(
        hostManager.statusFor(host.hostId),
      );
      for (final item in cache.values) {
        item.setAvailability(ConnectionStatus.unavailable, diagnostic);
      }
      return cache.values.toList(growable: false);
    }
  }

  Connection _mapRemoteConnection(AndroidPairedHost host, Connection remote) =>
      Connection(
        id: ConnectionId(_remoteConnectionKey(host.hostId, remote.id.value)),
        kind: remote.kind,
        label: remote.label,
        location: remote.location,
        executionTarget: ExecutionTarget.host(host.hostId),
        status: remote.status,
        protocolVersion: remote.protocolVersion,
        diagnostic: remote.diagnostic,
      );

  Connection _acceptHostSetupResult(
    AndroidPairedHost host,
    ConnectionAdapter adapter,
    Map<String, Object?> result,
  ) {
    final remoteId = result['connectionId'];
    final label = result['label'];
    final kindName = result['kind'];
    final statusName = result['status'];
    if (remoteId is! String ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$').hasMatch(remoteId) ||
        label is! String ||
        label.trim().isEmpty ||
        label.length > 100 ||
        kindName != adapter.kind.name ||
        statusName is! String) {
      throw const FormatException('Mac Host 保存连接结果无效');
    }
    final status = ConnectionStatus.values
        .where((value) => value.name == statusName)
        .firstOrNull;
    if (status == null) throw const FormatException('Mac Host 连接状态无效');
    final remote = _AndroidRemoteConnection(
      hostId: host.hostId,
      remoteId: remoteId,
      connection: Connection(
        id: ConnectionId(_remoteConnectionKey(host.hostId, remoteId)),
        kind: adapter.kind,
        label: label,
        location: 'Mac Host',
        executionTarget: ExecutionTarget.host(host.hostId),
        status: status,
      ),
    );
    _remoteConnections[remote.connection.id.value] = remote;
    _remoteConnectionsByHost.putIfAbsent(host.hostId, () => {})[remoteId] =
        remote;
    if (!_changes.isClosed) _changes.add(null);
    return remote.connection;
  }

  String _remoteConnectionKey(String hostId, String connectionId) =>
      'remote:$hostId:$connectionId';

  @override
  String? connectionDisplayName(ConnectionId connection) =>
      _remoteConnections[connection.value]?.connection.label ??
      _entries[connection.value]?.spec.label ??
      (connection.value.startsWith('remote:') ? 'Mac Host' : null);

  @override
  String? capabilityDisplayName(CapabilityId capability) {
    final remote = _remoteCapabilities[capability.key];
    if (remote != null) return remote.capability.title;
    if (capability.connection.value.startsWith('remote:')) return 'Mac 功能';
    for (final entry in _entries.values) {
      for (final item in entry.capabilities) {
        if (item.id.key == capability.key) return item.title;
      }
    }
    return null;
  }

  Future<List<Capability>> _searchRemoteCapabilities(
    AndroidPairedHost host,
    SearchQuery query,
  ) async {
    await _loadRemoteConnections(host);
    try {
      final response = await hostManager.call(
        host.hostId,
        'capability.search',
        {'query': query.text},
      );
      final rawCapabilities = response['capabilities'];
      if (rawCapabilities is! List) {
        throw const FormatException('Host capability list is invalid');
      }
      final result = <Capability>[];
      for (final raw in rawCapabilities) {
        final remote = Capability.fromJson(raw);
        if (query.kind != null && remote.id.kind != query.kind) continue;
        final connection =
            _remoteConnectionsByHost[host.hostId]?[remote.id.connection.value];
        if (connection == null) continue;
        final visible = Capability(
          id: CapabilityId(
            connection.connection.id,
            remote.id.kind,
            remote.id.name,
          ),
          title: remote.title,
          description: remote.description,
          permission: remote.permission,
          inputSchema: remote.inputSchema,
          presentation: remote.presentation,
        );
        _remoteCapabilities[visible.id.key] = _AndroidRemoteCapability(
          hostId: host.hostId,
          remoteId: remote.id,
          capability: visible,
        );
        result.add(visible);
      }
      return result;
    } on Object {
      return const [];
    }
  }

  String _hostStatusDiagnostic(AndroidHostStatus status) => switch (status) {
    AndroidHostStatus.offline => 'Mac Host 离线，请检查网络并重新连接。',
    AndroidHostStatus.connecting => '正在连接 Mac Host。',
    AndroidHostStatus.online => 'Mac Host 在线。',
    AndroidHostStatus.authenticationInvalid => 'Mac Host 认证失效，请重新连接或配对。',
    AndroidHostStatus.versionIncompatible => 'Mac Host 协议版本不兼容，请升级两端应用。',
    AndroidHostStatus.permissionDenied => 'Mac Host 拒绝了此设备的访问权限。',
    AndroidHostStatus.timedOut => 'Mac Host 请求超时，请检查网络与服务状态。',
    AndroidHostStatus.outcomeUnknown => '远端执行结果未知，请先在 Mac 上确认执行状态。',
  };

  @override
  Future<List<RunSummary>> listRecentRuns() async {
    final summaries = _localActivitySnapshot();
    final hosts = hostManager.hosts
        .where((host) => hostManager.isConnected(host.hostId))
        .toList(growable: false);
    await Future.wait(
      hosts.map((host) async {
        try {
          await _loadRemoteConnections(host);
          // Host activity contains only opaque capability references. Search
          // first so every displayed item can be mapped back to a visible,
          // source-qualified Android capability ID.
          await _searchRemoteCapabilities(host, const SearchQuery(''));
          final response = await hostManager.call(
            host.hostId,
            'run.listRecent',
            const {'limit': 100},
          );
          final rawRuns = response['runs'];
          if (rawRuns is! List) {
            throw const FormatException('Mac Host activity list is invalid');
          }
          for (final raw in rawRuns) {
            final summary = RunSummary.fromJson(raw);
            final capability = _remoteCapabilities.values
                .where(
                  (item) =>
                      item.hostId == host.hostId &&
                      item.remoteId.key == summary.capability.key,
                )
                .firstOrNull
                ?.capability;
            if (capability == null) continue;
            final runId = RunId(_remoteRunKey(host.hostId, summary.id.value));
            final existing = summaries.indexWhere(
              (item) => item.id.value == runId.value,
            );
            final remoteSummary = RunSummary(
              runId,
              capability.id,
              RunEvent(
                runId: runId,
                sequence: summary.latest.sequence,
                state: summary.latest.state,
                occurredAt: summary.latest.occurredAt,
                failure: summary.latest.failure,
              ),
            );
            if (existing >= 0) {
              final cached = summaries[existing];
              if (cached.capability.key == capability.id.key &&
                  cached.latest.state == RunState.outcomeUnknown &&
                  _isConfirmedRemoteTerminal(summary.latest.state)) {
                summaries[existing] = remoteSummary;
              }
            } else if (!_matchesCachedRemoteActivity(
              summaries,
              capability,
              summary,
            )) {
              summaries.add(remoteSummary);
            }
          }
        } on Object {
          // A Host may deny activity access or disconnect while another
          // source remains usable. Keep its local cache and other Hosts.
        }
      }),
    );
    summaries.sort(
      (a, b) => b.latest.occurredAt.compareTo(a.latest.occurredAt),
    );
    return List.unmodifiable(summaries.take(100));
  }

  @override
  Future<RunSummary?> lookupRunActivity(RunId id) async {
    final run = _runs[id.value];
    final hostId = run?.remoteHostId;
    if (run != null &&
        run.state == RunState.outcomeUnknown &&
        run.remoteRunId == null &&
        hostId != null) {
      final operationId = run.remoteOperationId;
      if (operationId != null && hostManager.isConnected(hostId)) {
        try {
          final response = await hostManager.call(
            hostId,
            'run.lookupOperation',
            {'operationId': operationId},
          );
          run.remoteRunId = RunHandle.fromJson(response['run']).id.value;
        } on Object {
          // An older Host, expired record or disconnected session cannot
          // confirm this run. Never retry the mutation to obtain an ID.
        }
      }
    }
    final activityId = run == null ? id : _activityRunId(run);
    final cached = _activity
        .where(
          (summary) =>
              summary.id.value == activityId.value ||
              summary.id.value == id.value,
        )
        .firstOrNull;
    final observed = (await listRecentRuns())
        .where((summary) => summary.id.value == activityId.value)
        .firstOrNull;
    if (cached == null || cached.latest.state != RunState.outcomeUnknown) {
      return observed;
    }
    if (observed == null ||
        observed.capability.key != cached.capability.key ||
        !_isConfirmedRemoteTerminal(observed.latest.state)) {
      return cached;
    }
    await _mutate(() async {
      // A query can complete after the user clears activity. Update only the
      // original cached row, never recreate a removed or replaced record.
      final index = _activity.indexOf(cached);
      if (index < 0) return;
      _activity[index] = observed;
      try {
        await _persistActivity();
      } on Object {
        _notices.add('已确认 Mac Host 的运行结果，但未能保存到本机活动记录。');
      }
      if (!_changes.isClosed) _changes.add(null);
    });
    return observed;
  }

  bool _isConfirmedRemoteTerminal(RunState state) => switch (state) {
    RunState.succeeded ||
    RunState.failed ||
    RunState.cancelled ||
    RunState.timedOut => true,
    _ => false,
  };

  String _remoteRunKey(String hostId, String remoteRunId) =>
      'remote-run:$hostId:$remoteRunId';

  bool _matchesCachedRemoteActivity(
    List<RunSummary> cached,
    Capability capability,
    RunSummary remote,
  ) => cached.any(
    (item) =>
        item.capability.connection.value == capability.id.connection.value &&
        item.capability.kind == capability.id.kind &&
        item.latest.sequence == remote.latest.sequence &&
        item.latest.state == remote.latest.state &&
        item.latest.occurredAt.isAtSameMomentAs(remote.latest.occurredAt),
  );

  @override
  Future<Connection> addConnection(ConnectionSpec spec) async {
    final report = await testConnectionSetup(
      ConnectionSetupDraft(
        adapterId: spec.npmCli == null
            ? 'mcp-http'
            : spec.kind == ConnectionKind.mcpStdio
            ? 'npm-stdio'
            : 'npm-cli',
        spec: spec,
      ),
    );
    if (!report.canSave) throw StateError(report.checks.last.detail);
    return saveConnectionSetup(report.draftId);
  }

  @override
  Future<void> removeConnection(ConnectionId id) async {
    final remote = _remoteConnections[id.value];
    if (remote != null) {
      await hostManager.call(remote.hostId, 'connection.remove', {
        'operationId': _newHostOperationId(),
        'connectionId': remote.remoteId,
      }, sideEffect: true);
      _remoteConnections.remove(id.value);
      _remoteConnectionsByHost[remote.hostId]?.remove(remote.remoteId);
      _remoteCapabilities.removeWhere(
        (_, capability) =>
            capability.hostId == remote.hostId &&
            capability.remoteId.connection.value == remote.remoteId,
      );
      return;
    }
    await _mutate(() async {
      final entry = _entries[id.value];
      if (entry == null) return;
      final token = entry.spec.hasCredential
          ? await _credentials.read(id.value)
          : null;
      if (entry.spec.hasCredential) await _credentials.delete(id.value);
      try {
        await _persistConnections(excluding: id.value);
      } catch (_) {
        if (token != null) await _credentials.write(id.value, token);
        rethrow;
      }
      _entries.remove(id.value);
      final allTerminalsClosed = await _closeLocalTerminals(connectionId: id);
      await _retireEntry(entry);
      if (!allTerminalsClosed) {
        _notices.add('连接已删除，但有本机终端未确认关闭。');
        if (!_changes.isClosed) _changes.add(null);
      }
    });
  }

  @override
  Future<void> moveConnection(ConnectionId id, int offset) async {
    final remote = _remoteConnections[id.value];
    if (remote != null) {
      await hostManager.call(remote.hostId, 'connection.move', {
        'operationId': _newHostOperationId(),
        'connectionId': remote.remoteId,
        'offset': offset.clamp(-1, 1),
      }, sideEffect: true);
      return;
    }
    await _mutate(() async {
      final entries = _entries.values.toList();
      final from = entries.indexWhere((entry) => entry.id == id.value);
      if (from < 0) return;
      final to = (from + offset).clamp(0, entries.length - 1);
      if (from == to) return;
      final item = entries.removeAt(from);
      entries.insert(to, item);
      await _store.saveConnections([
        for (final entry in entries) (id: entry.id, spec: entry.spec),
      ]);
      _entries
        ..clear()
        ..addEntries(entries.map((entry) => MapEntry(entry.id, entry)));
    });
  }

  @override
  Future<Connection> refreshConnection(ConnectionId id) async {
    if (_disposing) throw StateError('运行时正在关闭');
    final remote = _remoteConnections[id.value];
    if (remote != null) {
      final host = hostManager.hosts
          .where((item) => item.hostId == remote.hostId)
          .firstOrNull;
      if (host == null) throw ArgumentError('Mac Host 不存在');
      final response = await hostManager.call(
        remote.hostId,
        'connection.refresh',
        {'operationId': _newHostOperationId(), 'connectionId': remote.remoteId},
      );
      final decoded = Connection.fromJson(response);
      remote.setConnection(_mapRemoteConnection(host, decoded));
      return remote.connection;
    }
    final entry = _entries[id.value];
    if (entry == null) throw ArgumentError('连接不存在');
    await _refresh(entry);
    if (entry.retired || _disposing) throw StateError('连接已移除或运行时已关闭');
    return entry.toConnection();
  }

  void _validateSpec(ConnectionSpec spec, {bool saved = false}) {
    spec.validate();
    if (spec.label.trim().isEmpty || spec.label.length > 100) {
      throw const FormatException('连接名称应为 1–100 个字符');
    }
    if (spec.npmCli != null) {
      if (!{ConnectionKind.cli, ConnectionKind.mcpStdio}.contains(spec.kind) ||
          spec.executionTarget.kind != ExecutionTargetKind.device ||
          spec.executable != null ||
          (spec.kind == ConnectionKind.cli && spec.arguments.isNotEmpty) ||
          spec.workingDirectory != null ||
          spec.url != null ||
          spec.manifestPath != null ||
          spec.profileId != null ||
          spec.hasCredential ||
          spec.authToken != null) {
        throw const FormatException('Android npm CLI 连接字段无效');
      }
      if (spec.kind == ConnectionKind.mcpStdio) {
        AndroidNodeStdioClient.validateArguments(spec.arguments);
      }
      return;
    }
    if (spec.kind != ConnectionKind.mcpHttp ||
        spec.executionTarget.kind != ExecutionTargetKind.device ||
        spec.executable != null ||
        spec.arguments.isNotEmpty ||
        spec.workingDirectory != null ||
        spec.manifestPath != null ||
        spec.profileId != null) {
      throw const FormatException('Android 当前仅支持本机 HTTP MCP 或已安装 npm CLI');
    }
    if (!saved &&
        spec.hasCredential &&
        (spec.authToken == null || spec.authToken!.isEmpty)) {
      throw const FormatException('新连接需要重新输入 Bearer Token');
    }
    final uri = Uri.tryParse(spec.url ?? '');
    if (uri == null ||
        !uri.hasAuthority ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw const FormatException('请输入有效的 HTTP(S) MCP 地址，且不要把凭证写入 URL');
    }
    if (uri.scheme == 'http' && !_isLoopbackMcpHost(uri.host)) {
      throw const FormatException(
        '远程 MCP 地址必须使用 HTTPS；HTTP 仅允许 localhost 或 127.0.0.1',
      );
    }
  }

  bool _isLoopbackMcpHost(String host) =>
      host.toLowerCase() == 'localhost' || host == '127.0.0.1';

  ConnectionSpec _storedSpec(ConnectionSpec spec) => ConnectionSpec(
    kind: spec.kind,
    label: spec.label.trim(),
    url: spec.url,
    npmCli: spec.npmCli,
    arguments: List.unmodifiable(spec.arguments),
    hasCredential: spec.authToken?.isNotEmpty == true || spec.hasCredential,
  );

  String _newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${++_serial}';

  void _expireDrafts() {
    final now = DateTime.now();
    _drafts.removeWhere((_, draft) {
      if (!now.isAfter(draft.expiresAt)) return false;
      draft.discarded = true;
      draft.timer.cancel();
      return true;
    });
  }

  @override
  Future<String?> detectExecutable(String adapterId) async => null;

  @override
  Future<ConnectionSetupReport> testConnectionSetup(
    ConnectionSetupDraft draft,
  ) async {
    _expireDrafts();
    final id = _newId('setup');
    if (draft.adapterId == 'npm-cli' || draft.adapterId == 'npm-stdio') {
      final stdio = draft.adapterId == 'npm-stdio';
      try {
        if (draft.values.isNotEmpty ||
            draft.spec.kind !=
                (stdio ? ConnectionKind.mcpStdio : ConnectionKind.cli)) {
          throw const FormatException('npm 连接类型不匹配');
        }
        _validateSpec(draft.spec);
        final spec = _storedSpec(draft.spec);
        if (!await isLocalNpmPackageManagementAvailable()) {
          throw const FormatException('当前 Android 构建未包含本地 npm 运行时');
        }
        final reference = spec.npmCli;
        if (reference == null) {
          throw const FormatException('请选择已安装的 npm CLI');
        }
        final capabilities = await _readNpmInventory();
        final installed = capabilities.installedPackages
            .where((item) => item.id.value == reference.packageId.value)
            .firstOrNull;
        if (installed == null || !installed.bins.contains(reference.bin)) {
          throw const FormatException('所选 npm CLI 已不存在，请重新选择');
        }
        if (stdio) {
          final session = await _stdio.connect(
            id,
            reference,
            arguments: spec.arguments,
          );
          await session.close();
        } else if (_nodeProbeClient.requireIsolatedExecution &&
            !await _nodeProbeClient.supportsIsolatedCli(
              reference.packageId,
              reference.bin,
            )) {
          throw const FormatException(
            AndroidNodeProbeClient.isolationUnavailable,
          );
        }
        _stageConnectionDraft(id, spec);
        return ConnectionSetupReport(
          draftId: id,
          checks: [
            SetupCheck(
              stdio ? '本机 stdio MCP' : '本机 CLI',
              SetupCheckStatus.passed,
              stdio ? 'MCP 握手与功能发现成功。' : '已安装的包与命令入口有效；测试阶段不会执行 CLI。',
            ),
          ],
          canSave: true,
        );
      } on Object catch (cause) {
        return ConnectionSetupReport(
          draftId: id,
          checks: [
            SetupCheck(
              '本机 CLI',
              SetupCheckStatus.failed,
              _npmSetupFailure(cause),
            ),
          ],
          canSave: false,
        );
      }
    }
    if (draft.adapterId != 'mcp-http' || draft.values.isNotEmpty) {
      throw const FormatException('请选择受支持的 HTTP MCP 连接类型');
    }
    try {
      _validateSpec(draft.spec);
      if (draft.spec.kind != ConnectionKind.mcpHttp) {
        throw const FormatException('HTTP MCP 连接类型不匹配');
      }
      final session = await AndroidMcpSession.connect(
        id,
        Uri.parse(draft.spec.url!),
        draft.spec.authToken,
      );
      await session.close();
      _stageConnectionDraft(id, draft.spec);
      return ConnectionSetupReport(
        draftId: id,
        checks: const [
          SetupCheck('连通性', SetupCheckStatus.passed, 'MCP 握手与功能发现成功。'),
        ],
        canSave: true,
      );
    } catch (cause) {
      return ConnectionSetupReport(
        draftId: id,
        checks: [
          SetupCheck('连接测试', SetupCheckStatus.failed, _safeFailure(cause)),
        ],
        canSave: false,
      );
    }
  }

  void _stageConnectionDraft(String id, ConnectionSpec spec) {
    late final _AndroidDraft staged;
    staged = _AndroidDraft(
      spec,
      DateTime.now().add(_draftTtl),
      Timer(_draftTtl, () {
        staged.discarded = true;
        _drafts.remove(id);
      }),
    );
    _drafts[id] = staged;
  }

  @override
  Future<Connection> saveConnectionSetup(String draftId) async {
    _expireDrafts();
    final draft = _drafts[draftId];
    if (draft == null) throw StateError('连接测试已过期，请重新测试');
    if (!_savingDrafts.add(draftId)) {
      throw StateError('连接正在保存，请等待当前操作完成');
    }
    try {
      return await _mutate(() async {
        if (!_draftIsCurrent(draftId, draft)) {
          throw StateError('连接测试已取消或过期，请重新测试');
        }
        if (draft.spec.npmCli case final reference?) {
          if (_removingNpmPackageIds.contains(reference.packageId.value)) {
            throw StateError('此 npm 包正在移除，请刷新包清单后重试');
          }
          final AndroidNodeProbeCapabilities capabilities;
          try {
            capabilities = await _readNpmInventory();
          } on PlatformException catch (cause) {
            throw StateError(_npmSetupFailure(cause));
          }
          final installed = capabilities.installedPackages
              .where((item) => item.id.value == reference.packageId.value)
              .firstOrNull;
          if (installed == null || !installed.bins.contains(reference.bin)) {
            throw StateError('所选 npm CLI 已不存在，请重新选择');
          }
        }
        final id = _newId(
          draft.spec.npmCli == null
              ? 'android-http'
              : draft.spec.kind == ConnectionKind.mcpStdio
              ? 'android-npm-stdio'
              : 'android-npm-cli',
        );
        final spec = _storedSpec(draft.spec);
        final token = draft.spec.authToken;
        var tokenWritten = false;
        var configWritten = false;
        _AndroidEntry? entry;
        try {
          if (token != null && token.isNotEmpty) {
            await _credentials.write(id, token);
            tokenWritten = true;
          }
          if (!_draftIsCurrent(draftId, draft)) {
            throw StateError('连接测试已取消或过期，请重新测试');
          }
          await _store.saveConnections([
            for (final item in _entries.values) (id: item.id, spec: item.spec),
            (id: id, spec: spec),
          ]);
          configWritten = true;
          entry = _AndroidEntry(id, spec);
          _entries[id] = entry;
          await _refresh(entry);
          if (!_draftIsCurrent(draftId, draft)) {
            throw StateError('连接测试已取消或过期，请重新测试');
          }
          _drafts.remove(draftId)?.timer.cancel();
          return entry.toConnection();
        } catch (_) {
          if (configWritten) {
            _entries.remove(id);
            await _persistConnections();
          }
          if (entry != null) await _retireEntry(entry);
          if (tokenWritten) await _credentials.delete(id);
          rethrow;
        }
      });
    } finally {
      _savingDrafts.remove(draftId);
    }
  }

  bool _draftIsCurrent(String id, _AndroidDraft draft) =>
      identical(_drafts[id], draft) &&
      !draft.discarded &&
      DateTime.now().isBefore(draft.expiresAt);

  @override
  Future<void> discardConnectionSetup(String draftId) async {
    final draft = _drafts.remove(draftId);
    if (draft == null) return;
    draft.discarded = true;
    draft.timer.cancel();
  }

  Future<void> _persistConnections({String? excluding}) =>
      _store.saveConnections([
        for (final entry in _entries.values)
          if (entry.id != excluding) (id: entry.id, spec: entry.spec),
      ]);

  Future<void> _retireEntry(_AndroidEntry entry) async {
    entry.retired = true;
    try {
      await entry.refreshing;
    } finally {
      final session = entry.session;
      entry.session = null;
      await session?.close();
    }
  }

  Future<void> _refresh(_AndroidEntry entry) {
    if (_disposing || entry.retired) return Future.value();
    return entry.refreshing ??= _refreshOnce(entry).whenComplete(() {
      entry.refreshing = null;
    });
  }

  Future<void> _refreshOnce(_AndroidEntry entry) async {
    final previous = entry.session;
    entry.session = null;
    await previous?.close();
    if (_disposing || entry.retired) return;
    entry.capabilities = const [];
    entry.status = ConnectionStatus.connecting;
    if (entry.spec.npmCli case final reference?) {
      try {
        if (!await isLocalNpmPackageManagementAvailable()) {
          entry.status = ConnectionStatus.unavailable;
          entry.diagnostic = '当前 Android 构建未包含本地 npm 运行时。';
          return;
        }
        final capabilities = await _readNpmInventory();
        final installed = capabilities.installedPackages
            .where((item) => item.id.value == reference.packageId.value)
            .firstOrNull;
        entry.npmPackageSpec = installed?.spec;
        if (installed == null || !installed.bins.contains(reference.bin)) {
          entry.status = ConnectionStatus.unavailable;
          entry.diagnostic = installed == null
              ? '此连接引用的包已不在设备上。请用已安装的包新建连接，确认可用后再删除旧连接。'
              : '当前包没有命令入口 ${reference.bin}。请选用可用的入口新建连接。';
          return;
        }
        if (_disposing || entry.retired) return;
        if (entry.spec.kind == ConnectionKind.mcpStdio) {
          _attachSession(
            entry,
            await _stdio.connect(
              entry.id,
              reference,
              arguments: entry.spec.arguments,
            ),
          );
          return;
        }
        entry.terminalAvailable =
            !_nodeProbeClient.requireIsolatedExecution &&
            await _stdio.available();
        entry.npmCliIsolated = await _nodeProbeClient.supportsIsolatedCli(
          installed.id,
          reference.bin,
        );
        if (_disposing || entry.retired) return;
        if (_nodeProbeClient.requireIsolatedExecution &&
            !entry.npmCliIsolated) {
          throw const FormatException(
            AndroidNodeProbeClient.isolationUnavailable,
          );
        }
        entry.capabilities = [_npmCliCapability(entry, installed)];
        entry.status = ConnectionStatus.ready;
        entry.diagnostic = null;
      } on Object catch (cause) {
        entry.status = ConnectionStatus.unavailable;
        entry.diagnostic =
            cause is PlatformException && cause.code == 'stdioCapacity'
            ? _stdioCapacityMessage
            : cause is FormatException &&
                  cause.message == AndroidNodeProbeClient.isolationUnavailable
            ? AndroidNodeProbeClient.isolationUnavailable
            : entry.spec.kind == ConnectionKind.mcpStdio
            ? '无法连接本机 MCP，请确认所选 bin 支持 stdio，并检查启动参数。'
            : '无法读取本机 npm 包列表，请稍后刷新。';
      }
      return;
    }
    try {
      final token = entry.spec.hasCredential
          ? await _credentials.read(entry.id)
          : null;
      if (entry.spec.hasCredential && (token == null || token.isEmpty)) {
        throw StateError('连接凭证缺失');
      }
      if (_disposing || entry.retired) return;
      final session = await AndroidMcpSession.connect(
        entry.id,
        Uri.parse(entry.spec.url!),
        token,
      );
      _attachSession(entry, session);
    } catch (cause) {
      entry.status = ConnectionStatus.unavailable;
      entry.diagnostic = _safeFailure(cause);
    }
  }

  void _attachSession(_AndroidEntry entry, AndroidMcpSession session) {
    entry.session = session;
    // A late handshake still belongs to this entry. Retirement waits for the
    // refresh and closes it without publishing its tools.
    if (_disposing || entry.retired) return;
    session.client.onclose = () {
      if (!identical(entry.session, session)) return;
      entry.session = null;
      entry.capabilities = const [];
      entry.status = ConnectionStatus.unavailable;
      entry.diagnostic = entry.spec.kind == ConnectionKind.mcpStdio
          ? '本机 MCP 进程已结束，请刷新连接。'
          : 'MCP 连接已断开，请检查网络后刷新连接。';
      if (!_changes.isClosed) _changes.add(null);
    };
    entry.capabilities = session.capabilities;
    entry.version = session.protocolVersion;
    entry.status = ConnectionStatus.ready;
    entry.diagnostic = null;
  }

  void _pruneActivity() {
    final cutoff = DateTime.now().toUtc().subtract(
      Duration(days: _preferences.activityRetentionDays),
    );
    _activity.removeWhere((run) => run.latest.occurredAt.isBefore(cutoff));
    if (_activity.length > 100) _activity.removeRange(100, _activity.length);
  }

  List<RunSummary> _localActivitySnapshot() {
    final active = _runs[_activeNpmCliRunId];
    return [
      if (active != null && active.state == RunState.running)
        RunSummary(
          active.id,
          active.capability,
          RunEvent(
            runId: active.id,
            state: active.state,
            sequence: active.history.last.sequence,
            occurredAt: active.history.last.occurredAt,
          ),
        ),
      ..._activity,
    ];
  }

  Future<void> _persistActivity() => _store.write('activity', [
    for (final summary in _localActivitySnapshot().take(100)) summary.toJson(),
  ]);

  static const _stdioCapacityMessage = '已有两个本机 MCP 会话同时运行。请先释放一个会话，再重试。';

  String _npmSetupFailure(Object cause) {
    if (cause is PlatformException && cause.code == 'stdioCapacity') {
      return _stdioCapacityMessage;
    }
    if (cause is FormatException &&
        const {
          '当前 Android 构建未包含本地 npm 运行时',
          '连接名称应为 1–100 个字符',
          'Android npm CLI 连接字段无效',
          '请选择已安装的 npm CLI',
          '所选 npm CLI 已不存在，请重新选择',
          AndroidNodeProbeClient.isolationUnavailable,
        }.contains(cause.message)) {
      return cause.message;
    }
    if (cause is PlatformException && cause.code == 'busy') {
      return '本机 npm 运行时正在处理其他请求，请稍后重试。';
    }
    return '未能验证本机 npm CLI，请刷新已安装包列表后重试。';
  }

  String _safeFailure(Object cause) {
    if (cause is FormatException) {
      const safeMessages = {
        'Android 当前仅支持本机 HTTP MCP 连接',
        '连接名称应为 1–100 个字符',
        '新连接需要重新输入 Bearer Token',
        '请输入有效的 HTTP(S) MCP 地址，且不要把凭证写入 URL',
        '远程 MCP 地址必须使用 HTTPS；HTTP 仅允许 localhost 或 127.0.0.1',
      };
      if (safeMessages.contains(cause.message)) return cause.message;
    }
    if (cause is TimeoutException) return '连接超时，请检查网络与服务状态。';
    if (cause is SocketException || cause is HttpException) {
      return '网络或服务连接中断，请检查地址与网络。';
    }
    switch (_mcpHttpFailurePhase(cause)) {
      case RuntimeFailure.mcpHttpAuthenticationPhase:
        return 'MCP 认证失败，请检查 Bearer Token。';
      case RuntimeFailure.mcpHttpAuthorizationPhase:
        return 'MCP 服务拒绝访问，请检查账号权限。';
    }
    if (cause is StateError && cause.message == '连接凭证缺失') {
      return 'MCP 凭证已丢失，请删除连接后重新添加。';
    }
    return 'MCP 连接失败，请检查地址、协议与服务状态。';
  }

  String? _mcpHttpFailurePhase(Object cause) {
    // Only the transport's status prefix is diagnostic evidence. The body
    // may contain unrelated status numbers or sensitive server text.
    if (cause is mcp.McpError && cause.code == 0) {
      if (cause.message.startsWith('Error POSTing to endpoint (HTTP 401):')) {
        return RuntimeFailure.mcpHttpAuthenticationPhase;
      }
      if (cause.message.startsWith('Error POSTing to endpoint (HTTP 403):')) {
        return RuntimeFailure.mcpHttpAuthorizationPhase;
      }
    }
    return null;
  }

  @override
  Future<JsonMap?> loadActionManifest(ConnectionId id) async => _unavailable();

  @override
  Future<JsonMap> readActionManifestFile(String path) async => _unavailable();

  @override
  Future<void> saveActionManifest(ConnectionId id, JsonMap manifest) async =>
      _unavailable();

  @override
  Future<void> exportActionManifest(
    ConnectionId id,
    JsonMap manifest,
    String path,
  ) async => _unavailable();

  @override
  Future<RunHandle> invoke(
    CapabilityId id,
    JsonMap arguments, {
    bool permissionGranted = false,
  }) async {
    final remote = _remoteCapabilities[id.key];
    if (remote != null) {
      return _startRemoteInvocation(
        id,
        remote,
        arguments,
        permissionGranted: permissionGranted,
      );
    }
    final entry = _entries[id.connection.value];
    if (entry?.spec.npmCli != null && entry?.spec.kind == ConnectionKind.cli) {
      return _invokeNpmCli(
        entry!,
        id,
        arguments,
        permissionGranted: permissionGranted,
      );
    }
    if (entry?.session == null) throw StateError('连接不可用，请先刷新');
    final matches = entry!.capabilities.where((item) => item.id.key == id.key);
    if (matches.isEmpty || id.kind != CapabilityKind.mcpTool) {
      throw ArgumentError('工具不存在，请刷新连接');
    }
    final run = _AndroidRun(RunId(_newId('run')), id);
    _runs[run.id.value] = run;
    _emit(run, RunState.created);
    _emit(run, RunState.validating);
    if (matches.single.permission != PermissionLevel.read &&
        !permissionGranted) {
      _emit(
        run,
        RunState.failed,
        failure: const RuntimeFailure(
          RuntimeErrorCode.permissionDenied,
          '需要确认此功能的执行权限',
          phase: 'permission',
        ),
      );
      return RunHandle(run.id);
    }
    try {
      final schema = matches.single.inputSchema;
      if (schema.isNotEmpty) {
        compileJsonSchemaValidator(
          mcp.JsonSchema.fromJson(Map<String, dynamic>.from(schema)),
        )(arguments);
      }
    } catch (_) {
      _emit(
        run,
        RunState.failed,
        failure: const RuntimeFailure(
          RuntimeErrorCode.invalidArguments,
          '参数不符合工具要求，请检查字段与类型',
          phase: 'validation',
        ),
      );
      return RunHandle(run.id);
    }
    _emit(run, RunState.running);
    unawaited(_call(run, entry.session!, arguments));
    return RunHandle(run.id);
  }

  Future<RunHandle> _invokeNpmCli(
    _AndroidEntry entry,
    CapabilityId id,
    JsonMap arguments, {
    required bool permissionGranted,
  }) async {
    final capability = entry.capabilities
        .where((item) => item.id.key == id.key)
        .firstOrNull;
    if (entry.status != ConnectionStatus.ready || capability == null) {
      throw StateError('本机 npm CLI 不可用，请刷新连接');
    }
    final reference = entry.spec.npmCli!;
    final run = _AndroidRun(RunId(_newId('run')), id)
      ..localNpmCli = true
      ..npmCliIsolated = entry.npmCliIsolated;
    _runs[run.id.value] = run;
    _emit(run, RunState.created);
    _emit(run, RunState.validating);
    if (!permissionGranted) {
      _emit(
        run,
        RunState.failed,
        failure: const RuntimeFailure(
          RuntimeErrorCode.permissionDenied,
          '运行本机 CLI 需要确认执行权限',
          phase: 'permission',
        ),
      );
      return RunHandle(run.id);
    }
    if (_activeNpmCliRunId != null || _activeNpmOperationId != null) {
      _emit(
        run,
        RunState.failed,
        failure: const RuntimeFailure(
          RuntimeErrorCode.connectionFailed,
          '另一个本机 npm 操作正在运行，请稍后重试。',
          phase: 'cli',
        ),
      );
      return RunHandle(run.id);
    }
    late final List<String> argv;
    try {
      argv = AndroidNodeProbeClient.checkedCliArguments(
        arguments.containsKey('argv') ? arguments['argv'] : const <String>[],
      );
      compileJsonSchemaValidator(
        mcp.JsonSchema.fromJson(
          Map<String, dynamic>.from(capability.inputSchema),
        ),
      )(arguments);
    } on Object {
      _emit(
        run,
        RunState.failed,
        failure: const RuntimeFailure(
          RuntimeErrorCode.invalidArguments,
          '请用 argv 字符串数组传参，最多 32 项，每项长度不超过 2048，总长度不超过 8192，不能包含空字符。',
          phase: 'validation',
        ),
      );
      return RunHandle(run.id);
    }
    _activeNpmCliRunId = run.id.value;
    _emit(run, RunState.running);
    final checkpoint = _persistActivity();
    unawaited(_runNpmCli(run, reference, argv));
    _changes.add(null);
    try {
      await checkpoint;
    } on Object {
      _notices.add('本次命令已派发，但未能保存运行中的活动记录。');
    }
    return RunHandle(run.id);
  }

  Capability _npmCliCapability(
    _AndroidEntry entry,
    InstalledNpmPackage installed,
  ) {
    final reference = entry.spec.npmCli!;
    return Capability(
      id: CapabilityId(
        ConnectionId(entry.id),
        CapabilityKind.cliAction,
        reference.bin,
      ),
      title:
          '${installed.spec.name}@${installed.spec.version} · ${reference.bin}',
      description: '在此 Android 设备上运行已安装 npm 包中的 JavaScript 命令。',
      permission: PermissionLevel.unknown,
      inputSchema: const {
        'type': 'object',
        'additionalProperties': false,
        'properties': {
          'argv': {
            'type': 'array',
            'description': '每个参数单独填写为一个字符串，例如 ["--version"]。最多 32 项，不含命令名称。',
            'items': {'type': 'string', 'maxLength': 2048},
            'maxItems': 32,
          },
        },
      },
    );
  }

  Future<void> _runNpmCli(
    _AndroidRun run,
    NpmCliReference reference,
    List<String> arguments,
  ) async {
    final elapsed = Stopwatch()..start();
    try {
      final result = await _nodeProbeClient.runInstalledCli(
        runId: run.id,
        isolate: run.npmCliIsolated,
        packageId: reference.packageId,
        bin: reference.bin,
        arguments: arguments,
      );
      if (_disposing || run.terminal) return;
      final payload = _decodeNpmCliResult(result, reference);
      final rawStdout = payload['stdout']! as String;
      final rawStderr = payload['stderr']! as String;
      final outputTruncated =
          payload['outputTruncated'] == true ||
          rawStdout.length > 64 * 1024 ||
          rawStderr.length > 64 * 1024;
      final stdout = _redactNpmCliOutput(rawStdout);
      final stderr = _redactNpmCliOutput(rawStderr);
      final blocks = <ResultBlock>[
        if (stdout.isNotEmpty) ResultBlock(ResultKind.text, stdout),
        if (stderr.isNotEmpty) ResultBlock(ResultKind.text, 'stderr:\n$stderr'),
        ResultBlock(ResultKind.json, {
          'exitCode': result.exitCode,
          'durationMs': elapsed.elapsedMilliseconds,
          'outputTruncated': outputTruncated,
        }),
      ];
      final RunState state;
      final RuntimeFailure? failure;
      if (outputTruncated) {
        state = RunState.failed;
        failure = const RuntimeFailure(
          RuntimeErrorCode.outputLimitExceeded,
          'CLI 输出超过显示上限，结果可能不完整。',
          phase: 'cli',
        );
      } else if (result.exitCode != 0) {
        state = RunState.failed;
        failure = RuntimeFailure(
          RuntimeErrorCode.internal,
          'CLI 以退出码 ${result.exitCode} 结束。',
          phase: 'cli',
        );
      } else {
        state = RunState.succeeded;
        failure = null;
      }
      _emit(run, state, blocks: blocks, failure: failure);
    } on Object catch (error) {
      if (_disposing || run.terminal) return;
      // These native refusal codes are issued before starting the command.
      // A lost or malformed receipt cannot establish whether it ran.
      final failure = switch (error) {
        FormatException(message: AndroidNodeProbeClient.isolationUnavailable) =>
          const RuntimeFailure(
            RuntimeErrorCode.connectionFailed,
            AndroidNodeProbeClient.isolationUnavailable,
            phase: 'cli',
          ),
        PlatformException(code: 'busy') => const RuntimeFailure(
          RuntimeErrorCode.connectionFailed,
          '本机运行时正在处理其他请求，此命令未启动。请稍后重试。',
          phase: 'cli',
        ),
        PlatformException(code: 'invalidArgument') => const RuntimeFailure(
          RuntimeErrorCode.invalidArguments,
          '本机运行时拒绝了命令参数，此命令未启动。',
          phase: 'validation',
        ),
        _ => const RuntimeFailure(
          RuntimeErrorCode.outcomeUnknown,
          '本机 CLI 已派发，但未收到有效结果；执行结果未知，请检查命令影响后再决定是否重试。',
          phase: 'cli',
        ),
      };
      _emit(
        run,
        failure.code == RuntimeErrorCode.outcomeUnknown
            ? RunState.outcomeUnknown
            : RunState.failed,
        failure: failure,
      );
    } finally {
      if (_activeNpmCliRunId == run.id.value) _activeNpmCliRunId = null;
      if (!_changes.isClosed) _changes.add(null);
    }
  }

  JsonMap _decodeNpmCliResult(
    AndroidNodeProbeResult result,
    NpmCliReference reference,
  ) {
    try {
      final decoded = jsonDecode(result.detail);
      if (decoded is! Map) throw const FormatException('CLI result is invalid');
      final payload = jsonObject(decoded, 'androidNpmCliResult');
      if (payload['action'] != 'run-cli' ||
          payload['packageId'] != reference.packageId.value ||
          payload['bin'] != reference.bin ||
          payload['exitCode'] != result.exitCode ||
          payload['stdout'] is! String ||
          payload['stderr'] is! String ||
          payload['outputTruncated'] is! bool) {
        throw const FormatException('CLI result does not match its request');
      }
      return payload;
    } on Object {
      throw const FormatException('本机 CLI 未返回有效终态回执');
    }
  }

  String _redactNpmCliOutput(String value) {
    var safe = value;
    final privateRoot = _store.directory.path;
    if (privateRoot.isNotEmpty) {
      safe = safe.replaceAll(privateRoot, '<private path>');
    }
    safe = safe.replaceAll(
      RegExp(
        r'''/(?:data/(?:user(?:_de)?/\d+|data)/|storage/emulated/\d+/Android/data/)[^\s"'(),;]+''',
      ),
      '<private path>',
    );
    return safe.length <= 64 * 1024 ? safe : '${safe.substring(0, 64 * 1024)}…';
  }

  Future<void> _refreshNpmCliConnections() async {
    final entries = _entries.values
        .where(
          (entry) =>
              entry.spec.kind == ConnectionKind.cli &&
              entry.spec.npmCli != null,
        )
        .toList(growable: false);
    await Future.wait(entries.map(_refresh));
    if (entries.isNotEmpty && !_changes.isClosed) _changes.add(null);
  }

  Future<RunHandle> _startRemoteInvocation(
    CapabilityId id,
    _AndroidRemoteCapability remote,
    JsonMap arguments, {
    required bool permissionGranted,
  }) async {
    final run = _AndroidRun(RunId(_newId('run')), id);
    _runs[run.id.value] = run;
    _emit(run, RunState.created);
    _emit(run, RunState.validating);
    if (remote.capability.permission != PermissionLevel.read &&
        !permissionGranted) {
      _emit(
        run,
        RunState.failed,
        failure: const RuntimeFailure(
          RuntimeErrorCode.permissionDenied,
          '需要确认此功能的执行权限',
          phase: 'permission',
        ),
      );
      return RunHandle(run.id);
    }
    try {
      final schema = remote.capability.inputSchema;
      if (schema.isNotEmpty) {
        compileJsonSchemaValidator(
          mcp.JsonSchema.fromJson(Map<String, dynamic>.from(schema)),
        )(arguments);
      }
    } catch (_) {
      _emit(
        run,
        RunState.failed,
        failure: const RuntimeFailure(
          RuntimeErrorCode.invalidArguments,
          '参数不符合工具要求，请检查字段与类型',
          phase: 'validation',
        ),
      );
      return RunHandle(run.id);
    }
    _emit(run, RunState.running);
    unawaited(_invokeRemote(run, remote, arguments));
    return RunHandle(run.id);
  }

  Future<void> _invokeRemote(
    _AndroidRun run,
    _AndroidRemoteCapability remote,
    JsonMap arguments,
  ) async {
    if (!hostManager.isConnected(remote.hostId)) {
      final status = hostManager.statusFor(remote.hostId);
      _emit(
        run,
        RunState.failed,
        failure: RuntimeFailure(
          status == AndroidHostStatus.authenticationInvalid
              ? RuntimeErrorCode.authenticationRequired
              : RuntimeErrorCode.connectionFailed,
          _hostStatusDiagnostic(status),
          phase: status == AndroidHostStatus.authenticationInvalid
              ? RuntimeFailure.hostAuthenticationPhase
              : 'remote',
        ),
      );
      return;
    }
    run.remoteHostId = remote.hostId;
    final operationId = _newHostOperationId();
    run.remoteOperationId = operationId;
    try {
      final response = await hostManager.call(remote.hostId, 'run.invoke', {
        'operationId': operationId,
        'capability': remote.remoteId.toJson(),
        'permissionLevel': remote.capability.permission.name,
        'arguments': arguments,
      }, sideEffect: true);
      final rawRun = response['run'];
      if (rawRun is! Map) {
        _emit(
          run,
          RunState.outcomeUnknown,
          failure: const RuntimeFailure(
            RuntimeErrorCode.outcomeUnknown,
            'Mac Host 未返回运行编号，执行结果未知；请先在 Mac 上确认状态。',
            phase: 'invoke',
          ),
        );
        return;
      }
      final remoteRun = RunHandle.fromJson(rawRun);
      run.remoteHostId = remote.hostId;
      run.remoteRunId = remoteRun.id.value;
      run.remoteNotifications = hostManager
          .watchNotifications(remote.hostId)
          .listen(
            (notification) => _acceptRemoteNotification(run, notification),
            onError: (Object error) =>
                _failRemoteRun(run, error, afterDispatch: true),
            onDone: () {
              if (!run.terminal) {
                _failRemoteRun(
                  run,
                  const AndroidHostPairingException(
                    AndroidHostPairingFailure.transportClosed,
                  ),
                  afterDispatch: true,
                );
              }
            },
          );
      final subscription = await hostManager.call(
        remote.hostId,
        'run.subscribe',
        {'runId': remoteRun.id.value},
      );
      final subscriptionId = subscription['subscriptionId'];
      if (subscriptionId is! String || subscriptionId.isEmpty) {
        throw const FormatException('Mac Host run subscription is invalid');
      }
      if (run.remoteSubscriptionId != null &&
          run.remoteSubscriptionId != subscriptionId) {
        throw const FormatException('Mac Host run subscription did not match');
      }
      run.remoteSubscriptionId = subscriptionId;
      if (run.terminal) await run.remoteNotifications?.cancel();
    } on Object catch (error) {
      _failRemoteRun(run, error, afterDispatch: run.remoteHostId != null);
    }
  }

  void _acceptRemoteNotification(
    _AndroidRun run,
    Map<String, Object?> notification,
  ) {
    if (run.terminal ||
        notification['method'] != 'run.event' ||
        notification['params'] is! Map) {
      return;
    }
    try {
      final params = jsonObject(notification['params'], 'notification.params');
      final event = RunEvent.fromJson(params['event']);
      final notificationSequence = params['sequence'];
      if (event.runId.value != run.remoteRunId ||
          notificationSequence != event.sequence) {
        return;
      }
      final subscriptionId = params['subscriptionId'];
      if (subscriptionId is! String || subscriptionId.isEmpty) return;
      if (run.remoteSubscriptionId != null &&
          run.remoteSubscriptionId != subscriptionId) {
        return;
      }
      run.remoteSubscriptionId ??= subscriptionId;
      if (event.sequence <= (run.remoteSequence ?? -1)) return;
      run.remoteSequence = event.sequence;
      if (event.state == RunState.created ||
          event.state == RunState.validating) {
        return;
      }
      _emit(
        run,
        event.state,
        blocks: event.blocks,
        failure: event.failure,
        occurredAt: event.occurredAt,
      );
      if (run.terminal) unawaited(run.remoteNotifications?.cancel());
    } on Object {
      // Ignore malformed notifications; the authenticated RPC remains open.
    }
  }

  void _failRemoteRun(
    _AndroidRun run,
    Object error, {
    required bool afterDispatch,
  }) {
    if (run.terminal) return;
    final status = hostManager.statusFor(run.remoteHostId ?? '');
    final permissionDenied =
        status == AndroidHostStatus.permissionDenied ||
        error is AndroidHostRpcException && error.code == -32002;
    final authenticationRequired =
        status == AndroidHostStatus.authenticationInvalid ||
        error is AndroidHostRpcException && error.code == -32016;
    final unknown =
        afterDispatch &&
        (run.remoteRunId != null ||
            status == AndroidHostStatus.outcomeUnknown ||
            error is AndroidHostPairingException &&
                error.failure == AndroidHostPairingFailure.requestTimedOut ||
            error is AndroidHostRpcException && error.code == -32004 ||
            error is AndroidHostRpcException && error.code == -32603 ||
            error is AndroidHostPairingException &&
                error.failure == AndroidHostPairingFailure.transportClosed);
    if (unknown) {
      _emit(
        run,
        RunState.outcomeUnknown,
        failure: const RuntimeFailure(
          RuntimeErrorCode.outcomeUnknown,
          'Mac Host 连接中断，执行结果未知；请先在 Mac 上确认状态。',
          phase: 'remote',
        ),
      );
    } else {
      _emit(
        run,
        RunState.failed,
        failure: RuntimeFailure(
          permissionDenied
              ? RuntimeErrorCode.permissionDenied
              : authenticationRequired
              ? RuntimeErrorCode.authenticationRequired
              : error is AndroidHostPairingException &&
                    error.failure == AndroidHostPairingFailure.requestTimedOut
              ? RuntimeErrorCode.timedOut
              : RuntimeErrorCode.connectionFailed,
          permissionDenied
              ? 'Mac Host 拒绝了此设备的访问权限。'
              : authenticationRequired
              ? _hostStatusDiagnostic(AndroidHostStatus.authenticationInvalid)
              : _hostStatusDiagnostic(status),
          phase: authenticationRequired && !permissionDenied
              ? RuntimeFailure.hostAuthenticationPhase
              : 'remote',
        ),
      );
    }
    unawaited(run.remoteNotifications?.cancel());
  }

  String _newHostOperationId() =>
      'android-op-${DateTime.now().toUtc().millisecondsSinceEpoch}-${++_serial}';

  Future<void> _call(
    _AndroidRun run,
    AndroidMcpSession session,
    JsonMap arguments,
  ) async {
    try {
      final result = await session.call(run.capability.name, arguments);
      if (run.terminal) return;
      _emit(
        run,
        result.isError ? RunState.failed : RunState.succeeded,
        blocks: result.blocks,
        failure: result.isError
            ? const RuntimeFailure(
                RuntimeErrorCode.protocolError,
                'MCP 工具返回错误',
                phase: 'call',
              )
            : null,
      );
    } on AndroidMcpConcurrencyLimitException catch (error) {
      if (!run.terminal) {
        _emit(
          run,
          RunState.failed,
          failure: RuntimeFailure(
            RuntimeErrorCode.connectionFailed,
            '当前 MCP 请求较多（上限 ${error.limit}），本次未发送，请稍后重试。',
            phase: 'call',
          ),
        );
      }
    } on TimeoutException {
      if (!run.terminal) {
        _emit(
          run,
          RunState.outcomeUnknown,
          failure: const RuntimeFailure(
            RuntimeErrorCode.outcomeUnknown,
            '等待 MCP 响应超时，远端是否执行成功尚不确定',
            phase: 'call',
          ),
        );
      }
    } catch (cause) {
      final entry = _entries[run.capability.connection.value];
      if (!run.terminal) {
        _emit(
          run,
          RunState.outcomeUnknown,
          failure: RuntimeFailure(
            RuntimeErrorCode.outcomeUnknown,
            'MCP 调用中断，结果待确认：${_safeFailure(cause)}',
            phase: entry?.spec.kind == ConnectionKind.mcpHttp
                ? _mcpHttpFailurePhase(cause) ?? 'call'
                : 'call',
          ),
        );
      }
      if (entry != null && identical(entry.session, session)) {
        entry.session = null;
        entry.capabilities = const [];
        entry.status = ConnectionStatus.unavailable;
        entry.diagnostic = _safeFailure(cause);
        unawaited(session.close());
      }
    }
  }

  void _emit(
    _AndroidRun run,
    RunState state, {
    List<ResultBlock> blocks = const [],
    RuntimeFailure? failure,
    DateTime? occurredAt,
  }) {
    if (run.terminal) return;
    run.state = state;
    final event = RunEvent(
      runId: run.id,
      sequence: run.history.length,
      state: state,
      occurredAt: occurredAt ?? DateTime.now().toUtc(),
      blocks: blocks,
      failure: failure,
    );
    run.history.add(event);
    _events.add(event);
    if (run.terminal) {
      _activity.insert(
        0,
        RunSummary(
          _activityRunId(run),
          run.capability,
          RunEvent(
            runId: _activityRunId(run),
            sequence: event.sequence,
            state: state,
            occurredAt: event.occurredAt,
            failure: failure,
          ),
        ),
      );
      _pruneActivity();
      unawaited(
        _persistActivity().catchError((Object _) {
          _notices.add('活动记录保存失败。');
        }),
      );
    }
  }

  @override
  Stream<RunEvent> watchRun(RunId id) {
    final run = _runs[id.value];
    if (run == null) throw ArgumentError('运行不存在');
    return Stream.multi((controller) {
      final subscription = _events.stream
          .where((event) => event.runId.value == id.value)
          .listen(controller.add);
      for (final event in run.history) {
        controller.add(event);
      }
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> cancel(RunId id) async {
    final run = _runs[id.value];
    if (run == null || run.terminal) return;
    if (run.remoteHostId case final hostId?) {
      try {
        final remoteRunId = run.remoteRunId;
        if (remoteRunId == null) {
          _emit(
            run,
            RunState.outcomeUnknown,
            failure: const RuntimeFailure(
              RuntimeErrorCode.outcomeUnknown,
              'Mac Host 尚未确认运行编号，执行结果未知。',
              phase: 'cancel',
            ),
          );
          return;
        }
        await hostManager.call(hostId, 'run.cancel', {
          'operationId': _newHostOperationId(),
          'runId': remoteRunId,
        }, sideEffect: true);
        _emit(
          run,
          RunState.outcomeUnknown,
          failure: const RuntimeFailure(
            RuntimeErrorCode.outcomeUnknown,
            '已向 Mac Host 请求停止；远端最终状态仍需确认。',
            phase: 'cancel',
          ),
        );
      } on Object catch (error) {
        _failRemoteRun(run, error, afterDispatch: true);
      } finally {
        await run.remoteNotifications?.cancel();
      }
      return;
    }
    if (run.localNpmCli) {
      // Sending CANCEL does not establish how the command ended. Its original
      // request can still deliver an exit receipt, including after Binder death.
      await _nodeProbeClient.cancel(runId: id, isolate: run.npmCliIsolated);
      return;
    }
    _emit(
      run,
      RunState.outcomeUnknown,
      failure: const RuntimeFailure(
        RuntimeErrorCode.outcomeUnknown,
        '已停止等待；远端是否执行成功尚不确定',
        phase: 'cancel',
      ),
    );
    final entry = _entries[run.capability.connection.value];
    await entry?.session?.close();
    if (entry != null) {
      entry.session = null;
      entry.status = ConnectionStatus.unavailable;
      entry.capabilities = const [];
    }
  }

  RunId _activityRunId(_AndroidRun run) {
    final hostId = run.remoteHostId;
    final remoteRunId = run.remoteRunId;
    if (hostId == null || remoteRunId == null) return run.id;
    return RunId(_remoteRunKey(hostId, remoteRunId));
  }

  @override
  Future<List<ResultBlock>> readResource(ResourceRef ref) async {
    final remote = _remoteCapabilities[ref.capability.key];
    if (remote != null) {
      final response = await hostManager.call(remote.hostId, 'resource.read', {
        'ref': ResourceRef(
          remote.remoteId,
          Uri.parse(remote.remoteId.name),
        ).toJson(),
      });
      return _resultBlocks(response['blocks']);
    }
    final entry = _entries[ref.capability.connection.value];
    if (entry?.session == null ||
        !entry!.capabilities.any(
          (item) =>
              item.id.key == ref.capability.key &&
              ref.capability.kind == CapabilityKind.mcpResource,
        )) {
      throw StateError('资源连接不可用，请刷新');
    }
    try {
      return await entry.session!.readResource(ref.uri);
    } catch (cause) {
      throw StateError(_safeFailure(cause));
    }
  }

  @override
  Future<List<ResultBlock>> getPrompt(PromptRef ref, JsonMap arguments) async {
    final remote = _remoteCapabilities[ref.capability.key];
    if (remote != null) {
      final response = await hostManager.call(remote.hostId, 'prompt.get', {
        'ref': PromptRef(remote.remoteId).toJson(),
        'arguments': arguments,
      });
      return _resultBlocks(response['blocks']);
    }
    final entry = _entries[ref.capability.connection.value];
    if (entry?.session == null ||
        !entry!.capabilities.any(
          (item) =>
              item.id.key == ref.capability.key &&
              ref.capability.kind == CapabilityKind.mcpPrompt,
        )) {
      throw StateError('提示连接不可用，请刷新');
    }
    try {
      return await entry.session!.getPrompt(ref.capability.name, arguments);
    } catch (cause) {
      throw StateError(_safeFailure(cause));
    }
  }

  List<ResultBlock> _resultBlocks(Object? raw) {
    if (raw is! List) {
      throw const FormatException('Host result blocks are invalid');
    }
    return raw.map(ResultBlock.fromJson).toList(growable: false);
  }

  @override
  Future<List<ResultBlock>> previewLocalFile(String path) async =>
      _unavailable();

  @override
  Future<void> revealLocalFile(String path) async => _unavailable();

  @override
  Future<AccountSnapshot?> readAccount(ConnectionId connection) async {
    final remote = _remoteConnectionFor(connection);
    if (remote == null) return null;
    return _decodeAccountSnapshot(
      await hostManager.call(remote.hostId, 'account.read', {
        'connectionId': remote.remoteId,
      }),
    );
  }

  @override
  Future<TerminalSession> beginAccountLogin(ConnectionId connection) async {
    final remote = _remoteConnectionFor(connection);
    if (remote == null) {
      throw UnsupportedError('账号登录仅支持配对 Mac Host 上的连接');
    }
    final response = await hostManager.call(
      remote.hostId,
      'account.beginLogin',
      {'operationId': _newHostOperationId(), 'connectionId': remote.remoteId},
      sideEffect: true,
    );
    return _registerRemoteTerminal(remote, response, accountLogin: true);
  }

  @override
  Future<int> waitAccountLogin(TerminalSession session) async {
    final remote = _remoteTerminal(session);
    final sessionId = remote.accountSessionId;
    if (!remote.accountLogin || sessionId == null) {
      throw ArgumentError('终端会话不是账号登录会话');
    }
    final response = await hostManager.call(
      remote.hostId,
      'account.waitLogin',
      {'sessionId': sessionId},
    );
    final exitCode = response['exitCode'];
    if (exitCode is! int) {
      throw const FormatException('Mac Host account login result is invalid');
    }
    return exitCode;
  }

  @override
  Future<AccountSnapshot> logoutAccount(
    ConnectionId connection, {
    required bool confirmed,
  }) async {
    if (!confirmed) throw StateError('退出账号需要明确确认');
    final remote = _remoteConnectionFor(connection);
    if (remote == null) {
      throw UnsupportedError('账号管理仅支持配对 Mac Host 上的连接');
    }
    final response = await hostManager.call(remote.hostId, 'account.logout', {
      'operationId': _newHostOperationId(),
      'connectionId': remote.remoteId,
      'confirmed': true,
    }, sideEffect: true);
    final snapshot = _decodeAccountSnapshot(response);
    if (snapshot == null) {
      throw const FormatException('Mac Host account logout result is invalid');
    }
    return snapshot;
  }

  AccountSnapshot? _decodeAccountSnapshot(Map<String, Object?> response) {
    final raw = response['snapshot'];
    if (raw == null) return null;
    final json = jsonObject(raw, 'accountSnapshot');
    if (json.keys.toSet().difference(const {
      'state',
      'nickname',
      'message',
    }).isNotEmpty) {
      throw const FormatException('Mac Host account snapshot is invalid');
    }
    final state = AccountState.values
        .where((item) => item.name == json['state'])
        .firstOrNull;
    final nickname = json['nickname'];
    final message = json['message'];
    if (state == null ||
        nickname != null && (nickname is! String || nickname.length > 256) ||
        message != null && (message is! String || message.length > 512)) {
      throw const FormatException('Mac Host account snapshot is invalid');
    }
    return AccountSnapshot(
      state,
      nickname: nickname as String?,
      message: message as String?,
    );
  }

  _AndroidRemoteConnection? _remoteConnectionFor(ConnectionId id) {
    final remote = _remoteConnections[id.value];
    if (remote == null) return null;
    if (!hostManager.isConnected(remote.hostId)) {
      throw StateError(
        _hostStatusDiagnostic(hostManager.statusFor(remote.hostId)),
      );
    }
    return remote;
  }

  @override
  bool canOpenTerminal(CapabilityId id) {
    if (_remoteConnections[id.connection.value] case final remote?) {
      return id.kind == CapabilityKind.cliCommand &&
          remote.connection.kind == ConnectionKind.cli;
    }
    final entry = _entries[id.connection.value];
    return entry != null &&
        !entry.retired &&
        entry.status == ConnectionStatus.ready &&
        entry.terminalAvailable &&
        entry.capabilities.any((item) => item.id.key == id.key);
  }

  @override
  Future<TerminalSession> openTerminal(CliCommand command) async {
    final remote = _remoteConnectionFor(command.connection);
    if (remote == null) {
      return _mutate(() async {
        final entry = _entries[command.connection.value];
        final reference = entry?.spec.npmCli;
        if (_disposing ||
            entry == null ||
            entry.retired ||
            entry.spec.kind != ConnectionKind.cli ||
            reference == null) {
          throw UnsupportedError('终端仅支持本机 npm CLI 或配对 Mac Host 的 CLI 连接');
        }
        if (entry.status != ConnectionStatus.ready ||
            _removingNpmPackageIds.contains(reference.packageId.value)) {
          throw StateError('本机 CLI 连接不可用');
        }
        final worker = await _stdio.openTerminal(
          reference,
          arguments: command.arguments,
        );
        if (_disposing || entry.retired) {
          await worker.close();
          throw StateError('连接已关闭');
        }
        final id = _newId('local-terminal');
        _localTerminals[id] = _AndroidLocalTerminal(entry.id, worker);
        return TerminalSession(id);
      });
    }
    if (remote.connection.kind != ConnectionKind.cli) {
      throw ArgumentError('只有 CLI 连接可以打开终端');
    }
    if (command.arguments.length > 256 ||
        command.arguments.any(
          (argument) => argument.length > 4096 || argument.contains('\u0000'),
        )) {
      throw const FormatException('终端参数无效');
    }
    try {
      final response = await hostManager.call(remote.hostId, 'terminal.open', {
        'operationId': _newHostOperationId(),
        'connectionId': remote.remoteId,
        'arguments': command.arguments,
      }, sideEffect: true);
      return _registerRemoteTerminal(remote, response, accountLogin: false);
    } on AndroidHostRpcException catch (error) {
      if (error.code == -32002) {
        throw StateError('Mac Host 拒绝打开终端，请在 Mac 上检查此设备和此连接的终端授权。');
      }
      rethrow;
    }
  }

  @override
  Stream<String> watchTerminal(TerminalSession session) {
    final local = _localTerminals[session.id];
    if (local != null) return local.worker.output;
    final remote = _remoteTerminals[session.id];
    if (remote == null) return Stream.error(ArgumentError('终端会话不存在'));
    if (!remote.closed) {
      remote.subscriptionFuture ??= _subscribeRemoteTerminal(remote);
    }
    return remote.output.stream;
  }

  @override
  Future<void> writeTerminal(TerminalSession session, String text) async {
    if (text.length > 1024 * 1024 || text.contains('\u0000')) {
      throw const FormatException('终端输入无效');
    }
    final local = _localTerminals[session.id];
    if (local != null) return local.worker.write(text);
    final remote = _activeRemoteTerminal(session);
    await hostManager.call(remote.hostId, 'terminal.write', {
      'operationId': _newHostOperationId(),
      'terminalId': remote.terminalId,
      'text': text,
    }, sideEffect: true);
  }

  @override
  Future<void> resizeTerminal(
    TerminalSession session,
    int columns,
    int rows,
  ) async {
    if (columns < 1 || columns > 400 || rows < 1 || rows > 200) {
      throw const FormatException('终端尺寸无效');
    }
    final local = _localTerminals[session.id];
    if (local != null) return local.worker.resize(columns, rows);
    final remote = _activeRemoteTerminal(session);
    await hostManager.call(remote.hostId, 'terminal.resize', {
      'operationId': _newHostOperationId(),
      'terminalId': remote.terminalId,
      'columns': columns,
      'rows': rows,
    }, sideEffect: true);
  }

  @override
  Future<void> interruptTerminal(TerminalSession session) async {
    final local = _localTerminals[session.id];
    if (local != null) return local.worker.interrupt();
    final remote = _activeRemoteTerminal(session);
    await hostManager.call(remote.hostId, 'terminal.interrupt', {
      'operationId': _newHostOperationId(),
      'terminalId': remote.terminalId,
    }, sideEffect: true);
  }

  @override
  Future<void> closeTerminal(TerminalSession session) async {
    final local = _localTerminals.remove(session.id);
    if (local != null) return local.worker.close();
    final remote = _remoteTerminals[session.id];
    if (remote == null || remote.closeRequested) return;
    remote.closeRequested = true;
    try {
      if (hostManager.isConnected(remote.hostId)) {
        await hostManager.call(remote.hostId, 'terminal.close', {
          'operationId': _newHostOperationId(),
          'terminalId': remote.terminalId,
        }, sideEffect: true);
      }
    } finally {
      _remoteTerminals.remove(session.id);
      await _closeRemoteTerminal(remote);
    }
  }

  Future<bool> _closeLocalTerminals({ConnectionId? connectionId}) async {
    final terminals = _localTerminals.entries
        .where(
          (item) =>
              connectionId == null ||
              item.value.connectionId == connectionId.value,
        )
        .toList();
    for (final entry in terminals) {
      _localTerminals.remove(entry.key);
    }
    final closed = await Future.wait(
      terminals.map((entry) async {
        try {
          await entry.value.worker.close();
          return true;
        } on Object {
          // The platform reclaims the local endpoints even when worker exit
          // cannot be confirmed. Give every sibling a chance to close.
          return false;
        }
      }),
    );
    return closed.every((confirmed) => confirmed);
  }

  _AndroidRemoteTerminal _remoteTerminal(TerminalSession session) =>
      _remoteTerminals[session.id] ?? (throw ArgumentError('终端会话不存在'));

  _AndroidRemoteTerminal _activeRemoteTerminal(TerminalSession session) {
    final remote = _remoteTerminal(session);
    if (remote.closed || !hostManager.isConnected(remote.hostId)) {
      throw StateError('Mac Host 终端会话已结束，请重新打开。');
    }
    return remote;
  }

  TerminalSession _registerRemoteTerminal(
    _AndroidRemoteConnection connection,
    Map<String, Object?> response, {
    required bool accountLogin,
  }) {
    final terminalId = response['terminalId'];
    final sessionId = response['sessionId'];
    if (terminalId is! String ||
        sessionId is! String ||
        !_validHostOpaqueId(terminalId) ||
        !_validHostOpaqueId(sessionId)) {
      throw const FormatException('Mac Host terminal session is invalid');
    }
    final localId = _newId('remote-terminal');
    _remoteTerminals[localId] = _AndroidRemoteTerminal(
      hostId: connection.hostId,
      terminalId: terminalId,
      accountSessionId: accountLogin ? sessionId : null,
      accountLogin: accountLogin,
    );
    return TerminalSession(localId);
  }

  bool _validHostOpaqueId(String value) =>
      value.length <= 128 &&
      RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$').hasMatch(value);

  Future<void> _subscribeRemoteTerminal(_AndroidRemoteTerminal remote) async {
    try {
      // Listen before subscribe: the Host can replay buffered output before
      // the RPC response containing its subscription ID arrives.
      remote.notifications = hostManager
          .watchNotifications(remote.hostId)
          .listen(
            (notification) =>
                _receiveRemoteTerminalNotification(remote, notification),
            onError: (_) => _closeRemoteTerminal(remote, 'Mac Host 终端连接已中断。'),
            onDone: () => _closeRemoteTerminal(remote, 'Mac Host 终端连接已关闭。'),
          );
      final response = await hostManager.call(
        remote.hostId,
        'terminal.subscribe',
        {'terminalId': remote.terminalId},
      );
      final subscriptionId = response['subscriptionId'];
      if (subscriptionId is! String ||
          !_validHostOpaqueId(subscriptionId) ||
          response['terminalId'] != remote.terminalId) {
        throw const FormatException(
          'Mac Host terminal subscription is invalid',
        );
      }
      remote.subscriptionId = subscriptionId;
      final pending = List<Map<String, Object?>>.of(
        remote.pendingNotifications,
      );
      remote.pendingNotifications.clear();
      for (final notification in pending) {
        _receiveRemoteTerminalNotification(remote, notification);
      }
    } on Object {
      _closeRemoteTerminal(remote, 'Mac Host 终端订阅失败，请检查权限和连接状态。');
    }
  }

  void _receiveRemoteTerminalNotification(
    _AndroidRemoteTerminal remote,
    Map<String, Object?> notification,
  ) {
    if (remote.closed || notification['method'] != 'terminal.event') return;
    try {
      final params = jsonObject(notification['params'], 'terminal.params');
      final event = jsonObject(params['event'], 'terminal.event');
      if (event['terminalId'] != remote.terminalId) return;
      final subscriptionId = params['subscriptionId'];
      if (subscriptionId is! String || !_validHostOpaqueId(subscriptionId)) {
        throw const FormatException(
          'Mac Host terminal notification is invalid',
        );
      }
      final sequence = event['sequence'];
      final kind = event['kind'];
      final text = event['text'];
      if (sequence is! int ||
          sequence < 0 ||
          sequence > 9007199254740991 ||
          params['sequence'] != sequence ||
          kind is! String ||
          !const {'output', 'closed', 'failed'}.contains(kind) ||
          (kind == 'output') != (text is String) ||
          text != null && text is! String ||
          text is String &&
              (utf8.encode(text).length > 1024 * 1024 ||
                  text.contains('\u0000'))) {
        throw const FormatException(
          'Mac Host terminal notification is invalid',
        );
      }
      if (remote.subscriptionId == null) {
        final pendingBytes = utf8.encode(text as String? ?? '').length;
        if (remote.pendingNotifications.length >= 256 ||
            remote.pendingNotificationBytes + pendingBytes > 1024 * 1024) {
          throw const FormatException('Mac Host sent too many terminal events');
        }
        remote.pendingNotifications.add(Map.unmodifiable(notification));
        remote.pendingNotificationBytes += pendingBytes;
        return;
      }
      if (subscriptionId != remote.subscriptionId) return;
      if (sequence <= remote.sequence) return;
      remote.sequence = sequence;
      if (kind == 'output') {
        if (!remote.output.isClosed) remote.output.add(text! as String);
      } else if (kind == 'failed') {
        _closeRemoteTerminal(remote, 'Mac Host 终端进程异常结束。');
      } else {
        _closeRemoteTerminal(remote);
      }
    } on Object catch (error) {
      if (error is FormatException) {
        _closeRemoteTerminal(remote, 'Mac Host 终端数据无效，会话已结束。');
      }
      // Other authenticated Host notifications are unrelated to this stream.
    }
  }

  void _closeRemoteTerminalsForHost(String hostId, String message) {
    for (final terminal in _remoteTerminals.values.toList()) {
      if (terminal.hostId == hostId) {
        unawaited(_closeRemoteTerminal(terminal, message));
      }
    }
  }

  Future<void> _closeRemoteTerminal(
    _AndroidRemoteTerminal remote, [
    String? message,
  ]) async {
    if (remote.closed) return;
    remote.closed = true;
    await remote.notifications?.cancel();
    if (remote.output.isClosed) return;
    if (message != null) remote.output.add('\r\n[$message]\r\n');
    await remote.output.close();
  }
}

final class _AndroidNpmPackageOperation {
  _AndroidNpmPackageOperation(this.id, this.kind, {this.spec, this.packageId});

  factory _AndroidNpmPackageOperation.restore(
    NpmPackageOperationEvent first,
    Object? target,
  ) {
    if (target != null) {
      try {
        return switch (first.kind) {
          NpmPackageOperationKind.install => _AndroidNpmPackageOperation(
            first.id,
            first.kind,
            spec: NpmPackageSpec.fromJson(target),
          ),
          NpmPackageOperationKind.remove => _AndroidNpmPackageOperation(
            first.id,
            first.kind,
            packageId: NpmPackageId.fromJson(target),
          ),
        };
      } on FormatException {
        // The optional target is only a recovery hint. Preserve the journaled outcome.
      }
    }
    return _AndroidNpmPackageOperation(first.id, first.kind);
  }

  final NpmPackageSpec? spec;
  final NpmPackageId? packageId;
  JsonMap? get targetJson => spec?.toJson() ?? packageId?.toJson();
  String get interruptedMessage {
    final target = switch (kind) {
      NpmPackageOperationKind.install =>
        spec == null ? 'npm 安装' : '安装 ${spec!.name}@${spec!.version}',
      NpmPackageOperationKind.remove =>
        packageId == null ? 'npm 移除' : '移除安装 ID ${packageId!.value}',
    };
    return '上次$target时未记录完成回执，结果未知。请先刷新已安装包列表，再决定是否重试。';
  }

  final NpmPackageOperationId id;
  final NpmPackageOperationKind kind;
  final List<NpmPackageOperationEvent> history = [];
  final StreamController<NpmPackageOperationEvent> events =
      StreamController<NpmPackageOperationEvent>.broadcast(sync: true);
  bool isTerminal = false;

  void emit(NpmPackageOperationEvent event) {
    history.add(event);
    events.add(event);
    if (event.state != NpmPackageOperationState.running) {
      isTerminal = true;
      unawaited(events.close());
    }
  }

  NpmPackageOperationEvent terminalEvent({
    required NpmPackageOperationState state,
    InstalledNpmPackage? installedPackage,
    RuntimeFailure? failure,
    bool cleanupPending = false,
  }) => NpmPackageOperationEvent(
    id: id,
    kind: kind,
    sequence: history.length,
    state: state,
    occurredAt: DateTime.now(),
    phase: kind == NpmPackageOperationKind.install ? 'install' : 'remove',
    installedPackage: installedPackage,
    failure: failure,
    cleanupPending: cleanupPending,
  );
}

final class _AndroidNpmPackageFailure implements Exception {
  const _AndroidNpmPackageFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

final class _AndroidNpmOutcomeUnknownFailure implements Exception {
  const _AndroidNpmOutcomeUnknownFailure();
}

final class _AndroidEntry {
  _AndroidEntry(this.id, this.spec);
  final String id;
  final ConnectionSpec spec;
  AndroidMcpSession? session;
  NpmPackageSpec? npmPackageSpec;
  Future<void>? refreshing;
  bool retired = false;
  bool terminalAvailable = false;
  bool npmCliIsolated = false;
  List<Capability> capabilities = const [];
  ConnectionStatus status = ConnectionStatus.unavailable;
  String? version;
  String? diagnostic;

  Connection toConnection() => Connection(
    id: ConnectionId(id),
    kind: spec.kind,
    label: spec.label,
    location: spec.npmCli == null
        ? spec.url!
        : [
            '本机 npm',
            if (npmPackageSpec case final pkg?) '${pkg.name}@${pkg.version}',
            spec.npmCli!.bin,
          ].join(' · '),
    status: status,
    protocolVersion: version,
    diagnostic: diagnostic,
  );
}

final class _AndroidDraft {
  _AndroidDraft(this.spec, this.expiresAt, this.timer);
  final ConnectionSpec spec;
  final DateTime expiresAt;
  final Timer timer;
  bool discarded = false;
}

final class _AndroidRun {
  _AndroidRun(this.id, this.capability);
  final RunId id;
  final CapabilityId capability;
  final List<RunEvent> history = [];
  RunState state = RunState.created;
  String? remoteHostId;
  String? remoteRunId;
  String? remoteOperationId;
  String? remoteSubscriptionId;
  int? remoteSequence;
  StreamSubscription<Map<String, Object?>>? remoteNotifications;
  bool localNpmCli = false;
  bool npmCliIsolated = false;
  bool get terminal => {
    RunState.succeeded,
    RunState.failed,
    RunState.cancelled,
    RunState.timedOut,
    RunState.outcomeUnknown,
  }.contains(state);
}

final class _AndroidDeviceConnectionSetupPort
    implements ConnectionSetupPort, LocalNpmPackagePort {
  const _AndroidDeviceConnectionSetupPort(
    this.runtime,
    this.npmAvailable,
    this.stdioAvailable,
  );

  final AndroidRuntimePort runtime;
  final bool npmAvailable;
  final bool stdioAvailable;

  @override
  List<ConnectionAdapter> get connectionAdapters => [
    ...runtime.connectionAdapters,
    if (stdioAvailable)
      const ConnectionAdapter(
        id: 'npm-stdio',
        label: '已安装 npm MCP（stdio）',
        kind: ConnectionKind.mcpStdio,
        defaultLabel: '本机 stdio MCP',
        showGenericCliFields: false,
      ),
    if (npmAvailable)
      const ConnectionAdapter(
        id: 'npm-cli',
        label: '已安装 npm CLI',
        kind: ConnectionKind.cli,
        defaultLabel: '本机 npm CLI',
        showGenericCliFields: false,
      ),
  ];

  @override
  Future<String?> detectExecutable(String adapterId) =>
      runtime.detectExecutable(adapterId);

  @override
  Future<ConnectionSetupReport> testConnectionSetup(
    ConnectionSetupDraft draft,
  ) => runtime.testConnectionSetup(draft);

  @override
  Future<Connection> saveConnectionSetup(String draftId) =>
      runtime.saveConnectionSetup(draftId);

  @override
  Future<void> discardConnectionSetup(String draftId) =>
      runtime.discardConnectionSetup(draftId);

  @override
  Future<bool> isLocalNpmPackageManagementAvailable() =>
      runtime.isLocalNpmPackageManagementAvailable();

  @override
  Future<List<InstalledNpmPackage>> listInstalledNpmPackages() =>
      runtime.listInstalledNpmPackages();

  @override
  Future<List<NpmPackageConnectionReference>> listNpmPackageConnections(
    NpmPackageId id,
  ) => runtime.listNpmPackageConnections(id);

  @override
  Future<NpmPackageOperationId> installNpmPackage(NpmPackageSpec spec) =>
      runtime.installNpmPackage(spec);

  @override
  Future<NpmPackageOperationId> removeNpmPackage(NpmPackageId id) =>
      runtime.removeNpmPackage(id);

  @override
  Stream<NpmPackageOperationEvent> watchNpmPackageOperation(
    NpmPackageOperationId id,
  ) => runtime.watchNpmPackageOperation(id);

  @override
  Future<void> cancelNpmPackageOperation(NpmPackageOperationId id) =>
      runtime.cancelNpmPackageOperation(id);
}

final class _AndroidLocalTerminal {
  _AndroidLocalTerminal(this.connectionId, this.worker);
  final String connectionId;
  final AndroidNodeTerminal worker;
}

final class _AndroidRemoteTerminal {
  _AndroidRemoteTerminal({
    required this.hostId,
    required this.terminalId,
    required this.accountSessionId,
    required this.accountLogin,
  });

  final String hostId;
  final String terminalId;
  final String? accountSessionId;
  final bool accountLogin;
  final StreamController<String> output = StreamController<String>.broadcast(
    sync: true,
  );
  final List<Map<String, Object?>> pendingNotifications = [];
  int pendingNotificationBytes = 0;
  StreamSubscription<Map<String, Object?>>? notifications;
  Future<void>? subscriptionFuture;
  String? subscriptionId;
  int sequence = -1;
  bool closed = false;
  bool closeRequested = false;
}

final class _AndroidRemoteConnection {
  _AndroidRemoteConnection({
    required this.hostId,
    required this.remoteId,
    required this.connection,
  });

  final String hostId;
  final String remoteId;
  Connection connection;

  void setConnection(Connection value) => connection = value;

  void setAvailability(ConnectionStatus status, String diagnostic) {
    connection = Connection(
      id: connection.id,
      kind: connection.kind,
      label: connection.label,
      location: connection.location,
      executionTarget: connection.executionTarget,
      status: status,
      protocolVersion: connection.protocolVersion,
      diagnostic: diagnostic,
    );
  }
}

final class _AndroidRemoteCapability {
  const _AndroidRemoteCapability({
    required this.hostId,
    required this.remoteId,
    required this.capability,
  });

  final String hostId;
  final CapabilityId remoteId;
  final Capability capability;
}

final class _AndroidHostConnectionSetupPort
    implements ConnectionSetupPort, ConnectionSetupExecutableSelectionPort {
  _AndroidHostConnectionSetupPort(this.runtime, this.host, this.adapters);

  final AndroidRuntimePort runtime;
  final AndroidPairedHost host;
  final List<ConnectionAdapter> adapters;
  final Map<String, Set<String>> _executableReferences = {};
  final Map<String, _AndroidHostSetupDraft> _drafts = {};

  @override
  List<ConnectionAdapter> get connectionAdapters => adapters;

  @override
  Future<String?> detectExecutable(String adapterId) async =>
      (await detectExecutableSelection(adapterId))?.path;

  @override
  Future<DetectedExecutableSelection?> detectExecutableSelection(
    String adapterId, {
    String? executableName,
  }) async {
    final adapter = _adapter(adapterId);
    final String method;
    final Map<String, Object?> params;
    if (executableName != null) {
      if (!{
            ConnectionKind.cli,
            ConnectionKind.mcpStdio,
          }.contains(adapter.kind) ||
          adapter.autoDetectExecutable) {
        throw const FormatException('此适配器不支持按命令名称查找');
      }
      method = 'setup.resolveExecutable';
      params = {'adapterId': adapterId, 'executableName': executableName};
    } else {
      if (!adapter.autoDetectExecutable) return null;
      method = 'setup.detectExecutable';
      params = {'adapterId': adapterId};
    }
    final response = await runtime.hostManager.call(
      host.hostId,
      method,
      params,
    );
    if (response['detected'] != true) return null;
    final reference = response['executableRef'];
    final displayLocation = response['displayLocation'];
    final expiresAtValue = response['expiresAt'];
    if (reference is! String ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$').hasMatch(reference) ||
        displayLocation is! String ||
        displayLocation.isEmpty ||
        displayLocation.length > 200 ||
        expiresAtValue is! String) {
      throw const FormatException('Mac Host 程序查找结果无效');
    }
    final expiresAt = DateTime.tryParse(expiresAtValue);
    if (expiresAt == null || !expiresAt.isAfter(DateTime.now())) {
      throw const FormatException('Mac Host 程序引用已过期');
    }
    _executableReferences.putIfAbsent(adapterId, () => {}).add(reference);
    return DetectedExecutableSelection(
      displayLocation: displayLocation,
      reference: reference,
    );
  }

  @override
  Future<ConnectionSetupReport> testConnectionSetup(
    ConnectionSetupDraft draft,
  ) async {
    final adapter = _adapter(draft.adapterId);
    if (draft.spec.executionTarget != ExecutionTarget.host(host.hostId) ||
        draft.spec.kind != adapter.kind ||
        draft.spec.executable != null ||
        draft.spec.workingDirectory != null ||
        draft.spec.manifestPath != null ||
        draft.spec.profileId != null) {
      throw const FormatException('Host 连接表单包含不支持的运行端字段');
    }
    if (adapter.kind != ConnectionKind.mcpHttp &&
        (draft.executableReference == null ||
            !_executableReferences[adapter.id]!.contains(
              draft.executableReference,
            ))) {
      throw const FormatException('请先通过 Mac Host 查找并确认程序');
    }
    final fieldKeys = adapter.fields.map((field) => field.key).toSet();
    if (draft.values.keys.any((key) => !fieldKeys.contains(key))) {
      throw const FormatException('连接表单包含未知字段');
    }
    final publicValues = <String, String>{};
    final secretValues = <String, String>{};
    for (final field in adapter.fields) {
      final value = draft.values[field.key];
      if (value == null) continue;
      if (field.kind == SetupFieldKind.secret) {
        secretValues[field.key] = value;
      } else {
        publicValues[field.key] = value;
      }
    }
    if (adapter.kind == ConnectionKind.mcpHttp &&
        draft.spec.authToken?.isNotEmpty == true) {
      secretValues['authToken'] = draft.spec.authToken!;
    }
    final payload = <String, Object?>{
      'adapterId': adapter.id,
      'label': draft.spec.label,
      'fieldValues': publicValues,
      if (adapter.kind == ConnectionKind.mcpHttp) 'url': draft.spec.url,
      if (draft.executableReference != null)
        'executableRef': draft.executableReference,
      if (draft.spec.arguments.isNotEmpty) 'arguments': draft.spec.arguments,
    };
    final response = await runtime.hostManager.call(host.hostId, 'setup.test', {
      'operationId': runtime._newHostOperationId(),
      'draft': payload,
      if (secretValues.isNotEmpty) 'secretValues': secretValues,
    }, sideEffect: true);
    final canSave = response['canSave'];
    final rawChecks = response['checks'];
    if (canSave is! bool || rawChecks is! List) {
      throw const FormatException('Mac Host 连接测试结果无效');
    }
    final checks = rawChecks.map(_decodeHostSetupCheck).toList(growable: false);
    if (!canSave) {
      return ConnectionSetupReport(
        draftId: runtime._newId('host-setup'),
        checks: checks,
        canSave: false,
      );
    }
    final handle = response['draftHandle'];
    if (handle is! String ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$').hasMatch(handle)) {
      throw const FormatException('Mac Host 测试草稿引用无效');
    }
    final localDraftId = runtime._newId('host-setup');
    _drafts[localDraftId] = _AndroidHostSetupDraft(
      adapter: adapter,
      handle: handle,
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
    return ConnectionSetupReport(
      draftId: localDraftId,
      checks: checks,
      canSave: true,
    );
  }

  @override
  Future<Connection> saveConnectionSetup(String draftId) async {
    final draft = _drafts[draftId];
    if (draft == null) throw StateError('Mac Host 测试草稿已过期，请重新测试');
    if (draft.savedConnection case final connection?) return connection;
    if (draft.saveOutcomeUnknown) {
      throw const ConnectionSetupOutcomeUnknown();
    }
    if (!draft.expiresAt.isAfter(DateTime.now())) {
      _drafts.remove(draftId);
      throw StateError('Mac Host 测试草稿已过期，请重新测试');
    }
    final operationId = draft.saveOperationId ??= runtime._newHostOperationId();
    try {
      final response = await runtime.hostManager.call(
        host.hostId,
        'setup.save',
        {'operationId': operationId, 'draftHandle': draft.handle},
        sideEffect: true,
      );
      if (response['replayed'] == true) {
        throw const ConnectionSetupOutcomeUnknown();
      }
      draft.savedConnection = runtime._acceptHostSetupResult(
        host,
        draft.adapter,
        response,
      );
      _drafts.remove(draftId);
      return draft.savedConnection!;
    } on AndroidHostRpcException catch (error) {
      if ({-32004, -32603}.contains(error.code)) {
        draft.saveOutcomeUnknown = true;
        throw const ConnectionSetupOutcomeUnknown();
      }
      await discardConnectionSetup(draftId);
      rethrow;
    } on ConnectionSetupOutcomeUnknown {
      draft.saveOutcomeUnknown = true;
      throw const ConnectionSetupOutcomeUnknown();
    } on Object {
      draft.saveOutcomeUnknown = true;
      throw const ConnectionSetupOutcomeUnknown();
    }
  }

  @override
  Future<void> discardConnectionSetup(String draftId) async {
    final draft = _drafts.remove(draftId);
    if (draft == null || draft.saveOutcomeUnknown) return;
    try {
      await runtime.hostManager.call(host.hostId, 'setup.discard', {
        'operationId': runtime._newHostOperationId(),
        'draftHandle': draft.handle,
      }, sideEffect: true);
    } on Object {
      // The Host expires unclaimed setup drafts and never stores client secrets.
    }
  }

  ConnectionAdapter _adapter(String adapterId) =>
      adapters.where((adapter) => adapter.id == adapterId).firstOrNull ??
      (throw const FormatException('Mac Host 适配器不存在'));
}

final class _AndroidHostSetupDraft {
  _AndroidHostSetupDraft({
    required this.adapter,
    required this.handle,
    required this.expiresAt,
  });

  final ConnectionAdapter adapter;
  final String handle;
  final DateTime expiresAt;
  String? saveOperationId;
  Connection? savedConnection;
  bool saveOutcomeUnknown = false;
}

ConnectionAdapter _decodeHostConnectionAdapter(Object? value, String hostId) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw const FormatException('Mac Host 适配器条目无效');
  }
  final json = value.cast<String, Object?>();
  final id = json['id'];
  final label = json['label'];
  final kindName = json['kind'];
  final defaultLabel = json['defaultLabel'];
  final description = json['description'];
  final allowedKinds = const {
    'netease-music': ConnectionKind.cli,
    'cli': ConnectionKind.cli,
    'mcp-stdio': ConnectionKind.mcpStdio,
    'mcp-http': ConnectionKind.mcpHttp,
  };
  final expectedKind = id is String ? allowedKinds[id] : null;
  if (id is! String ||
      expectedKind == null ||
      kindName != expectedKind.name ||
      label is! String ||
      label.trim().isEmpty ||
      label.length > 100 ||
      defaultLabel != null &&
          (defaultLabel is! String ||
              defaultLabel.trim().isEmpty ||
              defaultLabel.length > 100) ||
      description != null &&
          (description is! String || description.length > 500) ||
      json['fields'] is! List ||
      json['showGenericCliFields'] is! bool ||
      json['autoDetectExecutable'] is! bool) {
    throw const FormatException('Mac Host 适配器元数据无效');
  }
  final fields = <SetupField>[];
  final fieldKeys = <String>{};
  for (final rawField in json['fields']! as List) {
    if (rawField is! Map || rawField.keys.any((key) => key is! String)) {
      throw const FormatException('Mac Host 字段元数据无效');
    }
    final field = rawField.cast<String, Object?>();
    final key = field['key'];
    final fieldLabel = field['label'];
    final kindValue = field['kind'];
    final required = field['required'];
    final readFileContent = field['readFileContent'];
    final kind = SetupFieldKind.values
        .where((candidate) => candidate.name == kindValue)
        .firstOrNull;
    if (key is! String ||
        key.isEmpty ||
        key.length > 128 ||
        !fieldKeys.add(key) ||
        fieldLabel is! String ||
        fieldLabel.trim().isEmpty ||
        fieldLabel.length > 100 ||
        kind == null ||
        required is! bool ||
        readFileContent is! bool ||
        kind == SetupFieldKind.file && !readFileContent ||
        field['hint'] != null &&
            (field['hint'] is! String ||
                (field['hint'] as String).length > 500)) {
      throw const FormatException('Mac Host 字段元数据无效');
    }
    fields.add(
      SetupField(
        key: key,
        label: fieldLabel,
        kind: kind,
        required: required,
        hint: field['hint'] as String?,
        readFileContent: readFileContent,
      ),
    );
  }
  return ConnectionAdapter(
    id: id,
    label: label,
    kind: expectedKind,
    executionTarget: ExecutionTarget.host(hostId),
    fields: List.unmodifiable(fields),
    defaultLabel: defaultLabel as String?,
    description: description as String?,
    showGenericCliFields: json['showGenericCliFields']! as bool,
    autoDetectExecutable: json['autoDetectExecutable']! as bool,
  );
}

SetupCheck _decodeHostSetupCheck(Object? value) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw const FormatException('Mac Host 检查项无效');
  }
  final json = value.cast<String, Object?>();
  final label = json['label'];
  final statusName = json['status'];
  final detail = json['detail'];
  final status = SetupCheckStatus.values
      .where((candidate) => candidate.name == statusName)
      .firstOrNull;
  if (label is! String ||
      detail is! String ||
      status == null ||
      label.length > 100 ||
      detail.length > 500) {
    throw const FormatException('Mac Host 检查项无效');
  }
  return SetupCheck(label, status, detail);
}
