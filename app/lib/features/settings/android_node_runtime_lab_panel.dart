import 'dart:convert';

import 'package:aggregate_contracts/aggregate_contracts.dart';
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
  final _packageSpecController = TextEditingController();
  final _cliArgumentsController = TextEditingController(text: '["--version"]');
  AndroidNodeProbeResult? _result;
  String? _error;
  String? _installedPackageSpec;
  NpmPackageId? _installedPackageId;
  List<String> _packageCliBins = const <String>[];
  String? _selectedPackageCliBin;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _capabilities = _readCapabilities();
  }

  Future<AndroidNodeProbeCapabilities> _readCapabilities() async {
    final capabilities = await widget.client.capabilities();
    if (mounted) {
      setState(() {
        _installedPackageSpec = capabilities.installedPackageSpec;
        _packageCliBins = capabilities.packageCliBins;
        _installedPackageId = capabilities.installedPackages.lastOrNull?.id;
        _selectedPackageCliBin = _packageCliBins.firstOrNull;
        if (_packageSpecController.text.isEmpty &&
            _installedPackageSpec != null) {
          _packageSpecController.text = _installedPackageSpec!;
        }
      });
    }
    return capabilities;
  }

  Future<void> _refresh() async {
    setState(() {
      _capabilities = _readCapabilities();
      _result = null;
      _error = null;
    });
  }

  @override
  void dispose() {
    _packageSpecController.dispose();
    _cliArgumentsController.dispose();
    super.dispose();
  }

  Future<void> _runFixed(AndroidNodeProbeAction action) =>
      _runOperation(() => widget.client.run(action));

  Future<void> _installPackage() async {
    final spec = _packageSpecController.text.trim();
    await _runOperation(() => widget.client.installPackage(spec));
    final result = _result;
    if (result == null || result.exitCode != 0) return;
    try {
      final decoded = jsonDecode(result.detail);
      if (decoded is! Map ||
          decoded['packageSpec'] is! String ||
          decoded['packageId'] is! String) {
        return;
      }
      final bins = decoded['packageCliBins'];
      if (bins is! List) return;
      final packageId = NpmPackageId(decoded['packageId'] as String)
        ..validate();
      setState(() {
        _installedPackageSpec = decoded['packageSpec'] as String;
        _installedPackageId = packageId;
        _packageCliBins = bins.whereType<String>().toList(growable: false);
        _selectedPackageCliBin = _packageCliBins.firstOrNull;
      });
    } on FormatException {
      // The output remains visible below; the next capability refresh can read
      // an already-promoted package if it was installed successfully.
    }
  }

  Future<void> _runInstalledCli() async {
    final packageId = _installedPackageId;
    final bin = _selectedPackageCliBin;
    if (packageId == null || bin == null) return;
    late final List<String> arguments;
    try {
      final decoded = jsonDecode(_cliArgumentsController.text);
      if (decoded is! List || decoded.any((value) => value is! String)) {
        throw const FormatException('CLI 参数必须是 JSON 字符串数组');
      }
      arguments = decoded.cast<String>();
    } on FormatException catch (failure) {
      setState(() => _error = failure.message);
      return;
    }
    await _runOperation(
      () => widget.client.runInstalledCli(
        packageId: packageId,
        bin: bin,
        arguments: arguments,
      ),
    );
  }

  Future<void> _runOperation(
    Future<AndroidNodeProbeResult> Function() operation,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await operation();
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
              const Text(
                '仅 Debug 实验。指定精确版本的 npm 包会以忽略生命周期脚本的方式安装；CLI 在单独的 NodeProbe service 进程运行，仍具有本应用 UID 权限。普通 Release 不包含此入口。',
              ),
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
                    for (final action in AndroidNodeProbeAction.fixedActions)
                      FilledButton.tonal(
                        onPressed:
                            _busy || !capabilities.actions.contains(action)
                            ? null
                            : () => _runFixed(action),
                        child: Text(switch (action) {
                          AndroidNodeProbeAction.nodeVersion => '检查 Node 版本',
                          AndroidNodeProbeAction.npmVersion => '检查 npm 版本',
                          AndroidNodeProbeAction.json5CliVersion =>
                            '检查 JSON5 CLI 版本',
                          AndroidNodeProbeAction.npmInstallFixture =>
                            '安装离线 npm 示例包',
                          AndroidNodeProbeAction.npmInstallPackage =>
                            '安装指定 npm 包',
                          AndroidNodeProbeAction.npmRemovePackage =>
                            '删除指定 npm 包',
                          AndroidNodeProbeAction.npmCleanupRemovedPackage =>
                            '清理已移除 npm 包',
                          AndroidNodeProbeAction.runInstalledCli => '运行本机 CLI',
                        }),
                      ),
                    if (capabilities.actions.contains(
                      AndroidNodeProbeAction.npmInstallPackage,
                    ))
                      SizedBox(
                        width: 280,
                        child: TextField(
                          key: const Key('android-node-package-spec'),
                          controller: _packageSpecController,
                          enabled: !_busy,
                          decoration: const InputDecoration(
                            labelText: 'npm 包（精确版本）',
                            hintText: 'cowsay@1.6.0',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    if (capabilities.actions.contains(
                      AndroidNodeProbeAction.npmInstallPackage,
                    ))
                      FilledButton.tonal(
                        key: const Key('android-node-package-install'),
                        onPressed:
                            _busy ||
                                !AndroidNodeProbeClient.isPinnedPackageSpec(
                                  _packageSpecController.text.trim(),
                                )
                            ? null
                            : _installPackage,
                        child: const Text('安装指定 npm 包'),
                      ),
                    if (_installedPackageSpec != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text('当前包：$_installedPackageSpec'),
                      ),
                    if (capabilities.actions.contains(
                          AndroidNodeProbeAction.runInstalledCli,
                        ) &&
                        _packageCliBins.isNotEmpty)
                      SizedBox(
                        width: 280,
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(
                            'android-node-package-cli-bin-${_packageCliBins.join(',')}',
                          ),
                          initialValue: _selectedPackageCliBin,
                          decoration: const InputDecoration(
                            labelText: '包提供的 CLI',
                          ),
                          items: [
                            for (final bin in _packageCliBins)
                              DropdownMenuItem(value: bin, child: Text(bin)),
                          ],
                          onChanged: _busy
                              ? null
                              : (value) => setState(
                                  () => _selectedPackageCliBin = value,
                                ),
                        ),
                      ),
                    if (capabilities.actions.contains(
                          AndroidNodeProbeAction.runInstalledCli,
                        ) &&
                        _packageCliBins.isNotEmpty)
                      SizedBox(
                        width: 280,
                        child: TextField(
                          key: const Key('android-node-package-cli-arguments'),
                          controller: _cliArgumentsController,
                          enabled: !_busy,
                          decoration: const InputDecoration(
                            labelText: 'CLI 参数（JSON 字符串数组）',
                            hintText: '["--version"]',
                          ),
                        ),
                      ),
                    if (capabilities.actions.contains(
                          AndroidNodeProbeAction.runInstalledCli,
                        ) &&
                        _packageCliBins.isNotEmpty)
                      FilledButton.tonal(
                        key: const Key('android-node-package-cli-run'),
                        onPressed: _busy || _installedPackageId == null
                            ? null
                            : _runInstalledCli,
                        child: const Text('运行本机 CLI'),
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
