import 'dart:io';

import 'package:aggregate/platform/android/android_runtime_port.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mcp_dart/mcp_dart.dart' as mcp;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android HTTP status is accurate and SDK logs are redacted', (
    tester,
  ) async {
    expect(Platform.isAndroid, isTrue);
    await tester.runAsync(() async {
      final data = await Directory.systemTemp.createTemp(
        'aggregate-http-status-',
      );
      final runtime = await AndroidRuntimePort.open(dataDirectory: data);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      const token = 'synthetic-a7-token';
      const body = 'unrelated error mentions HTTP 401 and 403';
      var status = 500;
      server.listen((request) async {
        await request.drain<void>();
        request.response
          ..statusCode = status
          ..write('$token: $body');
        await request.response.close();
      });
      final messages = <String>[];
      mcp.setMcpLogHandler((_, _, message) => messages.add(message));
      try {
        for (final (code, message) in [
          (500, 'MCP 连接失败'),
          (401, 'MCP 认证失败'),
          (403, 'MCP 服务拒绝访问'),
        ]) {
          status = code;
          final report = await runtime.testConnectionSetup(
            ConnectionSetupDraft(
              adapterId: 'mcp-http',
              spec: ConnectionSpec(
                kind: ConnectionKind.mcpHttp,
                label: 'Local HTTP fixture',
                url: 'http://127.0.0.1:${server.port}/mcp',
                authToken: token,
              ),
            ),
          );
          expect(report.canSave, isFalse);
          expect(report.checks.single.detail, startsWith(message));
          expect(report.checks.single.detail, isNot(contains(token)));
        }
        expect(
          messages.where(
            (message) => message.contains('MCP Client Initialization Failed'),
          ),
          hasLength(3),
        );
        expect(messages, isNot(anyElement(contains(token))));
        expect(messages, isNot(anyElement(contains(body))));
        expect(await runtime.listConnections(), isEmpty);
      } finally {
        mcp.resetMcpLogHandler();
        await runtime.dispose();
        await server.close(force: true);
        await data.delete(recursive: true);
      }
    });
    debugPrint('A7_HTTP_STATUS_TEST_COMPLETED');
  }, skip: !const bool.fromEnvironment('A7_HTTP_STATUS_TEST'));
}
