# A4 Flutter Android Debug NodeProbe 桥接阶段记录（2026-12-04）

## 目标与边界

本文先记录 2026-12-04 Debug NodeProbe 桥接初版：固定 Node/npm/CLI 版本检查和 APK 内置离线 npm 样例安装，用于证明 Flutter UI → MethodChannel → Android Messenger/JNI probe 的编译与打包路径可用。后续受控用户包/JavaScript bin 扩展见本文末尾，不替代初版阶段的历史记录。本文全部内容仍是实验原型，不代表产品功能完成。Android 本地 npm/CLI 已由 ADR 0004 确认为产品目标；本文件早期各节形成时尚未接入 RuntimePort，当前有限 Debug adapter 接线见末尾补记。普通 Release 仍不包含 NodeBridge。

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

这只是 Android 本地 npm/CLI 目标的局部 Debug 实验。此前 [ADR 0003](decisions/0003-android-local-execution.md) 对具体 Node/TTY/平台依赖失败的记录仍有效，但其“Mac Host 可替代 Android 本机执行”的产品范围已由已接受的 [ADR 0004](decisions/0004-android-local-npm-cli-target.md) 取代。Mac Host 能力可独立保留，不能作为本地 npm/CLI 目标的完成证据；本实验也不代表产品目标完成。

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
- 为保护真实安装测试，NodeProbe capability 会回读当前 applicationId；集成用例里的 Dart applicationId 断言只在 APK 已安装并启动、测试体开始后执行，是补充检查，不是安装前保护。固定包 `semver@7.8.6` 用例运行有效版本检查，再以无效版本触发 bin 内 `process.exit(1)`，并检查 MethodChannel 的 `processExitRecovered=true`。经下述 host-side wrapper 运行后，这些 Dart 断言通过；但同一运行期间 Node `:node` 进程发生 native SIGABRT，故不能把它记为无崩溃的运行时通过。
- 运行用例前，从 [npm 官方 registry 元数据](https://registry.npmjs.org/semver/7.8.6)读取 `semver@7.8.6` 并下载 tarball；33,566-byte tarball 的 SHA-512 integrity 与 registry 值 `sha512-9lpSSU4Mly3mrtruwLs1eLK6+gzbzqeBFwRNjIjE+9LuDpWdYctrQlQ3ej1Ilgi7gknpsTRnPoLP8DpCHqHIJw==` 相符。元数据声明 bin 为 `bin/semver.js`、Node 要求 `>=10`，无运行时依赖，也无 install 生命周期脚本。将包解至临时目录的正确 package-relative 路径后，用主机 Node `v24.14.1` 验证 `semver 7.8.6` 输出并以 0 退出、无效版本以 1 退出。此为 tarball/主机 CLI 预检；不证明 Android npm registry 安装、NodeProbe 进程退出恢复或设备行为。
- 为该 opt-in 集成用例预构建 arm64 `.integration` Debug APK（`a3Probe=true`、`aggregateIsolatedIntegration=true`，并启用三个 dart-define）：SHA-256 `2bbfdc1497ed5236c112e88a2c657309277d3ed9fb458cfdb2ee352d7d24a1d2`，大小约 100 MB，applicationId `io.github.guog962464.aggregate.integration`。v2 Debug 签名验证与 Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；manifest 为 `extractNativeLibs=true`。APK 含 11 个 arm64 DSO，35 个 `PT_LOAD` 均满足 `p_align >= 0x4000` 和 16 KB offset/vaddr 同余，Flutter/Vulkan validation DSO 为 64 KB 对齐。此仅是静态预构建；没有安装或运行该包，静态结果不替代 4 KB/16 KB 系统运行验收。
- 在 `60669d9` 后、加入显式恢复标记前，曾重建 arm64 Debug APK：SHA-256 `7bf15752a841f3cd3f49fc469668a3974ce17d9021b67965f987d60e8dde42aa`，大小 `201185748` bytes；v2 Debug 签名、Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。11 个 arm64 DSO、35 个 `PT_LOAD` 满足 `p_align >= 0x4000` 与 16 KB offset/vaddr 同余，其中 Flutter 与 Vulkan validation DSO 使用 64 KB 对齐。此为中间源码版本，仅作历史记录。
- 在 `3aa90d0` 对应源码状态重建当前 arm64 Debug APK：SHA-256 `c397de90a1d882cc0be7f47effc6f4417fa45b9adab4f374904058848a784f7f`，大小 `201211522` bytes；v2 Debug 签名、`zipalign -c -P 16 4` 通过。11 个 arm64 DSO、35 个 `PT_LOAD` 均满足静态 16 KB 对齐/同余条件，含 64 KB 对齐段。另重建普通 arm64 Release APK：SHA-256 `dbe95e76b7e10b3c36e758b01af16daf15d7113e553f4748b3712ef8997fac77`，大小 `27847624` bytes；306 个 ZIP 条目中无 NodeBridge/NodeProbe DSO、`assets/a4-*` 或 NodeProbeService。7 个 arm64 DSO、20 个 `PT_LOAD` 静态满足 16 KB 对齐/同余，且 `zipalign -c -P 16 4` 通过。该 Release 未签名（`apksigner` 缺少 `META-INF/MANIFEST.MF`），签名和 16 KB 真机运行仍未验收。
- 本次只通过下述 host-side wrapper 执行 `.integration` 用例；三个 dart-define 仅启用测试，Dart applicationId 断言发生在安装和启动之后，不保护普通包。APK 签名与静态 ELF/APK 对齐检查不代表系统运行兼容。4 KB 设备上 npm install/CLI 的 Dart 断言通过，但 Node `:node` 进程出现下述 SIGABRT，因此 Binder 结果恢复仍未验收。Node 24.22.1-0 与 NDK r28.2 的发布来源/许可证闭包、正式签名、安装/升级/回滚/超时清理、原生 addon、其他 ABI、TTY/stdio、16 KB 真机仍开放；A4 与 A3.6 发布门槛不关闭。

### 2026-12-04 用户包/bin 集成测试安装前保护

- 新增 `app/tool/run_android_a4_user_package_test.py` 作为唯一受保护、受支持的真机运行入口。直接调用 `flutter test` 加相同 defines 会绕过宿主预检；Dart applicationId 断言在安装后执行，不能保护普通包，因此不应直接运行。wrapper 构建后同时检查 Gradle `output-metadata.json` 与 APK 的 aapt manifest/badging，要求包名、variant、启动 Activity 精确匹配 `.integration`，并拒绝 instrumentation APK。
- wrapper 使用 `flutter drive --use-application-binary=<已校验 APK>` 配合 `test_driver/integration_test.dart`。本机 Flutter SDK 3.47.8 的 drive 将指定路径作为预构建应用传给 Android `startApp`，本机已成功构建的 compileSdk 36 配置满足预构建分支，不会在安装前另建 APK；这避免先检查一份 APK、再由 `flutter test` 重建另一份后安装。`A4_LIVE_NPM_TEST=true` 会跳过同一集成文件里的其它 A3/探针用例，只运行固定 semver 用例。该 runner 保证的是经 wrapper 的受支持路径，不阻止开发者自行调用 Flutter 命令绕过它。
- 真机模式还要求显式 `ALLOW_DEVICE_TEST=1`、唯一指定的 LGE AN10 ADB serial、`PAGE_SIZE=4096`、HONOR Launcher 前台，并通过逐个 Android package-manager user 查询确认 `.integration`/`.integration.test` 均未安装。测试结束后只 force-stop/uninstall 隔离包，跨用户回读确认隔离包已移除，并核对普通 Aggregate 的 package path/version/install timestamps 未变且 Launcher 恢复。设备前置状态不符时不执行测试。
- 本轮离线运行 `python3 tool/run_android_a4_user_package_test.py` 成功构建并校验 APK：applicationId `io.github.guog962464.aggregate.integration`，SHA-256 `6dc6bd391a02fd85516b1a012e63facc89cb42df42a98a8d032d3c0591302ab1`；APK v2 Debug 签名与 `zipalign -c -P 16 4` 通过，11 个 arm64 DSO 的 35 个 `PT_LOAD` 均满足 `p_align >= 0x4000` 和 16 KB offset/vaddr 同余。未运行 ADB 命令或安装 APK。Runner 单元测试 11/11 通过，覆盖精确包名接受、普通包名拒绝、元数据不符拒绝、unexpected instrumentation 拒绝、构建与 drive 共用 Dart defines、复用已校验 APK/固定 driver 与 target、隔离包卸载后的读回核验、前台行解析及跨 Android user 的包身份预检。
- 这一 host-side gate 保护 Flutter 测试开始安装前的目标身份，但它不是 Android 平台签名、任意 instrumentation 配置或运行时无崩溃的证明。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，通过 wrapper 对 APK `6dc6bd391a02fd85516b1a012e63facc89cb42df42a98a8d032d3c0591302ab1`（`io.github.guog962464.aggregate.integration`）运行一次；Flutter 报告 `All tests passed`，有效 `semver` 输出、无效输入退出码 1 和 `processExitRecovered=true` 断言通过。运行期间 logcat 同时记录 Node `:node` 子进程中的 `pthread_mutex_lock called on a destroyed mutex`、`SIGABRT`（线程 `a3-event-reader`），随后 ActivityManager 安排重启 `NodeProbeService`。现有日志不能把崩溃精确归因到某一条测试断言或 npm/bin 动作，需 NodeProbe runtime 修复后再验证。
- wrapper 的最终清理和读回通过：`.integration` 与 `.integration.test` 在设备所有用户下均不存在，Launcher 恢复前台，`PAGE_SIZE=4096`；普通 `io.github.guog962464.aggregate` 在运行前后均不存在，设备包快照未改变。未操作 Mac Host、LAN、macOS Keychain、模拟器或设备设置。此结果是“功能断言通过、原生进程崩溃未解决”，不计为无条件真机验收通过。

### 2026-12-04 Node `process.exit()` 与事件读取线程隔离复验

- 对照前一轮 crash buffer，最新 `a3-event-reader` SIGABRT 发生于 10:16:29；在 `NodeProbeService` 中，用户包 npm/CLI action 现在不启动并行 Java event-reader。该 action 的 `STARTED` Messenger 消息仍在 native Node 启动前发送，用于绑定 generation；request-specific 结果文件仍由 Binder-death recovery 读取。普通 NodeProbe 入口继续使用事件线程。此改动避免把 event-reader 与可能直接终止隔离 `:node` 进程的 `process.exit()` 生命周期并发运行；不提供该用户包 action 的实时事件流。
- 验证：`node --check` 与 Node 测试 2/2 通过；受保护 runner 的 Python 测试 13/13 通过；`-Pa3Probe=true :app:compileDebugKotlin :nodebridge:compileDebugJavaWithJavac` 成功（80 tasks，9 executed）。重新构建的 arm64 `.integration` Debug APK SHA-256 为 `1932a08a467030d8158554b2e5b3e3bf256b67f9932b6a8b4479a24fac3b4fa2`。在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页上，通过 `ALLOW_DEVICE_TEST=1 python3 app/tool/run_android_a4_user_package_test.py --run-device` 执行；runner marker `A4_LIVE_NPM_TEST_STARTED` 已出现，Flutter 输出显示唯一 live semver case 通过（`+1 ~3`，其余 3 个前置 case 被跳过），最终 `+2 ~11: All tests passed`，runner 退出 0。测试覆盖 `semver@7.8.6` registry 安装、有效输出 `7.8.6\n`、无效参数退出码 1 和 `processExitRecovered=true`。
- crash buffer 未清除；按本轮开始 epoch `1796350894`（10:21:34 CST）筛查，最近一条 `a3-event-reader` SIGABRT 仍为前一轮 10:16:29，没有本轮新增 `pthread_mutex_lock`/SIGABRT。此次单次 4 KB 复验支持 event-reader 与进程退出竞争这一原因假设，并显示该隔离修正下没有复现；它不是长期稳定性或其它 Node action 的结论。
- runner 完成清理和读回：`.integration`/`.integration.test` 当前均未安装，普通 Aggregate 包运行前后状态一致且均未安装，Launcher 为前台，`PAGE_SIZE=4096`。未触碰 Host/LAN、macOS Keychain、设备设置或模拟器。A4 Debug 样本的功能与本轮无崩溃观察不构成 Android 产品 RuntimePort 集成；A3.6 许可/来源、Node 26 + NDK r30、正式签名、Play 原生 addon 策略、其它 ABI 与 16 KB 真机门槛继续开放。

### 2026-12-04 AndroidRuntimePort 本地 npm 包管理 adapter

- `AndroidRuntimePort` 现实现可选 `LocalNpmPackagePort`，经 Debug-only `AndroidNodeProbeClient` 提供能力查询、已安装包清单、精确 semver 安装、按 opaque package ID 删除，以及有序 operation events/取消。NodeProbe 包注册从单 active pointer 扩展为 `packages.json`，并迁移旧 `active.json`；CLI 请求必须明确指定 `packageId`，不再默认执行最近安装包。Dart 接口不暴露本机包路径。
- 验证：Node fixture 5/5；Flutter NodeProbe client、Debug panel 与 `AndroidRuntimePort` 定向测试 21/21；shared contracts 9/9；A4 crash-gate runner tests 22/22。Dart analyze 无问题、format 无差异、`git diff --check` 通过；在 `app/android` 以 Gradle 9.3.1 离线编译 `:app:compileDebugKotlin` 与 `:nodebridge:compileDebugJavaWithJavac` 成功。workspace 根锁恢复并保持提交 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- 本轮没有组装 APK 或运行设备。operation ID/历史仅存内存，应用重启后的恢复未实现；普通产品 UI/Release 未接入；`ConnectionSpec.cli`/stdio MCP 的产品连接、长驻会话调用与取消仍未实现。此前 event-reader 隔离后的单次 4 KB semver 样本没有新增 SIGABRT，但更早 native SIGABRT 仍保留，单轮观察不证明长期稳定性。
- 此提交只关闭 AndroidRuntimePort 的 Debug 本地包管理 adapter 接线子项，不关闭 Android 本地 npm/CLI 产品目标或 A4.7。Node 26 + NDK r30/A3.6 来源许可与 NOTICE、生命周期脚本/包信任决策、Play `.node` 分发、普通产品 Release/正式签名、产品包 4 KB 真机与 16 KB 真机运行仍未验收。

### 2026-12-04 Android 连接 UI 到本机 npm bin 的 Debug 接线

- `AndroidRuntimePort.setupForTarget(device)` 仅在 Debug NodeProbe 支持包管理时列出 `npm-cli` adapter。连接设置 UI 支持空包提示、精确 semver 安装、加载并选择已安装包/bin、测试及保存；安装可取消，取消或终态未知由操作事件决定。安装说明明确 lifecycle scripts 被禁用。
- 保存后的连接以 `ConnectionSpec.npmCli` 表示，仅持有 package ID 与 bin，不写 executable/work directory 等绝对路径；AndroidRuntimePort 恢复连接时验证包/bin，并将它暴露为需明确权限确认的一次性 `cliAction`，经 `invoke/watchRun/cancelRun` 执行。
- 两个 Flutter 测试文件共 31/31 通过，四个涉及源码/测试文件 `flutter analyze --no-pub` 无问题。390×844 Widget fake 覆盖空包→精确版本→包/bin 选择→测试→保存以及取消；MethodChannel fake 覆盖持久化、重载、权限门控、argv 与只含包/bin的 spec。根锁 SHA 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- 这是 Debug-only Flutter/MethodChannel fake 测试，不是真实 npm、Node service、APK 或设备验收。NodeBridge 仅在 `-Pa3Probe=true` 的 Debug 构建进入；普通 Release 不具备此适配器。包卸载/引用处理、持久化 operation recovery、stdio MCP、交互式 CLI/TUI、任意 lifecycle scripts 和 native addons 未覆盖。A3.6/Node26+NDK r30 来源与许可/NOTICE、Play 对外部 native addons 的政策判断、正式签名、4 KB 产品包与 16 KB 真机仍是开放门槛。

## 2026-12-08 Node 26 与 RuntimePort 集成用例

- 在基线 `f91f501` 上合入 Node 26 Debug 构建守卫。隔离用例先验证运行时版本和 JNI 头版本一致，再沿用 RuntimePort 的 semver 安装、CLI 调用、引用保护、移除和终态回读。Node 26 用户包探针走内嵌 JS 路径，安装禁用包脚本，跳过独立 `node` 启动器检查。旧版用户包路径和生命周期探针仍要求启动器。
- 从 Node 官方分发目录恢复源码包，SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622` 与固定输入一致。准备脚本重新校验原候选 APK 并提取两份 DSO 和 617 个源码或头文件。输入清单位于 `/private/tmp/aggregate-a4-node26-refresh.eeCjHa/inputs/input-manifest.json`，SHA-256 `c388bb5b9bc1527707d1242ff8938c330efc53fc9fb3823315b2e5880c2e409b`。包内 npm 为既有实验资产 12.2.2。
- 受保护 runner 以离线 Gradle 构建 arm64 `.integration` Debug APK，SHA-256 `38f9297e9573a957bcfd149a15660d034e15e9c836fdb73cd1f098b21a0650ac`。v2 签名、`zipalign -c -P 16 4`、包内 Node/r30 libc++ 哈希和 10 个 DSO 的 29 个 `PT_LOAD` 静态检查均通过。APK 含内嵌 npm 资产，未带独立启动器。A4 Python runner 测试 28/28、集成 Dart 文件静态分析和 `git diff --check` 通过。单独验证 Release 和 Profile 均被 Debug 守卫拒绝。
- 这次仅构建和静态验收。Node 26 下的 semver、引用保护、终态回读和退出恢复仍须执行 4 KB 真机用例。正式发布集成、签名和 16 KB 真机仍开放。

### 2026-12-08 受保护 runner 的包校验与完成判据

- 构建后使用同一套 Android Build Tools 检查签名与 ZIP 16 KB 对齐。对 Node 26 APK 再核对两份候选 DSO 的固定 SHA-256、arm64 ABI、JNI 桥与必需的 npm 资产，并在真机前置检查后核对 APK 哈希。
- runner 以完整 semver 用例结束时的 `A4_LIVE_NPM_TEST_COMPLETED` 为成功条件之一，同时要求 Flutter 正常退出、同一时间窗无目标包崩溃且清理验证通过。只出现旧的开始标记时，即使 Flutter 退出 0 也会失败。
- A4 Python 测试 31/31，集成 Dart 格式与静态分析通过。在 `60f3f14` 基线上重建的 Node 26 隔离 APK SHA-256 为 `04095779515fade5c8296b6c4a2be06787fe0d95dc3662c516b75284e575f860`，通过 runner 新增检查及 10 个 DSO 共 29 个加载段的静态对齐核对。本轮为构建验收，设备上的完成标记及运行仍需验证。

### 2026-12-08 合入操作记录失败修复后的包复核

- 在 Node 26 验收分支合入 `fdcb919`。开始记录写入失败时恢复此前的记录集合，已收到终态但无法持久化时说明重启后可能显示结果未知。Flutter RuntimePort 与连接设置回归 39/39，Python runner 测试 31/31，定向 Flutter 分析和 diff 检查通过。
- 合并后的 Node 26 arm64 `.integration` Debug APK SHA-256 为 `9ad4930677048cc11653d7a388b64d50ac9219797e85826e38628f00173e691d`。通过 runner 的包名、签名、ZIP 对齐、候选库哈希及 npm 资源检查。10 个 arm64 库的 29 个加载段通过静态 16 KB 核对。设备只读前置检查发现 4 KB LGE-AN10 的新闻 App task 47635 仍在前台，未安装 APK。
- 同一源码使用默认选项离线构建普通 arm64 Release APK，包名 `io.github.guog962464.aggregate`，SHA-256 `f82a9ac2211b5873bb11b4e7836db9e00aa679af0e4e54512fd79bcb9ee67b0a`。包内无 Node 探针原生库和 A3/A4 资产。ZIP 16 KB 对齐及 7 个库的 20 个加载段静态检查通过。该产物无正式签名，未安装。两种构建的真机运行和 16 KB 实体设备验收仍开放。
