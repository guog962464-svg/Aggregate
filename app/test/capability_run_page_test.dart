import 'dart:async';

import 'package:aggregate/app/theme.dart';
import 'package:aggregate/features/connections/connection_home_page.dart';
import 'package:aggregate/features/invocation/capability_run_page.dart';
import 'package:aggregate/features/music/music_mini_player.dart';
import 'package:aggregate/features/music/music_session.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _macOS = TargetPlatformVariant({TargetPlatform.macOS});

void main() {
  testWidgets('Android npm action opens and closes an interactive terminal', (
    tester,
  ) async {
    final runtime = _RunRuntime()..terminalEnabled = true;
    addTearDown(runtime.dispose);
    const capability = Capability(
      id: CapabilityId(
        ConnectionId('connection-1'),
        CapabilityKind.cliAction,
        'bin',
      ),
      title: '本机命令',
      description: '测试 npm 命令。',
      permission: PermissionLevel.unknown,
      inputSchema: {
        'type': 'object',
        'properties': {
          'argv': {
            'type': 'array',
            'items': {'type': 'string'},
          },
        },
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CapabilityRunPage(runtime: runtime, capability: capability),
      ),
    );
    await tester.pumpAndSettle();
    final terminal = find.byIcon(Icons.terminal);
    await tester.ensureVisible(terminal);
    await tester.tap(terminal);
    await tester.pumpAndSettle();
    expect(runtime.terminalCommand, isNull);
    expect(find.text('确认打开终端'), findsOneWidget);
    expect(find.text('初始命令权限'), findsOneWidget);
    expect(find.textContaining('这些命令可能修改执行端的数据'), findsOneWidget);
    await tester.tap(find.text('确认执行').last);
    await tester.pumpAndSettle();
    expect(runtime.terminalCommand?.connection.value, 'connection-1');
    expect(runtime.terminalCommand?.arguments, isEmpty);
    expect(runtime.invocations, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(runtime.terminalCloseCalls, 1);
  }, variant: TargetPlatformVariant({TargetPlatform.android}));

  testWidgets(
    'Android local CLI without a terminal keeps single-run available',
    (tester) async {
      _usePhoneSize(tester);
      final runtime = _RunRuntime()
        ..connectionLookup = (Completer<List<Connection>>()
          ..complete([
            Connection(
              id: ConnectionId('connection-1'),
              kind: ConnectionKind.cli,
              label: '本机命令',
              location: '此设备',
            ),
          ]));
      addTearDown(runtime.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: CapabilityRunPage(
            runtime: runtime,
            capability: const Capability(
              id: CapabilityId(
                ConnectionId('connection-1'),
                CapabilityKind.cliAction,
                'bin',
              ),
              title: '本机命令',
              description: '测试 npm 命令。',
              permission: PermissionLevel.unknown,
              inputSchema: {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('执行单次命令'), findsOneWidget);
      expect(find.byIcon(Icons.terminal), findsNothing);
      await tester.tap(find.byKey(const Key('capability-run')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认执行').last);
      await tester.pump();
      expect(runtime.invocations, 1);
      expect(runtime.terminalCommand, isNull);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  test('mobile themes keep body text at accessible contrast', () {
    for (final theme in [AggregateTheme.light, AggregateTheme.dark]) {
      expect(
        _contrastRatio(theme.colorScheme.onSurface, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(
          theme.colorScheme.onSurfaceVariant,
          theme.colorScheme.surface,
        ),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('embedded failure recovery stays above the global mini player', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1512, 870);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final runtime = _RunRuntime();
    addTearDown(runtime.dispose);
    final musicSession = MusicSession(runtime)
      ..visible = true
      ..title = '示例歌曲';
    addTearDown(musicSession.dispose);
    const capability = Capability(
      id: CapabilityId(
        ConnectionId('connection-1'),
        CapabilityKind.mcpTool,
        'restore-error',
      ),
      title: '失败恢复演示',
      description: '检查固定迷你播放器旁的恢复操作是否完整可见。',
      permission: PermissionLevel.read,
      inputSchema: {},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: MusicMiniPlayer(session: musicSession),
          body: ConnectionHomePage(
            connection: _hostConnection(),
            capabilities: const [capability],
            runtime: runtime,
            musicSession: musicSession,
            onOpen: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(capability.title).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('capability-run')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    runtime.events.add(
      RunEvent(
        runId: const RunId('run-1'),
        sequence: 1,
        state: RunState.failed,
        occurredAt: DateTime.utc(2026, 11, 14),
        failure: const RuntimeFailure(
          RuntimeErrorCode.connectionFailed,
          'Mac Host 离线',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pageScroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(CapabilityRunPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    pageScroll.position.jumpTo(pageScroll.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final recoveryButton = tester.getRect(find.text('检查活动状态'));
    final pageViewport = tester.getRect(
      find
          .descendant(
            of: find.byType(CapabilityRunPage),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
    );
    final miniPlayer = tester.getRect(find.byType(MusicMiniPlayer));
    expect(recoveryButton.top, greaterThanOrEqualTo(pageViewport.top));
    expect(recoveryButton.bottom, lessThanOrEqualTo(pageViewport.bottom));
    expect(
      recoveryButton.bottom,
      lessThanOrEqualTo(miniPlayer.top),
      reason: 'the fixed mini player must not cover the last recovery action',
    );
    expect(tester.takeException(), isNull);
  }, variant: _macOS);

  testWidgets(
    'phone run shows execution context, redacts submitted secrets, and expands long output',
    (tester) async {
      _usePhoneSize(tester);
      final runtime = _RunRuntime();
      addTearDown(runtime.dispose);
      await _showRunPage(tester, runtime);

      expect(find.text('来源'), findsOneWidget);
      expect(find.text('示例服务'), findsOneWidget);
      expect(find.text('执行端'), findsOneWidget);
      expect(find.text('配对 Mac'), findsOneWidget);
      expect(find.text('外部写入'), findsOneWidget);

      final field = find.byKey(const Key('field-apiToken'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'do-not-display');
      await tester.tap(find.text('运行'));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(
          of: dialog,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SelectableText &&
                (widget.data?.contains('••••••') ?? false),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('do-not-display')),
        findsNothing,
      );
      await tester.tap(find.widgetWithText(FilledButton, '确认执行'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      expect(runtime.invocations, 1);
      expect(runtime.lastArguments?['apiToken'], 'do-not-display');

      final longOutput = '输出内容' * 600;
      runtime.events.add(
        RunEvent(
          runId: const RunId('run-1'),
          sequence: 1,
          state: RunState.failed,
          occurredAt: DateTime.utc(2026, 11, 14),
          blocks: [ResultBlock(ResultKind.text, longOutput)],
          failure: const RuntimeFailure(
            RuntimeErrorCode.connectionFailed,
            '连接已断开',
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('本次提交参数（密钥字段已隐藏）'));
      await tester.tap(find.text('本次提交参数（密钥字段已隐藏）'));
      await tester.pump();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is SelectableText &&
              (widget.data?.contains('••••••') ?? false),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('检查网络和执行端在线状态'), findsOneWidget);
      await tester.ensureVisible(find.text('展开完整内容（${longOutput.length} 字符）'));
      await tester.tap(find.text('展开完整内容（${longOutput.length} 字符）'));
      await tester.pump();
      expect(
        tester
            .widgetList<SelectableText>(find.byType(SelectableText))
            .any((text) => text.data == longOutput),
        isTrue,
      );

      final runButton = find.text('运行');
      final buttonRect = tester.getRect(runButton);
      expect(
        buttonRect.bottom,
        lessThanOrEqualTo(tester.view.physicalSize.height),
      );
      expect(
        runtime.invocations,
        1,
        reason: 'error recovery must not auto-run',
      );
    },
  );

  testWidgets(
    'Command+Enter runs only the current capability after its confirmation',
    (tester) async {
      final runtime = _RunRuntime();
      addTearDown(runtime.dispose);
      var searchCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CapabilityRunPage(
            runtime: runtime,
            capability: _capability,
            onSearchAll: () => searchCalls++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> pressCommandEnter() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();
      }

      final field = find.byKey(const Key('field-apiToken'));
      await tester.enterText(field, 'test-token');
      await pressCommandEnter();
      expect(
        find.byKey(const Key('execution-confirmation-title')),
        findsOneWidget,
      );
      expect(find.text('检查执行目标与参数后再继续。'), findsOneWidget);
      expect(
        find.byKey(const Key('execution-confirmation-row-capability')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('execution-confirmation-row-source')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('execution-confirmation-row-target')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('execution-confirmation-row-permission')),
        findsOneWidget,
      );
      expect(find.text('提交参数（密钥字段已隐藏）'), findsOneWidget);
      expect(find.text('请确认执行目标与输入内容。外部写入可能无法撤回。'), findsOneWidget);
      expect(runtime.invocations, 0);
      expect(searchCalls, 0);

      await pressCommandEnter();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(runtime.invocations, 0);
      expect(searchCalls, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(runtime.invocations, 0);
      expect(Focus.of(tester.element(field)).hasFocus, isTrue);

      await pressCommandEnter();
      expect(
        find.byKey(const Key('execution-confirmation-title')),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, '确认执行'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(runtime.invocations, 1);
      expect(searchCalls, 0);
    },
    variant: _macOS,
  );

  testWidgets('unknown outcome can inspect activity without re-running', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final runtime = _RunRuntime();
    addTearDown(runtime.dispose);
    await _showRunPage(tester, runtime);

    await tester.enterText(find.byKey(const Key('field-apiToken')), 'test');
    await tester.tap(find.text('运行'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '确认执行'));
    await tester.pump();
    expect(runtime.invocations, 1);
    runtime.events.add(
      RunEvent(
        runId: const RunId('run-1'),
        sequence: 1,
        state: RunState.outcomeUnknown,
        occurredAt: DateTime.utc(2026, 11, 14),
        failure: const RuntimeFailure(
          RuntimeErrorCode.outcomeUnknown,
          '等待远端响应超时',
        ),
      ),
    );
    runtime.recentRuns = [
      RunSummary(
        const RunId('run-1'),
        _capability.id,
        RunEvent(
          runId: const RunId('run-1'),
          sequence: 1,
          state: RunState.outcomeUnknown,
          occurredAt: DateTime.utc(2026, 11, 14),
          failure: const RuntimeFailure(
            RuntimeErrorCode.outcomeUnknown,
            '等待远端响应超时',
          ),
        ),
      ),
    ];
    await tester.pump();
    await tester.ensureVisible(find.text('检查活动状态'));
    await tester.tap(find.text('检查活动状态'));
    await tester.pumpAndSettle();
    expect(
      runtime.activityChecks,
      2,
      reason: 'one restore read and one manual check',
    );
    expect(runtime.invocations, 1);
    expect(find.text('结果仍未知；请先在执行端确认，不要直接重跑。'), findsOneWidget);
  });

  testWidgets('phone run action remains above the software keyboard', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final runtime = _RunRuntime();
    addTearDown(runtime.dispose);
    await _showRunPage(tester, runtime);

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final runButton = tester.getRect(find.text('运行'));
    expect(runButton.bottom, lessThanOrEqualTo(492));
    expect(tester.takeException(), isNull);
  });

  testWidgets('run page waits for the execution target before labeling it', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final runtime = _RunRuntime()
      ..connectionLookup = Completer<List<Connection>>();
    addTearDown(runtime.dispose);
    await _showRunPage(tester, runtime);

    expect(find.text('执行端待确认'), findsOneWidget);
    runtime.connectionLookup!.complete([_hostConnection()]);
    await tester.pumpAndSettle();
    expect(find.text('配对 Mac'), findsOneWidget);
    expect(find.text('执行端未知'), findsNothing);
  });

  testWidgets(
    'viewing a selected activity follows its run when another run has the same capability',
    (tester) async {
      _usePhoneSize(tester);
      final runtime = _RunRuntime();
      addTearDown(runtime.dispose);
      RunSummary summary(String value) {
        final id = RunId(value);
        return RunSummary(
          id,
          _capability.id,
          RunEvent(
            runId: id,
            sequence: 1,
            state: RunState.running,
            occurredAt: DateTime.utc(2026, 12, 8),
          ),
        );
      }

      final selected = summary('selected');
      runtime.recentRuns = [summary('newer'), selected];
      await tester.pumpWidget(
        MaterialApp(
          home: CapabilityRunPage(
            runtime: runtime,
            capability: _capability,
            selectedRun: selected,
          ),
        ),
      );
      await tester.pump();
      expect(runtime.watchedRuns, ['selected']);
      runtime.events.add(
        RunEvent(
          runId: const RunId('newer'),
          sequence: 2,
          state: RunState.succeeded,
          occurredAt: DateTime.utc(2026, 12, 8),
          blocks: const [ResultBlock(ResultKind.text, 'other result')],
        ),
      );
      runtime.events.add(
        RunEvent(
          runId: selected.id,
          sequence: 2,
          state: RunState.succeeded,
          occurredAt: DateTime.utc(2026, 12, 8),
          blocks: const [ResultBlock(ResultKind.text, 'selected result')],
        ),
      );
      await tester.pump();
      expect(find.text('selected result'), findsWidgets);
      expect(find.text('other result'), findsNothing);
      expect(runtime.invocations, 0);
    },
  );

  testWidgets('an ongoing run resumes from activity and remains cancellable', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final runtime = _RunRuntime();
    addTearDown(runtime.dispose);
    runtime.recentRuns = [
      RunSummary(
        const RunId('run-1'),
        _capability.id,
        RunEvent(
          runId: const RunId('run-1'),
          sequence: 3,
          state: RunState.running,
          occurredAt: DateTime.utc(2026, 11, 14),
          blocks: const [ResultBlock(ResultKind.text, '仍在运行')],
        ),
      ),
    ];
    await _showRunPage(tester, runtime);

    expect(find.text('正在运行…'), findsOneWidget);
    expect(find.text('已从活动记录恢复运行状态；原始参数不会保存在活动记录中。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pump();
    expect(runtime.cancelCalls, 1);
    expect(find.text('已取消'), findsOneWidget);
    expect(runtime.invocations, 0);
  });

  for (final rejected in [false, true]) {
    testWidgets(
      'cancel control leaves the run observable, rejected=$rejected',
      (tester) async {
        _usePhoneSize(tester);
        final runtime = _RunRuntime()
          ..onCancel = () async {
            if (rejected) throw StateError('control unavailable');
          };
        addTearDown(runtime.dispose);
        const id = RunId('run-1');
        runtime.recentRuns = [
          RunSummary(
            id,
            _capability.id,
            RunEvent(
              runId: id,
              sequence: 1,
              state: RunState.running,
              occurredAt: DateTime.utc(2026, 11, 14),
            ),
          ),
        ];
        await _showRunPage(tester, runtime);
        await tester.tap(find.text('取消'));
        await tester.pump();
        if (rejected) {
          expect(find.text('取消请求未确认，正在等待运行结果。'), findsOneWidget);
          expect(find.text('取消'), findsOneWidget);
        } else {
          expect(find.text('等待停止结果…'), findsOneWidget);
          await tester.tap(find.text('等待停止结果…'));
          expect(runtime.cancelCalls, 1);
        }
        expect(find.text('正在运行…'), findsOneWidget);
        runtime.events.add(
          RunEvent(
            runId: id,
            sequence: 2,
            state: RunState.succeeded,
            occurredAt: DateTime.utc(2026, 11, 14),
            blocks: const [ResultBlock(ResultKind.text, 'late receipt')],
          ),
        );
        await tester.pump();
        expect(find.text('late receipt'), findsWidgets);
        expect(find.text('等待停止结果…'), findsNothing);
        expect(runtime.invocations, 0);
      },
    );
  }

  testWidgets(
    'Android run page handles long bilingual schemas, large text, themes, and window sizes',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final viewports = [
        const Size(320, 720),
        const Size(393, 852),
        const Size(700, 900),
        const Size(900, 900),
        const Size(844, 390),
      ];
      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1;
          final runtime = _RunRuntime()
            ..connectionLookup = Completer<List<Connection>>()
            ..connectionLookup!.complete([
              Connection(
                id: const ConnectionId('connection-1'),
                kind: ConnectionKind.mcpHttp,
                label: '超长连接名称 Long Aggregate Workflow Service for Mobile Acceptance',
                location: 'Mac Host',
                executionTarget: ExecutionTarget.host('test-host'),
                status: ConnectionStatus.unavailable,
                diagnostic: 'Mac Host 离线',
              ),
            ]);
          await tester.pumpWidget(
            MaterialApp(
              theme: AggregateTheme.forPlatform(
                AggregateTheme.light,
                TargetPlatform.android,
              ),
              darkTheme: AggregateTheme.forPlatform(
                AggregateTheme.dark,
                TargetPlatform.android,
              ),
              themeMode: brightness == Brightness.dark
                  ? ThemeMode.dark
                  : ThemeMode.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: CapabilityRunPage(
                runtime: runtime,
                capability: _matrixCapability,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.textContaining('Submit a detailed mobile payload'),
            findsNWidgets(2),
          );
          final source = find.bySemanticsLabel(RegExp('来源：超长连接名称'));
          expect(source, findsOneWidget);
          final sourceBounds = tester.getSemantics(source).rect;
          final execution = find.bySemanticsLabel(RegExp(r'执行端[\s\S]*配对 Mac'));
          expect(execution, findsOneWidget);
          final executionBounds = tester.getSemantics(execution).rect;
          final permission = find.bySemanticsLabel(RegExp(r'权限[\s\S]*外部写入'));
          expect(permission, findsOneWidget);
          final permissionBounds = tester.getSemantics(permission).rect;
          expect(_comesBefore(sourceBounds, executionBounds), isTrue);
          expect(_comesBefore(executionBounds, permissionBounds), isTrue);
          expect(
            tester.takeException(),
            isNull,
            reason: '$brightness $viewport',
          );

          if (viewport.width < 600) {
            final runButton = tester.getSemantics(
              find.widgetWithText(FilledButton, '运行'),
            );
            expect(
              runButton.rect.height,
              greaterThanOrEqualTo(48),
              reason: 'Android primary actions should have a 48 dp hit area',
            );
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await runtime.dispose();
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      semantics.dispose();
    },
  );

  testWidgets('failure recovery uses the connection execution target', (
    tester,
  ) async {
    final scenarios = [
      (
        code: RuntimeErrorCode.authenticationRequired,
        message: '访问令牌已失效',
        recovery: '到连接页完成登录或更新凭据',
        local: false,
        phase: null,
      ),
      (
        code: RuntimeErrorCode.authenticationRequired,
        message: 'Mac Host 认证失效',
        recovery: '到设置中的 Mac Host 重新连接或配对',
        local: false,
        phase: RuntimeFailure.hostAuthenticationPhase,
      ),
      (
        code: RuntimeErrorCode.connectionFailed,
        message: 'Mac Host 离线',
        recovery: '检查网络和执行端在线状态',
        local: false,
        phase: null,
      ),
      (
        code: RuntimeErrorCode.executableMissing,
        message: 'node: command not found',
        recovery: '检查 Mac Host 上的 CLI 是否安装',
        local: false,
        phase: null,
      ),
      (
        code: RuntimeErrorCode.permissionDenied,
        message: 'Host 拒绝访问',
        recovery: '配对 Mac 的 Host 设置中检查此连接的授权范围',
        local: false,
        phase: null,
      ),
      (
        code: RuntimeErrorCode.permissionDenied,
        message: '执行权限未确认',
        recovery: '确认此功能所需的执行权限',
        local: true,
        phase: null,
      ),
      (
        code: RuntimeErrorCode.executableMissing,
        message: 'CLI 不可用',
        recovery: '检查执行端上的 CLI 是否安装',
        local: true,
        phase: null,
      ),
      (
        code: RuntimeErrorCode.outcomeUnknown,
        message: '测试 HTTP 401 详情',
        recovery: '请到连接页检查 Bearer Token',
        local: true,
        phase: RuntimeFailure.mcpHttpAuthenticationPhase,
      ),
      (
        code: RuntimeErrorCode.outcomeUnknown,
        message: '测试 HTTP 403 详情',
        recovery: '请检查账号权限，确认原操作状态',
        local: true,
        phase: RuntimeFailure.mcpHttpAuthorizationPhase,
      ),
    ];
    for (final scenario in scenarios) {
      _usePhoneSize(tester);
      final runtime = _RunRuntime();
      if (scenario.local) {
        runtime.connectionLookup = Completer<List<Connection>>()
          ..complete([
            Connection(
              id: ConnectionId('connection-1'),
              kind: ConnectionKind.mcpHttp,
              label: '本机服务',
              location: '此设备',
            ),
          ]);
      }
      await _showRunPage(tester, runtime);
      await tester.enterText(find.byKey(const Key('field-apiToken')), 'token');
      await tester.tap(find.text('运行'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '确认执行'));
      await tester.pump();
      runtime.events.add(
        RunEvent(
          runId: const RunId('run-1'),
          sequence: 1,
          state: scenario.code == RuntimeErrorCode.outcomeUnknown
              ? RunState.outcomeUnknown
              : RunState.failed,
          occurredAt: DateTime.utc(2026, 11, 14),
          failure: RuntimeFailure(
            scenario.code,
            scenario.message,
            phase: scenario.phase,
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining(scenario.recovery), findsOneWidget);
      if (scenario.code == RuntimeErrorCode.outcomeUnknown) {
        expect(find.text('结果待确认'), findsOneWidget);
        expect(find.text(scenario.message), findsNothing);
        expect(runtime.invocations, 1);
      }
      if (scenario.local) {
        expect(find.textContaining('Mac Host 上的 CLI'), findsNothing);
        expect(find.textContaining('配对 Mac 的 Host 设置'), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await runtime.dispose();
    }
  });
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
}

Future<void> _showRunPage(WidgetTester tester, _RunRuntime runtime) async {
  await tester.pumpWidget(
    MaterialApp(
      home: CapabilityRunPage(runtime: runtime, capability: _capability),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  expect(tester.takeException(), isNull);
}

const _capability = Capability(
  id: CapabilityId(
    ConnectionId('connection-1'),
    CapabilityKind.mcpTool,
    'submit',
  ),
  title: '提交数据',
  description: '测试手机调用结果流程',
  permission: PermissionLevel.externalWrite,
  inputSchema: {
    'properties': {
      'apiToken': {'type': 'string', 'title': '访问令牌', 'writeOnly': true},
    },
    'required': ['apiToken'],
  },
);

const _matrixCapability = Capability(
  id: CapabilityId(
    ConnectionId('connection-1'),
    CapabilityKind.mcpTool,
    'submit',
  ),
  title: '提交复杂配置 Submit a detailed mobile payload safely',
  description: '检查中英文说明、长连接名称与复杂参数在 Android 手机、平板和分屏宽度下的布局。',
  permission: PermissionLevel.externalWrite,
  inputSchema: {
    'required': ['payload'],
    'properties': {
      'payload': {
        'type': 'object',
        'title': '复杂配置 Complex payload',
        'description': '嵌套 JSON 对象 / Nested JSON configuration',
      },
      'items': {'type': 'array', 'title': '项目清单 Items'},
      'language': {
        'type': 'string',
        'title': '显示语言 / Display language',
        'enum': ['中文', 'English'],
      },
      'enabled': {'type': 'boolean', 'title': '启用 / Enabled'},
    },
  },
);

final class _RunRuntime implements RuntimePort, TerminalCapabilityPort {
  final StreamController<RunEvent> events =
      StreamController<RunEvent>.broadcast(sync: true);
  Completer<List<Connection>>? connectionLookup;
  JsonMap? lastArguments;
  List<RunSummary> recentRuns = [];
  int invocations = 0;
  int activityChecks = 0;
  final watchedRuns = <String>[];
  int cancelCalls = 0;
  Future<void> Function()? onCancel;

  @override
  bool get isPreview => false;

  @override
  RuntimeFeatures get features =>
      terminalEnabled ? RuntimeFeatures.localDesktop : RuntimeFeatures.httpOnly;

  bool terminalEnabled = false;
  CliCommand? terminalCommand;
  int terminalCloseCalls = 0;

  @override
  bool canOpenTerminal(CapabilityId id) =>
      terminalEnabled && id.kind == CapabilityKind.cliAction;

  @override
  Future<TerminalSession> openTerminal(CliCommand command) async {
    terminalCommand = command;
    return const TerminalSession('test-terminal');
  }

  @override
  Stream<String> watchTerminal(TerminalSession session) => const Stream.empty();

  @override
  Future<void> resizeTerminal(
    TerminalSession session,
    int columns,
    int rows,
  ) async {}

  @override
  Future<void> closeTerminal(TerminalSession session) async {
    terminalCloseCalls++;
  }

  @override
  Future<List<Connection>> listConnections() async =>
      connectionLookup?.future ?? [_hostConnection()];

  @override
  Future<RunHandle> invoke(
    CapabilityId id,
    JsonMap arguments, {
    bool permissionGranted = false,
  }) async {
    invocations++;
    lastArguments = arguments;
    return const RunHandle(RunId('run-1'));
  }

  @override
  Stream<RunEvent> watchRun(RunId id) {
    watchedRuns.add(id.value);
    return events.stream;
  }

  @override
  Future<void> cancel(RunId id) async {
    cancelCalls++;
    if (onCancel case final action?) return action();
    events.add(
      RunEvent(
        runId: id,
        sequence: 4,
        state: RunState.cancelled,
        occurredAt: DateTime.utc(2026, 11, 14),
        failure: const RuntimeFailure(RuntimeErrorCode.cancelled, '已取消'),
      ),
    );
  }

  @override
  Future<List<RunSummary>> listRecentRuns() async {
    activityChecks++;
    return recentRuns;
  }

  Future<void> dispose() => events.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Connection _hostConnection() => Connection(
  id: ConnectionId('connection-1'),
  kind: ConnectionKind.mcpHttp,
  label: '示例服务',
  location: 'Mac Host',
  executionTarget: ExecutionTarget.host('test-host'),
);

double _contrastRatio(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}

bool _comesBefore(Rect first, Rect second) =>
    first.top < second.top ||
    first.top == second.top && first.left <= second.left;
