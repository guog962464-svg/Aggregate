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
        Future<Map<String, dynamic>> run(String mode) async {
          final result = await const MethodChannel('aggregate/node_stdio')
              .invokeMapMethod<String, dynamic>('testIsolatedCli', {
                'mode': mode,
              })
              .timeout(const Duration(seconds: 30));
          expect(result, isNotNull);
          expect(result!['workerUid'], isA<int>());
          expect(result['workerUid'], isNot(result['appUid']));
          return result;
        }

        final result = await run('normal');
        expect(result['exitCode'], 23, reason: result.toString());
        expect(result['stderr'], 'isolated diagnostic\n');
        final output = jsonDecode(result['stdout'] as String) as List<dynamic>;
        expect(result['workerPid'], isA<int>());
        expect(output, [result['workerPid'], 'v26.14.0', '中文', '😀', '--help']);
        final exited = await run('exit');
        expect(exited['exitCode'], 17, reason: exited.toString());
        expect(exited['stdout'], 'before exit\n');
        expect(exited['stderr'], isEmpty);

        final threw = await run('throw');
        expect(threw['exitCode'], 1, reason: threw.toString());
        expect(threw['stdout'], 'before exception\n');
        expect({
          result['workerPid'],
          exited['workerPid'],
          threw['workerPid'],
        }, hasLength(3));

        // The protected runner checks the marker as well as Flutter's exit.
        // ignore: avoid_print
        print('A4_ISOLATED_CLI_TEST_COMPLETED');
      });
    },
    skip: !const bool.fromEnvironment('A4_ISOLATED_CLI_TEST'),
  );
}
