import 'package:aggregate/platform/android/android_node_probe_client.dart';
import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('aggregate/node_probe');

void main() {
  test(
    'CLI arguments preserve valid Unicode and reject unpaired surrogates',
    () {
      expect(AndroidNodeProbeClient.checkedCliArguments(['中文', '😀']), [
        '中文',
        '😀',
      ]);
      for (final codeUnit in [0xd800, 0xdc00]) {
        expect(
          () => AndroidNodeProbeClient.checkedCliArguments([
            String.fromCharCode(codeUnit),
          ]),
          throwsFormatException,
        );
      }
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    calls.clear();
  });

  test(
    'isolated CLI uses the same run owner for execution and cancellation',
    () async {
      const isolated = MethodChannel('aggregate/node_stdio');
      messenger.setMockMethodCallHandler(isolated, (call) async {
        calls.add(call);
        return call.method == 'runInstalledIsolatedCli'
            ? {'kind': 3, 'exitCode': 0, 'detail': '{}'}
            : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(isolated, null));
      const client = AndroidNodeProbeClient(
        channel: _channel,
        integrationIsolatedCliChannel: isolated,
      );
      const runId = RunId('isolated-run');
      final result = await client.runInstalledCli(
        packageId: const NpmPackageId('1796356075794-c2c22843'),
        bin: 'semver',
        arguments: ['1.2.3'],
        runId: runId,
        isolate: true,
      );
      await client.cancel(runId: runId, isolate: true);
      expect(result.exitCode, 0);
      expect(calls.map((call) => call.method), [
        'runInstalledIsolatedCli',
        'cancelInstalledIsolatedCli',
      ]);
      expect(calls.map((call) => call.arguments['runId']), [
        runId.value,
        runId.value,
      ]);
    },
  );

  test(
    'isolated CLI is advertised only for the verified version and bin',
    () async {
      const isolated = MethodChannel('aggregate/node_stdio');
      var available = true;
      messenger.setMockMethodCallHandler(isolated, (call) async {
        calls.add(call);
        return available;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(isolated, null));
      const client = AndroidNodeProbeClient(
        integrationIsolatedCliChannel: isolated,
      );
      const sample = NpmPackageSpec(name: 'semver', version: '7.8.6');
      expect(
        await const AndroidNodeProbeClient.forRuntime().supportsIsolatedCli(
          sample,
          'semver',
        ),
        isFalse,
      );
      expect(await client.supportsIsolatedCli(sample, 'other-bin'), isFalse);
      expect(
        await client.supportsIsolatedCli(
          const NpmPackageSpec(name: 'semver', version: '7.8.5'),
          'semver',
        ),
        isFalse,
      );
      expect(calls, isEmpty);
      expect(await client.supportsIsolatedCli(sample, 'semver'), isTrue);
      expect(calls.single.method, 'isolatedCliAvailable');
      available = false;
      expect(await client.supportsIsolatedCli(sample, 'semver'), isFalse);
    },
  );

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

  test('capabilities decode the native event and expose recognized actions', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return {
        'kind': 10,
        'detail':
            '{"packaged":true,"probeActions":["nodeVersion","npmVersion",'
            '"json5CliVersion","npmInstallFixture","npmInstallPackage",'
            '"npmRemovePackage","runInstalledCli","arbitrary"],"headerVersion":"v24.22.1",'
            '"installedPackageSpec":"cowsay@1.6.0",'
            '"packageCliBins":["cowsay"],"installedPackages":[{"schemaVersion":1,'
            '"id":{"value":"1796356075794-c2c22843"},"spec":{"schemaVersion":1,'
            '"name":"cowsay","version":"1.6.0"},"bins":["cowsay"]}]}',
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
      AndroidNodeProbeAction.npmRemovePackage,
      AndroidNodeProbeAction.runInstalledCli,
    });
    expect(capabilities.installedPackageSpec, 'cowsay@1.6.0');
    expect(capabilities.packageCliBins, ['cowsay']);
    expect(capabilities.installedPackages, hasLength(1));
    expect(
      capabilities.installedPackages.single.id.value,
      '1796356075794-c2c22843',
    );
    expect(capabilities.installedPackages.single.spec.name, 'cowsay');
    expect(capabilities.installedPackages.single.spec.version, '1.6.0');
    expect(capabilities.installedPackages.single.bins, ['cowsay']);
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
      const packageId = NpmPackageId('1796356075794-c2c22843');
      await client.runInstalledCli(
        packageId: packageId,
        bin: 'tool',
        arguments: ['--version'],
      );
      await client.removePackage(packageId);

      expect(calls.map((call) => call.arguments), [
        {'action': 'npmInstallPackage', 'packageSpec': '@scope/tool@2.3.4'},
        {
          'action': 'runInstalledCli',
          'packageId': '1796356075794-c2c22843',
          'bin': 'tool',
          'arguments': ['--version'],
        },
        {'action': 'npmRemovePackage', 'packageId': '1796356075794-c2c22843'},
      ]);
      expect(() => client.installPackage('tool@latest'), throwsFormatException);
      expect(
        () => client.runInstalledCli(
          packageId: packageId,
          bin: '../tool',
          arguments: const [],
        ),
        throwsFormatException,
      );
      expect(calls, hasLength(3));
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
