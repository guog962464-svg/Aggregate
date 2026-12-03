import 'dart:async';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:aggregate/features/connections/connection_setup_dialog.dart';
import 'package:aggregate/features/connections/connections_page.dart';
import 'package:aggregate/app/theme.dart';
import 'package:aggregate/widgets/glass/aggregate_buttons.dart';
import 'package:aggregate/features/catalog/workspace_page.dart';
import 'package:aggregate/preview/ui6_inspection_runtime.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _navigationDestinations = <NavigationDestination>[
  NavigationDestination(icon: Icon(Icons.search_outlined), label: '功能'),
  NavigationDestination(icon: Icon(Icons.hub_outlined), label: '连接'),
  NavigationDestination(icon: Icon(Icons.history_outlined), label: '活动'),
  NavigationDestination(icon: Icon(Icons.tune_outlined), label: '设置'),
];

Widget _shortPaneApp({
  required Ui6InspectionRuntime runtime,
  required ValueChanged<ConnectionKind> onAddConnection,
}) => MaterialApp(
  theme: AggregateTheme.forPlatform(
    AggregateTheme.light,
    TargetPlatform.android,
  ),
  home: Scaffold(
    appBar: AppBar(toolbarHeight: 64, title: const Text('Aggregate')),
    body: WorkspacePage(
      runtime: runtime,
      onOpen: (_) {},
      onAddConnection: onAddConnection,
      favoriteKeys: const [],
      onFavoriteChanged: (_, _) {},
      autofocusSearch: false,
    ),
    bottomNavigationBar: NavigationBar(
      height: 80,
      destinations: _navigationDestinations,
    ),
  ),
);

void _configureAndroidPane(WidgetTester tester, double physicalHeight) {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  const devicePixelRatio = 2.976;
  const statusBarFrameHeightPx = 141.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
  });
  tester.view.physicalSize = Size(1312, physicalHeight);
  tester.view.devicePixelRatio = devicePixelRatio;
  // LGE-AN10's Android statusBars source reported a 141px physical frame.
  // This models that OS frame; Flutter's product MediaQuery inset is unknown.
  tester.view.viewPadding = const FakeViewPadding(top: statusBarFrameHeightPx);
}

final class _ShortPaneHttpRuntime
    implements RuntimePort, ConnectionSetupPort, ConnectionSetupTargetPort {
  final List<Connection> _saved = [];
  final Map<String, ConnectionSetupDraft> _drafts = {};
  int _nextDraft = 0;
  ConnectionSetupDraft? latestDraft;

  @override
  bool get isPreview => false;

  @override
  RuntimeFeatures get features => RuntimeFeatures.httpOnly;

  @override
  List<String> get startupNotices => const [];

  @override
  List<ConnectionAdapter> get connectionAdapters => const [
    ConnectionAdapter(
      id: 'short-pane-http',
      label: 'HTTP MCP',
      kind: ConnectionKind.mcpHttp,
      executionTarget: ExecutionTarget.device,
      defaultLabel: '分屏测试 MCP',
      showGenericCliFields: false,
    ),
  ];

  @override
  Future<List<ConnectionSetupTargetOption>> listSetupTargets() async => const [
    ConnectionSetupTargetOption(
      target: ExecutionTarget.device,
      label: '本机 Android',
      detail: '默认执行设备 · 在此设备运行',
    ),
  ];

  @override
  Future<ConnectionSetupPort> setupForTarget(ExecutionTarget target) async {
    if (target.kind != ExecutionTargetKind.device) {
      throw StateError('Unexpected target in local HTTP MCP fixture');
    }
    return this;
  }

  @override
  Future<List<Connection>> listConnections() async => List.of(_saved);

  @override
  Future<List<Capability>> searchCapabilities(SearchQuery query) async =>
      const [];

  @override
  Future<List<RunSummary>> listRecentRuns() async => const [];

  @override
  Future<String?> detectExecutable(String adapterId) async => null;

  @override
  Future<ConnectionSetupReport> testConnectionSetup(
    ConnectionSetupDraft draft,
  ) async {
    latestDraft = draft;
    final draftId = 'short-pane-draft-${++_nextDraft}';
    _drafts[draftId] = draft;
    return ConnectionSetupReport(
      draftId: draftId,
      checks: const [
        SetupCheck('表单流程', SetupCheckStatus.passed, '仅验证分屏配置表单路径。'),
      ],
      canSave: true,
    );
  }

  @override
  Future<Connection> saveConnectionSetup(String draftId) async {
    final draft = _drafts.remove(draftId);
    if (draft == null) throw StateError('Unknown short-pane setup draft');
    final spec = draft.spec;
    final connection = Connection(
      id: const ConnectionId('short-pane-http-saved'),
      kind: spec.kind,
      label: spec.label,
      location: spec.url ?? '',
      executionTarget: spec.executionTarget,
    );
    _saved.add(connection);
    return connection;
  }

  @override
  Future<void> discardConnectionSetup(String draftId) async {
    _drafts.remove(draftId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ShortPaneFlowApp extends StatefulWidget {
  const _ShortPaneFlowApp({required this.runtime, required this.onAdded});

  final _ShortPaneHttpRuntime runtime;
  final ValueChanged<Connection> onAdded;

  @override
  State<_ShortPaneFlowApp> createState() => _ShortPaneFlowAppState();
}

final class _ShortPaneFlowAppState extends State<_ShortPaneFlowApp> {
  final connectionsKey = GlobalKey<ConnectionsPageState>();
  int selectedIndex = 0;

  void _addConnection(ConnectionKind kind) {
    setState(() => selectedIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final page = connectionsKey.currentState;
      if (page != null) unawaited(page.add(initialKind: kind));
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: AggregateTheme.forPlatform(
      AggregateTheme.light,
      TargetPlatform.android,
    ),
    home: Scaffold(
      appBar: AppBar(toolbarHeight: 64, title: const Text('Aggregate')),
      body: IndexedStack(
        index: selectedIndex,
        children: [
          WorkspacePage(
            runtime: widget.runtime,
            onOpen: (_) {},
            onAddConnection: _addConnection,
            favoriteKeys: const [],
            onFavoriteChanged: (_, _) {},
            autofocusSearch: false,
          ),
          ConnectionsPage(
            key: connectionsKey,
            runtime: widget.runtime,
            onOpen: (_) {},
            onAdded: widget.onAdded,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 80,
        selectedIndex: selectedIndex,
        onDestinationSelected: (value) => setState(() => selectedIndex = value),
        destinations: _navigationDestinations,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'short Android split pane can scroll the workspace empty action into view',
    (tester) async {
      _configureAndroidPane(tester, 1417);
      try {
        final runtime = Ui6InspectionRuntime(emptyWorkspace: true);
        final addedKinds = <ConnectionKind>[];
        await tester.pumpWidget(
          _shortPaneApp(runtime: runtime, onAddConnection: addedKinds.add),
        );
        await tester.pumpAndSettle();

        final scrollable = find.descendant(
          of: find.byType(WorkspacePage),
          matching: find.byType(SingleChildScrollView),
        );
        expect(scrollable, findsOneWidget);
        final viewport = tester.getRect(scrollable);
        final action = find.text('添加 CLI');
        expect(action, findsOneWidget);
        expect(tester.getRect(action).bottom, greaterThan(viewport.bottom));
        final scrollState = tester.state<ScrollableState>(
          find.ancestor(of: action, matching: find.byType(Scrollable)),
        );
        final offsetBeforeDrag = scrollState.position.pixels;

        await tester.drag(scrollable, const Offset(0, -220));
        await tester.pumpAndSettle();

        final actionAfterDrag = tester.getRect(action);
        expect(scrollState.position.pixels, greaterThan(offsetBeforeDrag));
        expect(actionAfterDrag.top, greaterThanOrEqualTo(viewport.top));
        expect(actionAfterDrag.bottom, lessThanOrEqualTo(viewport.bottom));
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(addedKinds, [ConnectionKind.cli]);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'short Android split pane can scroll the HTTP-only empty action into view',
    (tester) async {
      _configureAndroidPane(tester, 1417);
      try {
        final runtime = Ui6InspectionRuntime(
          emptyWorkspace: true,
          features: RuntimeFeatures.httpOnly,
        );
        final addedKinds = <ConnectionKind>[];
        await tester.pumpWidget(
          _shortPaneApp(runtime: runtime, onAddConnection: addedKinds.add),
        );
        await tester.pumpAndSettle();

        const emptyMessage = '还没有连接。添加第一个 HTTP MCP，功能会出现在这里。';
        final message = find.text(emptyMessage);
        final action = find.text('添加 HTTP MCP');
        expect(message, findsOneWidget);
        expect(action, findsOneWidget);

        final scrollable = find.descendant(
          of: find.byType(WorkspacePage),
          matching: find.byType(SingleChildScrollView),
        );
        expect(scrollable, findsOneWidget);
        final viewport = tester.getRect(scrollable);
        expect(tester.getRect(action).bottom, greaterThan(viewport.bottom));
        final scrollState = tester.state<ScrollableState>(
          find.ancestor(of: action, matching: find.byType(Scrollable)),
        );
        final offsetBeforeDrag = scrollState.position.pixels;

        await tester.drag(scrollable, const Offset(0, -220));
        await tester.pumpAndSettle();

        final actionAfterDrag = tester.getRect(action);
        expect(scrollState.position.pixels, greaterThan(offsetBeforeDrag));
        expect(actionAfterDrag.top, greaterThanOrEqualTo(viewport.top));
        expect(actionAfterDrag.bottom, lessThanOrEqualTo(viewport.bottom));
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(addedKinds, [ConnectionKind.mcpHttp]);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'taller Android pane starts revealing the HTTP-only empty message',
    (tester) async {
      _configureAndroidPane(tester, 1653);
      try {
        final runtime = Ui6InspectionRuntime(
          emptyWorkspace: true,
          features: RuntimeFeatures.httpOnly,
        );
        await tester.pumpWidget(
          _shortPaneApp(runtime: runtime, onAddConnection: (_) {}),
        );
        await tester.pumpAndSettle();

        final scrollable = find.descendant(
          of: find.byType(WorkspacePage),
          matching: find.byType(SingleChildScrollView),
        );
        expect(scrollable, findsOneWidget);
        final viewport = tester.getRect(scrollable);
        final message = tester.getRect(
          find.text('还没有连接。添加第一个 HTTP MCP，功能会出现在这里。'),
        );
        expect(message.top, greaterThanOrEqualTo(viewport.top));
        expect(message.top, lessThan(viewport.bottom));
        expect(message.bottom, greaterThan(viewport.bottom));
        final scrollState = tester.state<ScrollableState>(
          find.ancestor(
            of: find.text('还没有连接。添加第一个 HTTP MCP，功能会出现在这里。'),
            matching: find.byType(Scrollable),
          ),
        );
        expect(scrollState.position.pixels, 0);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'short Android split pane can configure and save HTTP MCP from the workspace',
    (tester) async {
      _configureAndroidPane(tester, 1417);
      try {
        final runtime = _ShortPaneHttpRuntime();
        final added = <Connection>[];
        await tester.pumpWidget(
          _ShortPaneFlowApp(runtime: runtime, onAdded: added.add),
        );
        await tester.pumpAndSettle();

        final workspaceScroll = find.descendant(
          of: find.byType(WorkspacePage),
          matching: find.byType(SingleChildScrollView),
        );
        final action = find.text('添加 HTTP MCP');
        final workspaceViewport = tester.getRect(workspaceScroll);
        expect(
          tester.getRect(action).bottom,
          greaterThan(workspaceViewport.bottom),
        );

        await tester.drag(workspaceScroll, const Offset(0, -220));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(action).bottom,
          lessThanOrEqualTo(workspaceViewport.bottom),
        );
        await tester.tap(action);
        await tester.pumpAndSettle();

        expect(find.text('第 1 步 · 选择执行设备'), findsOneWidget);
        await tester.tap(find.text('本机 Android'));
        await tester.pumpAndSettle();
        expect(find.text('第 2 步 · 配置连接'), findsOneWidget);

        final formScroll = find.descendant(
          of: find.byType(ConnectionSetupDialog),
          matching: find.byType(SingleChildScrollView),
        );
        expect(formScroll, findsOneWidget);
        final nameField = find.widgetWithText(TextField, '名称');
        final urlField = find.widgetWithText(TextField, 'HTTP URL');
        await tester.ensureVisible(nameField);
        await tester.enterText(nameField, '分屏 HTTP 服务');
        await tester.ensureVisible(urlField);
        final formViewport = tester.getRect(formScroll);
        expect(
          tester.getRect(urlField).top,
          greaterThanOrEqualTo(formViewport.top),
        );
        await tester.enterText(urlField, 'https://mcp.example.test/mcp');
        await tester.tap(find.text('测试连接'));
        await tester.pumpAndSettle();

        expect(runtime.latestDraft?.spec.kind, ConnectionKind.mcpHttp);
        expect(runtime.latestDraft?.spec.label, '分屏 HTTP 服务');
        expect(runtime.latestDraft?.spec.url, 'https://mcp.example.test/mcp');
        expect(
          runtime.latestDraft?.spec.executionTarget.kind,
          ExecutionTargetKind.device,
        );
        expect(find.text('仅验证分屏配置表单路径。'), findsOneWidget);

        await tester.tap(find.text('保存连接'));
        await tester.pumpAndSettle();
        expect(added, hasLength(1));
        expect(added.single.kind, ConnectionKind.mcpHttp);
        expect(added.single.label, '分屏 HTTP 服务');
        expect(added.single.location, 'https://mcp.example.test/mcp');
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
  testWidgets('short pane HTTP setup with simulated IME insets', (
    tester,
  ) async {
    _configureAndroidPane(tester, 1417);
    addTearDown(tester.view.resetViewInsets);
    try {
      final runtime = _ShortPaneHttpRuntime();
      final added = <Connection>[];
      await tester.pumpWidget(
        _ShortPaneFlowApp(runtime: runtime, onAdded: added.add),
      );
      await tester.pumpAndSettle();
      final workspaceScroll = find.descendant(
        of: find.byType(WorkspacePage),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(workspaceScroll, const Offset(0, -220));
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加 HTTP MCP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('本机 Android'));
      await tester.pumpAndSettle();

      // Flutter viewInsets simulation only; this is not a system keyboard.
      const imeHeight = 180.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: imeHeight * 2.976);
      await tester.pumpAndSettle();
      final imeTop = 1417 / 2.976 - imeHeight;
      final formScroll = find.descendant(
        of: find.byType(ConnectionSetupDialog),
        matching: find.byType(SingleChildScrollView),
      );
      final name = find.widgetWithText(TextField, '名称');
      final url = find.widgetWithText(TextField, 'HTTP URL');
      final test = find.text('测试连接');
      final save = find.text('保存连接');
      void expectFieldVisible(Finder field) {
        final viewport = tester.getRect(formScroll);
        final rect = tester.getRect(field);
        expect(rect.top, greaterThanOrEqualTo(viewport.top));
        expect(rect.bottom, lessThanOrEqualTo(viewport.bottom));
      }

      void expectActionsAboveIme() {
        for (final action in [test, save]) {
          final button = find
              .ancestor(
                of: action,
                matching: find.byType(AggregateActionButton),
              )
              .first;
          expect(tester.getRect(button).bottom, lessThanOrEqualTo(imeTop));
        }
      }

      await tester.ensureVisible(name);
      await tester.pumpAndSettle();
      expectFieldVisible(name);
      await tester.enterText(name, '分屏 IME 服务');
      await tester.ensureVisible(url);
      await tester.pumpAndSettle();
      expectFieldVisible(url);
      await tester.enterText(url, 'https://mcp.example.test/ime');
      expectActionsAboveIme();
      await tester.tap(test);
      await tester.pumpAndSettle();
      expect(runtime.latestDraft?.spec.label, '分屏 IME 服务');
      expect(runtime.latestDraft?.spec.url, 'https://mcp.example.test/ime');
      expect(find.text('仅验证分屏配置表单路径。'), findsOneWidget);
      expectActionsAboveIme();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(added, hasLength(1));
      expect(added.single.label, '分屏 IME 服务');
      expect(added.single.location, 'https://mcp.example.test/ime');
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
