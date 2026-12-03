# A4 Flutter Android Debug NodeProbe 桥接阶段记录（2026-12-04）

## 目标与边界

本文先记录 2026-12-04 Debug NodeProbe 桥接初版：固定 Node/npm/CLI 版本检查和 APK 内置离线 npm 样例安装，用于证明 Flutter UI → MethodChannel → Android Messenger/JNI probe 的编译与打包路径可用。后续受控用户包/JavaScript bin 扩展见本文末尾，不替代初版阶段的历史记录。本文全部内容仍是实验原型，不代表产品功能完成，也不改变 Android 本地 Node/npm/任意 CLI 尚未纳入普通产品 RuntimePort 的事实。

初版实验面板仅在 Android Debug 且显式传入 `--dart-define=A4_LOCAL_NODE_LAB=true` 时进入设置页。初版 Dart API 只接受 `nodeVersion`、`npmVersion`、`json5CliVersion`、`npmInstallFixture` 四个动作；原生端再把动作映射到固定入口和固定参数，不接受用户 package spec 或 CLI 参数。新增 `a4-node-version` 入口的结果 JSON 只包含 `process.version`；为遵守现有探针协议，它仍写入 app-private 结果文件和事件日志。初版 npm 安装动作仅安装 APK 内置的一个固定 fixture tarball，并以 `--offline` 和精确 `file:` 生命周期授权运行该 fixture。该桥接不提供终端、TTY、stdio MCP 或任意 shell。

## 改动

- Android MethodChannel 增加固定 allowlist action，并在每次请求开始与终止时清理可选参数；新增动作只运行 APK 内置离线 npm fixture。
- NodeProbeService 增加 Node 版本入口和能力描述。
- 新增窄类型 Dart client、Debug-only 实验设置面板和对应单测。
- 扩展 NodeProbe integration test，检查四个固定动作、固定 fixture lifecycle 结果及任意 action 拒绝。
- 普通 Android Release 不启用 NodeBridge；Android 本地产品 RuntimePort 行为未改变。仅显式设置 `aggregateIsolatedIntegration=true` 时为隔离测试打开 legacy native packaging，供 `libnode_cli.so` 在 app-private native library 目录作为固定 Node launcher 执行。此 Gradle 属性同时为 app 增加 `.integration` 后缀；它是构建级属性，设置时也会影响该隔离配置下构建的 Release 变体。普通产品构建不设置该属性。

## 验证结果

- `nice -n 19 flutter test --no-pub test/android_node_probe_client_test.dart test/android_node_runtime_lab_panel_test.dart --reporter expanded`：6/6 通过。
- `flutter analyze --no-pub`：无问题。
- Debug arm64 APK 构建成功；命令：`ORG_GRADLE_PROJECT_a3Probe=true nice -n 19 flutter build apk --debug --no-pub --target-platform android-arm64 --dart-define=A4_LOCAL_NODE_LAB=true`。
- Debug APK SHA-256：`bf13185f41fffc51a056544d42663be82586dbca63d4087c936298af852230d9`，大小 197,222,041 bytes。APK v2 Debug 签名验证通过，`zipalign -c -P 16 4` 通过；四个 NodeBridge arm64 ELF 的所有 `PT_LOAD` 均为 `p_align=0x4000`。
- Debug APK 静态检查包含 NodeBridge DSO、probe assets、JNI service 和 Debug 面板；普通 arm64 Release APK 构建成功，SHA-256 `18190e806348d0cbd5d569ddf4376f530f178af5f63b75ea026704658fdfc936`，大小 27,847,624 bytes，未包含 NodeBridge DSO、probe assets、service 或实验面板标记。该回归构建未设置隔离属性；Release 按项目配置保持未签名，正式签名门槛仍开放。
- workspace 根 `pubspec.lock` SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；没有 `app/pubspec.lock`。
- **4 KB 真机 Flutter→NodeProbe 集成：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`，使用 `.integration` applicationId 隔离包，普通 `io.github.guog962464.aggregate` 仍保留安装，测试结束后 `.integration` 已清理且前台回到 HONOR Launcher。定向命令 `ORG_GRADLE_PROJECT_a3Probe=true ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter test --no-pub --reporter expanded integration_test/android_node_probe_test.dart --plain-name 'Flutter can run only the fixed local Node npm and CLI checks' --dart-define=A3_PROBE_ENABLED=true --dart-define=A4_LOCAL_NODE_LAB=true -d AEMN022427001360`：1/1 通过。结果断言 Node `v24.22.1`、npm `12.2.2`、JSON5 CLI `2.2.3`，且任意 action 被拒绝；没有联网、npm install 或配对调用。最终隔离 APK SHA-256 `f5c2f89d7b2e62995c86e8df541cec2a0e3e221187427541fd5403d21cfa585b`，manifest `extractNativeLibs=true`。

### 2026-12-04 固定离线 npm 样例安装补验

- Flutter 面板增加第四个固定动作 `npmInstallFixture`。NodeProbe 仅把它映射为 `a4-npm` 的 `script-allowed-offline`：npm 对 APK 内复制到 app-private 的 `a4-npm-install-script.tgz` 执行 `install --global --prefix … --offline --allow-scripts=file:<fixture> --foreground-scripts <fixture>`。fixture 包名/版本固定为 `aggregate-a4-install-script-fixture@1.0.0`；安装脚本只调用 `node --version`，核对与 `process.version` 一致后写 marker。没有用户输入的 package spec、命令或脚本入口。
- `nice -n 19 flutter test --no-pub --reporter expanded test/android_node_probe_client_test.dart test/android_node_runtime_lab_panel_test.dart`：6/6 通过；`flutter analyze --no-pub`：无问题。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 的定向 integration test：1/1 通过，Node `v24.22.1`、npm `12.2.2`、JSON5 CLI `2.2.3`、离线 fixture npm exit 0、marker `installed=true`、child Node 版本与主运行时一致、child status 0 / signal null；任意 action 仍被拒绝。
- 本轮最终 `.integration` Debug APK SHA-256 `0dc8feae454cd74d8e3365c2534c1078c8d7462bb725372c8c1fb5b4c01f2c1c`，大小 123,163,221 bytes；v2 Debug 签名通过，`extractNativeLibs=true`，`zipalign -c -P 16 4` 通过，APK 内 11 个 arm64 DSO 的每个 `PT_LOAD` 均满足 `p_align >= 0x4000` 且 offset/vaddr 模 16 KB 一致。npm fixture tar SHA-256 `0d219bd565ad021ca12b7cb34e18c8b565dfe16946edbe8b27f59b94c1b0759f`；其 tracked `package.json`/`install.js` SHA-256 分别为 `a7eba54f82a25830c766d032c5da60b417747d5a18a678606e40eb22dddaab7f` / `c4a7dcfbb263eba5cc19cbd7e1320af1bb0d12f0ab8aa1983b8ca6cf4899e137`。
- 不设置 `aggregateIsolatedIntegration` 或 `a3Probe`，另行重建普通 arm64 Release APK：SHA-256 `d094614f599d28da197c4b45a8b715a1f5bbd77101d7ecd4b2932d32314cade2`，大小 27,847,624 bytes。静态检查确认没有 NodeProbe DSO 或 `assets/a4-*`，7 个 arm64 DSO 的 `PT_LOAD` 静态对齐和 `zipalign -P 16` 通过；manifest `extractNativeLibs=false`。`apksigner verify` 报缺少 `META-INF/MANIFEST.MF`，证实该 Release APK 未签名，正式签名门槛仍开放。
- integration 用例在同一次 1/1 测试中连续触发两次 fixture 安装；第二次在重置 fixture app-private prefix 后再次得到 exit 0 与新 marker，降低旧结果残留造成假阳性的风险。测试结束后，`io.github.guog962464.aggregate.integration` 已从设备移除，Launcher 在前台，未观察到 Aggregate/Node 进程。该轮没有向普通 Aggregate 包执行安装/卸载命令；厂商 `pm list packages` 对其他用户返回 `SecurityException`，因此不对普通包当前安装状态作新断言。没有操作 Host、配对或 Keychain。
- 构建使用从主 checkout 复制来的 `.gitignore` 本地 DSO、Node headers、npm/JSON5 包资产；安装 fixture 源文件是仓库已跟踪输入，但生成的 tarball 和 Node/npm 资产仍被忽略。`prepare_a4.sh` / `prepare_a4_npm.sh` 可用于准备对应测试资产；本轮没有从干净 checkout 重跑准备流程，故不是 hermetic build。该样例仅是 Debug NodeProbe 的离线安装子项，不代表任意 npm 包、任意生命周期脚本、普通产品 RuntimePort、其他 ABI、正式签名、许可/NOTICE 闭包或 16 KB 真机通过。

## 可复现性与未覆盖项

隔离 worktree 的构建输入不完整：NodeBridge 的 `.gitignore` 本地 DSO、`vendor/include/node` 和 A4 npm/JSON5 包资产未跟踪，本轮从主 checkout 复制到隔离树后构建。关键输入为 Node 24.22.1 `libnode.so` SHA-256 `fd0212ffe75fe0e4843642644deffc2658174a5a2bf3803fecab4e8fafec651b`、NDK r28.2 `libc++_shared.so` SHA-256 `ab4e6c71b96b851de45a8a9bd86369e7dbc2130a44b3b4520564be94847910f2`，以及 `libnode_cli.so` SHA-256 `9ff877f4e718b07a5d4e8253a8a657fcce82827b6e777379c4fc2e88bef85413`。因此这不是干净 checkout/hermetic 构建，也没有升级到 Node 26.14.0 candidate。
真机第一次运行 npm action 暴露两个隔离构建前置条件：普通 APK manifest 的 `extractNativeLibs=false`，NodeProbe 的 native 预检因 `libnode_cli.so` 无法作为 `nativeLibraryDir` 可执行文件而失败；随后只在显式设置 `aggregateIsolatedIntegration=true` 时增加 `useLegacyPackaging=true`；该属性会影响该隔离配置下构建的所有变体，普通产品构建不设置该属性。第二次执行通过 native 预检后发现 `.gitignore` 的 `a4-npm-manifest.json` 缺失；将主 checkout 中既有的 npm CLI、generated、JSON5 与 fixture assets 复制到隔离 worktree 后才通过。复制的 manifest/fixture SHA-256 分别为 `abdd52eb2d997d4f7f3f364a53dadc702fad8f1011a9d863994b38d736f871df`（npm）、`03b2a6d28633372991f94aeb0a4f0fbd16c54304fe3e3618232fe3df24f23e9a`（JSON5）、`0d219bd565ad021ca12b7cb34e18c8b565dfe16946edbe8b27f59b94c1b0759f`（install fixture）。这些本地忽略输入没有纳入 Git；干净 checkout 仍需按既有准备流程生成/获取它们。

这只是原始 Android 本地 npm/CLI 目标的局部 Debug 实验。产品边界继续遵守已接受的 [ADR 0003](decisions/0003-android-local-execution.md)：正式 Android App 不提供用户安装 npm 包或运行任意 CLI；CLI/TUI/stdio MCP 由配对 Mac Host 执行。本实验不调整该决定，也不代表本地 npm/CLI 产品目标完成。

本阶段通过 ADB 安装并运行了 `.integration` 隔离测试包；测试结束后包已卸载，未安装或替换普通 Aggregate 包，前台已回到 Launcher。未访问 macOS Keychain、Host 或 LAN，也未调用 Android 配对/身份接口；未使用模拟器。尚未验证 npm install/升级/回滚、任意 CLI、TTY/stdio、长期服务生命周期、其他 ABI、原生 addon、产品 Release 集成、正式签名、许可证/NOTICE/SBOM 闭包或 16 KB 真机运行。A3.6 与 A4 发布验收保持开放；本报告只记录 Debug 原型和 4 KB 定向桥接样本的边界。

## 2026-12-04 clean checkout 准备与 4 KB 复验

- 在新的集成 worktree `/private/tmp/aggregate-a4-node-debug-integrated` 中从无 ignored Node/npm/JSON5 资产的状态开始准备。`ANDROID_NDK_HOME=/Users/guo/Library/Android/sdk/ndk/28.2.13676358 ./android/nodeprobe/prepare.sh` 校验 pinned Node 24.22.1-0 archive 与 LICENSE、NDK r28.2 NOTICE，并生成三 ABI 的 Node/libc++/CLI launcher 及头文件；随后 `prepare_a4.sh` 和 `prepare_a4_npm.sh` 获取并校验固定 JSON5 2.2.3、npm 12.2.2 与 esbuild 0.25.12，生成实验资产。准备依赖本机 NDK/工具链和网络/缓存，不是完全 hermetic 的构建证明。
- 首次干净运行发现 `prepare_a4.sh` 在目标目录还不存在时先 `cd "$target/.."`，导致准备失败；修为直接定位 assets 根并 `mkdir -p`。NodeProbe integration 测试的固定能力断言也补上已有的第四动作 `npmInstallFixture`。fixture 打包去掉 gzip 时间戳并规范化目录/文件 mtime；两次本地准备都得到 SHA-256 `054e8f3418dc170cb83c68a1c6dc4ec849f23d5984463354f0368ba28d26ed18`。这证明同一工具环境下重复输出一致，不承诺跨 tar 实现/主机的字节可复现。
- 初次 integration 测试在 action 执行前因能力列表断言失败；Flutter 默认 teardown 随后尝试卸载未加隔离后缀的 `io.github.guog962464.aggregate`，并返回 `DELETE_FAILED_INTERNAL_ERROR`。后续运行统一带 `--no-uninstall`，只对 `.integration` 包做显式安装/清理，避免测试框架触碰普通包。最终命令：`ORG_GRADLE_PROJECT_a3Probe=true ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true nice -n 19 flutter test --no-pub --reporter expanded --no-uninstall integration_test/android_node_probe_test.dart --plain-name 'Flutter can run only the fixed local Node npm and CLI checks' --dart-define=A3_PROBE_ENABLED=true --dart-define=A4_LOCAL_NODE_LAB=true -d AEMN022427001360`；LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`，1/1 通过，覆盖固定 Node/npm/JSON5 版本、两次离线本地 fixture lifecycle 安装与未知 action 拒绝。没有做普通包操作、网络包安装或 Host 配对。
- 在同一 clean worktree 运行 `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` 成功，workspace 根锁 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。随后复跑 `nice -n 19 flutter test --no-pub --reporter expanded test/android_node_probe_client_test.dart test/android_node_runtime_lab_panel_test.dart`：6/6 通过；限定 integration/widget 文件的 `flutter analyze --no-pub` 无问题；两个准备脚本 `bash -n` 与 `git diff --check` 通过。
- 当前保留的 `.integration` Debug APK 为 SHA-256 `23cde5b5faff0dd77a291eecd328481d0231d4122291dc8f4c67f35658305fdc`、126,904,354 bytes、applicationId `io.github.guog962464.aggregate.integration`；v2 Debug 签名验证与 `zipalign -c -P 16 4` 通过，包含 11 个 arm64 DSO。此 APK 的静态 ELF 对齐不是 16 KB 系统运行验收。生成的 NDK 根 `NOTICE` 随 prepare 脚本按 NDK 内容哈希校验并被打包；该文件与其他下载/生成 runtime assets 一样不纳入源码提交。
- 本次 clean-preparation 结果更新并取代本报告此前“未从干净 checkout 准备资产”的阶段性限制；仍未证明跨环境 hermeticity 或上游完整 provenance。实验包已卸载、Launcher 已恢复；普通产品 Release/RuntimePort 未更改。正式签名、完整许可/NOTICE/SBOM、Node 26 候选集成及 16 KB 真机验收保持开放；原始本地 npm/CLI 产品目标没有因此完成。

## 2026-12-04 Debug 指定 npm 包与 JavaScript bin 原型扩展

- 在隔离分支 `codex/a4-local-npm-cli-20261204` 扩展 Debug 实验面板。仍须 Android Debug 构建并显式设置 `A4_LOCAL_NODE_LAB=true`；NodeBridge 仍只通过 `a3Probe` 构建开关进入 Debug APK，没有接入普通产品 RuntimePort。
- 安装输入只接受 `name@精确版本` 或 `@scope/name@精确版本`，npm 配置固定为 `https://registry.npmjs.org/`，并使用随探针打包的 npm `12.2.2`。安装参数包含 `--ignore-scripts`、`--save-exact`、`--package-lock=true`、`--no-audit` 与 `--no-fund`；不接受 tag、URL、git spec、自定义 registry 或任意安装参数。固定 registry 只约束 npm 的 registry 配置，不检查包元数据声明的传递依赖来源；依赖仍可能指向 Git 或 URL，因此实验只应安装已审核、可信的包。安装仍需要网络，本轮没有执行真实 registry 下载。
- npm 写入 app-private `files/a4-user-packages/.staging`。返回成功后再核对安装清单中的名称和版本，筛选包内 `.js`/`.cjs`/`.mjs` bin，并拒绝越出包目录的符号链接目标及大于 8 MiB 的入口。成功时先把 stage 目录 rename 到 `versions/`，再用同一目录中的 `active.json.next` rename 替换 `active.json`；npm 失败清理 stage 并保留旧活动指针。旧版本不会自动回收；没有 fsync、断电或强杀耐久性保证。
- CLI 只允许运行当前活动包已登记的 bin；参数以字符串数组传递、不经过 shell，数量上限 32，单参数长度上限 2048，总长度上限 8192，并拒绝 NUL。stdout/stderr 合计最多返回 16 KiB。单次参数请求放在 app cache，Node 读入后立即 unlink；结果元数据不回显参数。CLI 若调用 `process.exit()`，探针先落结果，再终止独立 `:node` Android 服务进程；Flutter 侧以 action、request ID、generation 匹配该次结果后恢复返回值。未匹配的 Binder 断开仍作为结果未知处理。
- `:node` 是同一 Android App UID 下的独立进程，不是隔离 UID 或 JS 安全沙箱。包安装忽略生命周期脚本，但被选中的 CLI 是实际执行的 JS 代码；它仍能访问该 App UID 的私有数据和应用权限。该功能只用于内部 Debug 实验，只应运行已审核、可信的包；它不是可分发的产品能力。
- 验证：`node --test app/android/nodebridge/test/a4-user-package-probe.test.js` 1/1；Node asset 与测试 `node --check` 通过；Flutter NodeProbe client/panel 定向测试 9/9；五个 Dart 文件 `flutter analyze --no-pub` 无问题；Android `:app:compileDebugKotlin` 与 `:nodebridge:compileDebugJavaWithJavac` 成功。fixture 模拟 npm CLI，验证安全参数、成功晋升、失败保留旧指针、JS bin 参数/输出/退出码和 `process.exit()` 后代码不运行；不是实际 npm 下载测试。
- arm64 Debug APK 构建 SHA-256 `def533278b4f23bf41d3dfe0422f012c2ef1885f781079342f014e20a8b97658`，大小 `201169066` bytes；v2 Debug 签名验证、`zipalign -c -P 16 4` 通过。APK 含 NodeProbe/JNI、npm `12.2.2` CLI 与用户包 probe。11 个 arm64 `.so` 的全部 `PT_LOAD` 均满足 `p_align >= 0x4000` 且 offset/vaddr 16 KB 同余；`libflutter.so` 和 `libVkLayer_khronos_validation.so` 使用 `0x10000`（64 KB）对齐，亦满足该静态条件。另一个不设置 probe 开关的普通 Release APK SHA-256 `8a56a98e5fc8ae79e3a006c3cff3252366a3862cdc58d27e4d2f5cf8309df765`，大小 `27847624` bytes；静态检查确认不含 NodeProbe DSO、assets 或 `:node` Service。该 Release 未签名。
- 本轮没有安装/启动设备、模拟器或 Host，没有访问 Keychain，也没有执行真实 npm registry 安装。APK 签名与静态 ELF/APK 对齐结果不代表 4 KB 或 16 KB 系统运行验收。Node 24.22.1-0 与 NDK r28.2 的发布来源/许可证闭包、正式签名、真实 npm 安装/升级/回滚/超时清理、Android 设备上的 `process.exit()` Binder 恢复、原生 addon、其他 ABI、TTY/stdio、16 KB 真机仍开放；A4 与 A3.6 发布门槛不关闭。
