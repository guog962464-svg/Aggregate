import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../platform/android/android_node_probe_client.dart';

class AndroidNodeRuntimeLabPanel extends StatefulWidget {
  const AndroidNodeRuntimeLabPanel({super.key, required this.client});

  final AndroidNodeProbeClient client;

  @override
  State<AndroidNodeRuntimeLabPanel> createState() =>
      _AndroidNodeRuntimeLabPanelState();
}

class _AndroidNodeRuntimeLabPanelState
    extends State<AndroidNodeRuntimeLabPanel> {
  late Future<AndroidNodeProbeCapabilities> _capabilities;
  AndroidNodeProbeResult? _result;
  String? _error;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _capabilities = widget.client.capabilities();
  }

  Future<void> _refresh() async {
    setState(() {
      _capabilities = widget.client.capabilities();
      _result = null;
      _error = null;
    });
  }

  Future<void> _run(AndroidNodeProbeAction action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await widget.client.run(action);
      if (mounted) setState(() => _result = result);
    } on PlatformException catch (failure) {
      if (mounted) {
        setState(
          () => _error = '${failure.code}: ${failure.message ?? '本机运行时调用失败'}',
        );
      }
    } on Object catch (failure) {
      if (mounted) setState(() => _error = failure.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _prettyResult(AndroidNodeProbeResult result) {
    try {
      final decoded = jsonDecode(result.detail);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } on FormatException {
      return result.detail;
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('android-node-runtime-lab'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: FutureBuilder<AndroidNodeProbeCapabilities>(
        future: _capabilities,
        builder: (context, snapshot) {
          final capabilities = snapshot.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '本地运行时实验（Debug）',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              const Text('仅检查内置工具版本或安装 APK 内置离线样例；不会安装用户指定包或执行用户命令。'),
              if (snapshot.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('读取实验能力失败：${snapshot.error}'),
                )
              else if (!snapshot.hasData)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: LinearProgressIndicator(),
                )
              else if (!capabilities!.packaged)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text('当前 Debug APK 未包含 NodeProbe。'),
                )
              else ...[
                if (capabilities.nodeHeaderVersion != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Node headers：${capabilities.nodeHeaderVersion}',
                    ),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final action in AndroidNodeProbeAction.values)
                      FilledButton.tonal(
                        onPressed:
                            _busy || !capabilities.actions.contains(action)
                            ? null
                            : () => _run(action),
                        child: Text(switch (action) {
                          AndroidNodeProbeAction.nodeVersion => '检查 Node 版本',
                          AndroidNodeProbeAction.npmVersion => '检查 npm 版本',
                          AndroidNodeProbeAction.json5CliVersion =>
                            '检查 JSON5 CLI 版本',
                          AndroidNodeProbeAction.npmInstallFixture =>
                            '安装离线 npm 示例包',
                        }),
                      ),
                    TextButton(
                      onPressed: _busy ? null : _refresh,
                      child: const Text('重新检查'),
                    ),
                  ],
                ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: LinearProgressIndicator(),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SelectableText(_error!),
                  ),
                if (_result != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SelectableText(
                      'exit ${_result!.exitCode} · ${_result!.elapsedMs} ms\n${_prettyResult(_result!)}',
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
