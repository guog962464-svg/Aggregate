import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:aggregate/features/catalog/workspace_page.dart';
import 'package:aggregate/preview/ui6_inspection_runtime.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'short Android split pane can scroll the workspace empty action into view',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      try {
        tester.view.physicalSize = const Size(1312, 1417);
        tester.view.devicePixelRatio = 2.976;

        final runtime = Ui6InspectionRuntime(emptyWorkspace: true);
        final addedKinds = <ConnectionKind>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(toolbarHeight: 64, title: const Text('Aggregate')),
              body: WorkspacePage(
                runtime: runtime,
                onOpen: (_) {},
                onAddConnection: addedKinds.add,
                favoriteKeys: const [],
                onFavoriteChanged: (_, _) {},
                autofocusSearch: false,
              ),
              bottomNavigationBar: NavigationBar(
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.search_outlined),
                    label: '功能',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.hub_outlined),
                    label: '连接',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.history_outlined),
                    label: '活动',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.tune_outlined),
                    label: '设置',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scrollable = find.descendant(
          of: find.byType(WorkspacePage),
          matching: find.byType(SingleChildScrollView),
        );
        expect(scrollable, findsOneWidget);
        final viewport = tester.getRect(scrollable);
        final scrollState = tester.state<ScrollableState>(
          find.ancestor(
            of: find.text('添加 CLI'),
            matching: find.byType(Scrollable),
          ),
        );
        final action = find.text('添加 CLI');
        expect(action, findsOneWidget);
        expect(tester.getRect(action).bottom, greaterThan(viewport.bottom));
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
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      try {
        tester.view.physicalSize = const Size(1312, 1417);
        tester.view.devicePixelRatio = 2.976;

        final runtime = Ui6InspectionRuntime(
          emptyWorkspace: true,
          features: RuntimeFeatures.httpOnly,
        );
        final addedKinds = <ConnectionKind>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(toolbarHeight: 64, title: const Text('Aggregate')),
              body: WorkspacePage(
                runtime: runtime,
                onOpen: (_) {},
                onAddConnection: addedKinds.add,
                favoriteKeys: const [],
                onFavoriteChanged: (_, _) {},
                autofocusSearch: false,
              ),
              bottomNavigationBar: NavigationBar(
                height: 80,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.search_outlined),
                    label: '功能',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.hub_outlined),
                    label: '连接',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.history_outlined),
                    label: '活动',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.tune_outlined),
                    label: '设置',
                  ),
                ],
              ),
            ),
          ),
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
}
