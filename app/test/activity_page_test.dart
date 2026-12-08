import 'package:aggregate/features/activity/activity_page.dart';
import 'package:aggregate/preview/ui6_inspection_runtime.dart';
import 'package:aggregate/widgets/glass/glass_motion.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _macOS = TargetPlatformVariant({TargetPlatform.macOS});

void main() {
  test('UI inspection activity seed is isolated and terminal', () async {
    final runtime = Ui6InspectionRuntime();

    await runtime.seedActivityForInspection();
    await runtime.seedActivityForInspection();
    final runs = await runtime.listRecentRuns();
    final states = runs.map((run) => run.latest.state).toSet();

    expect(runs, hasLength(3));
    expect(
      states,
      containsAll({RunState.succeeded, RunState.failed, RunState.cancelled}),
    );
    expect(runs.every((run) => run.id.value.startsWith('preview-')), isTrue);
    expect(
      runs.every(
        (run) => run.capability.connection.value.startsWith('ui6-review-'),
      ),
      isTrue,
    );
  });

  test(
    'UI inspection can seed and cancel an in-memory running activity',
    () async {
      final runtime = Ui6InspectionRuntime();

      await runtime.seedActivityForInspection(includeRunning: true);
      await runtime.seedActivityForInspection(includeRunning: true);
      final runs = await runtime.listRecentRuns();
      expect(runs, hasLength(4));
      final running = runs.first;
      expect(running.latest.state, RunState.running);
      expect(running.id.value, 'ui6-inspection-running');
      expect(running.capability.connection.value, 'ui6-review-git');

      final events = <RunEvent>[];
      final subscription = runtime.watchRun(running.id).listen(events.add);
      await Future<void>.delayed(Duration.zero);
      await runtime.cancel(running.id);
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      expect(
        events.map((event) => event.state),
        containsAll([RunState.running, RunState.cancelled]),
      );
      final updatedRuns = await runtime.listRecentRuns();
      expect(updatedRuns.first.latest.state, RunState.cancelled);
      expect(
        updatedRuns.skip(1).map((run) => run.latest.state).toSet(),
        containsAll({RunState.succeeded, RunState.failed, RunState.cancelled}),
      );
      await runtime.clearActivity();
    },
  );

  test(
    'UI inspection can seed missing activity filter states idempotently',
    () async {
      final runtime = Ui6InspectionRuntime();

      await runtime.seedActivityForInspection(includeFilterStates: true);
      await runtime.seedActivityForInspection(includeFilterStates: true);
      final runs = await runtime.listRecentRuns();
      final states = runs.map((run) => run.latest.state).toSet();

      expect(runs, hasLength(5));
      expect(
        states,
        containsAll({
          RunState.succeeded,
          RunState.failed,
          RunState.cancelled,
          RunState.timedOut,
          RunState.outcomeUnknown,
        }),
      );
      expect(runs.map((run) => run.id.value).toSet(), hasLength(runs.length));
      expect(
        runs.every(
          (run) => run.capability.connection.value.startsWith('ui6-review-'),
        ),
        isTrue,
      );

      await runtime.clearActivity();
      expect(await runtime.listRecentRuns(), isEmpty);
    },
  );

  testWidgets('activity list builds more rows as the list scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final runtime = _ActivityRuntime()
      ..runs = [for (var index = 0; index < 60; index++) _activityRun(index)];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Material(
            child: ActivityPage(runtime: runtime, onOpen: (_, {run}) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('sample-59'), findsNothing);
    final list = find.byType(ListView);
    final listScrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('sample-59'),
      240,
      scrollable: listScrollable,
    );

    expect(find.text('sample-59'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('activity reopens an ongoing run and can request cancellation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final runtime = _ActivityRuntime();
    Capability? opened;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Material(
            child: ActivityPage(
              runtime: runtime,
              onOpen: (capability, {run}) {
                expect(run?.id.value, runtime.runs.first.id.value);
                opened = capability;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsWidgets);
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    expect(find.text('查看运行'), findsOneWidget);
    expect(find.text('取消运行'), findsOneWidget);
    await tester.tap(find.text('查看运行'));
    await tester.pumpAndSettle();
    expect(opened?.id.key, _capability.id.key);

    await tester.tap(find.text('取消运行'));
    await tester.pumpAndSettle();
    expect(runtime.cancelCalls, 1);
    expect(find.text('已请求取消；请刷新确认最终状态。'), findsOneWidget);
    expect(find.text('已取消'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed activity reopens its capability without invoking it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final runtime = _ActivityRuntime()
      ..runs = [
        RunSummary(
          const RunId('failed-run'),
          _capability.id,
          RunEvent(
            runId: const RunId('failed-run'),
            sequence: 1,
            state: RunState.failed,
            occurredAt: DateTime.utc(2026, 11, 19),
          ),
        ),
      ];
    final clock = ManualGlassMotionClock();
    Capability? opened;
    var openCalls = 0;
    addTearDown(clock.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: GlassMotionScope(
          clock: clock,
          child: Scaffold(
            body: ActivityPage(
              runtime: runtime,
              onOpen: (capability, {run}) {
                expect(run, isNull);
                opened = capability;
                openCalls++;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('重新打开功能'), findsOneWidget);
    final actionRect = tester.getRect(find.bySemanticsLabel('重新打开功能'));
    expect(actionRect.width, greaterThanOrEqualTo(40));
    expect(actionRect.height, greaterThanOrEqualTo(40));

    await tester.tap(find.bySemanticsLabel('重新打开功能'));
    await tester.pumpAndSettle();

    expect(runtime.searchCapabilityCalls, 1);
    expect(openCalls, 1);
    expect(opened?.id.key, _capability.id.key);
    expect(runtime.cancelCalls, 0);
    expect(tester.takeException(), isNull);
  }, variant: _macOS);

  testWidgets('failed activity copies only its redacted diagnostic', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? clipboardPayload;
    var clipboardWrites = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final arguments = call.arguments as Map<Object?, Object?>;
        clipboardPayload = arguments['text'] as String?;
        clipboardWrites++;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final runtime = _ActivityRuntime()
      ..runs = [
        RunSummary(
          const RunId('failed-run'),
          _capability.id,
          RunEvent(
            runId: const RunId('failed-run'),
            sequence: 1,
            state: RunState.failed,
            occurredAt: DateTime(2026, 11, 19, 12, 34, 56),
          ),
        ),
      ];
    final clock = ManualGlassMotionClock();
    addTearDown(clock.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: GlassMotionScope(
          clock: clock,
          child: Scaffold(
            body: ActivityPage(runtime: runtime, onOpen: (_, {run}) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('复制诊断'));
    await tester.pump();

    expect(clipboardWrites, 1);
    expect(clipboardPayload, 'Run failed-run · 失败 · 2026-11-19 12:34:56');
    expect(find.text('已复制脱敏诊断'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: _macOS);
}

const _capability = Capability(
  id: CapabilityId(
    ConnectionId('host:connection-1'),
    CapabilityKind.cliCommand,
    'backup',
  ),
  title: '正在备份',
  description: '远程任务',
  permission: PermissionLevel.localControl,
);

final class _ActivityRuntime implements RuntimePort {
  int cancelCalls = 0;
  int searchCapabilityCalls = 0;
  List<RunSummary> runs = [
    RunSummary(
      const RunId('run-1'),
      _capability.id,
      RunEvent(
        runId: const RunId('run-1'),
        sequence: 1,
        state: RunState.running,
        occurredAt: DateTime.utc(2026, 11, 14),
      ),
    ),
  ];

  @override
  bool get isPreview => false;

  @override
  RuntimeFeatures get features => RuntimeFeatures.httpOnly;

  @override
  Future<List<RunSummary>> listRecentRuns() async => runs;

  @override
  Future<List<Capability>> searchCapabilities(SearchQuery query) async {
    searchCapabilityCalls++;
    return const [_capability];
  }

  @override
  Future<void> cancel(RunId id) async {
    cancelCalls++;
    runs = [
      RunSummary(
        id,
        _capability.id,
        RunEvent(
          runId: id,
          sequence: 2,
          state: RunState.cancelled,
          occurredAt: DateTime.utc(2026, 11, 14, 1),
          failure: const RuntimeFailure(
            RuntimeErrorCode.cancelled,
            'cancel requested',
          ),
        ),
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

RunSummary _activityRun(int index) {
  final id = RunId('run-${index + 1}');
  final capability = CapabilityId(
    ConnectionId('connection-${index + 1}'),
    CapabilityKind.cliCommand,
    'sample-$index',
  );
  return RunSummary(
    id,
    capability,
    RunEvent(
      runId: id,
      sequence: 1,
      state: RunState.succeeded,
      occurredAt: DateTime.utc(2026, 11, 14).add(Duration(minutes: index)),
    ),
  );
}
