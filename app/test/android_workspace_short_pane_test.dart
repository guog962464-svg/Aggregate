import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:aggregate/app/theme.dart';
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
}
