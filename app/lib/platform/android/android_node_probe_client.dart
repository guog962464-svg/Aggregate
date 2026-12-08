import 'dart:convert';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';

enum AndroidNodeProbeAction {
  nodeVersion('nodeVersion'),
  npmVersion('npmVersion'),
  json5CliVersion('json5CliVersion'),
  npmInstallFixture('npmInstallFixture'),
  npmInstallPackage('npmInstallPackage'),
  npmRemovePackage('npmRemovePackage'),
  npmCleanupRemovedPackage('npmCleanupRemovedPackage'),
  runInstalledCli('runInstalledCli');

  const AndroidNodeProbeAction(this.identifier);

  final String identifier;

  static const fixedActions = <AndroidNodeProbeAction>{
    nodeVersion,
    npmVersion,
    json5CliVersion,
    npmInstallFixture,
  };

  static const packageActions = <AndroidNodeProbeAction>{
    npmInstallPackage,
    npmRemovePackage,
    npmCleanupRemovedPackage,
    runInstalledCli,
  };
}

final class AndroidNodeProbeCapabilities {
  const AndroidNodeProbeCapabilities({
    required this.packaged,
    required this.actions,
    this.nodeHeaderVersion,
    this.installedPackageSpec,
    this.packageCliBins = const <String>[],
    this.installedPackages = const <InstalledNpmPackage>[],
  });

  final bool packaged;
  final Set<AndroidNodeProbeAction> actions;
  final String? nodeHeaderVersion;
  final String? installedPackageSpec;
  final List<String> packageCliBins;
  final List<InstalledNpmPackage> installedPackages;

  factory AndroidNodeProbeCapabilities.fromPlatform(
    Map<Object?, Object?>? response,
  ) {
    if (response?['kind'] == 10 && response?['detail'] is String) {
      final decoded = jsonDecode(response!['detail']! as String);
      if (decoded is! Map) {
        throw const FormatException(
          'Android Node probe capability payload is invalid',
        );
      }
      response = Map<Object?, Object?>.from(decoded);
    }
    if (response == null || response['packaged'] is! bool) {
      throw const FormatException(
        'Android Node probe capabilities are invalid',
      );
    }
    final packaged = response['packaged'] as bool;
    if (!packaged) {
      return const AndroidNodeProbeCapabilities(
        packaged: false,
        actions: <AndroidNodeProbeAction>{},
      );
    }
    final actions = <AndroidNodeProbeAction>{};
    final rawActions = response['probeActions'];
    if (rawActions is List) {
      for (final value in rawActions.whereType<String>()) {
        for (final action in AndroidNodeProbeAction.values) {
          if (value == action.identifier) actions.add(action);
        }
      }
    }
    final rawVersion =
        response['headerVersion'] ?? response['nodeHeaderVersion'];
    final rawInstalledPackages = response['installedPackages'];
    final installedPackages = <InstalledNpmPackage>[];
    if (rawInstalledPackages is List) {
      for (final rawPackage in rawInstalledPackages) {
        installedPackages.add(InstalledNpmPackage.fromJson(rawPackage));
      }
    }
    return AndroidNodeProbeCapabilities(
      packaged: true,
      actions: Set.unmodifiable(actions),
      nodeHeaderVersion: rawVersion is String ? rawVersion : null,
      installedPackageSpec: response['installedPackageSpec'] is String
          ? response['installedPackageSpec'] as String
          : null,
      packageCliBins: response['packageCliBins'] is List
          ? List.unmodifiable(
              (response['packageCliBins'] as List).whereType<String>(),
            )
          : const <String>[],
      installedPackages: List.unmodifiable(installedPackages),
    );
  }
}

final class AndroidNodeProbeResult {
  const AndroidNodeProbeResult({
    required this.action,
    required this.exitCode,
    required this.detail,
    required this.elapsedMs,
  });

  final AndroidNodeProbeAction action;
  final int exitCode;
  final String detail;
  final int elapsedMs;

  factory AndroidNodeProbeResult.fromPlatform(
    AndroidNodeProbeAction action,
    Map<Object?, Object?>? response,
  ) {
    if (response == null ||
        response['kind'] != 3 ||
        response['exitCode'] is! int ||
        response['detail'] is! String) {
      throw const FormatException('Android Node probe result is invalid');
    }
    return AndroidNodeProbeResult(
      action: action,
      exitCode: response['exitCode'] as int,
      detail: response['detail'] as String,
      elapsedMs: response['elapsedMs'] is int
          ? response['elapsedMs'] as int
          : 0,
    );
  }
}

/// Bridge for the Android Node runtime candidate.
///
/// AndroidRuntimePort uses operation IDs for package management and run IDs
/// for CLI execution. The experiment panel can still use unowned requests.
/// Package installation skips npm lifecycle scripts and uses the app UID.
/// The opt-in integration build can run the verified CLI in a separate UID.
final class AndroidNodeProbeClient {
  const AndroidNodeProbeClient({
    this.channel = const MethodChannel('aggregate/node_probe'),
    this.integrationIsolatedCliChannel,
    this.requireIsolatedExecution = false,
  });

  const AndroidNodeProbeClient.forRuntime()
    : channel = const MethodChannel('aggregate/node_probe'),
      requireIsolatedExecution = const bool.fromEnvironment(
        'A4_REQUIRE_ISOLATED_NPM',
      ),
      integrationIsolatedCliChannel =
          (const bool.fromEnvironment('A4_ISOLATED_NPM_CLI') ||
              const bool.fromEnvironment('A4_REQUIRE_ISOLATED_NPM'))
          ? const MethodChannel('aggregate/node_stdio')
          : null;

  final MethodChannel channel;

  final bool requireIsolatedExecution;

  static const isolationUnavailable = '当前包或设备无法使用独立 Android 运行进程。';

  /// Implemented by the isolated Debug and opted-in internal Release builds.
  final MethodChannel? integrationIsolatedCliChannel;

  Future<AndroidNodeProbeCapabilities> capabilities() async {
    final response = await channel.invokeMapMethod<Object?, Object?>(
      'capabilities',
    );
    return AndroidNodeProbeCapabilities.fromPlatform(response);
  }

  Future<AndroidNodeProbeResult> run(AndroidNodeProbeAction action) async {
    if (AndroidNodeProbeAction.packageActions.contains(action)) {
      throw ArgumentError.value(action, 'action', 'Package input is required');
    }
    return _run(action, {'action': action.identifier});
  }

  Future<AndroidNodeProbeResult> installPackage(
    String packageSpec, {
    NpmPackageOperationId? operationId,
  }) {
    operationId?.validate();
    if (!isPinnedPackageSpec(packageSpec)) {
      throw const FormatException(
        '请输入精确版本，例如 cowsay@1.6.0 或 @scope/tool@2.3.4',
      );
    }
    return _run(AndroidNodeProbeAction.npmInstallPackage, {
      'action': AndroidNodeProbeAction.npmInstallPackage.identifier,
      'packageSpec': packageSpec,
      if (operationId != null) 'operationId': operationId.value,
    });
  }

  Future<AndroidNodeProbeResult> removePackage(
    NpmPackageId packageId, {
    NpmPackageOperationId? operationId,
  }) {
    operationId?.validate();
    packageId.validate();
    return _run(AndroidNodeProbeAction.npmRemovePackage, {
      'action': AndroidNodeProbeAction.npmRemovePackage.identifier,
      if (operationId != null) 'operationId': operationId.value,
      'packageId': packageId.value,
    });
  }

  Future<AndroidNodeProbeResult> cleanupRemovedPackage(
    NpmPackageId packageId, {
    required NpmPackageOperationId operationId,
  }) {
    packageId.validate();
    operationId.validate();
    return _run(AndroidNodeProbeAction.npmCleanupRemovedPackage, {
      'action': AndroidNodeProbeAction.npmCleanupRemovedPackage.identifier,
      'packageId': packageId.value,
      'operationId': operationId.value,
    });
  }

  Future<bool> supportsIsolatedCli(NpmPackageId packageId, String bin) async {
    final isolated = integrationIsolatedCliChannel;
    if (isolated == null) return false;
    try {
      return await isolated.invokeMethod<bool>('isolatedCliAvailable', {
            'packageId': packageId.value,
            'bin': bin,
          }) ==
          true;
    } on MissingPluginException {
      return false;
    }
  }

  Future<AndroidNodeProbeResult> runInstalledCli({
    required NpmPackageId packageId,
    required String bin,
    required List<String> arguments,
    RunId? runId,
    bool isolate = false,
  }) {
    packageId.validate();
    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{0,127}$').hasMatch(bin)) {
      throw const FormatException('CLI 名称格式无效');
    }
    final argv = checkedCliArguments(arguments);
    if (requireIsolatedExecution &&
        (!isolate || integrationIsolatedCliChannel == null)) {
      throw const FormatException(isolationUnavailable);
    }
    if (isolate) {
      return _runIsolatedCli(
        integrationIsolatedCliChannel!,
        packageId,
        bin,
        argv,
        runId,
      );
    }
    return _run(AndroidNodeProbeAction.runInstalledCli, {
      'action': AndroidNodeProbeAction.runInstalledCli.identifier,
      if (runId != null) 'runId': runId.value,
      'packageId': packageId.value,
      'bin': bin,
      'arguments': argv,
    });
  }

  Future<AndroidNodeProbeResult> _runIsolatedCli(
    MethodChannel isolated,
    NpmPackageId packageId,
    String bin,
    List<String> argv,
    RunId? runId,
  ) async {
    final response = await isolated.invokeMapMethod<Object?, Object?>(
      'runInstalledIsolatedCli',
      {
        'packageId': packageId.value,
        'bin': bin,
        'arguments': argv,
        if (runId != null) 'runId': runId.value,
      },
    );
    return AndroidNodeProbeResult.fromPlatform(
      AndroidNodeProbeAction.runInstalledCli,
      response,
    );
  }

  static List<String> checkedCliArguments(Object? value) {
    if (value is! List || value.length > 32) {
      throw const FormatException('argv 必须是最多包含 32 项的字符串数组');
    }
    final arguments = <String>[];
    var totalLength = 0;
    for (final argument in value) {
      if (argument is! String ||
          argument.contains('\u0000') ||
          argument.length > 2048) {
        throw const FormatException('每个 CLI 参数须为字符串，长度不超过 2048，且不能包含空字符');
      }
      if (utf8.decode(utf8.encode(argument)) != argument) {
        throw const FormatException('CLI 参数包含无效的 Unicode 字符');
      }
      totalLength += argument.length;
      if (totalLength > 8192) {
        throw const FormatException('CLI 参数总长度不能超过 8192');
      }
      arguments.add(argument);
    }
    return arguments;
  }

  Future<bool> supportsLocalPackageManagement() async {
    try {
      final available = await capabilities();
      return available.packaged &&
          available.actions.containsAll({
            AndroidNodeProbeAction.npmInstallPackage,
            AndroidNodeProbeAction.npmRemovePackage,
            AndroidNodeProbeAction.runInstalledCli,
          });
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> cancelPackageOperation(NpmPackageOperationId id) async {
    id.validate();
    await channel.invokeMethod<void>('cancel', {'operationId': id.value});
  }

  Future<void> cancel({RunId? runId, bool isolate = false}) async {
    if (isolate && runId != null) {
      await integrationIsolatedCliChannel!.invokeMethod<void>(
        'cancelInstalledIsolatedCli',
        {'runId': runId.value},
      );
      return;
    }
    await channel.invokeMethod<void>(
      'cancel',
      runId == null ? null : {'runId': runId.value},
    );
  }

  static bool isPinnedPackageSpec(String value) =>
      value.length <= 256 &&
      RegExp(
        r'^(?:@[a-z0-9][a-z0-9._~-]*/)?[a-z0-9][a-z0-9._~-]*@\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$',
      ).hasMatch(value);

  Future<AndroidNodeProbeResult> _run(
    AndroidNodeProbeAction action,
    Map<String, Object?> arguments,
  ) async {
    final response = await channel.invokeMapMethod<Object?, Object?>(
      'runAllowlistedAction',
      arguments,
    );
    return AndroidNodeProbeResult.fromPlatform(action, response);
  }
}
