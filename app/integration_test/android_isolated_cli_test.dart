import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'isolated CLI returns an exit receipt and keeps standard streams separate',
    (tester) async {
      await tester.runAsync(() async {
        final result = await const MethodChannel('aggregate/node_stdio')
            .invokeMapMethod<String, dynamic>('testIsolatedCli')
            .timeout(const Duration(seconds: 30));
        expect(result, isNotNull);
        expect(result!['workerUid'], isA<int>());
        expect(result['workerUid'], isNot(result['appUid']));
        expect(result['exitCode'], 23, reason: result.toString());
        expect(result['stderr'], 'isolated diagnostic\n');
        final output = jsonDecode(result['stdout'] as String) as List<dynamic>;
        expect(result['workerPid'], isA<int>());
        expect(output, [result['workerPid'], 'v26.14.0', '中文', '😀', '--help']);
        // The protected runner checks the marker as well as Flutter's exit.
        // ignore: avoid_print
        print('A4_ISOLATED_CLI_TEST_COMPLETED');
      });
    },
    skip: !const bool.fromEnvironment('A4_ISOLATED_CLI_TEST'),
  );
}
