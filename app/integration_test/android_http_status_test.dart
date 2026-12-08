import 'dart:io';

import 'package:aggregate/features/connections/connection_setup_dialog.dart';
import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate/widgets/glass/aggregate_buttons.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mcp_dart/mcp_dart.dart' as mcp;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android HTTP status is accurate and SDK logs are redacted', (
    tester,
  ) async {
    expect(Platform.isAndroid, isTrue);
    late Directory data;
    late AndroidRuntimePort runtime;
    late HttpServer server;
    const token = 'synthetic-a7-token';
    const body = 'unrelated error mentions HTTP 401 and 403';
    var status = 500;
    await tester.runAsync(() async {
      data = await Directory.systemTemp.createTemp('aggregate-http-status-');
      runtime = await AndroidRuntimePort.open(dataDirectory: data);
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        await request.drain<void>();
        request.response
          ..statusCode = status
          ..write('$token: $body');
        await request.response.close();
      });
    });
    final messages = <String>[];
    mcp.setMcpLogHandler((_, _, message) => messages.add(message));
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<Connection>(
                  context: context,
                  builder: (_) => ConnectionSetupDialog(
                    setup: runtime,
                    initialKind: ConnectionKind.mcpHttp,
                    allowedKinds: const {ConnectionKind.mcpHttp},
                  ),
                ),
                child: const Text('打开连接设置'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开连接设置'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Local HTTP fixture');
      await tester.enterText(
        fields.at(1),
        'http://127.0.0.1:${server.port}/mcp',
      );
      await tester.enterText(fields.at(2), token);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final testButton = find.text('测试连接');
      final saveButton = find.text('保存连接');
      for (final (code, message) in [
        (500, 'MCP 连接失败'),
        (401, 'MCP 认证失败'),
        (403, 'MCP 服务拒绝访问'),
      ]) {
        status = code;
        await tester.ensureVisible(testButton);
        await tester.tap(testButton);
        final diagnostic = find.textContaining(message);
        for (
          var attempt = 0;
          attempt < 30 && diagnostic.evaluate().isEmpty;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(diagnostic, findsOneWidget, reason: 'HTTP $code');
        expect(find.textContaining(body), findsNothing);
        expect(saveButton, findsOneWidget);
        final saveAction = tester.widget<AggregateActionButton>(
          find.ancestor(
            of: saveButton,
            matching: find.byType(AggregateActionButton),
          ),
        );
        expect(saveAction.enabled, isFalse);
        expect(saveAction.onPressed, isNull);
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(ConnectionSetupDialog), findsOneWidget);
        expect(await tester.runAsync(runtime.listConnections), isEmpty);
      }
      expect(
        messages.where(
          (message) => message.contains('MCP Client Initialization Failed'),
        ),
        hasLength(3),
      );
      expect(messages, isNot(anyElement(contains(token))));
      expect(messages, isNot(anyElement(contains(body))));
    } finally {
      mcp.resetMcpLogHandler();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await runtime.dispose();
        await server.close(force: true);
        await data.delete(recursive: true);
      });
    }
    debugPrint('A7_HTTP_STATUS_TEST_COMPLETED');
  }, skip: !const bool.fromEnvironment('A7_HTTP_STATUS_TEST'));
}
