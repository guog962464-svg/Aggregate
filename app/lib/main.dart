import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/aggregate_app.dart';
import 'features/settings/android_host_settings_panel.dart';
import 'features/settings/android_node_runtime_lab_panel.dart';
import 'platform/macos/reduce_motion_preference.dart';
import 'platform/android/android_runtime_port.dart';
import 'platform/android/android_node_probe_client.dart';
import 'platform/macos/mac_host_settings_panel.dart';
import 'platform/macos/local_runtime_port.dart';
import 'platform/runtime_factory.dart';

const _enableAndroidNodeRuntimeLab = bool.fromEnvironment('A4_LOCAL_NODE_LAB');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final runtime = await createRuntimePort();
  final settingsSections = switch (runtime) {
    LocalRuntimePort(:final hostControl) => [
      MacHostSettingsPanel(
        hostControl: hostControl,
        pairingControl: hostControl,
        loadConnections: runtime.listConnections,
      ),
    ],
    AndroidRuntimePort(:final hostManager) => [
      AndroidHostSettingsPanel(hostManager: hostManager),
      if (kDebugMode && _enableAndroidNodeRuntimeLab)
        const AndroidNodeRuntimeLabPanel(client: AndroidNodeProbeClient()),
    ],
    _ => const <Widget>[],
  };
  final reduceMotionPreference = defaultTargetPlatform == TargetPlatform.macOS
      ? MacReduceMotionPreference()
      : null;
  await reduceMotionPreference?.start();
  runApp(
    AggregateApp(
      runtime: runtime,
      platformSettingsSections: settingsSections,
      systemDisableAnimations: reduceMotionPreference,
    ),
  );
}
