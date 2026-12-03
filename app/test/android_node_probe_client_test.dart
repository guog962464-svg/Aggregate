import 'package:aggregate/platform/android/android_node_probe_client.dart';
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

  test('unavailable probe publishes no runnable actions', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return {'packaged': false, 'entrypoints': <String>[]};
    });
    final client = AndroidNodeProbeClient(channel: _channel);

    final capabilities = await client.capabilities();

    expect(capabilities.packaged, isFalse);
    expect(capabilities.actions, isEmpty);
  });

  test('capabilities expose only recognized fixed actions', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return {
        'packaged': true,
        'probeActions': [
          'nodeVersion',
          'npmVersion',
          'json5CliVersion',
          'npmInstallFixture',
          'arbitrary',
        ],
        'nodeHeaderVersion': 'v24.22.1',
      };
    });
    final client = AndroidNodeProbeClient(channel: _channel);

    final capabilities = await client.capabilities();

    expect(capabilities.packaged, isTrue);
    expect(capabilities.nodeHeaderVersion, 'v24.22.1');
    expect(capabilities.actions, {
      AndroidNodeProbeAction.nodeVersion,
      AndroidNodeProbeAction.npmVersion,
      AndroidNodeProbeAction.json5CliVersion,
      AndroidNodeProbeAction.npmInstallFixture,
    });
    expect(calls.single.method, 'capabilities');
  });

  test('actions cross the channel only by their fixed identifiers', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return {
        'kind': 3,
        'exitCode': 0,
        'detail': '{"version":"12.2.2","stdout":"12.2.2\\n"}',
      };
    });
    final client = AndroidNodeProbeClient(channel: _channel);

    final results = <AndroidNodeProbeResult>[];
    for (final action in AndroidNodeProbeAction.values) {
      results.add(await client.run(action));
    }

    expect(calls.map((call) => call.arguments), [
      {'action': 'nodeVersion'},
      {'action': 'npmVersion'},
      {'action': 'json5CliVersion'},
      {'action': 'npmInstallFixture'},
    ]);
    expect(
      calls.every((call) => call.method == 'runAllowlistedAction'),
      isTrue,
    );
    expect(results.map((result) => result.exitCode), everyElement(0));
    expect(results.last.detail, contains('12.2.2'));
  });

  test('malformed terminal result is rejected', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      return {'kind': 4, 'exitCode': -1, 'detail': 'failed'};
    });
    final client = AndroidNodeProbeClient(channel: _channel);

    await expectLater(
      client.run(AndroidNodeProbeAction.npmVersion),
      throwsFormatException,
    );
  });
}
