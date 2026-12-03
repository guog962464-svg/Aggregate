# A4 Flutter Android Debug NodeProbe 桥接阶段记录（2026-12-04）

## 目标与边界

本阶段在隔离分支把现有 Debug-only NodeProbe 从 Flutter 调到固定 Node/npm/CLI 版本检查，用于证明 Flutter UI → MethodChannel → Android Messenger/JNI probe 的编译与打包路径可用。它是原始“Android 本地 npm/CLI”目标的受限原型，不代表产品功能完成，也不改变 Android 本地 Node/npm/任意 CLI 尚未纳入普通产品 RuntimePort 的事实。

新增实验面板仅在 Android Debug 且显式传入 `--dart-define=A4_LOCAL_NODE_LAB=true` 时进入设置页。Dart API 只接受 `nodeVersion`、`npmVersion`、`json5CliVersion` 三个动作；原生端再把动作映射到固定入口和固定参数，不接受任意脚本、可执行文件、npm package spec 或 CLI 参数。新增 `a4-node-version` 入口的结果 JSON 只包含 `process.version`；为遵守现有探针协议，它仍写入 app-private 结果文件和事件日志。此桥接不提供安装包、一般 npm install、终端、TTY、stdio MCP 或任意 shell。

## 改动

- Android MethodChannel 增加固定 allowlist action，并在每次请求开始与终止时清理可选参数。
- NodeProbeService 增加 Node 版本入口和能力描述。
- 新增窄类型 Dart client、Debug-only 实验设置面板和对应单测。
- 扩展 NodeProbe integration test，检查三个固定动作及任意 action 拒绝。
- 普通 Android Release 不启用 NodeBridge；Android 本地产品 RuntimePort 行为未改变。仅显式设置 `aggregateIsolatedIntegration=true` 时为隔离测试打开 legacy native packaging，供 `libnode_cli.so` 在 app-private native library 目录作为固定 Node launcher 执行。此 Gradle 属性同时为 app 增加 `.integration` 后缀；它是构建级属性，设置时也会影响该隔离配置下构建的 Release 变体。普通产品构建不设置该属性。

## 验证结果

- `nice -n 19 flutter test --no-pub test/android_node_probe_client_test.dart test/android_node_runtime_lab_panel_test.dart --reporter expanded`：6/6 通过。
- `flutter analyze --no-pub`：无问题。
- Debug arm64 APK 构建成功；命令：`ORG_GRADLE_PROJECT_a3Probe=true nice -n 19 flutter build apk --debug --no-pub --target-platform android-arm64 --dart-define=A4_LOCAL_NODE_LAB=true`。
- Debug APK SHA-256：`bf13185f41fffc51a056544d42663be82586dbca63d4087c936298af852230d9`，大小 197,222,041 bytes。APK v2 Debug 签名验证通过，`zipalign -c -P 16 4` 通过；四个 NodeBridge arm64 ELF 的所有 `PT_LOAD` 均为 `p_align=0x4000`。
- Debug APK 静态检查包含 NodeBridge DSO、probe assets、JNI service 和 Debug 面板；普通 arm64 Release APK 构建成功，SHA-256 `18190e806348d0cbd5d569ddf4376f530f178af5f63b75ea026704658fdfc936`，大小 27,847,624 bytes，未包含 NodeBridge DSO、probe assets、service 或实验面板标记。该回归构建未设置隔离属性；Release 按项目配置保持未签名，正式签名门槛仍开放。
- workspace 根 `pubspec.lock` SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；没有 `app/pubspec.lock`。
- **4 KB 真机 Flutter→NodeProbe 集成：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`，使用 `.integration` applicationId 隔离包，普通 `io.github.guog962464.aggregate` 仍保留安装，测试结束后 `.integration` 已清理且前台回到 HONOR Launcher。定向命令 `ORG_GRADLE_PROJECT_a3Probe=true ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter test --no-pub --reporter expanded integration_test/android_node_probe_test.dart --plain-name 'Flutter can run only the fixed local Node npm and CLI checks' --dart-define=A3_PROBE_ENABLED=true --dart-define=A4_LOCAL_NODE_LAB=true -d AEMN022427001360`：1/1 通过。结果断言 Node `v24.22.1`、npm `12.2.2`、JSON5 CLI `2.2.3`，且任意 action 被拒绝；没有联网、npm install 或配对调用。最终隔离 APK SHA-256 `f5c2f89d7b2e62995c86e8df541cec2a0e3e221187427541fd5403d21cfa585b`，manifest `extractNativeLibs=true`。

## 可复现性与未覆盖项

隔离 worktree 的构建输入不完整：NodeBridge 的 `.gitignore` 本地 DSO、`vendor/include/node` 和 A4 npm/JSON5 包资产未跟踪，本轮从主 checkout 复制到隔离树后构建。关键输入为 Node 24.22.1 `libnode.so` SHA-256 `fd0212ffe75fe0e4843642644deffc2658174a5a2bf3803fecab4e8fafec651b`、NDK r28.2 `libc++_shared.so` SHA-256 `ab4e6c71b96b851de45a8a9bd86369e7dbc2130a44b3b4520564be94847910f2`，以及 `libnode_cli.so` SHA-256 `9ff877f4e718b07a5d4e8253a8a657fcce82827b6e777379c4fc2e88bef85413`。因此这不是干净 checkout/hermetic 构建，也没有升级到 Node 26.14.0 candidate。
真机第一次运行 npm action 暴露两个隔离构建前置条件：普通 APK manifest 的 `extractNativeLibs=false`，NodeProbe 的 native 预检因 `libnode_cli.so` 无法作为 `nativeLibraryDir` 可执行文件而失败；随后只在显式设置 `aggregateIsolatedIntegration=true` 时增加 `useLegacyPackaging=true`；该属性会影响该隔离配置下构建的所有变体，普通产品构建不设置该属性。第二次执行通过 native 预检后发现 `.gitignore` 的 `a4-npm-manifest.json` 缺失；将主 checkout 中既有的 npm CLI、generated、JSON5 与 fixture assets 复制到隔离 worktree 后才通过。复制的 manifest/fixture SHA-256 分别为 `abdd52eb2d997d4f7f3f364a53dadc702fad8f1011a9d863994b38d736f871df`（npm）、`03b2a6d28633372991f94aeb0a4f0fbd16c54304fe3e3618232fe3df24f23e9a`（JSON5）、`0d219bd565ad021ca12b7cb34e18c8b565dfe16946edbe8b27f59b94c1b0759f`（install fixture）。这些本地忽略输入没有纳入 Git；干净 checkout 仍需按既有准备流程生成/获取它们。

这只是原始 Android 本地 npm/CLI 产品目标的局部 Debug 桥接原型。是否据此调整产品范围或接受 Mac Host 远程执行仍待用户确认；本阶段不能代表本地 npm/CLI 目标完成。

本阶段通过 ADB 安装并运行了 `.integration` 隔离测试包；测试结束后包已卸载，未安装或替换普通 Aggregate 包，前台已回到 Launcher。未访问 macOS Keychain、Host 或 LAN，也未调用 Android 配对/身份接口；未使用模拟器。尚未验证 npm install/升级/回滚、任意 CLI、TTY/stdio、长期服务生命周期、其他 ABI、原生 addon、产品 Release 集成、正式签名、许可证/NOTICE/SBOM 闭包或 16 KB 真机运行。A3.6 与 A4 发布验收保持开放；本报告只记录 Debug 原型和 4 KB 定向桥接样本的边界。
