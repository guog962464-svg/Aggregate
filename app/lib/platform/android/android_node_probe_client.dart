import 'package:flutter/services.dart';

enum AndroidNodeProbeAction {
  nodeVersion('nodeVersion'),
  npmVersion('npmVersion'),
  json5CliVersion('json5CliVersion'),
  npmInstallFixture('npmInstallFixture');

  const AndroidNodeProbeAction(this.identifier);

  final String identifier;
}

final class AndroidNodeProbeCapabilities {
  const AndroidNodeProbeCapabilities({
    required this.packaged,
    required this.actions,
    this.nodeHeaderVersion,
  });

  final bool packaged;
  final Set<AndroidNodeProbeAction> actions;
  final String? nodeHeaderVersion;

  factory AndroidNodeProbeCapabilities.fromPlatform(
    Map<Object?, Object?>? response,
  ) {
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

/// Debug-only bridge for fixed Node/npm/JSON5 CLI smoke actions.
///
/// This is deliberately separate from the application runtime. It cannot run
/// arbitrary JavaScript, install a user-selected package, or expose a local CLI
/// connection. Its npm install action is limited to an APK-bundled fixture.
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
    final response = await channel.invokeMapMethod<Object?, Object?>(
      'runAllowlistedAction',
      {'action': action.identifier},
    );
    return AndroidNodeProbeResult.fromPlatform(action, response);
  }
}
