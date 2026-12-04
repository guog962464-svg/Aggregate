import 'package:aggregate/features/settings/android_node_runtime_lab_panel.dart';
import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('aggregate/node_probe');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    calls.clear();
  });

  testWidgets('runs only the fixed actions reported by the debug bridge', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      if (call.method == 'capabilities') {
        return {
          'packaged': true,
          'probeActions': ['nodeVersion', 'npmVersion', 'npmInstallFixture'],
          'headerVersion': 'v24.22.1',
        };
      }
      return {
        'kind': 3,
        'exitCode': 0,
        'elapsedMs': 14,
        'detail': '{"version":"12.2.2","stdout":"12.2.2\\n"}',
      };
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AndroidNodeRuntimeLabPanel(
            client: AndroidNodeProbeClient(channel: _channel),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Node headers：v24.22.1'), findsOneWidget);
    expect(find.text('检查 Node 版本'), findsOneWidget);
    expect(find.text('检查 npm 版本'), findsOneWidget);
    expect(find.text('安装离线 npm 示例包'), findsOneWidget);

    final json5Button = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('检查 JSON5 CLI 版本'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(json5Button.onPressed, isNull);

    await tester.tap(find.text('检查 npm 版本'));
    await tester.pumpAndSettle();

    expect(calls.last.method, 'runAllowlistedAction');
    expect(calls.last.arguments, {'action': 'npmVersion'});
    expect(find.textContaining('exit 0 · 14 ms'), findsOneWidget);
    expect(find.textContaining('12.2.2'), findsOneWidget);

    await tester.tap(find.text('安装离线 npm 示例包'));
    await tester.pumpAndSettle();

    expect(calls.last.method, 'runAllowlistedAction');
    expect(calls.last.arguments, {'action': 'npmInstallFixture'});
  });

  testWidgets('explains when the runtime is not packaged', (tester) async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      return {'packaged': false, 'entrypoints': <String>[]};
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AndroidNodeRuntimeLabPanel(
            client: AndroidNodeProbeClient(channel: _channel),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('当前 Debug APK 未包含 NodeProbe。'), findsOneWidget);
    expect(find.text('检查 npm 版本'), findsNothing);
  });

  testWidgets(
    'installs a pinned package and runs one advertised JavaScript CLI',
    (tester) async {
      final packageCalls = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        if (call.method == 'capabilities') {
          return {
            'packaged': true,
            'probeActions': ['npmInstallPackage', 'runInstalledCli'],
            'headerVersion': 'v24.22.1',
          };
        }
        final arguments = Map<Object?, Object?>.from(call.arguments as Map);
        packageCalls.add(arguments);
        return {
          'kind': 3,
          'exitCode': 0,
          'elapsedMs': 28,
          'detail': arguments['action'] == 'npmInstallPackage'
              ? '{"promoted":true,"packageSpec":"cowsay@1.6.0",'
                    '"packageId":"1796356075794-c2c22843",'
                    '"packageCliBins":["cowsay"]}'
              : '{"bin":"cowsay","exitCode":0,"stdout":"cowsay 1.6.0\\n"}',
        };
      });
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AndroidNodeRuntimeLabPanel(
                client: AndroidNodeProbeClient(channel: _channel),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('忽略生命周期脚本'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('android-node-package-spec')),
        'cowsay@1.6.0',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('android-node-package-install')));
      await tester.pumpAndSettle();

      expect(packageCalls.single, {
        'action': 'npmInstallPackage',
        'packageSpec': 'cowsay@1.6.0',
      });
      expect(find.text('当前包：cowsay@1.6.0'), findsOneWidget);

      await tester.tap(find.byKey(const Key('android-node-package-cli-run')));
      await tester.pumpAndSettle();

      expect(packageCalls.last, {
        'action': 'runInstalledCli',
        'packageId': '1796356075794-c2c22843',
        'bin': 'cowsay',
        'arguments': ['--version'],
      });
      expect(find.textContaining('cowsay 1.6.0'), findsOneWidget);
    },
  );
}
