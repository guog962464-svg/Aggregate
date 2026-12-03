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

  test(
    'capabilities decode the native event and expose recognized actions',
    () async {
      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        return {
          'kind': 10,
          'detail':
              '{"packaged":true,"probeActions":["nodeVersion","npmVersion",'
              '"json5CliVersion","npmInstallFixture","npmInstallPackage",'
              '"runInstalledCli","arbitrary"],"headerVersion":"v24.22.1",'
              '"installedPackageSpec":"cowsay@1.6.0",'
              '"packageCliBins":["cowsay"]}',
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
        AndroidNodeProbeAction.npmInstallPackage,
        AndroidNodeProbeAction.runInstalledCli,
      });
      expect(capabilities.installedPackageSpec, 'cowsay@1.6.0');
      expect(capabilities.packageCliBins, ['cowsay']);
      expect(calls.single.method, 'capabilities');
    },
  );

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
    for (final action in AndroidNodeProbeAction.fixedActions) {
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

  test(
    'package actions validate inputs before crossing the platform channel',
    () async {
      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        return {'kind': 3, 'exitCode': 0, 'detail': '{"promoted":true}'};
      });
      final client = AndroidNodeProbeClient(channel: _channel);

      await client.installPackage('@scope/tool@2.3.4');
      await client.runInstalledCli(bin: 'tool', arguments: ['--version']);

      expect(calls.map((call) => call.arguments), [
        {'action': 'npmInstallPackage', 'packageSpec': '@scope/tool@2.3.4'},
        {
          'action': 'runInstalledCli',
          'bin': 'tool',
          'arguments': ['--version'],
        },
      ]);
      expect(() => client.installPackage('tool@latest'), throwsFormatException);
      expect(
        () => client.runInstalledCli(bin: '../tool', arguments: const []),
        throwsFormatException,
      );
      expect(calls, hasLength(2));
    },
  );

  test(
    'fixed run API cannot invoke package actions without their inputs',
    () async {
      final client = AndroidNodeProbeClient(channel: _channel);

      await expectLater(
        client.run(AndroidNodeProbeAction.npmInstallPackage),
        throwsArgumentError,
      );
      await expectLater(
        client.run(AndroidNodeProbeAction.runInstalledCli),
        throwsArgumentError,
      );
    },
  );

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
