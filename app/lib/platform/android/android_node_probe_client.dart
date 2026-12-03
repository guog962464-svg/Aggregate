import 'dart:convert';

import 'package:flutter/services.dart';

enum AndroidNodeProbeAction {
  nodeVersion('nodeVersion'),
  npmVersion('npmVersion'),
  json5CliVersion('json5CliVersion'),
  npmInstallFixture('npmInstallFixture'),
  npmInstallPackage('npmInstallPackage'),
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
  });

  final bool packaged;
  final Set<AndroidNodeProbeAction> actions;
  final String? nodeHeaderVersion;
  final String? installedPackageSpec;
  final List<String> packageCliBins;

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

/// Debug-only bridge for the isolated Node runtime experiment.
///
/// Exact-version package installation and installed JavaScript CLI execution
/// are separate from the application's Android runtime and remain opt-in Debug
/// actions. Install ignores npm lifecycle scripts; a selected CLI runs in the
/// isolated NodeProbe service process under the app UID.
final class AndroidNodeProbeClient {
  const AndroidNodeProbeClient({
    this.channel = const MethodChannel('aggregate/node_probe'),
  });

  final MethodChannel channel;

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

  Future<AndroidNodeProbeResult> installPackage(String packageSpec) {
    if (!isPinnedPackageSpec(packageSpec)) {
      throw const FormatException(
        '请输入精确版本，例如 cowsay@1.6.0 或 @scope/tool@2.3.4',
      );
    }
    return _run(AndroidNodeProbeAction.npmInstallPackage, {
      'action': AndroidNodeProbeAction.npmInstallPackage.identifier,
      'packageSpec': packageSpec,
    });
  }

  Future<AndroidNodeProbeResult> runInstalledCli({
    required String bin,
    required List<String> arguments,
  }) {
    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{0,127}$').hasMatch(bin)) {
      throw const FormatException('CLI 名称格式无效');
    }
    if (arguments.length > 32 ||
        arguments.any(
          (argument) => argument.length > 2048 || argument.contains('\u0000'),
        ) ||
        arguments.fold<int>(0, (length, argument) => length + argument.length) >
            8192) {
      throw const FormatException('CLI 参数数量或总长度超出限制');
    }
    return _run(AndroidNodeProbeAction.runInstalledCli, {
      'action': AndroidNodeProbeAction.runInstalledCli.identifier,
      'bin': bin,
      'arguments': arguments,
    });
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
