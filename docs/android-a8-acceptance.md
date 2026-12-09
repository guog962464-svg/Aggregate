# Android A8 发布前检查与文档验收

最新留存普通候选为 `24425ac`。两批同时采用显式严格隔离 Node 构建设置，各自的四分包均为测试签名，并通过身份、签名、1788 项载荷及静态 16 KiB 对齐检查。两批留存普通 APK 的 1788 项载荷中，仅 `libapp.so` 字节不同。

| 基线 | APK / AAB SHA-256 | 4 KiB 实际场景 |
| --- | --- | --- |
| `24425ac` | APK `600dc3ed9ca016a2a57ee9a66fc36423f46cbb2b89483b9a4ad14518e3c6d9f5`、AAB `cdd07152f8bef376ce8fec294619060f585592a47d2a5ff05ab81e8524f1565b` | 两次安装回读，分别验证本机回环 HTTP MCP 调用 401／403 直接恢复指引和标记窗口崩溃审计。另验回环 HTTP 工具明确失败后，同一连接再次调用成功。另验证本机 json5 退出 0／1 和 ENOENT、npm 引用与移除保护，以及指定 npm stdio MCP 的安装、冷启动恢复、Echo 和文本资源读取。[A4 复验](android-a4-progress.md#2026-12-09--24425ac-普通候选本机-npm-mcp-真机复验) · [A7 记录](android-a5-a7-targeted-acceptance-2026-12-03.md#2026-12-09--http-调用结果页直接显示认证与权限指引) |
| `ba6f047` | APK `292e19da264cdfe4b1e4d8e9f23817d20e47682862c8b41abb6981444e726a24`、AAB `bc926aa0bd41d64339c0b74322b515d08a4fd57a7c5dfefca4cbcf415a1a1e12` | 回环 HTTP MCP 工具成功和工具失败，以及本机 npm 包引用保护、json5 成功／失败、stdio MCP 冷启动恢复、Echo 和文本资源读取。[A7 记录](android-a5-a7-targeted-acceptance-2026-12-03.md) · [A4 记录](android-a4-progress.md) |

独立使用 `.integration` 测试包的 A8 冷启动另记。正式签名、16 KiB 真机与完整发行许可仍开放。

> 检查日期：2026-11-26（安全复扫与 WSS 分片边界复验；最近 Release 复验见下文 9b7c310）。Android 与 Mac Host 现共用 WSS 帧前置检查器：每条消息必须是未压缩、未分片、至多 1 MiB 的单数据帧；在交给 Dart `WebSocket` 解码器前检查，避免其分片累积绕过单帧上限。针对 Android 客户端和 Mac Host 服务端均有原始帧回归测试；完整 Dart 分析、定向测试与 Android Debug 构建通过。Android 仍未达到分发验收：缺少正式签名身份、16 KB 页真机及生产 Host/音乐闭环。Android 仍是实验目标，仓库当前产品发布目标为 macOS。

## A8.4 安全、依赖与分发检查

### 检查范围与方法

此前 Codex Security Standard 扫描目标修订为 `a5dde7507e268c7079b1eea63058636bbe4ed665`，覆盖 Android/Flutter Runtime、配对 Mac Host、Node/npm 探针、密钥/日志、构建与分发配置。该工作台扫描 ID `be3aab55-1467-4e8c-b571-0a56f577389d` 最终标记为 failed，不能作为无漏洞结论。本轮工作树差异审查 ID `96cfdbea-0984-4bc6-8ea5-0e45608ad884` 已完成：审阅 92 项源文件 inventory，0 项可报告漏洞；覆盖状态为 partial。原报告保留外部 HTTPS 当前版本复验、MCP 并发/超时取消语义、Host 账本恢复三个后续问题；其中当前 Android HTTP MCP 代码的外部 HTTPS 用例已于 2026-11-20 在真机单独复验，原扫描本身仍不包含该证据。扫描快照之后，本轮增加了 Android 全局 POST 并发上限和协议级请求 deadline/HTTP abort 回归测试，并补充 Host 账本人工恢复流程；这些后续材料不属于原报告覆盖。扫描针对 base `bd8034286ac168c596def1f09ab3960ce01d4e0e` 的冻结工作树快照，不是全仓库审计，也不能替代 16 KB 设备或生产服务验收。没有正式签名的 Android Release，也没有 16 KB 页实体设备。

### 运行时、npm 与许可证

- 主 Android App 的 Release 不包含 NodeBridge；NodeBridge 通过 `debugImplementation` 和探针开关接入 Debug。固定入口、样本包、独立 NodeProbe 与主 App 的任意 npm/CLI 能力要分别看待。
- 本地生成的 Node 探针运行时为 fogtape `nodejs-mobile` fork `24.22.1-0`，Node 版本显示 `v24.22.1`；随包 npm 为 `12.2.2`，SHA-512 integrity 固定。`@music163/ncm-cli` 样本为 `0.1.7`，锁文件 SHA-256 为 `64b01d9e8f90ea92086d4e8950e891a630b85922528b50224d5c2522e2296f7a`。这些是本地忽略的 Debug 实验资产，不是 Android 产品 Release 依赖。
- 官方 Node 24 安全版本 `24.22.3` 于 2026-11-11 发布；探针低两个补丁版本并且是预发布 fork，不能晋升为产品运行时。上游 `nodejs-mobile` 最新 Android core 仍基于 Node 18.20.4；Node 18 已于 2025-03-27 EOL。升级/迁移前需重新验证稳定维护、Android ABI/页对齐、Node/npm 兼容性、许可证和漏洞响应。
- 在固定 `a4-ncm` Debug 样本锁文件上执行 `npm audit --package-lock-only --json`，结果为 8 条 advisory：2 critical、5 high、1 moderate。受影响依赖树含 `@music163/ncm-cli@0.1.7`、`image-size`、`js-yaml`、`timespan`、`uglify-js`、`zod` 等；锁文件有 74 个依赖，其中 11 个缺少 license 元数据。该锁文件属于实验 fixture，不能据此声称主 Android Release 含这些 npm 包；也不能在未完成上游修复、重新审计和许可证核实前把样本推广为发布能力。
- `prepare.sh` 对 Node 归档、Node License 和 NDK LLVM NOTICE 做 SHA-256 校验，并复制 license/notice；npm CLI 元数据标为 `Artistic-2.0`。本机 NDK 提供的 `libc++_shared.so` 没有独立的仓库校验值。发布前仍需输出完整 SBOM/许可证清单，并固定、审计所有实际随包二进制及依赖。

### 动态代码分发

当前产品路线只开放随 App 构建的受控代码；设备端任意 npm 安装、执行用户下载的 npm 包、通用本地 CLI/TUI/stdio MCP 均未承诺。固定 JS/npm 测试仅在独立 Debug 探针中使用。Google Play 的动态代码规则对 Dex/JAR/`.so` 与解释执行代码有不同条款；解释器能力本身并不豁免其他 Play 政策。Android 官方还建议只从可信来源加载动态代码并限制其存储和完整性风险。Android 发布前必须按选择的渠道复核当时规则，不把 Debug 探针用作 Play 发布依据。

- [Google Play Device and Network Abuse policy](https://support.google.com/googleplay/android-developer/answer/18265346)
- [Android Dynamic Code Loading security guidance](https://developer.android.com/privacy-and-security/risks/dynamic-code-loading)
- [Android security best practices](https://developer.android.com/privacy-and-security/security-best-practices)

### APK/AAB 体积、签名与页大小

| 工件 | 大小 | 签名/用途 |
| --- | ---: | --- |
| 主 App Debug APK：`app/build/app/outputs/flutter-apk/app-debug.apk` | 124,368,287 bytes | arm64 本轮构建，`apksigner` 验证通过，使用 Android Debug 证书；仅内部测试 |
| 独立 NodeProbe Debug APK：`app/build/nodeprobe/outputs/apk/debug/nodeprobe-debug.apk` | 290,622,972 bytes | Android Debug 证书；包含实验运行时，不是主 App 产品包 |
| 独立 NodeProbe Debug AAB：`app/build/nodeprobe/outputs/bundle/debug/nodeprobe-debug.aab` | 39,012,187 bytes | Debug 探针 Bundle，不是发布 AAB |
| 主 App Release APK：`app/build/app/outputs/flutter-apk/app-release.apk` | 27,572,424 bytes | Release 构建成功；保持未签名，不能分发 |
| 主 App Release AAB：`app/build/app/outputs/bundle/release/app-release.aab` | 25,305,762 bytes | Bundletool 1.18.3 校验通过；保持未签名，不能上传商店 |

通过 `app/android/app/src/release/java/dev/flutter/plugins/integration_test/IntegrationTestPlugin.java` 为 Flutter 生成注册表中的 dev-only 项提供 Release 专用空实现；测试插件本身仍不进入 Release compile classpath。Release APK/AAB 均成功构建，`GeneratedPluginRegistrant` 注册该空实现，不包含测试通道方法。移除了 Release 使用 Debug 签名的配置；当前 APK/AAB 经 `apksigner`/`jarsigner` 核验为未签名。仓库没有正式发布密钥，因此不生成或宣称签名候选包已通过。[Android app signing](https://developer.android.com/studio/publish/app-signing)

A8.2 普通 arm64 APK 与固定 Node Debug 探针曾通过静态对齐检查。本轮主 App Release APK 和 AAB 各含 7 个 arm64 原生库；NDK 28.2.13676358 `llvm-readobj` 检查全部 `PT_LOAD` 均满足 16 KB 对齐，APK 的 Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过。LGE AN10 实机仍是 4 KB 页，没有 16 KB 页设备，不能声明 16 KB 系统运行通过。正式发行前须在 16 KB 环境做运行验收。[Android 16 KB page-size guidance](https://developer.android.com/guide/practices/page-sizes)

### 仍需处理的安全发现

以下发现来自此前源代码审查。本轮实现并复测对应缓解措施：

| ID | 原严重性 | 本轮处置与剩余边界 |
| --- | --- | --- |
| A8SEC-1 | 中 | **已缓解。** Android Runtime 拒绝所有非回环 `http://` MCP 地址（无论是否带 Token）；Android Network Security Config 全局禁用明文，仅对精确 `localhost` 与 `127.0.0.1` 开放。新建和旧存储配置均经过相同校验；错误配置会备份并拒绝加载。单测与 LGE AN10 实机验证远程 HTTP 拒绝、回环 HTTP 仍可用。 |
| A8SEC-2 | 中 | **攻击放大路径已修复，账本容量仍有限。** 已配对且获 `connectionSetup` 的设备对不存在/过期草稿执行 `setup.discard` 时直接返回幂等成功，不写持久 operation ledger；200 个不同 operation ID 回归测试确认不创建记录。新增临时文件单测将 `maxEntries` 设为 1，验证满额后新的真实 mutation 返回 `operationLedgerFull` 且不改写原账本；重开账本时未完成的旧记录仍变为 `outcomeUnknown`。生产默认仍受全 Host 共享的 10,000 条/4 MiB 硬上限约束。下方定义了人工恢复步骤；操作流程尚未在生产 Host 演练，没有自动压缩或管理员恢复 UI。 |
| A8SEC-3 | 低 | **已缓解并覆盖边界测试。** Android MCP HTTP transport 在 JSON/SSE 解码前限制每个响应 8 MiB、取消超限流并拒绝重定向；跨所有 Android 会话的并发 POST 上限为 16，超额请求在发送前失败。MCP operation/discovery 使用协议级 deadline；超时时触发请求 abort 并关闭该会话，调用仍记录为结果未知，不自动重放。发现层限制每类最多 20 页、总能力 1,000 个、目录总量 4 MiB、schema 256 KiB、字段 16 KiB、cursor 4 KiB、提示参数 64 个。自动化测试覆盖 1,001 个工具目录拒绝、跨客户端并发上限、deadline 后 AbortableRequest 中止；既有 LGE AN10 真机曾验证 8 MiB+1 响应在解码前被拒绝。 |

#### Host operation ledger 达到容量后的人工恢复

`operationLedgerFull` 会拒绝新的真实 mutation；当前没有自动回收或设置页重置按钮。为保留幂等防重放语义，不应在复用原 Host/配对身份的同时直接删除账本。若实验 Host 触顶，按以下维护流程恢复；此流程需 Host 管理员手动执行，尚未做生产演练：

1. 停止 Mac Host 并备份 Host 状态目录和 `operations.json`，将副本放在活动 Host 目录之外并限制访问。
2. 检查账本中的 `started` / `outcomeUnknown` 记录。逐项通过对应服务确认实际结果；仍无法确认的操作保持未解决，不清空账本或重放 mutation。
3. 在 Mac Host 设置中撤销所有已配对设备。对每个客户端轮换本机配对密钥，使其重新配对时生成新的 `deviceId`；Android 需要清理应用数据并重新配置连接/凭证。未能轮换密钥或确认撤权时，不继续维护操作。
4. 将旧 `operations.json` 归档到 Host 活动目录之外，再启动 Host。仅批准新密钥身份，核对新 `deviceId` 后恢复 mutation。不要复用旧设备密钥、旧配对会话或任何未解决操作 ID。
5. 保留旧账本备份和维护记录；若无法确认每台旧设备已撤权或轮换，保持 Host 停止并升级人工处理，不要手工改写账本内容。

这只是容量触顶后的人工恢复方案，不提供无损在线压缩，也不代表已测试的产品 UI。Host ledger 文件在重启时会把残留 `started` 记录标为 `outcomeUnknown`，仍需逐项解决。

**2026-12-03 当前提交复测：** 在隔离 worktree、提交 `72b91e43f56a348563ed3b97a6fbb5c5182a9430` 上，以提交锁文件 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` 完成 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile`，随后运行 `nice -n 19 flutter test --no-pub test/host_rpc_protocol_test.dart --reporter expanded`，22/22 通过；包括满账本拒绝新 mutation、原账本字节不变，以及重开后 `started` 转为 `outcomeUnknown`。这些用例使用临时文件账本，不执行 Mac Host 的全设备撤权、身份轮换/重新配对；A8SEC-2 生产恢复演练仍未完成。

A8SEC-1 与 A8SEC-3 的对应风险路径已封闭到上述范围；A8SEC-2 的不存在草稿放大方式已移除，Host 全局账本仍保留有限容量。其它经核对不作为本次漏洞报告：Host stdio 启动受已授权 `connectionSetup` 权限约束；Host 内容读取受配对和逐连接授权约束；npm audit 命中的是独立 Debug fixture；Release 签名身份、16 KB 实机及真实服务闭环仍未完成。

差异审查对 HTTP 响应包装流中的错误完成行为曾记录一个候选：如果下游收到错误但继续监听，原实现不会发出结束事件。逐条检查 `mcp_dart` JSON/SSE 消费路径后确认产品当前消费者会在错误后终止或取消订阅，因此该候选不构成可达安全漏洞。审查快照之后，修正了包装层的 Stream 语义并新增错误/数据/`onDone` 回归；也增加跨 Android 会话的并发 POST 上限，以及 MCP protocol deadline、AbortableRequest 中止和超时会话关闭测试。这些后续变更不属于原扫描快照。

旧 Codex Security 扫描 ID `be3aab55-1467-4e8c-b571-0a56f577389d` 最终为 failed，其 0 findings 不能作为无风险结论。本轮差异扫描 ID `96cfdbea-0984-4bc6-8ea5-0e45608ad884` 已正常完成并生成报告；报告路径见工作区外的 Codex Security scan artifacts。该扫描没有验证 16 KB 设备行为；外部 HTTPS 实机闭环由 2026-11-20 的独立测试补验，详见本记录末尾。

### 官方核验来源

- [Node.js v24.22.3 Security Release](https://nodejs.org/en/blog/release/v24.22.3/)
- [Node.js EOL schedule](https://nodejs.org/en/about/eol)
- [nodejs-mobile releases](https://github.com/nodejs-mobile/nodejs-mobile/releases)
- [Node.js Android build support](https://github.com/nodejs/node/blob/main/BUILDING.md)
- [npm audit documentation](https://docs.npmjs.com/cli/v11/commands/npm-audit/)

## A8.5 Android 用户与故障文档

- 新增 [Android 内部测试指南](android-user-guide.md)，说明只安装 Debug APK、HTTP MCP/Host/音乐的运行位置、配对与最小权限、实际音频输出位置及能力边界。
- 更新[跨平台故障排查](troubleshooting.md#android-内部测试)，加入 Host、HTTPS/Token、任意 CLI/npm、Node 探针、音乐出声和运行结果待确认的处理步骤。
- macOS [用户指南](user-guide.md)仍对应当前产品版本；其中明确 Android 文档仅供内部实验使用。
- A7/A8.1–A8.3 已记录 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机的安装、运行、HTTP MCP、配对、UI/IME、生命周期及存储验证。Android HTTP MCP Integration Test 文件于 2026-11-20 在真机运行 5 项全部通过，其中外部 HTTPS 用例使用公开只读的 [Bommel Bot Agent Gateway](https://bommel.bot/agents)，无账号或 Token。没有 16 KB 真机、生产 Host LAN/Bonjour、实际音乐账号或签名 Release；无障碍/TalkBack 专项测试按用户决定不纳入范围。

## 本轮验证

- Flutter 全量测试：211 项通过，包含 HTTP 包装流错误后继续传递数据和 `onDone`、跨会话并发上限、timeout 后请求 abort 的回归用例。
- `flutter analyze --no-pub`：无问题。
- Dart format、公共层边界检查、15 项共享包测试：通过。
- Android arm64 Debug APK、Release APK/AAB 与 macOS Debug 构建：通过；macOS 构建有 `mobile_scanner` 使用 macOS 10.15 弃用 API 的既有编译警告。
- Bundletool 1.18.3 `validate`、APK `zipalign -P 16`、Release APK/AAB 内 7 个 arm64 原生库的 16 KB ELF `PT_LOAD` 检查：通过。Release 工件未签名；无正式签名身份。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机：既有 HTTP MCP 集成文件 4 项通过，外部 HTTPS 用例当时因未设置环境变量跳过。2026-11-20 改用隔离 `.integration` 包重跑后，5 项（含外部 HTTPS）全部通过；普通 Aggregate 包未被测试 runner 触碰，临时隔离包已卸载。历史上的主包移除/Keystore 数据丢失记录仍保留为早期非隔离运行的风险依据；本次未使用模拟器。
- HTTP 包装流修正发生在差异扫描快照封存之后；本地测试覆盖了修正，但扫描报告不包含该后续变更。
- 用户已有 root `pubspec.lock` 镜像 URL 改动保持未暂存；任务只提交 MCP path override 对应 lock hunk。

## 2026-11-14 主 App Release 干净构建补验

在精确提交 `82b49e42144b4c026456b265695da90e5a555349` 的隔离 worktree 中，初次标准 `flutter build apk --release --no-pub` 因根级任务图同时构建独立 NodeProbe/NodeBridge 而要求忽略的 `libnode.so`，在未准备探针时失败。现把这两个实验模块改为只有显式 `a3Probe=true` 才加入 Gradle 项目图，并更新探针重建/升级说明。修正后标准 Flutter Android Debug APK、Release APK 与 Release AAB 命令均成功；默认项目图没有 NodeProbe，显式 `-Pa3Probe=true` 或 `ORG_GRADLE_PROJECT_a3Probe=true` 时仍包括探针模块。

此 HEAD 的主 App Release APK SHA-256 为 `ed8d595e60593e593c1e1f628a638d681bf5fc2a34d80382786927d4fca1db5c`，大小 27,575,804 bytes；AAB SHA-256 为 `b066e65f77c1b217b45d051731c3dc593df8fe68f99423a0ce15d50b838e6765`，大小 25,362,693 bytes。两种包各含 7 个 arm64 native libraries，不含 `libnode.so`、NodeBridge、npm `node_modules` 或 nodejs-mobile 声明。Build Tools 36.0.0 的 APK `zipalign -c -P 16 4`、每个 ELF 的 `PT_LOAD p_align >= 0x4000` 与 offset/virtual-address congruence 检查、Bundletool 1.18.3 AAB `validate` 和 `PAGE_ALIGNMENT_16K` 配置检查均通过。APK 与 AAB 仍未签名；本检查是 Node-free 主 App 的静态构建证据，不是 Node 候选发行 SBOM、正式签名或 16 KB 真机运行验收。完整哈希和范围见 [A3.6 运行时研究](android-a3-runtime-research.md#2026-11-14-aggregate-release-干净构建与原生库复核)。

## 2026-11-17 当前主线 Release 构建复验

基于当前主线提交 `ea23879034fa8c7bd2a81ff45a98c966f818f152` 重新执行：

- `flutter build apk --release --no-pub --target-platform android-arm64`：通过。APK 27,708,052 bytes，SHA-256 `cf9a0e881594b6d148780bcf7362326271cd1e935e7101612be541b6c33c51bb`。
- `flutter build appbundle --release --no-pub --target-platform android-arm64`：通过。AAB 25,466,264 bytes，SHA-256 `47a476c841492d6c32c87b032a577de6c598d253a10da6afe4843df3b1ad043a`。
- APK `aapt dump badging` 只列出 `arm64-v8a`，versionCode 8、versionName 0.3.7；APK 包含 7 个 arm64 ELF，AAB 也只含 arm64 的这 7 个 ELF。每个 ELF 的所有 `PT_LOAD p_align` 均不小于 `0x4000`；Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。
- Bundletool 1.18.3 `validate` 通过，`dump config` 报告 `PAGE_ALIGNMENT_16K`。`apksigner` 与 `jarsigner` 均确认产物未签名；APK/AAB 均不含 NodeProbe、NodeBridge、`libnode.so` 或 npm `node_modules`。
- 本次只构建并静态检查，没有安装或运行产物。当前 ADB 设备列表为空；这不替代 16 KB 系统实机、正式签名或生产 Host/音乐链路验收。
- 4 KB 真机覆盖新鲜度（2026-11-18 复核）：`aecbd0c` 是 A5.5 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 业务集成验收对应提交。核对 `aecbd0c..c2bb4b0` 后，`app/android` 与 `app/lib/platform/android` 无变化；共享 Flutter App shell、主题、玻璃按钮/页面框架、主题切换及 Android Host 测试/runner 有后续改动。因此旧实机结果仍是有效的历史证据，但不覆盖当前共享 UI 或最新 E2E runner。当前 316 项 Flutter 测试与 analyze 通过，Android Release APK/AAB 已重建；ADB 列表为空，当前代码未重跑 4 KB 实机 E2E，也未安装本轮 Release 工件。

## 2026-11-18 当前主线 Release 与主题对比回归

在 `34d9c9ebc6be2d269e6bd271de4d8b93597161ab` 基础上，修复 macOS 玻璃背景文本对比调整覆盖 `ColorScheme.onSurface/onSurfaceVariant` 的问题。移动背景采样可把颜色设为黑或白，而 Material surface 仍可能处于主题插值的中间值；实测 `onSurface` 与当前 surface 对比度降到 `3.289:1`。现在背景上的动态正文、AppBar、图标和列表文本仍按背景更新，surface 语义色则保留经 surface 对比修正的值。设计令牌测试分别验证背景文本随动以及三个 Material surfaces 上语义色达到 4.5:1。此变更修复共享 Flutter/macOS 主题层，不改 Android Runtime 或原生桥接。

- 全量 `flutter test --no-pub --reporter compact`：316 项通过；`flutter analyze --no-pub`：无问题。主题切换、surface 对比和动态玻璃文字专项测试通过。
- `flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 均通过。APK 为 27,708,052 bytes，SHA-256 `7ec10656e50f27869dcbd5f384015aa4296d16cd0cea9db7631a3e82b7193273`；AAB 为 25,481,449 bytes，SHA-256 `3b8769328aac58e3563c45fac2d852885f1219b4a098fddaa8952668cc712aae`。`aapt dump badging` 确认 versionCode 8、versionName 0.3.7、仅 `arm64-v8a`。
- Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；APK 与 AAB 各含 7 个 arm64 ELF，每个 `PT_LOAD p_align >= 0x4000` 且 offset/virtual-address congruence 通过。Bundletool 1.18.3 `validate` 与 `PAGE_ALIGNMENT_16K` 配置通过。两种产物均未签名，且 archive entry 中未发现 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm `node_modules`。
- 当前 ADB 设备列表为空；本轮只构建与静态检查，没有安装或运行新工件。静态对齐结果不替代 16 KB Android 系统实机验证；正式签名、16 KB 真机及 production Host/音乐链路仍未完成。

## 2026-11-18 Current-worktree Android Release rebuild and static checks

The build ran from HEAD `125161e6e649301cfb8a8b6dfb0ed5748dd7e7f3` plus the then-current uncommitted shared Flutter glass UI changes. Those UI and golden files were later committed as `d029ef3b99f052534dbca8720d4b22a0126422a9`; the root `pubspec.lock` change remains uncommitted. The build used `--no-pub`, and neither the lockfile nor UI files were staged in the Android acceptance commit below.

- `flutter test --no-pub --reporter compact`: all 316 tests passed. `flutter analyze --no-pub`: no issues.
- `flutter build apk --release --no-pub --target-platform android-arm64`: passed. APK: 27,779,264 bytes, SHA-256 `3d46271c2c32db9f52fadd22b33cd6737cddef95efc326ee6a341da65c825ec2`.
- `flutter build appbundle --release --no-pub`: passed. AAB: 25,521,790 bytes, SHA-256 `2fe1f90d5175730a1005e80c177be5754764d5db9db957d035437b2816e5858f`.
- Build Tools 36.0.0 `aapt dump badging` reports `io.github.guog962464.aggregate`, versionCode 8/versionName 0.3.7, arm64 only. APK `zipalign -c -P 16 4` passed. Bundletool 1.18.3 `validate` passed and `dump config` reports `PAGE_ALIGNMENT_16K`.
- Both APK and AAB contain the same seven arm64 native libraries. NDK 28.2.13676358 `llvm-readelf` verified every `PT_LOAD` has at least 16 KB alignment and congruent file/virtual offsets. APK/AAB signature entries are absent; `apksigner` reports the APK does not verify, and `jarsigner` reports the AAB is unsigned. Neither archive contains NodeBridge, `libnode.so`, NodeProbe or npm assets.
- The artifacts were not installed or run. The separate A5.5 runner installed only its isolated Debug package on the 4 KB device; this does not establish Release runtime or 16 KB runtime behavior. Formal signing, 16 KB hardware and production Host/music acceptance remain open.

## 2026-11-18 Isolated test-signed Release smoke on 4 KB hardware

At HEAD `f559d7b642b51c2d08135c2ed42144189060b45c`, a detached worktree temporarily added the `.integration` application ID suffix to the Release variant and selected the Android Debug signing config. The current worktree and product Gradle configuration were left unchanged. `flutter build apk --release --no-pub --target-platform android-arm64` passed; the APK is versionCode 8, targetSdk 36, arm64-v8a, and SHA-256 `aa28c7974d093dd1db268fab14529f498306670dd6ab911b98a434f1f2f0ce04`. Build Tools 36.0.0 `zipalign -c -P 16 4` passed; `apksigner verify` confirmed the APK v2 signature from the Android Debug test certificate (SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`).

On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, isolated installation succeeded and `am start -W` reported `Status: ok` and `Complete`; the app process remained alive with MainActivity resumed. No `FATAL EXCEPTION` appeared in the inspected recent logcat window; one ART profile-path SELinux read-denied warning was observed and not separately diagnosed. The isolated package was uninstalled, the ordinary app remained installed, ADB reverse was empty, Host port 47321 had no listener, and the detached worktree/build directory was removed. This is a 4 KB test-signed Release startup smoke only; it does not establish production signing, 16 KB runtime behavior, the full Release interaction/permission matrix, Node/npm qualification, or production Host/music acceptance.

## 2026-11-18 Current-main Release static checks and isolated launch recheck

The source baseline was HEAD `014111d6c3bbea4cf3bf00cfbc29b2c315a2044a`, which includes the committed shared Flutter glyph update `a7109e6`. From the current workspace, `flutter build apk --release --no-pub --target-platform android-arm64` and the matching `flutter build appbundle` both passed. The APK is 27,779,264 bytes (SHA-256 `481758cbdec3db6aebfe0980a0b717267044e616dda3d5324abef9a9cba9dd97`); the AAB is 25,528,924 bytes (SHA-256 `7db9f90926ad806fd9b352dcedca0f93bc670bb524a2559f342d7b71033097c4`). `aapt` reports package `io.github.guog962464.aggregate`, versionCode 8/versionName 0.3.7, arm64 only. Each archive contains the same seven AArch64 `.so` files. NDK 28.2.13676358 `llvm-readelf` checks all LOAD alignments/congruence and GNU_RELRO layouts; Build Tools 36.0.0 APK `zipalign -P 16`, Bundletool 1.18.3 `validate`, and AAB `PAGE_ALIGNMENT_16K` all pass. Neither package contains NodeProbe, NodeBridge, `libnode.so`, or npm assets. APK/AAB are unsigned product artifacts.

A detached worktree then built an isolated `.integration` Release APK using the Android Debug test certificate. `flutter pub get --offline --enforce-lockfile` did not succeed in that worktree; for this bounded launch check the existing workspace `.dart_tool` package configuration and Flutter plugin list were copied into the temporary worktree, and the build ran with `--no-pub`. The temporary worktree and all generated files were removed afterward; no tracked source or lockfile was modified.

On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, the test-signed APK installed successfully. `am start -W` returned `Status: ok` and `Complete` for `io.github.guog962464.aggregate.MainActivity`. After two seconds, `pidof` and `ps -A` showed no Aggregate process; `dumpsys activity` showed the isolated Activity had been destroyed and the previous foreground Activity resumed. The initial review checked the AndroidRuntime buffer but missed the native crash buffer, so its “no fatal signal” statement was incomplete. The historical launch was not accepted at that point; the later crash-buffer evidence and corrected cold-start result are recorded below.

The `.integration` package was force-stopped and uninstalled; the ordinary Aggregate package remained installed and ADB reverse was empty. This was an isolated test-signing check on a 4 KB device, not a production-signature or 16 KB runtime check. The 16 KB physical device, formal signing identity, and production Host/music workflow remain outstanding.

## 2026-11-18 Android Release startup SIGSEGV correction and recheck

This section corrects the incomplete crash assessment above. The crash buffer contains two native failures from the isolated Release process at `16:47:36` and `16:49:39` on 2026-11-18. Both are `SIGSEGV` / `SEGV_MAPERR` at address `0x0`; the abort message is `JNI is not initialized. Are you trying to invoke a Java API from Dart code too early...`. The first frames are `libdartjni.so` `FindClassUnchecked` and `FindClass`. The app startup path called `getApplicationSupportDirectory()` from `AndroidRuntimePort.open()` before `runApp`; `path_provider_android 2.3.1` implements that lookup through `jni`/`jni_flutter`. This establishes the failing JNI call path. The available trace does not establish why the JNI plugin's process context lacked a JavaVM.

The runtime now obtains Android's app support path over `aggregate/application_directory`. `AndroidApplicationDirectoryChannel` returns `Context.filesDir.absolutePath`; the Dart startup path no longer invokes `path_provider_android`'s JNI-backed implementation. The app storage location and persistence format are unchanged. The isolated Release cold-start runner is [run_android_release_cold_start.py](../app/tool/run_android_release_cold_start.py); it checks process survival, resumed `MainActivity`, and newly emitted crash-buffer lines, then uninstalls only the `.integration` package.

The updated product Release APK and AAB were built with `./gradlew --no-daemon --no-build-cache :app:assembleRelease :app:bundleRelease`. The arm64 APK is 28,262,312 bytes (SHA-256 `091838c61fcdc5322d1bee41bef352a3e4f65c700f26c3a00ed23f5ea20d37f5`); the AAB is 26,018,382 bytes (SHA-256 `b826640064fe584454de8a8028e9124d1f6a623479c1db5c24335d0477be7683`). `aapt` reports package `io.github.guog962464.aggregate`, versionCode 8/versionName 0.3.7. Both artifacts contain seven arm64 native libraries; all 21 `PT_LOAD` segments meet 16 KB alignment and offset/virtual-address congruence. APK `zipalign -c -P 16 4`, Bundletool 1.18.3 `validate`, and AAB `PAGE_ALIGNMENT_16K` checks pass. Both product artifacts are unsigned and contain no NodeProbe, NodeBridge, `libnode.so`, or npm assets.

For device verification, the isolated `.integration` Release APK was signed with the local Android Debug test certificate (certificate SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`; APK SHA-256 `12efe3492dec4d6e9aa8fbf0370beffd42858c0f5fae1b8fc2e661f4253ffcf4`). On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, `python3 app/tool/run_android_release_cold_start.py --device AEMN022427001360 --apk app/build/aggregate-isolated-release-smoke.apk` passed three consecutive cold starts. `am start -W` returned `Status: ok` each time; `MainActivity` remained resumed and the process remained alive (PIDs 11163, 13240, 13816; launch wait times 1590 ms, 1383 ms, 1183 ms). No new JNI crash was reported. Each run removed the isolated package; `io.github.guog962464.aggregate` remained installed.

The current-main 4 KB test-signed Release cold start is accepted for this device and build. Android distribution remains open because a 16 KB physical device, production signing identity, and production Host/music end-to-end evidence are still unavailable. The test certificate and this 4 KB smoke do not establish production signing or 16 KB runtime acceptance.

## 2026-11-19 当前主线 Release 重建与静态门禁

- **基线与构建：**当前 `HEAD=3e44b6bca051d124f1495b98c699b33f27acc149`。在 `app/` 分别运行 `flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64`，均通过。`aapt dump badging` 显示包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36；仅包含 arm64。
- **产物：**APK 27,713,728 bytes，SHA-256 `e89b25d45fba39793fd50ab13ff73a345901b94cc39b7c09302e81522eeaffe1`；AAB 25,471,282 bytes，SHA-256 `8b5d916025fdcc3278379c335b80cdaf675f420ccfd408109167333761c51c00`。两者均有 7 个 arm64 原生库，不含 NodeProbe、NodeBridge、`libnode.so` 或 npm `node_modules`。
- **静态检查：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过，`dump config` 报告 `PAGE_ALIGNMENT_16K`。NDK 28.2.13676358 `llvm-readelf` 检查 APK 与 AAB 各 7 个库的全部 21 个 `PT_LOAD`，均为至少 16 KB 且文件偏移/虚拟地址对齐余数相符；`libapp.so` 与 `libflutter.so` 为 64 KB，其余库为 16 KB。
- **签名与设备：**Gradle 明确只为 `.integration` 配置 Debug test signer，产品 Release 在提供正式签名配置前保持 unsigned；本次 `apksigner verify` 失败并报告缺少签名，符合预期。ADB 设备列表为空，未安装或运行本次产物。正式签名、16 KB 物理设备运行及 production Host/音乐链路仍未验收。本次只验证构建和静态产物，不把 16 KB 静态对齐表述为 16 KB 系统运行通过。
- **代码范围：**Android/Dart 源码相对本任务此前 `1515583` 基线没有变化；完整 Flutter suite 328 项通过/analyze 无问题的证据仍按此前验收记录引用，本次没有重跑测试。


## 2026-11-20 当前主线 Debug 与 4 KB 真机复验

- **基线与构建：**`HEAD=dedcdaba191898ec3a00b42d21a7593307a2f22f`。在 `app/` 运行 `flutter build apk --debug --no-pub --target-platform android-arm64`，构建成功。APK SHA-256 `aa26411163d708633f200825b8f2a72e267a2b28d43f09fb09f1f5c136a66cfd`，大小 99,843,319 bytes。`aapt` 显示 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、targetSdk 36、arm64；APK 使用本机 Android Debug signer（SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`）。构建使用 `--no-pub`，没有重新解析依赖。
- **静态检查：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。NDK 28.2.13676358 `llvm-readelf` 检查包内 7 个 arm64 `.so` 的 21 个 `PT_LOAD`，全部满足 `p_align >= 0x4000` 且文件偏移/虚拟地址的 16 KB 余数相符；APK 不含 `libnode.so` 或 NodeProbe 资产。
- **代码验证：**`flutter test --no-pub test/android_host_pairing_client_test.dart test/android_host_settings_panel_test.dart` 的 13 项全部通过；`flutter analyze --no-pub` 无问题。未运行全量测试。
- **4 KB 真机：**LGE AN10 / Android 15 / API 35 / arm64，`PAGE_SIZE=4096`。在保留应用数据的情况下 `adb install -r` 成功；`am start -W` 返回 `Status: ok`、`LaunchState: COLD`、`Complete`，用时 3,016 ms；进程存活且 `MainActivity` 为 top-resumed。该进程最近 500 行 logcat 未见 `FATAL EXCEPTION`、`Fatal signal` 或 tombstone 标记。验收后发送 HOME，系统启动器恢复为前台，普通 Aggregate 包仍安装；没有启动 NodeProbe/testnode。
- **范围：**本节证明当前 Debug APK 在这台 4 KB 设备的安装/冷启动，以及包内原生库的 16 KB 静态对齐。没有运行产品 Release，也没有正式签名或 16 KB 系统设备；静态对齐不表示 16 KB 系统实机兼容。production Host 业务和音乐闭环仍未验收；TalkBack 专项测试不在当前验收范围。`pubspec.lock` 的工作区修改未暂存；构建未执行 pub 解析。ADB reverse 为空，Host 47321/47322 无监听。


## 2026-11-20 基线 02855aa Release APK/AAB 干净工作树复建

- **源码与依赖输入：**从 `02855aa49e0546eee8ae9ecbe6ae352e3e8b0f01` 创建独立 detached worktree；为满足该提交当前 pubspec 的约束，将主工作区未提交的 `pubspec.lock` 复制到临时 worktree，并以 `flutter pub get --enforce-lockfile` 校验成功。当前未提交的 Dart UI 文件未进入这次构建。
- **产物：**`flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 均通过。APK 为 27,713,920 bytes，SHA-256 `f5afb195e9e866e36b65e11aa8f3a13f62cf4e6777bdfb69a31c35af31f0af8e`；AAB 为 25,478,659 bytes，SHA-256 `8681295f929f5e272f4a4ce35d18c02a505e6599be725b3060ce86511d9eeb86`。包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36、arm64。
- **静态门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过且 `uncompressNativeLibraries.alignment=PAGE_ALIGNMENT_16K`。APK/AAB 各含 7 个 arm64 原生库，全部 21 个 `PT_LOAD` 均满足至少 16 KB 对齐与文件偏移/虚拟地址同余。没有 NodeProbe、NodeBridge、`libnode.so` 或 npm 载荷。
- **签名与验收边界：**APK `apksigner verify` 报缺少 `META-INF/MANIFEST.MF`，APK/AAB 均无签名条目，符合当前产品 Release 尚未配置正式签名的状态。此次只做干净源码树的 Release 构建和静态检查，没有安装/启动该 unsigned 产物；不代表 16 KB Android 系统实机运行验收。16 KB 真机、正式签名、生产 Host/音乐闭环仍是 A8 发布门槛。


## 2026-11-20 fbe9fce 主线 Release APK/AAB 静态复验

- **源码与依赖输入：**在 `fbe9fce`（`按 v3.5 对齐工作台与连接首页`）创建独立 detached worktree；将主工作区未提交的 `pubspec.lock` 复制到临时 worktree，`flutter pub get --enforce-lockfile` 通过。此构建包含该提交中的 UI 调整，不包含临时工作区改动。
- **产物：**arm64 Release APK/AAB 构建成功。APK 27,713,920 bytes，SHA-256 `2fbed8a69c2069d1f6bdf075c95fc6964e1ba500785c555648966eac0f9b9422`；AAB 25,482,492 bytes，SHA-256 `3860d32a33a3b9379449dac4768da22a9dfe26fdf415ac9583101ff816809b1a`。包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36、arm64。
- **静态门禁：**Build Tools 36.0.0 APK `zipalign -c -P 16 4` 通过；官方 Bundletool 1.18.3（SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`）`validate` 通过，AAB 配置为 `PAGE_ALIGNMENT_16K`。APK 与 AAB 各含 7 个 arm64 原生库，21 个 `PT_LOAD` 全部满足至少 16 KB 对齐及 offset/virtual-address 余数相符；无 NodeProbe、NodeBridge、`libnode.so` 或 npm 载荷。
- **签名与验收边界：**APK/AAB 没有签名条目，APK `apksigner verify` 因缺少 `META-INF/MANIFEST.MF` 而失败，符合当前未配置产品 Release 正式签名的状态。产物未安装或运行，不表示 16 KB 系统实机兼容。正式签名、16 KB 真机和 production Host/音乐闭环仍是 A8 发布门槛。


## 2026-11-20 fbe9fce test-signed Release 4 KB cold-start recheck

- **构建输入：**在 `fbe9fce` 干净 detached worktree 构建 `aggregateIsolatedIntegration=true` arm64 Release APK；临时工作树使用主工作区未提交的 `pubspec.lock` 副本并通过 `flutter pub get --enforce-lockfile`。APK package 为 `io.github.guog962464.aggregate.integration`、versionCode 8、versionName 0.3.7，大小 27,722,124 bytes，SHA-256 `29b58f0d253b8feb6541f8a95dae5d096482f3f9a6c3a32a45ff4aefaa5e5c79`；使用 Android Debug test signer，证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。
- **设备验收：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`。首次官方 cold-start runner 返回 `Status: ok`、`LaunchState: COLD`，但 3 秒时 `MainActivity` 未 resumed；进程仍存在，crash buffer 没有该包匹配记录。按项目清理器已卸载 `.integration`。之后一次受控复核在 0.5/1.5/3 秒都观察到 `MainActivity` resumed、同一 PID 存活且无匹配 crash；随后官方 runner 连续 3 次通过，PIDs `1667`/`2893`/`4252`，`am start -W` 分别等待 1,334/2,103/1,156 ms。每次均自动 force-stop 并卸载 `.integration`，普通 Aggregate 保持安装。
- **结论范围：**记录一次未复现的瞬时 Activity-resume 检查失败和后续四次可复核成功；未定位首次异常根因，也未修改应用代码。当前结论仅为该 test-signed Release 在这台 4 KB 设备的冷启动复核；不能替代正式签名、16 KB 系统实机或 production Host/音乐验收。复核后无障碍设置仍为 `null/0`，ADB reverse 为空。


## 2026-11-20 `6507c92` 当前提交 Release APK/AAB 静态复建

- **基线与依赖：**从 `6507c92ee0b7b0f71393e0b45d4a2b476271f1d1` 创建 detached worktree。该提交中的 lock 与 pubspec 约束不一致；复制主工作区未提交的 `pubspec.lock` 后 `flutter pub get --enforce-lockfile` 通过。构建使用该提交的 Dart 源码，不含主工作区未提交 UI 修改。
- **验证：**`flutter analyze --no-pub` 无问题。Release APK/AAB 构建均成功；本轮只做构建与静态产物检查，没有运行 Flutter 测试、安装或启动 Release 包，也没有执行无障碍测试。
- **产物：**APK 27,779,456 bytes，SHA-256 `1b50fbd9e595b55c3ff5435f64345541ba0208ceab592dcb29239818f48e9c46`；AAB 25,502,275 bytes，SHA-256 `8fe2340230e3635d6342ea4d59b1a2befd1296e5dc22c46a0d737954dfb9bf4d`。`aapt dump badging` 显示包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36，arm64-v8a only。
- **静态门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过，`dump config` 报告 `PAGE_ALIGNMENT_16K`。APK/AAB 各有 7 个 arm64 原生库、21 个 `PT_LOAD`，全部满足至少 16 KB 对齐和 offset/virtual-address 同余。两种压缩包均无 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm `node_modules` 载荷。
- **签名与范围：**APK/AAB 没有签名条目，保持 unsigned；未在 4 KB 或 16 KB 设备安装/运行。本项证明当前提交的产品 Release 可构建并通过 16 KB 静态检查，不代表正式签名、16 KB 系统运行或 production Host/音乐验收。16 KB 实机、正式签名及生产 Host/音乐闭环仍开放。


## 2026-11-20 `df0ddfd` 当前提交 test-signed Release 4 KB 冷启动

- **构建输入：**在 `df0ddfd1e7dc739e6f6e956597ce09db1312bc15` 的 detached worktree 构建 arm64 `.integration` Release APK。复制主工作区 `pubspec.lock`（SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`）到 workspace 根目录后，`flutter pub get --enforce-lockfile` 通过；当前未提交 Dart UI 改动未进入构建。构建使用 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter build apk --release --target-platform android-arm64 --no-pub --build-name=0.3.7 --build-number=8`。
- **产物：**APK package `io.github.guog962464.aggregate.integration`、versionCode 8、versionName 0.3.7，大小 27,787,660 bytes，SHA-256 `a7721d97010f56b93d63bde25e16ec03a1a1aaa8db8e83dd9772dbfd3736b8b8`。由本机 Android Debug test signer 签名，证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`；Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。
- **设备验收：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`。官方隔离冷启动 runner 返回 `Status: ok`、`LaunchState: COLD`，`MainActivity` resumed 且进程存活（PID 22864，`am start -W` WaitTime 1,539 ms）；没有匹配该包的新 crash-buffer 记录。脚本 force-stop 并卸载仅属于本次的 `.integration` 包；普通 Aggregate 仍安装，启动前台的 `hg.zp.mengnews/.MainActivity` 在验收后保持前台，ADB reverse 为空，Mac Host 端口 47321/47322 无 listener。
- **结论范围：**当前提交的 test-signed Release 在这台 4 KB 真机冷启动通过；不代表产品正式签名或 16 KB 系统运行通过。未启动 NodeProbe/testnode，也未执行无障碍/TalkBack 测试（按用户决定不在验收范围）。正式签名、16 KB 真机及 production Host/音乐闭环仍开放。


## 2026-11-20 当前 UI 提交后的 Release 复建与 4 KB 冷启动检查

- **源码与依赖：**从当前 HEAD `86aab891ff30e37166e9b4783369c8b2a48d426b` 的工作树构建；应用代码包含 `3dc5dac` 的连接/活动 UI 更新。工作树保留用户未提交的 `pubspec.lock` 修改（`objective_c` 9.6.4；`.dart_tool/package_config.json` 也指向 9.6.4），命令使用 `--no-pub`，没有改写该锁文件。
- **自动化检查：**`flutter test --no-pub test/action_editor_test.dart --plain-name 'macOS action editor follows the v4 preview geometry'` 几何测试 1 项通过；随后用测试名正则运行 Host CLI 不显示本地动作编辑器、动作新增并保存、取消丢弃草稿 3 项功能测试，全部通过。`activity_page_test.dart` 7 项与 `connections_page_lazy_test.dart` 4 项也全部通过，覆盖活动重开/取消、连接长列表懒构建等交互。`flutter analyze --no-pub` 无问题。没有运行全量 Flutter suite，也没有运行无障碍/TalkBack 专项测试。
- **产品 Release 工件：**arm64 APK 27,779,456 bytes，SHA-256 `f1825817fe713db275ffbb9b62c55ace1c0b70e0c49387b7b19869d2a91de3e9`；AAB 25,519,983 bytes，SHA-256 `35fd983eab178a2f93dfc27cd9d8dbd0177d225a837304766df3586ea691b3fc`。Package `io.github.guog962464.aggregate`、versionCode 8/versionName 0.3.7、minSdk 24、targetSdk 36、arm64-v8a only。
- **静态门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过，AAB config 为 `PAGE_ALIGNMENT_16K`。APK 与 AAB 各 7 个 arm64 DSO，全部 21 个 `PT_LOAD` 均 `p_align >= 0x4000` 且文件偏移/虚拟地址模 16 KB 相同。APK/AAB 均无签名条目；APK `apksigner verify` 按预期报告缺少 `META-INF/MANIFEST.MF`。两个工件都不含 NodeProbe、NodeBridge、`libnode.so` 或 npm 载荷。
- **隔离真机包：**同一源码用 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true` 构建 test-signed `.integration` Release；APK SHA-256 `1446065084150c1e03be2fcc4f4eba7fbfbcb821ba24c356cb9ddeb5cb23bd66`，v2 test signer 证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。`zipalign -c -P 16 4` 通过，包内有 7 个 arm64 DSO，未发现 Node/npm 载荷。
- **4 KB 冷启动结果：**LGE AN10 / Android 15 / API 35 / `PAGE_SIZE=4096`。最初两次 runner 均得到 `Status: ok`，但 3 秒检查未观察到 `MainActivity` resumed；第一次检查后设备为 asleep，第二次检查时 Keyguard 仍显示，原因未证实。随后设备处于唤醒、解锁状态时，使用同一 APK 重跑，`LaunchState: COLD`，`MainActivity` resumed、进程存活，详见下方补验。两次早期 runner 及成功补验均只操作隔离 `.integration` 包；普通包未被 runner 操作。没有启动 NodeProbe/testnode；较早 `df0ddfd` 的结论不用于替代当前 UI 源码验收。
- **范围结论：**当前代码的 Release 构建、16 KB 静态检查及本机 4 KB test-signed 冷启动均通过；产品包仍 unsigned。4 KB 结果不改变正式签名、16 KB 真机和 production Host/音乐业务门槛。

## 2026-11-20 当前 UI 提交后的 4 KB Release 冷启动补验

- **设备状态与产物：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`。测试前只读状态为 `mWakefulness=Awake`、Keyguard `showing=false`，未发送唤醒或解锁指令。使用上节同一隔离 `.integration` Release APK，SHA-256 `1446065084150c1e03be2fcc4f4eba7fbfbcb821ba24c356cb9ddeb5cb23bd66`。
- **结果：**`app/tool/run_android_release_cold_start.py --device AEMN022427001360 --apk app/build/app/outputs/apk/release/app-release.apk` 返回成功；Android 报 `Status: ok`、`LaunchState: COLD`、`WaitTime: 1184 ms`，`MainActivity` resumed，PID 2680，进程保持存活，无匹配的新 crash-buffer 记录。冷启动项在该 4 KB 设备验收通过。
- **清理：**runner force-stop 并卸载本次隔离 `.integration` 包。测试后普通 Aggregate 与隔离包均未安装，ADB reverse 为空；屏幕仍唤醒且未锁定，前台恢复为 `hg.zp.mengnews/...NewsDetailH5Activity`。没有启动 NodeProbe/testnode，也没有运行无障碍/TalkBack 测试。

## 2026-11-20 当前 UI 提交后的 HTTPS MCP 集成复验

- **源码与命令：**应用代码基线 `86aab891ff30e37166e9b4783369c8b2a48d426b`（本次当前 HEAD `4c760115042bc4f78630ff8f1a4b5af9b86c65a7` 只增加验收文档）；在 `app/` 运行 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter test --no-pub --no-uninstall --reporter expanded integration_test/android_http_mcp_test.dart -d AEMN022427001360 --dart-define=A2_EXTERNAL_MCP_URL=https://bommel.bot/api/mcp`。
- **结果：**LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机整份集成文件 5 项全部通过，包括外部 HTTPS 测试；它验证 HTTPS setup、保存配置、发现 `get_site_info` 并成功调用。其余四项本地 HTTP/安全存储/响应上限/401 与超时测试也通过。
- **测试服务与边界：**使用 [Bommel Bot Agent Gateway](https://bommel.bot/agents) 公布的 `https://bommel.bot/api/mcp`。服务方将该入口说明为公开只读、无需账号或 API key；本测试没有 Token，只调用 `get_site_info`，并在测试 finally 中删除临时连接。该结果验证公开 HTTPS MCP endpoint 的当前客户端路径，不代表任何用户生产 endpoint 或业务数据。
- **清理与未覆盖：**测试使用隔离 `.integration` Debug 包；测试前后普通 `io.github.guog962464.aggregate` 包均未安装且没有被 runner 操作，测试后的 `.integration` 包已卸载，ADB reverse 为空。测试未设置 `A2_WIFI_SWITCH_TEST`，所以没有切换 Wi-Fi；不把测试名中的 network recovery 外推为本轮网络切换验收。没有运行 NodeProbe/testnode，也没有运行无障碍/TalkBack 测试。

## 2026-11-20 Host operation ledger 容量保护单测

- **实现范围：**只在 `app/test/host_rpc_protocol_test.dart` 增加临时文件回归，未更改 ledger 运行时代码。使用 `maxEntries: 1` 写入第一项后，验证第二项被 `operationLedgerFull` 拒绝且 `operations.json` 字节内容未变；重新打开后旧 `started` 记录转为 `outcomeUnknown`，被拒绝的 operation 不存在。
- **验证：**`flutter test --no-pub test/host_rpc_protocol_test.dart --plain-name 'rejects new operations without changing a full ledger'` 通过；整份 `host_rpc_protocol_test.dart` 22 项通过；`dart format test/host_rpc_protocol_test.dart` 检查 0 变更。没有启动生产 Host、读取/更改真实账本或执行无障碍测试。
- **范围限制：**确认本地账本容量拒绝与进程重启语义；文档中的真实 Host 管理员恢复流程仍未在生产 Host 演练，也未执行设备撤权/配对密钥轮换。

## 2026-11-23 当前 HEAD Release APK/AAB 静态复验与 4 KB 冷启动

- **源码与依赖：**从当前 HEAD `be41aaae36e1118dac705d0097c3a0fb172a7584` 的共享工作树构建；Android 源码无未提交修改。工作区 `pubspec.lock` 有用户未提交修改，SHA-256 为 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`；命令使用 `--no-pub`，未解析或改写依赖。
- **产品 Release 工件：**`flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 均通过。APK SHA-256 `2605b195f317a9c1bfc0d723006fa1070f629a185e241e44a335dbb0c427e587`、27,845,236 bytes；AAB SHA-256 `803b97a6227165504b15221ac103f4dc0bd43ed3fcd87d0cb3bf2d77c7384040`、25,571,035 bytes。包名 `io.github.guog962464.aggregate`、versionCode 8/versionName 0.3.7、minSdk 24、targetSdk 36，arm64 only；产品 APK/AAB 保持未签名。
- **静态门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。APK/AAB 各含相同的 7 个 arm64 原生库、21 个 `PT_LOAD`，全部 `p_align >= 0x4000` 且文件偏移与虚拟地址的 16 KB 余数相同；archive CRC 检查通过，未包含 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm `node_modules`。从 [Google Bundletool 1.18.3 release](https://github.com/google/bundletool/releases/tag/1.18.3) 下载的官方 jar SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` 与 GitHub release API asset digest 一致；`validate` 通过，AAB 配置报告 `PAGE_ALIGNMENT_16K`。
- **隔离 Release 冷启动：**同一源码构建 test-signed `io.github.guog962464.aggregate.integration` APK，SHA-256 `50b4a36d8bbc4d0f889ee9a8f992cb1cf3e99fcb46eb096061da5c82b23a4dfd`，使用 Android Debug test signer（证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`）；zipalign 检查通过。LGE AN10 / Android 15 / API 35 / 4 KB 真机冷启动 runner 返回 `Status: ok`、`LaunchState: COLD`、`MainActivity` resumed 且进程存活（PID 504，WaitTime 1,528 ms）。runner 随后卸载本轮隔离包。
- **清理与范围：**普通 Aggregate 包未被操作；ADB reverse 为空，Mac Host 端口 `47321/47322` 无 listener，手机返回 HONOR Launcher。此项是当前源码的 unsigned 产品 Release 静态检查与 test-signed Release 4 KB 冷启动，不代表正式签名或 16 KB 系统运行。没有启动 NodeProbe/testnode，也没有运行无障碍/TalkBack 专项测试；production Host/音乐闭环仍未验收。

## 2026-11-23 当前 HEAD 普通包名 Release 冷启动与静态复验

- **源码与构建：**基线为 `226c5b28b8975303a453e3cd7fba0915ff22d100`。`flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 均通过；`--no-pub` 未解析或改写工作区的用户 lockfile 修改。
- **产品工件：**arm64 APK SHA-256 `57085584c575dca996fe2d7b943f0203d367aa61e434a665b9222e7716c08781`（27,845,236 bytes）；AAB SHA-256 `11793d510080345edef6435bcbe1b23c78e86c1d0cf935b87732448351121f5b`（25,572,344 bytes）。`aapt` 报告包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7。产品 APK/AAB 均未签名。
- **静态门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。经 SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` 核验的官方 Bundletool 1.18.3 `validate` 通过，AAB 报告 `PAGE_ALIGNMENT_16K`。APK 与 AAB 各含 7 个 arm64 原生库；全部 42 个 ELF `PT_LOAD` 均满足 `p_align >= 0x4000` 且 file offset/virtual address 对 16 KB 同余。两种工件均无 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm `node_modules` 载荷，且没有产品签名条目。
- **普通 applicationId 冷启动：**使用短期 RSA 测试证书签名的同一 Release APK 安装为普通包名 `io.github.guog962464.aggregate`，`apksigner verify` 和 16 KB ZIP 对齐检查通过。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，`am start -W` 返回 `Status: ok`、`LaunchState: COLD`、`WaitTime: 1,442 ms`；`MainActivity` 是前台 resumed Activity，进程存活且无新增 crash-buffer 条目。随后 CAMERA“仅使用期间允许”路径通过：Package Manager 为 granted，appops 为 foreground allow，扫码预览正常；未扫描邀请或配对。另以 Package Manager `user-fixed` denied 状态确认普通包拒绝回退显示 `permissionDenied` 与粘贴邀请提示；没有在该包的系统弹窗中点选“禁止”。详细步骤和限制见 [A5.4 普通包名 Release 验收](android-a5-android-client.md#2026-11-23-普通包名测试签名-release-主界面与-camera-允许路径)。
- **清理与边界：**普通包已卸载，前台回到 HONOR Launcher；临时证书和 APK 已删除。此项通过当前产品源码的 arm64 Release 构建、静态 16 KB 门禁和普通包名 test-signed 4 KB 冷启动，不代表正式签名、正式签名升级/权限矩阵或 16 KB 系统运行。普通包的 CAMERA 拒绝回退状态由 Package Manager 构造并通过；弹窗点选“禁止”的路径仍只由此前隔离 `.integration` Release 验证。没有启动 NodeProbe/testnode 或运行无障碍/TalkBack 测试。

## 2026-11-23 当前 HEAD Release 工件同一性复验

- **基线与依赖：**从当前 HEAD `7e7add1956c7129dc60870c8828f89f69a5aeb20` 重建主 App arm64 Release APK/AAB。构建使用 `--no-pub`；用户未提交的 `pubspec.lock` SHA-256 前后均为 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`，未被构建改写。
- **工件：**`flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 均通过。APK SHA-256 `57085584c575dca996fe2d7b943f0203d367aa61e434a665b9222e7716c08781`、27,845,236 bytes；AAB SHA-256 `11793d510080345edef6435bcbe1b23c78e86c1d0cf935b87732448351121f5b`、25,572,344 bytes。`aapt` 确认 package `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、arm64 only。
- **静态门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；APK/AAB 各有 7 个 arm64 ELF、21 个 `PT_LOAD`，全部 `p_align >= 0x4000` 且 offset/virtual-address 对 16 KB 同余，ZIP CRC 检查通过。官方 Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`；`validate` 通过，AAB `dump config` 报告 `PAGE_ALIGNMENT_16K`。APK/AAB 均无签名条目，也不含 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm 载荷。
- **同一性与边界：**两种工件的 SHA-256 与本文件前述 `226c5b2` 当前提交 Release 工件完全一致；该 APK 已有 test-signed 4 KB 真机冷启动记录，本次不重复安装。此复验确认当前 HEAD 仍生成相同静态工件，不增加新的设备运行证据；产品仍未正式签名，LGE AN10 只有 4 KB 页，16 KB 系统运行仍未验收。

## 2026-11-23 当前 HEAD 49c2e7a Release 复建与 4 KB 隔离冷启动

- **基线与构建：**当前 `main` HEAD `49c2e7a329b428e653d0ea950d83f7ee06d4503c`；主 App arm64 Release APK/AAB 均以 `--no-pub` 重建通过。`pubspec.lock` SHA-256 保持 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`，没有触发依赖解析或改写。
- **主 App 工件：**APK SHA-256 `57085584c575dca996fe2d7b943f0203d367aa61e434a665b9222e7716c08781`（27,845,236 bytes），AAB SHA-256 `11793d510080345edef6435bcbe1b23c78e86c1d0cf935b87732448351121f5b`（25,572,344 bytes）。包名 `io.github.guog962464.aggregate`、versionCode 8/versionName 0.3.7、minSdk 24、targetSdk 36、arm64 only。两个产品工件均未签名；SHA-256 与上一条已验收工件完全一致。
- **静态 16 KB 门禁：**APK `zipalign -c -P 16 4` 通过；APK/AAB CRC 均通过，各含 7 个 arm64 ELF、21 个 `PT_LOAD`，NDK r28.2.13676358 `llvm-readelf` 检查的全部段 `p_align >= 0x4000` 且 file offset/virtual address 对 16 KB 同余。Bundletool 1.18.3（JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`）`validate` 通过，AAB 配置为 `PAGE_ALIGNMENT_16K`。未包含 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm `node_modules`。
- **4 KB 真机冷启动：**以 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true` 构建 `.integration` Release APK，SHA-256 `6dad15ca06c149adea50e9d39389baa3659ccdf672a889585558cd42e42779c8`，由 Android Debug test signer 证书 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832` 签名；v2 验签和 APK 16 KB zipalign 通过。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上冷启动返回 `Status: ok`、`LaunchState: COLD`、`WaitTime: 1,454 ms`；`MainActivity` 成为 top-resumed，等待 2 秒后 PID `28712` 仍存活。
- **清理与范围：**`.integration` Release 包已卸载，普通 `io.github.guog962464.aggregate` 包仍安装，手机回到 HONOR Launcher；ADB reverse 为空，Mac Host `47321/47322` 无 listener。没有运行无障碍/TalkBack 或启动 NodeProbe/testnode。此项是当前 APK/AAB 静态门禁和 4 KB 测试签名 Release 冷启动，不代表正式签名、签名升级、16 KB 系统运行或生产 CLI/账号业务通过。

## 2026-11-23 isolated test-signed Release version 8-to-9 upgrade on 4 KB device

- **Artifacts:** Built isolated Debug APK with `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter build apk --debug --no-pub` and isolated Release APK with the same Gradle property plus `--build-number=9`. Both use applicationId `io.github.guog962464.aggregate.integration`, versionName `0.3.7`; Debug is versionCode 8 and Release is versionCode 9. Debug APK SHA-256 `be7a4a3f9e50268d869c2fb25e38674e3c2d1068526a51a5ab379a9613e51981`; Release APK SHA-256 `aa504e06ddb15ec60f3ad19a7bf7a1be2e2a1a5aaa337766e491d06dfd2b01ef`. `apksigner verify --print-certs` returned the same test certificate SHA-256 for both: `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`.
- **Upgrade and launch:** On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, `adb install` of Debug returned `Success`; Package Manager recorded `firstInstallTime=2026-11-23 22:35:43`, versionCode 8. `adb install -r` of the higher-version Release returned `Success`; the same `firstInstallTime` remained and Package Manager reported versionCode 9. Release cold start returned `Status: ok`, `LaunchState: COLD`; `MainActivity` became top-resumed and AndroidRuntime had no matching crash log.
- **Cleanup and scope:** Force-stopped and uninstalled only `.integration`; ordinary `io.github.guog962464.aggregate` remained installed, ADB reverse was empty, and the phone returned to HONOR Launcher. This proves a real-device version 8→9 update with the Android Debug test certificate. It does not verify an official product signing key, update from a previously published production certificate, 16 KB device execution, or persisted user-data sentinel behavior. Formal signing and production upgrade remain release gates.

## 2026-11-23 Android formal signing configuration recheck

- At current `main` (`3b5e0f0` plus documentation-only commits), `app/android/app/build.gradle.kts` assigns the Android Debug test signer only when `aggregateIsolatedIntegration=true`; the product Release build remains unsigned until a separately managed production signing configuration is supplied.
- Read-only inspection found no `key.properties`, JKS, or keystore file under `app/android`. No release key was created, opened, copied, or added to the repository. Thus an official product-signed artifact and upgrade from its production certificate cannot be verified in this environment; prior test-signed v8→v9 evidence remains limited to the isolated package.


## 2026-11-24 当前 HEAD 952d87e Release 重建与 4 KB 隔离冷启动

- **基线与构建：**源代码基线为 main HEAD 952d87e56adc1193495aea4eca713d4fc4c4279e。主 App arm64 Release APK 与 AAB 使用 Flutter --no-pub 构建，均成功；pubspec.lock SHA-256 保持 9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500。aapt 确认包名 io.github.guog962464.aggregate、versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36、arm64 only。
- **产品工件：**APK 为 27,845,236 bytes，SHA-256 ff6e681c9c5bd554b26434ceaa6e2d6ea2d5960107f26030b0eaab2748706e20；AAB 为 25,570,163 bytes，SHA-256 e2f080c0b33c07021e248b93bcc0a992ed1feb7e9936411e9fa2c0aa83ce443b。APK 与 AAB 均有 7 个 arm64 原生库，不含 NodeProbe、NodeBridge、libnode.so、nodejs-mobile 或 npm node_modules。产品 APK/AAB 未签名，apksigner 对产品 APK 的缺签名结果符合当前配置。
- **静态 16 KB 检查：**Build Tools 36.0.0 zipalign -c -P 16 4 通过；APK/AAB ZIP CRC 均通过。NDK 28.2.13676358 llvm-readelf 检查两个工件各自的 7 个库，共 21 个 PT_LOAD，所有段满足 p_align 至少 0x4000 且文件偏移与虚拟地址对 16 KB 同余，异常数为 0。Bundletool 1.18.3 JAR SHA-256 为 a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29；validate 通过，AAB 配置为 PAGE_ALIGNMENT_16K。
- **4 KB 真机启动：**隔离 applicationId io.github.guog962464.aggregate.integration 的 Release APK SHA-256 为 d81ee6c95148cf8c3ad1dc51bb2cc30f4695e3ba4f4aced332b9339ad47789c7，使用 Android Debug test signer（证书 SHA-256 55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832），验签及 16 KB zipalign 通过。LGE AN10 / Android 15 / API 35 / arm64 / PAGE_SIZE=4096 上，冷启动返回 Status: ok、LaunchState: COLD；MainActivity resumed，进程 PID 30095 在约 3,078 ms 后仍存活。隔离包随后已卸载；普通 Aggregate 包保留安装，ADB reverse 为空。
- **范围：**本项更新当前 HEAD 的 Release 静态工件证据并补充 4 KB 测试签名隔离包冷启动。它不表示正式签名/签名升级、16 KB 系统实机、production Host、CLI 或真实账号音乐链路通过；无障碍/TalkBack 测试按用户决定不纳入。此次未启动 NodeProbe/testnode。

## 2026-11-24 当前 HEAD 36d0bff Release 重建与 4 KB 隔离冷启动

- **基线与依赖：**在 detached worktree `/private/tmp/aggregate-a8-head-build` 对提交 `36d0bffff56b7d6b52cc7946fb35259391d18546` 执行验收。依赖通过 `flutter pub get --offline` 按当前工作区锁定版本恢复，隔离 worktree 的 `pubspec.lock` 与当前工作区文件逐字比较一致；后续 build 使用 `--no-pub`。该提交包含 A5 Mac Host Dart 代码变更，当前构建产物哈希与 952d87e 记录不同；此项对当前 HEAD 重建并复验，不将 hash 差异单独归因于代码或构建非确定性。
- **产品 Release 工件：**`flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 均通过。APK SHA-256 `d8f72bf165ea21997e7694d50fc73c62321558958f0d2ca32d5cf0a2690c06c2`、27,845,236 bytes；AAB SHA-256 `796e46b28ea56ca37a0780fef4d8da80f512e6fde9f94c8fc17d4e2aaa188593`、25,570,168 bytes。包名 `io.github.guog962464.aggregate`，versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36，仅 arm64-v8a。
- **静态发布门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；APK/AAB ZIP CRC 均通过。每个工件含 7 个 arm64 原生库，各自 21 个 `PT_LOAD` 全部满足 `p_align >= 0x4000`，file offset 与 virtual address 对 16 KB 同余。官方 Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`，`validate` 通过，AAB 配置为 `PAGE_ALIGNMENT_16K`。两件产品工件均未签名；APK `apksigner verify` 不通过且 AAB 无签名条目。没有 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm 载荷。
- **当前 HEAD 4 KB 真机冷启动：**同一提交以 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter build apk --release --no-pub --target-platform android-arm64 --build-number=9` 生成隔离 test-signed APK；SHA-256 `15bccba58f8548c17473e03f6205cf28d89d4f53bb715adc60f3d9e14f165bb2`、27,853,440 bytes，包名 `io.github.guog962464.aggregate.integration`，versionCode 9，证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。zipalign 与 `apksigner` v2 验证通过。在 LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上冷启动 `Status: ok`、`LaunchState: COLD`、`WaitTime: 1686 ms`；2 秒后 PID 11356 仍存活，`MainActivity` 为 top-resumed，按 PID 过滤的 logcat 没有 Flutter error/fatal exception。隔离包卸载后，普通 `io.github.guog962464.aggregate` 仍安装，PID 11980 与其 `MainActivity` 恢复为 top-resumed，ADB reverse 为空。
- **未关闭的发布条件：**没有 16 KB 真机，也没有正式 Android 签名身份；静态 16 KB 结构和 4 KB 真机冷启动不证明 16 KB 系统运行兼容。A3.6 许可/来源闭包、法律审查及 A5 production Host Keychain/RPC/音乐业务也仍开放。未运行 NodeProbe/testnode 或无障碍测试。

## 2026-11-24 b8cdfea A8 产品源码与锁文件延续核对

- **核对范围：**核对时 HEAD `b8cdfea57ee115978ac89bff82d6d0e438a6df59` 与已完成 Release/4 KB 冷启动验证的提交 `36d0bffff56b7d6b52cc7946fb35259391d18546` 之间，提交差异只有文档。两个提交的 `app/` tree SHA-1 均为 `98813a338ce3267e412e88696b49ece9cc756a26`；根 `pubspec.lock` blob SHA-1 均为 `abf71868c5c521aae60eb060a422506034c6bf27`。
- **结论修订：**提交树中的 `app/` 与锁文件相同，只能证明提交内容相同。36d0bff 构建记录称临时工作树经离线恢复后锁文件匹配共享工作区锁；这没有独立证明构建使用的是提交树里的锁文件。下方 2026-11-24 A8 复核显示，严格使用当前提交锁文件会失败，因此旧工件证据仅按相同 app 源码延续，不能据此声称已按提交锁文件复现。
- **边界：**这只确认提交间产品源码/锁文件未变化，不增加 16 KB 真机、正式签名/签名升级、生产 Host 或真实 CLI/网易云业务证据。未运行 NodeProbe/testnode 或无障碍测试。

## 2026-11-24 当前 HEAD fac0ef7 Release 重建与 4 KB 隔离冷启动

- **基线与依赖锁：**从 `a497300e866cd4284db818cee6815faec998176b` 的 detached worktree 构建；当前 HEAD `fac0ef704c2a128e7d857b5f6a05e3510e1ddf84` 到该提交只有文档差异，`app/` tree 均为 `98813a338ce3267e412e88696b49ece9cc756a26`。提交根锁文件 SHA-1 为 `abf71868c5c521aae60eb060a422506034c6bf27`、SHA-256 为 `99cd95094ec9627f44758881fc1bd4853982acdce7efd6dc6980bda78f5333c8`。在临时 worktree 对它运行 `flutter pub get --offline --enforce-lockfile` 失败（退出码 65），pub 报告有 106 个依赖需要变化。普通 `flutter pub get --offline` 成功并生成 SHA-256 `71a41ca6d88b667886ebf2055a1d03ad8e4759ab3528adae426d1fa744c6a52a` 的临时根锁文件；例如 `cli_util` 0.6.0→0.6.1、`coverage` 1.16.0→1.16.1、`jni` 1.1.2→1.2.1、`jni_flutter` 1.0.4+1→1.1.0。产品和隔离测试构建随后使用该解析图并带 `--no-pub`。主工作区用户修改的根 `pubspec.lock`（SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`）未被改写或暂存。
- **产品 Release 工件：**arm64 APK/AAB Release 构建成功。APK SHA-256 `493b309a21a2a5ee66796f053df3e5004ec228c91cb6aed7b891c29339b6a877`，27,845,236 bytes；AAB SHA-256 `7b0127c17ac575e8dfd19c42a4b01bbceef3ab7d7a84925c653a967794f71e1b`，25,570,227 bytes。APK 包名 `io.github.guog962464.aggregate`、versionCode 8/versionName 0.3.7、minSdk 24、targetSdk 36、arm64 only。
- **静态发布门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 对产品 APK 通过，APK/AAB ZIP CRC 通过。每个产品工件含 7 个 arm64 原生库；NDK r28.2.13676358 检查的每个工件 21 个 `PT_LOAD` 全部满足 `p_align >= 0x4000` 且 file offset 与 virtual address 对 16 KB 同余。Bundletool 1.18.3（JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`）`validate` 通过，AAB 为 `PAGE_ALIGNMENT_16K`。产品 APK/AAB 均未签名；没有 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm 载荷。
- **4 KB 真机冷启动：**临时修改隔离构建变体后生成包名 `io.github.guog962464.aggregate.integration.a8check`、versionCode 10 的 test-signed arm64 Release APK，SHA-256 `e1e2ec27d0739a25149829fd7d7536dc88a2c4ae96522379e8fa58c4d2319fac`。Build Tools 36.0.0 `zipalign -c -P 16 4` 与 `apksigner verify` v2 均通过；测试证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，冷启动返回 `Status: ok`、`LaunchState: COLD`、`WaitTime: 794 ms`；等待约 2 秒后 PID `18955` 仍存活且 `MainActivity` 为 top-resumed，按 PID 筛查的 500 条 logcat 未发现 `E/flutter`、fatal exception 或 native fatal signal。
- **清理与范围：**只卸载本次创建的 `.integration.a8check`；普通 `io.github.guog962464.aggregate` 仍安装并恢复前台（PID `11980`），ADB reverse 为空。当前产品 app 源码的 Release 构建、16 KB 静态布局和 4 KB 测试签名冷启动已覆盖；严格按已提交锁文件复现仍未通过，需有明确归属的锁更新后再重跑。没有 16 KB 真机、正式签名、A3.6 来源/许可证闭包、production Host/RPC 或真实 CLI/音乐流程证据；未运行无障碍测试或 NodeProbe/testnode。
- **后续状态：**本节记录第一次离线解析工件。锁文件严格复现的当前结论、五项任务归属锁更新及其重建工件见下方 [标准 pub.dev 锁更新与 Release 最终复验](#2026-11-24-a8-标准-pubdev-锁更新与-release-最终复验)；后者取代本节“严格按已提交锁文件复现仍未通过”的当前状态。

## 2026-11-24 A8 标准 pub.dev 锁更新与 Release 最终复验

- **锁文件更新：**以原提交锁 SHA-1 `abf71868c5c521aae60eb060a422506034c6bf27` 为基线，保留 `https://pub.dev` source URL，仅更新 `objective_c` 9.6.3→9.6.4、`cli_util` 0.6.0→0.6.1、`coverage` 1.16.0→1.16.1、`jni` 1.1.2→1.2.1、`jni_flutter` 1.0.4+1→1.1.0。最终锁 SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 在隔离 worktree 成功，锁内容保持原哈希。当前主工作区用户修改的锁（SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`）原样保留且不进入本次暂存。
- **最终产品工件：**在 app tree `98813a338ce3267e412e88696b49ece9cc756a26` 上用上述锁执行 `flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 成功。APK 27,845,236 bytes，SHA-256 `ba4a855d3f7d6a7d8dfd99637290ab4f4aba2d2a4ba883c070456f0eca0109fa`；AAB 25,570,228 bytes，SHA-256 `a235860aaafcccc093137df7ef944a006c9ee5dd24c57fbde7bd3eab2dfcd03a`。包名 `io.github.guog962464.aggregate`，versionCode 8/versionName 0.3.7、minSdk 24、targetSdk 36、arm64 only；两件产品工件未签名。
- **最终静态检查：**APK `zipalign -c -P 16 4` 与 APK/AAB ZIP CRC 检查通过。两个工件各 7 个 arm64 原生库、21 个 `PT_LOAD`；NDK r28.2.13676358 `llvm-readobj` 检查的 42 段全部满足 `p_align >= 0x4000`，file offset 与 virtual address 对 16 KB 同余。Bundletool 1.18.3 `validate` 通过，AAB 配置为 `PAGE_ALIGNMENT_16K`。两件工件均无 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm `node_modules` 载荷。
- **最终 4 KB 真机冷启动：**使用同一锁构建独立 `.integration.a8check` test-signed Release APK，versionCode 10，大小 27,853,444 bytes，SHA-256 `6bdf809500967787cc6381600fe284e0b640247eca0a79a48d65e385e16dbcef`；`zipalign -c -P 16 4` 与 `apksigner verify` v2 通过，测试证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 冷启动 `Status: ok`、`LaunchState: COLD`、`WaitTime: 1,417 ms`；等待约 2 秒后 PID `22416` 存活且 Activity top-resumed，PID 日志筛查无 Flutter error 或 fatal signal。临时包随后卸载，普通 Aggregate 包 PID `11980` 恢复前台，ADB reverse 为空。
- **当前结论与发布门槛：**依赖锁已按当前解析结果更新并严格验证；产品 Release 构建、16 KB 静态布局和 4 KB test-signed 真机冷启动均通过。没有 16 KB 物理设备和正式签名身份；A3.6 来源/许可证闭包与法律审查、A5 production Host/只读 RPC、CLI/网易云真实业务仍开放。未运行无障碍测试或 NodeProbe/testnode。

## 2026-11-24 当前 HEAD 7c1fa64 Release 重建与 4 KB 隔离冷启动

- **基线与依赖：**从提交 `7c1fa64407218fb41cc0c7fda112f586c9328e8c` 的 detached worktree `/private/tmp/aggregate-a8-refresh-7c1fa64` 验收；当前 `app/` tree 为 `ca68074cdccb56bb1c0750233af43a5f725257d3`，提交内 `pubspec.lock` SHA-1 `2e26f7d400ccc288b9f6b1e82a3969963af1383f`、SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 通过，之后以 `--no-pub` 构建。主工作区未提交的 `pubspec.lock` 修改不属于该构建。
- **产品 Release 工件：**arm64 APK/AAB Release 构建通过。APK 27,845,300 bytes，SHA-256 `58af83fdf965fb48fa89d0a96119a21b2b5a3b462d4bab28d7470ce7fca27ecb`；AAB 25,581,824 bytes，SHA-256 `355e853f37e26fc238f0ff0060cfed14f91e5891e934d45be7eca251f5297ee1`。APK 包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36，仅 `arm64-v8a`。Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；APK/AAB ZIP CRC 通过；两个工件各含 7 个 arm64 DSO、21 个 `PT_LOAD`，全部满足 `p_align >= 0x4000` 且 file offset/virtual address 对 16 KB 同余。Bundletool 1.18.3 `validate` 通过，AAB 配置为 `PAGE_ALIGNMENT_16K`。产品 APK `apksigner verify` 未通过签名验证（Release 保持未签名），AAB 没有签名条目；两个工件均不包含 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm `node_modules` 载荷。
- **隔离 4 KB 真机冷启动：**只为验收临时将隔离 applicationId 后缀设为 `.integration.a8check`，没有修改提交源码。test-signed Release APK 为 27,853,508 bytes，SHA-256 `7452eca282d443a85a95c4be2746c4a0a2be888dc25b61233549bc1256274f96`，versionCode 10；签名证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。`apksigner verify` 与 16 KB zipalign 检查通过。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，`am start -W` 返回 `Status: ok`、`LaunchState: COLD`、`WaitTime: 1,629 ms`；约 2 秒后 PID `21680` 仍存活，`MainActivity` top-resumed，按进程过滤的日志没有 `FATAL EXCEPTION`、`Fatal signal`、`UnsatisfiedLinkError`、`FlutterError` 或 `AndroidRuntime` 错误。临时包已卸载，原前台 `hg.zp.mengnews/com.zjonline.xsb_main.MainActivity` 已恢复，ADB reverse 为空；未进入 testnode 或运行无障碍测试。
- **范围与门槛：**当前提交的 Flutter UI 源码已重新完成 Release 构建和 4 KB 真机冷启动；静态 16 KB 布局通过，但没有 16 KB 真机，不能宣称 16 KB 系统运行通过。正式签名/生产证书升级、A3.6 运行时来源与许可闭包/法律审查、A4 Node/npm/CLI 生产集成、A5 production Host/配对/RPC 与真实音乐业务仍未关闭；Release 产品工件不含 Node/npm 运行时。

## 2026-11-24 当前 HEAD 1d1f66c Flutter 静态分析与 UI 回归

- **源码与依赖：**在提交 `1d1f66c26e5cbea5d8855221af4b9a270cfab3dd` 的干净 detached worktree `/private/tmp/aggregate-a8-tests-1d1f66c` 执行；`app/` tree `ca68074cdccb56bb1c0750233af43a5f725257d3` 与上节 A8 Release/设备验收相同。严格 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功，隔离锁 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- **静态分析与测试：**`flutter analyze --no-pub` 返回 `No issues found`。`flutter test --no-pub test/glass_motion_test.dart test/android_theme_transition_test.dart test/android_mobile_navigation_test.dart --reporter expanded` 三个文件共 21 项全部通过，覆盖共享玻璃动效/主题过渡与 Android 手机导航回归；未运行无障碍/TalkBack 测试，也没有操作手机前台。
- **工作区隔离：**主工作区 `pubspec.lock` 仍为用户未提交的 SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`，本项未暂存。一次最初从主工作区执行的严格锁解析因该用户锁内容而拒绝解析；随后改在 detached worktree 按提交锁成功，主锁哈希复核未变。该结果不把用户锁或主工作区 `.dart_tool` 状态纳入验收。
- **范围：**这补充当前共享 Flutter UI 的静态分析和定向回归证据；不替代全量 Flutter suite、16 KB 真机、正式签名或 A3.6/A4/A5 的开放验收门槛。

## 2026-11-24 当前 HEAD 086c7aa A8 输入身份复核（11:43 Asia/Shanghai）

- **已提交产品输入：**当前 `HEAD:app` tree 为 `ca68074cdccb56bb1c0750233af43a5f725257d3`，与已完成 Flutter UI 检查及 Release/4 KB 验收的 `1d1f66c:app` tree 完全一致。当前 `HEAD:pubspec.lock` SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`，与 A8 Release/严格锁验证记录相同。
- **范围：**这只确认 A8 已提交源码和依赖锁身份未变化，因此既有 Release 静态检查与 4 KB 真机冷启动结果仍对应当前 HEAD；本次没有重建、重新安装或运行真机。主工作区未提交的测试文件与 `pubspec.lock` 修改不属于该产品输入，也未纳入本项结论。正式签名和 16 KB 真机门槛继续开放。

## 2026-11-24 app/test 非无障碍全量验收与 A5 Host 面板测试定位（11:44–11:51 Asia/Shanghai）

- **隔离与依赖：**在 detached worktree `/private/tmp/aggregate-a8-full-suite-20261124`（基线提交 `094c6a531a038013681186d2617928cf653e8b0a`）运行；`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功，使用提交锁。
- **A5 Host 面板测试：**全量首轮发现三个测试把语义标签当作可见文本查找、另有一个停机状态文案已变更。测试只改为查找 UI 实际显示的“连接向导”“轮换身份”“已停止”；产品代码和语义属性未改。`flutter test --no-pub test/mac_host_settings_panel_test.dart --reporter expanded` 5 项全部通过。
- **非无障碍全量结果：**第一次未过滤的 `flutter test` 自动发现了用户已排除的 `accessibility_test.dart` 并执行其中一项；这是本轮误纳入的越界测试，后续没有重跑。随后显式排除该文件运行 app 测试集；A5 面板修正前为 365 通过、8 失败，修正后为 **368 通过、5 失败**（退出码 1）。剩余 5 项全部为 `TargetPlatform.macOS` 的玻璃文本对比（2 项）、减弱动态效果下玻璃开关文字（1 项）和宽屏布局断言（2 项）；本次全量执行中没有 Android 目标测试失败。
- **范围与剩余项：**这不是全量 suite 通过。主工作区未提交的 `widget_test.dart`、玻璃对比测试与设计文件没有带入隔离 worktree；剩余 5 项未在本 Android 任务中改写。后续测试命令继续排除 `accessibility_test.dart`。本轮没有重建 APK/AAB、安装或操作手机；正式签名与 16 KB 真机门槛仍开放。

## 2026-11-24 当前 HEAD 9a7e50c A8 产品输入身份复核（11:55 Asia/Shanghai）

- **产品输入对照：**当前 `HEAD` 为 `9a7e50c0f07d37c009c95b16801acfad84eb18d3`。`app/lib`（tree `d0ebe510a651cd3d0e01c4465abfa98e0efe655b`）、`app/android`（tree `299e8a57fc45f8119dd0caa1b15b4fb3cc0a05f2`）、`app/pubspec.yaml`（blob `7a73244f5ce3c08e570eb9b92ced96a1bb3e69c7`）和根 `pubspec.lock`（SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`）均与 A8 Release/4 KB 验收基线 `094c6a5` 一致；根 `pubspec.yaml` 也未变。`094c6a5..HEAD` 在 `app/` 下唯一差异是 `app/test/mac_host_settings_panel_test.dart` 的测试查找修正，不影响 Android Release 构建输入。工作区未提交的 `pubspec.lock` 修改不属于已提交输入。
- **范围：**这仅确认已验收 Android 产品构建输入没有变化；本轮没有重新构建、运行测试、安装或操作手机。既有 Release 静态检查与 4 KB test-signed 冷启动证据可沿用到当前已提交产品输入。全量非无障碍 suite 仍有 5 个 macOS 目标失败；正式签名、16 KB 真机、A3.6 许可/来源闭包及 A5 production Host/配对/RPC 仍开放。

## 2026-11-24 当前 UI 测试输入的非无障碍全量复验（13:26 Asia/Shanghai）

- **隔离与输入：**在 detached worktree `/private/tmp/aggregate-a8-full-suite-20261124` 的提交 `094c6a531a038013681186d2617928cf653e8b0a` 复验，按已提交锁严格恢复依赖。`widget_test.dart` 和 `macos_dynamic_backdrop_text_contrast_test.dart` 从主工作区当前未提交版本复制到隔离 worktree；没有改写或暂存主工作区文件。为覆盖当前连续式设置页，对隔离副本中的旧 `Mac Host` 标签、旧 helper text、懒构建滚动及单视口逐标签 shader 截图定位作测试适配；`macos_reduce_motion_test.dart` 也仅在隔离 worktree 更新到当前 helper text。没有修改产品代码。
- **套件结果：**显式排除 `test/accessibility_test.dart` 后运行 66 个测试文件，**372 项通过、1 项失败**。A5 Host 面板测试及当前工作区改过的宽屏几何/标题断言通过；Android 目标用例没有失败。`macos_reduce_motion_test.dart` 的 live-switch 文案回归通过；玻璃按钮标签全尺寸/主题矩阵通过。
- **剩余失败：**仅 `macos_dynamic_backdrop_text_contrast_test.dart` 的 midpoint text halo 用例失败：macOS 800×600、暗色初始外观、shader phase `0.545` 的 appearance description 实测对比度 `4.428822014656451`，低于该用例 `4.5` 断言。保留阈值与实测失败，不将其改成通过。该项是 macOS 玻璃文本像素对比检查，不是 Android 目标失败；此次未运行 `accessibility_test.dart` 或 TalkBack 专项。
- **范围：**结果只覆盖当前用户测试文件的隔离副本、上述临时测试适配及提交产品代码；临时适配没有合入仓库。没有重新构建 APK/AAB、安装手机、启动 NodeProbe/testnode 或操作手机前台。A8 测试集仍有 1 个 macOS 目标失败；正式签名、16 KB 真机、A3.6 闭包和 A5 production Host/配对/RPC 仍开放。

## 2026-11-24 当前 HEAD a03e849 arm64 Release 重建与 16 KB 静态复核

- **源码和依赖：**在 detached worktree `aggregate-a8-current-a03e849` 的当前 HEAD `a03e8497eb8c237520c3b6cd6a86dbfd5ebf00c5` 运行 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile`，成功。提交内 `app/lib` tree `d0ebe510a651cd3d0e01c4465abfa98e0efe655b`、`app/android` tree `299e8a57fc45f8119dd0caa1b15b4fb3cc0a05f2`、`app/pubspec.yaml` blob `7a73244f5ce3c08e570eb9b92ced96a1bb3e69c7`、根 `pubspec.lock` SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` 与 4 KB 冷启动基线 `7c1fa64` 的产品构建输入相同；当前提交相对基线的差异不落在上述产品输入路径。
- **Release 工件：**`flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 均通过。APK 27,845,300 bytes，SHA-256 `417a51807a78093a79f091ce1f708d9a6e9b7ef036817c9dfc396675edaa6b88`；AAB 25,581,615 bytes，SHA-256 `d1a5996a56a563b4d9def156f65f4a3a8f80d93efae917372dcae04ae7c1bae8`。`aapt` 报包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、minSdk 24、targetSdk 36，仅 `arm64-v8a`。
- **静态门禁：**APK ZIP CRC 与 Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过，`dump config` 报 `PAGE_ALIGNMENT_16K`。APK/AAB 各含同样的 7 个 arm64 DSO；NDK r28.2.13676358 `llvm-readobj` 检查每件工件 21 个 `PT_LOAD`，共 42 段均有 `p_align >= 0x4000` 且 file offset/virtual address 对 16 KB 同余，最小对齐为 16 KB。两个 ZIP CRC 均通过，原生库 SHA-256 在 APK/AAB 间一致；没有 NodeProbe、NodeBridge、`libnode.so`、nodejs-mobile 或 npm 载荷。
- **发布与设备边界：**APK 的 `apksigner verify` 因缺失签名 manifest 而失败，AAB 没有签名块；两件产品工件均未签名。本轮未安装或操作手机。因为已验收的 `app/lib`、Android Gradle、包清单及锁文件与 `7c1fa64` 的 4 KB 冷启动输入一致，可沿用该次 4 KB 真机证据作为相同产品输入的验收记录；这不是本轮的新设备运行。没有 16 KB 真机，不声明 16 KB 系统实机通过。
- **范围：**此次只做隔离依赖恢复、arm64 Release 构建和静态工件检查；未运行测试、安装手机包、正式签名或 Node/npm 产品验证。隔离工件/worktree 在记录前清理；主工作区用户测试、设计及锁文件改动未带入。

## 2026-11-26 当前 main 1658785 A8 产品输入延续复核

- **输入身份：**当前已提交 HEAD `1658785466a575bea811ea2f15b6ca71ec9c4351` 与 A8 Release/静态基线 `a03e8497eb8c237520c3b6cd6a86dbfd5ebf00c5` 的 `app/lib` tree（`d0ebe510a651cd3d0e01c4465abfa98e0efe655b`）、`app/android` tree（`299e8a57fc45f8119dd0caa1b15b4fb3cc0a05f2`）、`app/pubspec.yaml` blob（`7a73244f5ce3c08e570eb9b92ced96a1bb3e69c7`）及提交内 `pubspec.lock` blob 完全一致，锁 SHA-256 仍为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- **适用证据：**因此 `a03e849` 的 arm64 APK/AAB 构建、zipalign/Bundletool/42 个 PT_LOAD 静态 16 KB 检查及 `7c1fa64` 同一产品输入的 4 KB 冷启动记录仍适用于当前已提交产品输入。本轮只做 tree/blob 身份比较，没有重建 Release 工件、重跑静态工具或安装手机。
- **工作区与发布边界：**当前工作树未提交的 `pubspec.lock`、UI 测试和设计文件不属于该结论。APK/AAB 仍未正式签名；没有 16 KB 实体设备，故仍无 16 KB 系统实机运行证据。该条只更新已提交产品输入的延续关系。

## 2026-11-26 当前 HEAD `fca0102` A8 Release 与 4 KB 真机复验（18:21 Asia/Shanghai）

- **输入身份与隔离：**在 detached worktree `/private/tmp/aggregate-a8-head-2b288c3` 对提交 `2b288c36b8468219251b6f3e023945b385e0b9b2` 执行构建和设备验收。当前 HEAD `fca0102` 相对该提交只增加 macOS UI 验收文档；`app/lib` tree `6d5333503d4b7a0c2c9acfa8ac07d40c9321b4f4`、`app/android` tree `299e8a57fc45f8119dd0caa1b15b4fb3cc0a05f2`、`app/pubspec.yaml` blob `7a73244f5ce3c08e570eb9b92ced96a1bb3e69c7` 与提交锁 blob `2e26f7d400ccc288b9f6b1e82a3969963af1383f` 均对应本次构建输入。使用 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功，隔离 worktree 锁文件未变化。主工作区未提交的 lock、测试与设计文件未纳入，也未修改。
- **静态检查与定向回归：**`flutter analyze --no-pub` 通过，输出 `No issues found`；`flutter test --no-pub test/action_editor_test.dart` 的 5 项全部通过。本轮没有运行无障碍/TalkBack 测试。
- **Release 工件：**arm64 产品 APK/AAB Release 构建通过。未签名 APK SHA-256 `ee9c08d1f8f83724c14ff20673433d1349c9a6fe0f89c1e385de5154d06e4dba`；未签名 AAB SHA-256 `e5d6c06c3c0d7f9e0193201190a85ad0c0fe2b1c0a9ca9f453696738209db7fd`。APK `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过且报告 `PAGE_ALIGNMENT_16K`。APK/AAB 的 7 个 arm64 原生库逐一相同，21 个 `PT_LOAD` 均满足 16 KB 对齐与地址同余要求。产品工件保持未签名，不能视作可发布签名包。
- **4 KB 真机冷启动：**仅为集成验收构建本地 debug key 签名的 `.integration` Release 包（证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`），安装到 LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 真机。启动后进程 PID `10203` 存活，`MainActivity` 为 top-resumed，日志未见 `FATAL EXCEPTION` 或 `AndroidRuntime` 崩溃。验收后已卸载隔离包、确认 ADB reverse 为空，并恢复原新闻 App 前台；未进入 testnode/NodeProbe，也未操作无障碍功能。
- **范围与发布门槛：**这是 arm64 Release 构建、16 KB 二进制静态布局检查和 4 KB 设备冷启动证据；没有 16 KB 真机，不能宣称 16 KB 系统运行通过。正式签名、A3.6 受维护运行时的来源/许可闭包、A4 Node/npm/CLI 生产集成，以及 A5 production Host 完整业务闭环仍未完成。

## 2026-11-26 当前 HEAD `64e6a0d` 非无障碍 app/test 全量回归（18:35 Asia/Shanghai）

- **输入与范围：**在隔离 worktree `/private/tmp/aggregate-a8-head-2b288c3` 的 `2b288c3` 源码上运行；当前 `64e6a0d` 相对该基线的应用代码、测试、Android 工程、pubspec 与提交锁均未变化。测试针对 `app/test` 下 67 个文件排除 `accessibility_test.dart` 后的 66 个文件；主工作区未提交测试和锁文件没有纳入，也没有修改。
- **结果：**`find test -type f -name '*_test.dart' ! -name accessibility_test.dart -print0 | xargs -0 flutter test --no-pub --reporter expanded` 结束为 **370 项通过、5 项失败**。5 项均为 `TargetPlatform.macOS`：玻璃按钮标签对比度、玻璃文本 halo 对比度、减弱动态效果下切换玻璃开关后的文本检查（`StateError: No element`）、v3.5 macOS 工作区几何、宽屏主页面布局。其他用例通过；本轮未运行无障碍/TalkBack 测试，也未操作手机或生产 Host。
- **验收范围：**这补充了当前已提交 Flutter 测试集的完整非无障碍结果，不能称为全套测试通过。失败均来自 macOS 目标；Android 适配的 Release/4 KB 证据见上一节。用户工作区里的 UI 测试更改仍未提交，不能混入本次结论。正式签名、16 KB 真机、A3.6/A4/A5 发布与业务门槛继续开放。

## 2026-11-26 当前 HEAD `5eba508` A8 输入连续性复核

- **输入身份：**当前 HEAD `5eba508b48278dd4dd1299abd510380417dfe69b` 与测试/构建基线 `2b288c3` 的 `app/lib` tree `6d5333503d4b7a0c2c9acfa8ac07d40c9321b4f4`、`app/android` tree `299e8a57fc45f8119dd0caa1b15b4fb3cc0a05f2`、`app/pubspec.yaml` blob `7a73244f5ce3c08e570eb9b92ced96a1bb3e69c7`、`app/test` 及 `pubspec.lock` blob `2e26f7d400ccc288b9f6b1e82a3969963af1383f` 完全一致。`2b288c3..HEAD` 的这些路径无差异，期间新增提交只涉及文档。
- **证据沿用范围：**因此前两节 arm64 Release/16 KB 静态检查、LGE AN10 4 KB 冷启动与非无障碍 app/test 结果对应当前已提交应用输入。本次只做路径/tree/blob 身份比较，没有重建或重跑测试。主工作区未提交的 macOS 测试和 lock 更改不包括在内。

## 2026-11-26 当前 HEAD `452ffb0` A8 输入延续与非无障碍套件复验

- **产品输入身份：**当前 HEAD `452ffb0dfd1dddfcb8fd8c52ba8f750efd38fa76` 的 `app/lib` tree `cd9b68db3cc4ce08a6cc0d49158c20c73a82ebde`、`app/android` tree `299e8a57fc45f8119dd0caa1b15b4fb3cc0a05f2`、`app/pubspec.yaml` blob `7a73244f5ce3c08e570eb9b92ced96a1bb3e69c7` 与根 `pubspec.lock` blob `2e26f7d400ccc288b9f6b1e82a3969963af1383f` 均与 Release/4 KB 验收基线 `25b405e` 相同；`25b405e..452ffb0` 没有 Android 产品代码、Gradle、manifest、pubspec 或锁文件变化。故 `25b405e` 的产品 APK/AAB（SHA-256 分别为 `3ab47d6ba74c9f7a8507f92cc6660e55a7567a46a7be684205d19ba6c5ca3d0c`、`f4c5fe7c1cad25c4e2fa6eedc3df83ac04356a07d7f721b2fdb605e4fe57b71d`）、16 KB ELF/ZIP 静态检查与 `.integration` 4 KB 真机冷启动证据仍适用于当前已提交 Android 产品输入；本节没有重新构建或安装手机包。
- **当前非无障碍测试：**在提交 `452ffb0` 的隔离 worktree 排除 `test/accessibility_test.dart` 后运行 `app/test` 全集，**373 项通过、4 项失败**。失败包括一项玻璃 halo 对比阈值断言、`macos_reduce_motion_test.dart` 中 live glass switch 文案 `StateError: No element`、`widget_test.dart` 中 macOS 工作区期望宽度 299 实测 280，以及宽屏主页面断言。后三项明确使用 macOS 目标；halo 阈值项是共享 GlassSceneFrame 检查。结果不标记为全绿，也没有将 macOS 用户测试改动带入。
- **边界：**本轮不运行 accessibility/TalkBack 测试，不操作手机或 NodeProbe/testnode。产品 APK/AAB 仍未正式签名；没有 16 KB 真机，不能声明 16 KB 系统运行通过。A3.6 来源/许可闭包与 A5 production Host/配对/RPC 继续开放。工作区未提交的 UI 测试、设计文件及 `pubspec.lock` 改动均不属于本记录。

## 2026-11-26 当前 HEAD `9b7c310` A8 Release 与 4 KB 真机复验

- **输入与隔离：**当前 HEAD `9b7c310c3f7675c96b1d3a8ff6bc6dd20a3e4ceb` 相对 `fca0102` 已有共享 Dart/UI 文件更新，因此在 detached worktree `/tmp/aggregate-a8-current-9b7c310` 按当前提交重新构建。`flutter pub get --enforce-lockfile` 成功，根锁 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；主工作区未提交的 UI 测试、设计文件与 lock 修改没有纳入。
- **产品工件：**arm64 APK/AAB Release 构建成功，包名 `io.github.guog962464.aggregate`、versionCode 8/versionName 0.3.7、compileSdk 36。APK SHA-256 `fd44e474251543d3ca1bbd81b8f8da05e8a8bb6be2fee79625fa56be250b84ba`；AAB SHA-256 `54d21264ff2d2e693d9ff1dc69d4c5325386ea9e83e15bc049a58e1698920c71`。产品 APK 未签名（`apksigner verify` 返回 `DOES NOT VERIFY`），不视作可发布签名包。
- **16 KB 静态门禁：**Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；Bundletool 1.18.3 `validate` 通过，`dump config` 报告 `PAGE_ALIGNMENT_16K`。APK/AAB 各有 7 个 arm64 `.so`，各自全部 21 个 `PT_LOAD` 最小 `p_align=16384`，文件偏移与虚拟地址对 16 KB 同余；ZIP CRC 检查通过。产品工件不含 NodeProbe、NodeBridge、`libnode.so` 或 npm 载荷。
- **4 KB 冷启动：**从同一源码构建 `.integration` test-signed Release APK，APK SHA-256 `809389cdf0e953358b12829afa259a4c50c6b79aaa05ba1eaee51fe1d13bde5b`，测试签名证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`；`run_android_release_cold_start.py` 报 `Status: ok`、`LaunchState: COLD`，`MainActivity` 为 resumed，PID `16333` 存活，`WaitTime=1636 ms`。验收脚本已 force-stop 并卸载仅供本轮使用的 `.integration` 包；普通 Aggregate 包安装状态未改变。完成后设备回到系统 Launcher，ADB reverse 为空；未启动 NodeProbe/testnode。
- **代码检查与边界：**`flutter test --no-pub test/connection_setup_target_test.dart` 6/6 通过，`flutter analyze --no-pub` 无问题。无障碍/TalkBack 测试按用户要求排除。没有 16 KB 真机，不能由静态布局推断 16 KB 系统运行通过；产品正式签名、A3.6/A4 运行时发布资格、A5 production Host 和 A6 真实账号/播放闭环仍是发布门槛。

## 2026-11-26 当前 Android Host WSS 安全复扫与单帧修复

- **范围：**Codex Security Standard 只读扫描 `app/`，基线提交 `dcdb1968c043fab9b784cf68bb6aee2189bc792e`，扫描 ID `825e1492-7867-4870-be4e-8052a43d22a5`。当前主线 `4449092994ecd3a3441efa3481472a3fd5e9918f` 相对该基线只修改了 `docs/macos-glass-ui/` 文件，`app/` 输入未改变，因此该发现仍适用于当前 App 源码。扫描没有执行 App、设备、攻击流量或外部服务。
- **发现：低严重度 / 高置信度 CWE-400。**`app/lib/platform/android/android_host_pairing_client.dart:287-292` 的 Android `WebSocket.connect` 没设置 `maxPayloadLength`；当前 Dart 默认上限接近 `int` 最大值。用户扫描攻击者控制的邀请并开始配对后，固定私有 IPv4 WSS 端点可发送超大帧，在 JSON 解码前消耗 App 进程内存并导致崩溃。Mac Host 的 1 MiB 入站上限约束服务端收到的数据，不会限制恶意服务端发给 Android 客户端的出站帧。
- **修复：**共享 WSS 协议新增 `hostWssMaxFrameBytes=1 MiB`；Mac Host 继续使用该同一值限制入站帧，Android `WebSocket.connect` 也设置 `maxPayloadLength`。超限时不把消息交付给上层，既有 TLS pin、子协议、超时及合法 RPC 路径保持不变。
- **验证：**先在未修代码上运行回归用例，合法小帧通过，1 MiB+1 的文本和二进制帧均被交付，测试按预期失败；修复后 `flutter test --no-pub test/android_host_socket_connector_test.dart test/android_host_pairing_client_test.dart` 15/15、`flutter test --no-pub test/host_wss_transport_test.dart test/host_rpc_protocol_test.dart test/android_host_setup_wss_e2e_test.dart` 28/28 通过。覆盖小帧、恰好 1 MiB、超限文本及超限二进制。四个修改/新增 Dart 文件的 `dart analyze` 通过。全量 `flutter analyze --no-pub` 报两个 `avoid_print` info，均位于用户未跟踪文件 `app/lib/preview/ui53_keyboard_probe_main.dart`，没有修改该文件。
- **当时剩余边界：**该次单帧修复没有限制分片消息的总长度。后续处理见“WSS 分片边界闭合”小节。尚无 16 KB 实机，正式签名、生产 Host 与真实音乐链路仍开放。
- **报告：**原始只读扫描报告保留于 `/Users/guo/.codex/state/plugins/codex-security/scans/aggregate-security-dcdb1968/unversioned_20261126T142508Z_tqynfyj3/report.md`。该扫描没有运行 App、设备、攻击流量或外部服务。

## 2026-11-26 WSS 分片边界闭合

- **SDK 行为：**Dart 3.13.7 的 `maxPayloadLength` 检查逐帧执行；非最终数据帧会累积到 `BytesBuilder`，解码器没有跨帧消息总量限制。控制帧与分片消息共用该 builder，因此任意分片还可能影响同一消息的内容。只设置 `maxPayloadLength` 不足以限制总分配。
- **实现策略：**新增共享 `HostWssFrameGuardSocket`，在 Dart WebSocket 解码器读取前解析帧头，要求 FIN、无 RSV 扩展位、正确的 client/server mask、合法控制帧，并对每个数据帧应用 1 MiB 上限。Host WSS 业务消息现在要求单一未压缩数据帧；分片文本和二进制消息会在载荷转交前关闭连接。Android 侧保留证书 pin、TLS 有效期/目标校验、HTTP 101/`Sec-WebSocket-Accept`/子协议校验、禁用重定向与压缩；Mac Host 继续先校验原有 Upgrade/路径/Origin/子协议/连接配额，再进行受限升级。`WebSocket.fromUpgradedSocket` 的 `maxPayloadLength` 仍作为第二层检查。
- **兼容约束：**RFC 6455 允许把一条消息拆成多个帧；本项目 Host WSS 现在明确收紧为每条文本/二进制消息一个完整帧。当前 Dart 客户端和 Host 服务都按 `WebSocket.add` 逐条发送完整 RPC 消息，互通回归通过。未来若加入会主动分片的第三方 WSS 对端，必须先实现有界的分片重组器再放宽策略。
- **验证：**`flutter test --no-pub test/android_host_socket_connector_test.dart test/android_host_pairing_client_test.dart test/host_wss_transport_test.dart test/host_rpc_protocol_test.dart test/android_host_setup_wss_e2e_test.dart` 49/49 通过；覆盖小帧、1 MiB 边界、超限文本/二进制、错误 `Sec-WebSocket-Accept`、错误子协议、TLS pin 不匹配、Android 收到分片、Mac Host 收到分片、配对与只读/设置 RPC。六个修改 Dart 文件的格式检查和定向 `dart analyze` 通过；`flutter analyze --no-pub` 无问题；`flutter build apk --debug --no-pub` 成功。
- **实机边界：**本次 WSS 原始帧回归在本机 loopback TLS 上运行，未安装或操作手机。4 KB 真机已有此前的冷启动/运行时证据，本次没有重新测真机 WSS；没有 16 KB 页设备，不能据此声称 16 KB 系统运行通过。A5 production Host/配对、正式签名与真实音乐链路仍开放。

## 2026-11-26 当前 HEAD `d8c82b0` Release 静态与 4 KB 真机复验

- **输入与隔离：**在 detached worktree `/tmp/aggregate-a8-current-d8c82b0` 验证提交 `d8c82b03ba7315266cba81a47856d56679d39854`，主工作区 UI 测试、设计文件、`pubspec.lock` 和失败工件均未进入构建。默认 Pub mirror 下 `flutter pub get --enforce-lockfile` 试图重解析并拒绝已提交锁；显式 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功，锁 SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- **产品 Release 工件：**arm64 APK/AAB 分别由 `flutter build apk --release --no-pub --target-platform android-arm64` 与 `flutter build appbundle --release --no-pub --target-platform android-arm64` 构建成功。APK 27,845,300 bytes、SHA-256 `337448549b75a4cc3ddd3a8cd68ac85cec5ab7840604d6568cdfe72c991c969b`；AAB 25,578,143 bytes、SHA-256 `e6649b6b7b9d2518296161ac469a383502fe7f4a310c1b74b678eb7912f7ff84`。aapt 报告 `io.github.guog962464.aggregate`、versionCode 8/versionName 0.3.7、minSdk 24、target/compileSdk 36、arm64-v8a。
- **静态 16 KB 门禁：**Build Tools 36.0.0 对 APK 执行 `zipalign -c -P 16 4` 通过。APK/AAB ZIP CRC 通过，各含 7 个 arm64 `.so` 和 21 个 `PT_LOAD`；NDK r28.2.13676358 检查的段最小 `p_align=16384`，file offset 与 virtual address 对 16 KB 同余。官方 Bundletool 1.18.3（SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`）`validate` 通过，AAB `dump config` 为 `PAGE_ALIGNMENT_16K`。两个产品包均不含 NodeProbe、NodeBridge、`libnode.so` 或 npm `node_modules`；产品 APK 的 `apksigner verify` 为 `DOES NOT VERIFY`，AAB 无签名条目，不能作为正式签名发布包。
- **4 KB 真机冷启动：**以 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter build apk --release --no-pub --target-platform android-arm64 --build-number=10` 构建隔离包 `io.github.guog962464.aggregate.integration`，versionCode 10，大小 27,853,504 bytes、SHA-256 `7c4222356a10096ec66950b63f01528652dbf92a7dd89f7f0184fb5e66232a44`；测试证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`，APK v2 签名与 16 KB zipalign 检查通过。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上 runner 返回 `Status: ok`、`LaunchState: COLD`、`WaitTime: 1216 ms`；3 秒检查时进程 PID `29289` 存活且 `MainActivity` resumed。runner 仅卸载本轮 `.integration` 包；之后手机回到 HONOR Launcher，ADB reverse 列表为空。运行后普通 `io.github.guog962464.aggregate` 未安装；运行前未检查其安装状态，因此不推断其此前状态。
- **源码验收与边界：**以提交锁在同一 worktree 重新运行 WSS connector、pairing、Host transport、RPC 与 WSS e2e 5 组测试，49/49 通过；`flutter analyze --no-pub` 无问题。此次真机只验证 4 KB 页冷启动，不验证 WSS 局域网、生产 Host、正式签名升级、音乐账号/播放或 16 KB 页运行。16 KB 实机与正式签名身份仍是 A8 发布门槛；A3.6/A4 产品运行时资格、A5 当前 production Host/配对/RPC、A6 音乐闭环仍开放。

## 2026-11-27 当前 HEAD `7b0ea25` A8 Release 静态与 4 KB 真机复验

- **输入与隔离：**在 detached worktree `/private/tmp/aggregate-a8-current-7b0ea25` 验证提交 `7b0ea256a6e14f94c815ed1d354d84ef1bd7ae62`，未包含主工作区未提交的 macOS UI、测试、设计文件和 `pubspec.lock`。该提交相对 `d8c82b0` 的 Android 构建输入没有变化；共享 Flutter 代码唯一变化是 `settings_page.dart` 中只供 macOS `_buildMacSettings` 使用的外观开关标定，Android 仍走 `_buildStandardSettings`。`PUB_HOSTED_URL=https://pub.dev dart pub get --enforce-lockfile` 成功，提交锁 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` 且未改变。
- **源码回归：**`flutter analyze --no-pub` 无问题；当前提交重跑 WSS connector、pairing、Host transport、RPC 与 WSS e2e 五组定向测试，49/49 通过。
- **产品 Release：**arm64 APK/AAB 构建成功，分别为 20,578,499 bytes / SHA-256 `0da1424ea7df75ad9ca4dfbe82f65ff39fd248a1f758dc568107a03524b0aa09` 与 20,091,474 bytes / SHA-256 `eb34bd583a22b0b3274198fa8321b05823281e9e4187eba985807dda5341659a`。包名 `io.github.guog962464.aggregate`，versionCode 8/versionName 0.3.7，minSdk 24、target/compileSdk 36。两包 ZIP CRC 通过；APK `zipalign -c -P 16 4` 通过；NDK r28.2.13676358 `llvm-readelf` 对 APK 与 AAB 的 3 个 arm64 `.so`、共 9 个 `PT_LOAD` 分别核验通过，最小 `p_align=16384` 且 offset 与 virtual address 对 16 KB 同余。Bundletool 1.18.3 `validate` 通过，AAB `dump config` 为 `PAGE_ALIGNMENT_16K`。两包均不含 NodeProbe、NodeBridge、`libnode.so`、npm CLI 或 `node_modules`。产品 APK `apksigner verify` 报 `DOES NOT VERIFY`，AAB 没有签名条目；二者都不是正式签名发布包。
- **4 KB 真机冷启动：**隔离 test-signed `.integration` Release APK SHA-256 `229776a326fab8817f1e9348a962cfbf59935bd85449966ab11008f9eaabf869`，versionCode 10，Android Debug test signer 证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`；v2 验签及 16 KB zipalign 通过。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，`run_android_release_cold_start.py` 返回 `Status: ok`、`LaunchState: COLD`、`WaitTime: 727 ms`；3 秒后 PID `11799` 存活且 `MainActivity` resumed。runner 验收后卸载仅属本轮的 `.integration` 包；回读确认手机在 HONOR Launcher、验收包/普通 Aggregate 包均未安装、ADB reverse 为空，没有 NodeProbe/testnode 进程。
- **边界：**本轮证明当前提交的 Release 构建、16 KB 静态对齐与 4 KB 真机冷启动，不证明 16 KB 页系统执行。16 KB 实体设备不可用；正式签名仍缺发布密钥。A3.6/A4 运行时来源与产品能力、A5 production Host/直连/NSD/配对/RPC、A6 真实音乐账号与播放继续开放。TalkBack/accessibility 按用户决定排除。

## 2026-11-27 当前 HEAD `85863f3` A8 Release 静态与 4 KB 真机复验

- **输入与隔离：**在 detached worktree `/tmp/aggregate-a8-current-85863f3` 验收提交 `85863f39adac450eeb834f5625dcbd017b1073af`。与上一 A8 基线相比，当前共享 Flutter UI 与 Android Host pairing client 已有源码变化，因此从当前精确提交重新构建；未带入主工作区未提交的 UI 测试、设计稿和 `pubspec.lock` 修改。`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功，根锁 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；`flutter analyze --no-pub` 报 `No issues found!`。
- **非无障碍测试：**显式排除 accessibility 测试后，app/test 套件结果为 **386 项通过、4 项失败**。四项都是 macOS UI 断言：玻璃主题动画、v3.5 工作区几何、宽屏设置页和宽屏主页面。结果不记为全绿；本轮没有运行 accessibility/TalkBack 测试。
- **产品 Release 工件：**arm64 APK/AAB 构建成功。APK 27,847,624 bytes，SHA-256 `df5e551c4fccb1b6e1091b0d1e78664776de003d5928a6db55a7b4a61860c436`；AAB 25,576,371 bytes，SHA-256 `c8963c1715452ea9a6045ca59f127a85bdd056e92466c367b4aa701bc761a532`。包名 `io.github.guog962464.aggregate`，versionCode 8/versionName 0.3.7、minSdk 24、target/compileSdk 36。APK/AAB ZIP CRC 与 Build Tools 36.0.0 `zipalign -c -P 16 4` 检查通过；Bundletool 1.18.3 `validate` 通过且 `dump config` 为 `PAGE_ALIGNMENT_16K`。两种工件都包含相同的 7 个 arm64 DSO；NDK r28.2.13676358 `llvm-readelf` 检查的所有 `PT_LOAD` 均满足 `p_align >= 0x4000` 且文件偏移/虚拟地址对 16 KB 同余。APK `apksigner verify` 显示缺少 `META-INF/MANIFEST.MF`，AAB `jarsigner` 显示未签名；两者均不是正式签名发布包。
- **4 KB 真机冷启动：**用同一源码构建隔离 `.integration` Release APK，versionCode 10、27,855,828 bytes、SHA-256 `a7aa774c67a8fbdf5ecc1cbea3b9237ee362675f5b61cfdbb9002bb29b367a06`；Android Debug 测试证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`，v2 验签与 16 KB zipalign 检查通过。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，`run_android_release_cold_start.py` 报 `Status: ok`、`LaunchState: COLD`、`TotalTime: 1658 ms`，PID `16729` 存活且 `MainActivity` resumed。脚本卸载了仅供本轮使用的 `.integration` 包；原版 Aggregate versionCode 8 仍安装，手机回到 Launcher，ADB reverse 为空，无 NodeProbe/testnode 进程。
- **边界：**这是当前提交的 Release 构建、静态 16 KB 检查和 4 KB 真机冷启动证据，不证明 16 KB 系统实机运行，也不覆盖 npm/CLI、生产 Host、音乐账号播放等流程。当前没有 16 KB 真机或正式签名密钥；A3.6 来源/许可闭包、A4 产品运行时、A5 production Host 配对/RPC、A6 真实账号/播放及 A8 正式签名/16 KB 实机仍开放。无障碍/TalkBack 按用户决定排除。

## 2026-11-27 A8 current Flutter shared UI Release rebuild (HEAD `22d23ff`)

- **Source and dependency scope:** Built the current product tree at HEAD `22d23ff7531a2165e0a05613c6d569be5fdeb4fe`. The current committed shared `PageFrame`/Settings changes are included. There were no uncommitted `app/lib` or Android source changes; the root `pubspec.lock` was user-modified and left untouched. Both Flutter commands used `--no-pub`, so package resolution was not rerun and the existing package configuration was used.
- **Analyze and build:** `flutter analyze --no-pub lib` reported no issues. `flutter build apk --release --no-pub --target-platform android-arm64` and the matching `flutter build appbundle --release --no-pub --target-platform android-arm64` both succeeded. `aapt` reports `io.github.guog962464.aggregate`, versionCode 8, versionName 0.3.7, minSdk 24, target/compileSdk 36; both artifacts contain arm64-v8a only.
- **Artifacts:** APK `app/build/app/outputs/flutter-apk/app-release.apk`, 27,847,624 bytes, SHA-256 `00baf783215d9ff1424fd92d8dbab7d564045264d496a4cef2b6888de69052d6`. AAB `app/build/app/outputs/bundle/release/app-release.aab`, 25,581,209 bytes, SHA-256 `79d5c07c3a93786436e1b66d7a01f044b5032cb1fd2fcb11023b0a135042b07b`.
- **Static 16 KB gates:** ZIP CRC checks passed. Build Tools 36.0.0 `zipalign -c -P 16 4` passed for the APK. Each archive contains the same 7 arm64 shared libraries with 21 `PT_LOAD` segments; all satisfy `p_align >= 0x4000` and file-offset/virtual-address congruence modulo 16 KB. `libapp.so` and `libflutter.so` use 64 KB alignment; the other five libraries use 16 KB. Official Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` passed `validate`; `dump config` reports `PAGE_ALIGNMENT_16K`.
- **Payload and signing:** Neither artifact contains NodeProbe, NodeBridge, `libnode.so`, nodejs-mobile or npm `node_modules`. APK and AAB have no product signing entries; `apksigner` does not verify the APK and `jarsigner` reports the AAB is unsigned. These are unsigned product Release artifacts, not distribution-ready signed packages.
- **Device boundary at initial rebuild:** ADB was disconnected during the static build, so the product artifacts were not launched at that point. The later 4 KB isolated Release cold-start recheck against the same HEAD is recorded below and supersedes the earlier “not rerun” status. No 16 KB physical device is available; 16 KB system runtime and production signing remain open.

## 2026-11-27 A8 current `22d23ff` isolated Release 4 KB cold-start recheck

- **Artifact:** Built the isolated `.integration` Release APK from the same source using `flutter build apk --release --no-pub --target-platform android-arm64 --android-project-arg=aggregateIsolatedIntegration=true`. Package `io.github.guog962464.aggregate.integration`, versionCode 8/versionName 0.3.7, minSdk 24, targetSdk 36, arm64-v8a; 27,855,828 bytes, SHA-256 `8b0261a3e1e61bc5e930d98361b9ae984b0042b62f007c81bf09a0b32c54c07d`. Android Debug test certificate SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`; `apksigner verify` and Build Tools 36.0.0 `zipalign -c -P 16 4` passed.
- **Device:** On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, `run_android_release_cold_start.py` returned `Status: ok`, `LaunchState: COLD`, `TotalTime: 1400 ms`; PID `12838` remained alive and `MainActivity` resumed. The runner uninstalled only the `.integration` package. Afterwards `pm path` found no integration package, `adb reverse --list` was empty, no NodeProbe/testnode/Aggregate process remained, and the prior `hg.zp.mengnews/...SubmitCommunityVideoActivity` foreground resumed.
- **Product artifact restoration:** Rebuilt the unsigned product APK after the isolated run. Its SHA-256 returned to `00baf783215d9ff1424fd92d8dbab7d564045264d496a4cef2b6888de69052d6`; the product AAB remained `79d5c07c3a93786436e1b66d7a01f044b5032cb1fd2fcb11023b0a135042b07b`. Product APK package name and arm64 ABI were rechecked; APK 16 KB zipalign passed.
- **Acceptance boundary:** This is one isolated test-signed 4 KB startup check, not production signing or 16 KB hardware validation. No 16 KB device is available. The run checked startup/process survival only, not visual screen-state behavior or Node/npm/CLI, production Host, account, or playback workflows. A8 remains open for formal signing and 16 KB physical runtime.

## 2026-11-27 A8 production signing configuration availability

- **Configuration check:** At repository HEAD `1ec46fc9c2fe1dd3b752df03b2cf274acadbc053`, `app/android/app/build.gradle.kts` explicitly leaves the product Release unsigned until a separately managed production signing configuration is supplied. Only the isolated `.integration` variant selects the local Android debug key.
- **Local files:** A filename-only search under `app/android` found no `key.properties`, `.jks`, `.keystore`, or `.p12` signing material. No secret values or keystore contents were read.
- **Result and boundary:** A formal product signature cannot be produced from the current repository configuration. No new signing key was generated and no test key was substituted. Product APK/AAB remain unsigned; this is an observed configuration prerequisite, not an Android build failure. A8 formal signing and 16 KB physical-device execution remain open.

## 2026-11-27 committed-lock Release build, 4 KB cold start, and app test status

- **Source and dependency identity:** Built detached worktree HEAD `ae407a8539e56b4c603ccd88a035cc8cef63c43c`; `app/lib`, `app/android`, app/root manifests, and the committed root lock have no product-input diff from the previous `22d23ff` A8 build. The committed `pubspec.lock` SHA-256 is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` and remained unchanged. The shell default `PUB_HOSTED_URL=https://pub.flutter-io.cn` initially conflicted with the lock's `pub.dev` sources; setting `PUB_HOSTED_URL=https://pub.dev` made `flutter pub get --enforce-lockfile` pass without changing the lock. The main worktree's uncommitted mirror-based lock and macOS UI/test edits were not included. Toolchain: Flutter 3.47.8 / Dart 3.13.7, NDK `30.0.16248370`, Build Tools 36.0.0, Bundletool 1.18.3.
- **Analyze and products:** `flutter analyze --no-pub lib` reported no issues. Arm64 product APK/AAB builds succeeded: APK 27,847,624 bytes, SHA-256 `dc73ac30c4cca08d7598620f63f85b041452870703d5c9bab4ed96f986606caa`; AAB 25,580,843 bytes, SHA-256 `0f19a6497ad31678f2e7b3a23f37d5514770ea9e5fde8ffa5e9ca3841224266d`. Package `io.github.guog962464.aggregate`, versionCode 8/versionName 0.3.7, minSdk 24/targetSdk 36. Product APK verification reports unsigned; AAB has no signing entries.
- **Static gates:** APK Build Tools 36.0.0 `zipalign -c -P 16 4` passed. Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` passed `validate`; `dump config` reports `PAGE_ALIGNMENT_16K`. APK and AAB ZIP CRC checks passed. Each contains the same seven arm64 shared libraries; their payload hashes match between APK and AAB. All 20 `PT_LOAD` segments have `p_align >= 0x4000` and file-offset/virtual-address congruence modulo 16 KB. No NodeProbe, NodeBridge, `libnode.so`, nodejs-mobile, or npm `node_modules` payload is present. This clean committed-lock artifact has 20 load segments; an earlier main-worktree `--no-pub` build recorded 21 under its then-existing package configuration and remains a separate historical artifact.
- **4 KB physical run:** The isolated `.integration` Release APK SHA-256 is `5b13080a4653b1bfddb86f39ce6e42115ca21c69b192dbacd379ef14833ae912`; size 27,855,828 bytes. It is package `io.github.guog962464.aggregate.integration`, versionCode 8/versionName 0.3.7, minSdk 24/targetSdk 36, signed with the Android debug test certificate SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`; v2 verification and 16 KB APK zip alignment passed. On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, `run_android_release_cold_start.py` returned `Status: ok`, `LaunchState: COLD`, `TotalTime: 2299 ms`; `MainActivity` resumed and PID `25561` remained alive. Cleanup removed only the `.integration` package. The ordinary Aggregate package remained installed, the prior news-app MainActivity resumed (PID `15773`), ADB reverse was empty, and no Aggregate/NodeProbe/testnode process remained.
- **Non-accessibility tests:** The accepted app run excluded `accessibility_test.dart`, `macos_dynamic_backdrop_text_contrast_test.dart`, and `workspace_search_semantics_test.dart`; the latter two accessibility-related files were inadvertently included in an earlier broad sweep, and those results are not part of this acceptance. The 66-file non-accessibility run finished with 376 passing and 7 failing tests across 63 passing and 3 failing files. The failures are limited to the macOS glass-theme calibration identity assertion, a Mac Host invitation test that did not find `Pixel 9`, and five macOS widget/layout assertions. The explicit Android theme-transition variant passed separately (1/1). Shared package suites passed: aggregate_contracts 6/6, aggregate_domain 3/3, aggregate_connectors 4/4, aggregate_runtime 2/2 (15 total). The current detached run does not include the main worktree's uncommitted macOS test/design updates.
- **Remaining gates:** This clean build strengthens committed-lock A8 evidence but does not close the seven macOS test failures, formal signing, a 16 KB physical-device run, production Host/Bonjour/NSD pairing, or real account/playback end-to-end acceptance. Accessibility/TalkBack remains excluded by user decision.

## 2026-12-01 HEAD `56d0bbf` arm64 Release rebuild and 16 KB static checks

- **Inputs and build:** In detached worktree HEAD `56d0bbf`, `app/lib`, `app/android`, app/root manifests and committed `pubspec.lock` match the previous `ae407a8` product-input trees. `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` passed; committed lock SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. `flutter analyze --no-pub lib` reported no issues. Arm64 Release APK: 27,847,624 bytes, SHA-256 `4cd73ce6a382da4c363cc5377c44b308f6cfb75cc841f361a3d7a0880f580f36`; AAB: 25,580,788 bytes, SHA-256 `f51fa08d6f9d3648b99eb388271a54ec0ec5c86a0f741a4773cb1c953a96942c`.
- **Static gates:** Build Tools 36.0.0 `zipalign -c -P 16 4` passed. Official Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` passed `validate`; `dump config` reports `PAGE_ALIGNMENT_16K`. APK/AAB ZIP CRC checks passed. Each artifact contains seven arm64 DSOs; NDK `llvm-readelf` inspection verified all 20 `PT_LOAD` segments are 16 KB aligned and offset/address residues match. No `libnode.so` or npm payload is included. `apksigner verify` reports the product APK unsigned, consistent with the Release configuration.
- **Boundary:** This rebuild did not install the Release artifact or run it on a phone. Static alignment is not a 16 KB system-device run. The separate A5 Debug UI launch is not Release cold-start evidence. Formal signing, A3.6 runtime source/license closure, A4 production Node/npm/CLI, A5 production pairing/RPC and A6 real music account/playback remain open; no accessibility tests were run.

## 2026-12-02 current HEAD `4852ed9` A8 committed-input continuity check

- `git diff --quiet 56d0bbf..4852ed9 -- app pubspec.yaml pubspec.lock` exited 0: the committed app tree, product/build inputs, and dependency manifests are unchanged from the 2026-12-01 A8 Release/4 KB acceptance commit. The intermediate `669f6fd` and current `4852ed9` commits only add A3.6/A8 documentation. The existing Release APK/AAB static 16 KB checks and isolated `.integration` 4 KB cold-start evidence therefore still describe the current committed product input.
- This is a source-identity continuity check, not a new build, install, or phone run. The working tree has uncommitted test/design/lockfile edits; they are excluded from the committed-input comparison. No Keychain, Android device, or accessibility test was used.
- Formal product signing and a 16 KB physical-device run remain open. This source-identity result does not certify those gates.

## 2026-12-02 current HEAD `db5f4bf` A8 product-input continuity check

- Compared committed product inputs from A8 baseline `56d0bbf` to current HEAD `db5f4bfe96a6e8959ec106cc978d0e81a2f4c786`: `git diff --name-status 56d0bbf..HEAD -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` returned no paths. The committed changes under `app/` since that baseline are test files only; the working-tree `pubspec.lock` edit is uncommitted and excluded. The existing arm64 Release APK/AAB static 16 KB checks and isolated 4 KB cold-start result therefore still apply to the current committed product source and dependency manifests.
- This is a read-only source-input comparison, not a new build, package install, or device run. No Keychain, Host, LAN, or accessibility tests were used.
- Formal product signing and physical 16 KB runtime remain open; this continuity check does not close either release gate.

## 2026-12-02 current HEAD `ff9bfa5` A8 arm64 Release rebuild and 16 KB static recheck

- **Source and dependency identity:** Built from a detached worktree at committed HEAD `ff9bfa5722f24795bd4b9faefcfab7cc9d1e96ec`. Compared with the prior A8 artifact baseline `56d0bbf`, committed product inputs differ only in `app/lib/platform/android/android_host_pairing_client.dart` (two lines changed in each direction for the connect-before-identity ordering). The committed workspace `pubspec.lock` SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`; `flutter pub get --enforce-lockfile` did not change it. Toolchain: Flutter 3.47.8 / Dart 3.13.7, Android NDK `28.2.13676358`, Build Tools 36.0.0, Bundletool 1.18.3. `flutter analyze --no-pub lib` reported no issues.
- **Products:** `flutter build apk --release --no-pub --target-platform android-arm64` and `flutter build appbundle --release --no-pub --target-platform android-arm64` both succeeded. APK SHA-256 `e6cdbf07b8dd0def62f35dabe1a3d909133911f95286d0e57fab24fcc3606c9b` (27,847,624 bytes); AAB SHA-256 `8410416ac029a658e08c3ce3f07286adf074fca8098e5852a4a82612314e365a` (25,581,029 bytes). Package `io.github.guog962464.aggregate`, versionCode 8/versionName 0.3.7, minSdk 24/targetSdk 36.
- **Static gates:** Build Tools 36.0.0 `zipalign -c -P 16 4` passed. Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` passed `validate`; `dump config` reports `PAGE_ALIGNMENT_16K`. APK/AAB ZIP CRC checks passed. Each has the same seven arm64 DSOs with matching payload hashes; NDK `llvm-readelf` inspection found 20 `PT_LOAD` segments per artifact, all with `p_align >= 0x4000` and matching file-offset/virtual-address residues modulo 16 KB. Neither artifact contains NodeProbe, NodeBridge, `libnode.so`, nodejs-mobile, or npm `node_modules` payload. The APK is unsigned (`apksigner verify` reports `DOES NOT VERIFY` and no manifest); the AAB contains no signing entries.
- **Boundary:** This was an isolated build and static artifact inspection only: no install, phone, ADB, Host, Keychain, or accessibility test. Static alignment is not a 16 KB system-device run. Formal product signing, A3.6 runtime source/license closure, A4 production Node/npm/CLI, A5 production pairing/RPC, A6 real music account/playback, and A7.6 full multi-window acceptance remain open.

## 2026-12-02 current HEAD `9d5a443` isolated Release 4 KB cold-start recheck

- **Source and artifact:** Built from detached HEAD `9d5a4434c452b05dc7752a93fc399a1989a27b19`, whose product inputs match the preceding `ff9bfa5` build; the intervening commit only updated A8 documentation. The isolated test-signed APK is `io.github.guog962464.aggregate.integration`, versionCode 8/versionName 0.3.7, SHA-256 `49afc02c2744b9a3acea64326bbf92b70699b780a75379ec4fe2e64eeeb2ac43` (27,855,828 bytes). `apksigner` v2 verification passed with the existing Android debug test certificate SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`; `zipalign -c -P 16 4` passed.
- **Static and physical checks:** The APK ZIP CRC passed; its seven arm64 DSOs contain 20 `PT_LOAD` segments, all meeting 16 KB alignment and offset/address congruence. On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, `run_android_release_cold_start.py` reported `Status: ok`, `LaunchState: COLD`, `TotalTime: 1815 ms`; `MainActivity` resumed and the isolated process remained alive (PID 3988).
- **Cleanup and boundary:** The runner uninstalled only the isolated `.integration` package. The ordinary Aggregate process remained alive (PID 29893), the previous News task 47386 returned to `com.cbdn.news/com.zjonline.xsb.loginregister.activity.FirstOpenAppWebActivity`, ADB reverse was empty, and LockTask mode was `NONE`. No production Host, pairing, user-data migration, Keychain, or accessibility path was used. This is 4 KB test-signed cold-start evidence, not formal product signing or 16 KB device runtime; both gates remain open.

## 2026-12-02 current HEAD `930be5e` A8 committed-input continuity

- `git diff --quiet 9d5a4434c452b05dc7752a93fc399a1989a27b19..930be5e29e64ac1995251e2ae27cae3012964dbc -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` exited 0. Commits since the 9d5a443 release build add tests and Android acceptance documentation only; the committed app, Android build files, manifests, and dependency lock are unchanged. The previous Release static 16 KB and isolated 4 KB cold-start results therefore still match current **committed** product inputs.
- The worktree has a separate uncommitted root `pubspec.lock` edit (current SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`; committed 9d5a443 lock SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`). That dirty dependency input was not included in the earlier build and is not covered by this continuity result.
- This check did not rebuild, install, or run an artifact. Formal product signing and 16 KB physical-device runtime remain open; no Keychain or device operation occurred.

## 2026-12-02 current HEAD `fa831b5` A8 committed-input continuity

- `git diff --quiet 9d5a4434c452b05dc7752a93fc399a1989a27b19 fa831b57c8fe31c3e6782c2a47b2e868d82a6ae4 -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` exited 0. The named product source, Android build files, manifests and committed dependency lock still match the 4 KB cold-start build inputs. The intervening committed paths are test and Android documentation files only.
- The working tree root `pubspec.lock` remains modified at SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`; committed `HEAD:pubspec.lock` is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The dirty lock was excluded from this source comparison and is not covered by the Release artifacts.
- This is a read-only continuity check, not a rebuild, install or device run. It carries forward the prior Release static 16 KB checks and isolated 4 KB cold-start evidence for the committed product inputs only. Formal product signing and 16 KB physical-device runtime remain open; no Keychain or device operation occurred.

## 2026-12-03 current HEAD `d0d317e` A8 committed-input continuity

- `git diff --name-status 9d5a4434c452b05dc7752a93fc399a1989a27b19..d0d317eb6dbcba2661818644ae990fdfa66c1baa -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` returned no paths. The committed app source, Android build files, manifests, workspace dependency manifests, and lockfile therefore still match the 2026-12-02 arm64 Release build and isolated 4 KB cold-start inputs.
- The shared worktree still has an uncommitted root `pubspec.lock` edit, SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`; committed `HEAD:pubspec.lock` is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. It was excluded from the source comparison and is not covered by those artifacts.
- This read-only continuity check is not a rebuild or device run. It carries forward only the prior unsigned Release static 16 KB checks and test-signed 4 KB cold-start result for committed inputs. Formal product signing and physical 16 KB runtime remain open; no Keychain, Host or device operation occurred.

## 2026-12-03 current HEAD `4ff371e` A8 committed-input continuity

- `git diff --name-status 9d5a4434c452b05dc7752a93fc399a1989a27b19..4ff371e8fa6abaee86cbb789346c66729e00db76 -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` returned no paths. The committed product sources, Android build files, manifests and dependency locks remain identical to the inputs used for the 2026-12-02 arm64 Release artifact and isolated 4 KB cold-start check.
- `9d5a443:pubspec.lock` and `4ff371e:pubspec.lock` both hash to `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The shared worktree's separate uncommitted root `pubspec.lock` hashes to `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`; it was excluded.
- This is a read-only source continuity check, not a new build, install or device run. It carries forward prior Release static 16 KB and test-signed 4 KB cold-start evidence for committed inputs. Formal product signing and physical 16 KB runtime remain open; no Keychain, Host or device operation occurred.

## 2026-12-03 current HEAD `d8cf18b` A8 committed-input continuity

- `git diff --name-status 9d5a4434c452b05dc7752a93fc399a1989a27b19..d8cf18b90e74367006de02edd54bdcf5864ca87e -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` returned no paths. The committed product source, Android build files, manifests, and locks remain identical to the inputs for the 2026-12-02 arm64 Release static checks and isolated 4 KB cold-start run.
- The committed baseline and HEAD root `pubspec.lock` both hash to `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The shared worktree's separate uncommitted root lock hashes to `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500` and is excluded from this result and from the referenced build evidence.
- This is a read-only continuity check, not a rebuild, install, or device run. It carries forward only the existing unsigned Release static 16 KB checks and test-signed 4 KB cold-start evidence for committed inputs. Formal product signing and physical 16 KB runtime remain open; no Keychain, Host, or device operation occurred.

## 2026-12-03 current HEAD `3bc9b74` arm64 Release APK/AAB rebuild

- **Input and build:** In detached worktree `/private/tmp/aggregate-a8-release-2026-12-03` at `3bc9b743631ddf01eaa6147fd7a45012280d740c`, `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` succeeded and committed root `pubspec.lock` remained SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. Flutter 3.47.8 / Dart 3.13.7 built the arm64 product Release APK and AAB successfully. Product config uses NDK `28.2.13676358`, minSdk 24, target/compileSdk 36, versionCode 8/versionName 0.3.7.
- **Artifacts:** APK SHA-256 `8a4fb95aed651833864ed204067df5957085ac8b54c497ee7bb662e0baad4391` (27,847,624 bytes); AAB SHA-256 `55cf31c43cc8090d8e7941fce296a3721984ab7dc0a74e7f583c6575d7542cf7` (25,581,050 bytes). Temporary copies remain outside the repository at `/private/tmp/aggregate-a8-release-artifacts-2026-12-03/`.
- **Static packaging:** APK ZIP CRC passed and Build Tools 36.0.0 `zipalign -c -P 16 4` passed. Bundletool 1.18.3 `validate` passed and `dump config` reports `PAGE_ALIGNMENT_16K`. Each archive contains seven arm64 DSOs; NDK r28.2.13676358 `llvm-readelf` found all PT_LOAD segments have `p_align >= 0x4000` and file-offset/virtual-address congruence modulo 16 KB. APK and AAB ZIP CRC checks passed; package inventory contains no NodeProbe, NodeBridge, libnode, nodejs-mobile, or npm payload.
- **Signing and device limits:** `apksigner verify` reports the APK does not verify because the manifest is absent; `jarsigner` reports the AAB is unsigned, consistent with the product Release signing configuration. This is not a distribution-ready build. Neither artifact was installed or run; this check does not prove 4 KB runtime or 16 KB hardware behavior. Formal product signing and physical 16 KB runtime remain open.
- **verified_scope:** Current committed product inputs at `3bc9b74`, committed lock above, two locally built arm64 Release artifacts and the static checks named above. No device/ADB, emulator, Keychain/Keystore, Host, LAN, UI, accessibility, or account workflow was used.

## 2026-12-03 current HEAD `02d0565` A8 product-input continuity

- `git diff --name-status 9d5a4434c452b05dc7752a93fc399a1989a27b19..02d05653f99f904008c842d3ee7fade00e6af5e8 -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` and the equivalent `3bc9b74..02d0565` comparison returned no paths. The committed product sources, Android build files, manifests, workspace dependency manifest and lock therefore still match both the 2026-12-02 isolated 4 KB cold-start input and the 2026-12-03 arm64 Release static-build input.
- The committed root `pubspec.lock` SHA-256 remains `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The shared worktree's uncommitted lock SHA-256 is `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`; it was excluded from both comparisons and is not covered by the APK/AAB or device evidence.
- This is a read-only committed-input continuity check, not a rebuild or new device run. It carries forward only the unsigned Release static 16 KB checks from `3bc9b74` and the test-signed isolated `.integration` 4 KB cold-start result from `9d5a443`; it does not certify a formally signed production APK or 16 KB device runtime. Those release gates remain open.

## 2026-12-03 retained workspace Release APK static and signing check

- Inspected the retained `app/build/app/outputs/flutter-apk/app-release.apk` by exact SHA-256 `26084aa285f0ed7461460793d7287373e2c43e8345eef81bb8c88729c0317496` (28,396,096 bytes; identical to `app/build/app/outputs/apk/release/app-release-unsigned.apk`). Build Tools 36.0.0 `zipalign -c -P 16 4` passed; Python ZIP CRC validation passed for all 306 entries. The archive contains seven arm64 ELF DSOs, no NodeProbe/NodeBridge/libnode/nodejs-mobile/npm payload, and every parsed `PT_LOAD` has `p_align >= 0x4000` with file offset and virtual address congruent modulo 16 KB.
- `apksigner verify --verbose --print-certs` reports `DOES NOT VERIFY` and `Missing META-INF/MANIFEST.MF`; this retained APK is unsigned. Current `app/android/app/build.gradle.kts` assigns the Android debug signing config only when `aggregateIsolatedIntegration=true` (and adds the `.integration` application ID suffix); ordinary product Release remains unsigned unless a separately managed production signing config is supplied. A debug-signed integration artifact is not a production signing identity.
- **Provenance limit:** this cached APK's hash differs from the documented clean-worktree `3bc9b74` Release APK. The current checkout's committed app/Android product inputs still match that baseline, but the shared root `pubspec.lock` has an uncommitted change and is excluded from the clean baseline; no build record ties this cached APK to an exact commit/lock pair. The checks above apply only to the stated APK hash. The retained AAB was not rebuilt or paired with it. No installation or device run occurred. Formal product signing and 16 KB physical-device execution remain open.

## 2026-12-03 current HEAD `2cd5a58` full Flutter regression

- **Input and isolation:** Ran in detached worktree `/private/tmp/aggregate-android-full-regression-2cd5a58` at commit `2cd5a58cc04484e4a9480967e0c197cfd5694483`. From `app/`, `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` succeeded; the committed workspace-root `pubspec.lock` SHA-256 stayed `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The shared worktree's uncommitted macOS design changes, root lock edit, and untracked files were excluded.
- **Regression result:** `nice -n 19 flutter test --no-pub --reporter expanded` completed with exit code 1: 403 tests passed and one failed. The failure is the macOS variant of `macos_dynamic_backdrop_text_contrast_test.dart`, “glass button labels remain readable over the live scene”; the ordinary button sample measured contrast `4.002652104649418` against the asserted minimum `4.5` (light start, daylight `0.555`). No Android test failure was reported. `flutter analyze --no-pub` completed with “No issues found”.
- **Scope and release boundary:** The isolated worktree was removed after verification. This is a Flutter unit/widget regression result, not a device, integration-test, Release-build, or 16 KB runtime result. It does not close A7.6 production WSS acceptance or the A8 formal-signing and physical 16 KB gates. No Keychain, phone/ADB, emulator, Host, LAN, or UI operation was performed.


## 2026-12-03 current HEAD `74b165e` A8 committed-input continuity

- Compared committed product inputs from arm64 Release build baseline `3bc9b743631ddf01eaa6147fd7a45012280d740c` and prior continuity baseline `02d05653f99f904008c842d3ee7fade00e6af5e8` to current committed HEAD `74b165e95bdcedbb3ab3e5cea2ff458231498222`, covering `app/lib`, `app/android`, `app/pubspec.yaml`, `app/pubspec.lock`, `pubspec.yaml`, and `pubspec.lock`. Both `git diff --name-status` comparisons returned no paths.
- The committed workspace-root `pubspec.lock` at the Release baseline, prior continuity baseline, and current HEAD has SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The shared worktree's uncommitted root lock has SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500` and was excluded, as were uncommitted macOS design files and probes.
- This read-only check carries forward only the previously recorded unsigned arm64 Release APK/AAB static 16 KB packaging result and isolated `.integration` 4 KB cold-start evidence for the same committed inputs. No build, install, or device run occurred. It does not establish formal product signing, normal-product 4 KB runtime, or 16 KB device behavior; those gates remain open. No Keychain, Host, or ADB operation occurred.


## 2026-12-03 current HEAD `2b33fc6` Flutter analyze

- In detached worktree `/private/tmp/aggregate-a8-analyze-2b33fc6` at `2b33fc637a22d3f9cee8d6ab828b7f9d99dd974c`, ran from `app/` `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` successfully, then `flutter analyze --no-pub`; Flutter 3.47.8 reported `No issues found!` (exit 0).
- Workspace-root `pubspec.lock` stayed at SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The worktree had no tracked modifications and was removed after analysis. The shared worktree's uncommitted macOS files, probes, and changed lock were outside this check.
- This is a static analyzer result for the committed Flutter package only. No test suite, APK/AAB build, device install/run, Keychain/Keystore, Host, LAN, or accessibility check was performed. Existing unsigned Release static packaging and isolated 4 KB evidence remain bounded as recorded; formal product signing and 16 KB device behavior remain open.

## 2026-12-03 current HEAD `792d7a9` isolated Release 4 KB cold start

- **Build inputs:** In detached worktree `/private/tmp/aggregate-a8-cold-start-792d7a9` at `792d7a92cc0e44e7758c873383f9e3f7c43eaaf9`, `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` succeeded with the committed root lock unchanged at SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. Built with `flutter build apk --release --no-pub --target-platform android-arm64 --android-project-arg=aggregateIsolatedIntegration=true` using Flutter 3.47.8 / Dart 3.13.7.
- **Artifact and preflight:** Isolated package `io.github.guog962464.aggregate.integration`, versionCode 8/versionName 0.3.7, minSdk 24/targetSdk 36; APK SHA-256 `dbf647593e8ed089f54152e60ebb0352bf896f320fb75e0c576645b23ab206b5`, 27,855,828 bytes. Debug test certificate SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`; APK v2 verification passed. Build Tools 36.0.0 `zipalign -c -P 16 4` and ZIP CRC passed. The seven arm64 DSOs have 20 `PT_LOAD` segments, all statically compatible with 16 KB alignment and offset/address congruence; no NodeProbe/NodeBridge/libnode payload. The retained APK is `/private/tmp/aggregate-a8-cold-start-artifacts-2026-12-03-792d7a9/aggregate.integration-release.apk`.
- **4 KB physical run:** `python3 app/tool/run_android_release_cold_start.py --device AEMN022427001360 --apk /private/tmp/aggregate-a8-cold-start-artifacts-2026-12-03-792d7a9/aggregate.integration-release.apk` returned exit 0 on LGE-AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`. Android reported `Status: ok`, `LaunchState: COLD`, `TotalTime: 1209 ms`, `WaitTime: 1211 ms`; `MainActivity` resumed and the process remained alive (PID 3204).
- **Cleanup and limit:** The runner removed only the `.integration` package. Readback found that package absent, the ordinary `io.github.guog962464.aggregate` APK still installed and running, ADB reverse empty, and HONOR Launcher restored to foreground. This checks isolated test-signed Release cold start only; it is not runtime evidence for the unsigned ordinary product APK, does not exercise app workflows, and does not establish behavior on a physical 16 KB device. Formal product signing and the 16 KB hardware gate remain open. No Keychain, Host, LAN, emulator or accessibility action occurred.

## 2026-12-03 current HEAD `792d7a9` arm64 Release rebuild

- **Inputs and build:** Used detached worktree `/private/tmp/aggregate-a8-release-792d7a9` at commit `792d7a92cc0e44e7758c873383f9e3f7c43eaaf9`. From `app/`, `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` succeeded; the committed workspace-root `pubspec.lock` stayed SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. Flutter 3.47.8 / Dart 3.13.7 built arm64 Release APK and AAB. Compared with the prior `3bc9b74` release baseline, the only committed Android-path changes are four A4.4 NodeProbe probe/verification files; this build includes them, and package inspection below confirms the ordinary Release artifacts contain no NodeProbe payload.
- **Artifacts:** APK SHA-256 `65d2c0f824b9bcdf7d054bab3c13a88a6566b9269660460e0c75448c22c5a960` (27,847,624 bytes); AAB SHA-256 `739cc690ff05a1e73a79cc165de4e645838a2c0b16a9a32b780ec4480d4334fd` (25,581,023 bytes). Copies and the pinned Bundletool JAR are retained outside the repository at `/private/tmp/aggregate-a8-release-artifacts-2026-12-03-792d7a9/`. Package identity is `io.github.guog962464.aggregate`, versionCode 8/versionName 0.3.7, minSdk 24, target/compileSdk 36, arm64-v8a.
- **Static gates:** Build Tools 36.0.0 `zipalign -c -P 16 4` passed. ZIP CRC validation passed for 306 APK and 317 AAB entries. Each artifact contains the same seven arm64 DSOs; all 20 `PT_LOAD` segments in each artifact have `p_align >= 0x4000` and file-offset/virtual-address congruence modulo 16 KB. Official Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` returned exit 0 for AAB `validate`; `dump config` reports `PAGE_ALIGNMENT_16K`. No NodeProbe, NodeBridge, `libnode.so`, nodejs-mobile or npm payload is present.
- **Release boundary:** `apksigner verify` reports the APK does not verify because `META-INF/MANIFEST.MF` is absent; the AAB has no signature entries. These artifacts are unsigned, were not installed or run, and do not establish normal-product 4 KB runtime or physical 16 KB behavior. This rebuild does not close formal product signing, A3.6/A4.7 Node licensing/integration, production Host/music, or the physical 16 KB device gate. The shared worktree's uncommitted macOS design files, probes and changed `pubspec.lock` were excluded; no Keychain, Keystore, device/ADB, emulator, Host, LAN or UI operation occurred.

## 2026-12-03 committed product-input continuity through `cc9b2ce`

- Compared Release build baseline `792d7a92cc0e44e7758c873383f9e3f7c43eaaf9` to committed HEAD `cc9b2ce4a0b129047889c288a03715b6c17c47de`. Changes in this range are limited to `app/test/android_runtime_port_test.dart` and Android documentation; `app/lib`, `app/android`, app/workspace manifests, and committed root `pubspec.lock` are unchanged. The committed lock SHA-256 at both endpoints is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`.
- This confirms the recorded APK/AAB static package checks and isolated `.integration` 4 KB cold-start results still refer to the same committed product inputs. No rebuild, test, install or device run was performed in this continuity check. The working-tree `pubspec.lock` remains user-modified at SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500` and is excluded. Formal signing and 16 KB hardware runtime remain open.

## 2026-12-03 current HEAD `2b554d1` A8 committed-input continuity

- Compared the arm64 Release rebuild and isolated 4 KB cold-start baseline `792d7a92cc0e44e7758c873383f9e3f7c43eaaf9` with current HEAD `2b554d198538c0a2c4e1ec976f85a32617e1450a`. `git diff --name-status 792d7a9..2b554d1 -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock packages` returned no paths. The committed Flutter code, Android modules/build configuration, manifests, path dependencies, and dependency locks are unchanged.
- The committed root `pubspec.lock` at both commits hashes to `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The separate uncommitted root lock in the shared worktree was excluded.
- This carries forward only the recorded unsigned Release APK/AAB static 16 KB packaging checks and isolated test-signed `.integration` 4 KB cold-start result for the same committed product inputs. No rebuild, test, install, or device run was performed. It does not establish formal product signing, ordinary-product runtime, or physical 16 KB behavior; those gates remain open. No Keychain, Host, or ADB operation was used for this check.

## 2026-12-03 current HEAD `ec06803` arm64 Release rebuild and 4 KB cold start

- **Inputs and build:** Used detached worktree `/private/tmp/aggregate-a8-current-release-ec06803` at commit `ec0680374c000f66cc818aabaa099d22bb096e7a`. From `app/`, `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` succeeded; the committed workspace-root `pubspec.lock` remained SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. Flutter 3.47.8 / Dart 3.13.7 and NDK 28.2.13676358 built ordinary arm64 Release APK/AAB with Build Tools 36.0.0; a separate test-signed `.integration` Release APK was built from the same source. Build commands used `flutter build apk --release --no-pub --target-platform android-arm64`, `flutter build appbundle --release --no-pub --target-platform android-arm64`, and `flutter build apk --release --no-pub --target-platform android-arm64 --android-project-arg=aggregateIsolatedIntegration=true`.
- **Product artifacts:** Ordinary package `io.github.guog962464.aggregate`, versionCode 8/versionName 0.3.7, minSdk 24/targetSdk 36. APK SHA-256 `6674222909f653f545c5539cf28380153003f4c4257af24606389edba0ced061` (27,847,624 bytes); AAB SHA-256 `20111b1fbd8dc6cca9f08fa7c2d885b3c6ffb2b154bbb426f2ca8653be24981e` (25,587,223 bytes). Copies are retained outside the repository at `/private/tmp/aggregate-a8-release-artifacts-2026-12-03-ec06803/`.
- **Static checks:** APK `zipalign -c -P 16 4` passed. Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` passed `validate`; `dump config` reports `PAGE_ALIGNMENT_16K`. ZIP CRC passed for 306 APK and 317 AAB entries. Both archives contain the same seven arm64 DSOs; NDK `llvm-readelf` found 20 `PT_LOAD` segments per artifact, all with `p_align >= 0x4000` and matching file-offset/virtual-address residues modulo 16 KB. No NodeProbe, NodeBridge, `libnode.so`, nodejs-mobile, npm, or `node_modules` payload was found. The APK has no signing manifest and `apksigner verify` reports `DOES NOT VERIFY`; the AAB has no signature entries. These are unsigned product artifacts, not distribution-ready builds.
- **Full Flutter analysis:** In a second clean detached worktree at the same commit `ec06803`, locked offline dependency restoration succeeded and `flutter analyze --no-pub` on Flutter 3.47.8 exited 0 with `No issues found!`; the committed root lock SHA-256 remained unchanged. No tests were run as part of this analyzer check.
- **4 KB physical cold start:** The isolated package `io.github.guog962464.aggregate.integration`, versionCode 8/versionName 0.3.7, was signed with the Android Debug test certificate SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`; APK SHA-256 `095f8d3db43a23e9ca02feb5c0323539265e0ca1201d2025f3072a9a08faedde` (27,855,828 bytes). APK v2 verification, 16 KB zipalign, and ZIP CRC passed. `python3 app/tool/run_android_release_cold_start.py --device AEMN022427001360 --apk /private/tmp/aggregate-a8-release-artifacts-2026-12-03-ec06803/aggregate.integration-release.apk` returned exit 0 on LGE-AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`: `Status: ok`, `LaunchState: COLD`, `TotalTime: 3420 ms`, `WaitTime: 3422 ms`; `MainActivity` resumed and process PID 11132 remained alive during the check. The runner checked new crash-buffer entries and found none for this app.
- **Cleanup and boundary:** Readback confirmed the `.integration` package was removed, the ordinary product package remained installed and running (PID 18476), ADB reverse was empty, and HONOR Launcher was foreground. This is an isolated test-signed Release cold start; it does not exercise pairing, production Host workflows, or the ordinary unsigned APK at runtime. No 16 KB physical device was available, so ELF/ZIP/Bundletool checks remain static and do not establish 16 KB OS execution. No formal product signing, Keychain, Host, LAN, emulator, or accessibility workflow was performed. A3.6 license/provenance, A5.4/A5.5 production flows, A7.6 production Host matrix, formal signing, and physical 16 KB runtime remain open.
- **verified_scope:** committed product inputs at `ec06803`, locked dependencies, ordinary Release APK/AAB static checks, and one isolated `.integration` 4 KB cold-start run. No production Host or 16 KB device behavior is claimed.

## 2026-12-03 current HEAD `581de4b` A8 product-input continuity

- Compared the Release/build and 4 KB cold-start baseline `ec0680374c000f66cc818aabaa099d22bb096e7a` with current HEAD `581de4bcb527d08b6b08d6951fd5cb610da92cdb`. The range changes only `docs/android-a8-acceptance.md` and `docs/android-adaptation-plan.md`; the scoped product-input diff across `app/lib`, `app/android`, app/workspace manifests, path dependencies, and committed lockfiles is empty.
- The committed root `pubspec.lock` hashes to `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` at both endpoints. The shared worktree's separate uncommitted macOS design/probe changes and `pubspec.lock` were excluded.
- This carries forward only the recorded unsigned Release APK/AAB static checks, `.integration` test-signed 4 KB cold start, and full analyzer result for unchanged committed product inputs. No rebuild, test, install, or device operation was performed for this continuity check. Formal signing and physical 16 KB runtime remain open; this does not establish production Host behavior.

## 2026-12-03 current HEAD `9edd3a8` A8 product-input continuity

- Compared the Release/4 KB cold-start baseline `ec0680374c000f66cc818aabaa099d22bb096e7a` to current committed HEAD `9edd3a8c4579bb394e03ebd92223236b3936d3aa`. The full range contains one WSS test change and Android documentation; the scoped product-input diff across `app/lib`, `app/android/app`, Android settings/build configuration, app/workspace manifests, `packages`, and committed lockfiles is empty.
- The committed workspace-root `pubspec.lock` hashes to `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` at both endpoints. The shared worktree's uncommitted root lock (`9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`) and macOS design/probe changes were excluded.
- This carries forward only the previously recorded unsigned arm64 Release APK/AAB static 16 KB checks, full Flutter analysis, and isolated test-signed `.integration` 4 KB cold start for unchanged committed product inputs. No rebuild, test, install, or device run occurred in this continuity check. It does not establish formal product signing, ordinary-product runtime, or physical 16 KB behavior; those release gates remain open. No Keychain, Host, or ADB operation occurred.

## 2026-12-03 current HEAD `e0954c5` A8 product-input continuity

- Compared the A8 Release/4 KB cold-start baseline `ec0680374c000f66cc818aabaa099d22bb096e7a` with current committed HEAD `e0954c5e0ec72330d8cbac167d5b158575757e63`. The intervening commits changed Android documentation and added A3.6 license-scope reports only; `git diff --name-status` is empty for `app/lib`, `app/android`, app/workspace manifests, `packages`, and committed lockfiles.
- The committed workspace-root `pubspec.lock` SHA-256 is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` at both endpoints. The shared worktree's uncommitted lock (`9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`) and unrelated macOS design/probe changes were excluded.
- This carries forward only the previously recorded unsigned Release APK/AAB static 16 KB checks, full Flutter analysis, and isolated test-signed `.integration` 4 KB cold start for unchanged committed product inputs. No rebuild, test, install, or device run occurred. Formal signing and physical 16 KB runtime remain open; no production Host behavior is established. No Keychain, Host, or ADB operation occurred.

## 2026-12-03 current HEAD `b5b69b7` A8 committed-input continuity

- Compared Release/4 KB cold-start baseline `ec0680374c000f66cc818aabaa099d22bb096e7a` with current HEAD `b5b69b71c05c689c69f258a97f098905fcfa9e50`. The scoped product-input diff across `app/lib`, `app/android`, app/workspace manifests, `packages`, and committed lockfiles is empty; the range contains Android documentation only.
- The committed workspace-root `pubspec.lock` remains SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` at both endpoints. The shared uncommitted lock and macOS design/probe changes are excluded.
- This carries forward only the existing unsigned Release APK/AAB static 16 KB checks, full Flutter analysis, and isolated test-signed `.integration` 4 KB cold-start result. No rebuild, test, install, or device operation occurred. Formal signing, physical 16 KB runtime, and production Host behavior remain open.

## 2026-12-04 current HEAD `3e08d89` A8 product-input continuity

- Compared the A8 Release/4 KB cold-start baseline `ec0680374c000f66cc818aabaa099d22bb096e7a` with committed HEAD `3e08d892c4db09a8f5182a61f116c1b5adb6ceff`. The scoped product-input diff across `app/lib`, `app/android`, app/workspace manifests, `packages`, and committed lockfiles is empty. The range includes Android WSS tests and documentation changes; test/docs are outside the shipped product-input scope.
- The committed workspace-root `pubspec.lock` SHA-256 is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` at both endpoints. The shared worktree's uncommitted lock (`9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`) and macOS design/probe changes were excluded.
- This carries forward only previously recorded unsigned arm64 Release APK/AAB static 16 KB checks, full Flutter analysis, and isolated test-signed `.integration` 4 KB cold-start evidence for unchanged committed product inputs. No rebuild, test, install, or device run occurred. Formal product signing and physical 16 KB runtime remain open; this check establishes no production Host behavior. No Keychain, Host, or ADB operation occurred.

## 2026-12-04 isolated glass-theme full-file test under modified lock

- In the existing detached worktree `/private/tmp/aggregate-a8-glass-theme-a2c3108` at `a2c3108f760d035fac8f4cb87cb7f3d3122fbb6f`, `cd app && flutter test --no-pub test/glass_theme_switch_test.dart` exited 0 with 11/11 tests passing. The tracked test source and HEAD were unchanged before and after the run.
- The worktree's only tracked modification was the workspace-root `pubspec.lock`: working SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`, versus committed lock SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` (114 insertions and 114 deletions). This result therefore applies only to that isolated worktree's package configuration; it does not verify the committed-lock environment. The earlier exact 1/1 calibration test with the enforced committed lock is a separate result and must not be combined with this 11/11 run.
- This is Flutter unit/widget evidence only, not Android installed-product UI, device behavior, formal signing, or 16 KB runtime acceptance. The isolated worktree was not modified or removed by this recording task. No test was rerun, and no device/ADB, emulator, Host, LAN, Keychain, or Keystore operation occurred.

## 2026-12-04 current HEAD `3e45926` A8 committed-input continuity

- Compared the Release/4 KB cold-start baseline `ec0680374c000f66cc818aabaa099d22bb096e7a` with current committed HEAD `3e45926a15186a2681fe2b04640856f48a28e586`. `git diff --name-status` is empty for `app/lib`, `app/android`, app/workspace manifests and lockfiles, and `packages`; the intervening WSS test and Android documentation changes are outside shipped product inputs.
- The committed workspace-root `pubspec.lock` SHA-256 is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` at both endpoints. The shared worktree's uncommitted root lock (`9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`) and unrelated macOS design/probe changes were excluded.
- This carries forward only previously recorded unsigned arm64 Release APK/AAB static 16 KB checks, Flutter analysis, and isolated test-signed `.integration` 4 KB cold-start evidence for unchanged committed product inputs. No rebuild, test, install, or device run occurred in this continuity check. Formal product signing and physical 16 KB runtime remain open; this does not establish production Host behavior. No Keychain, Host, or ADB operation occurred.

## 2026-12-04 current HEAD `085c66d` continuity from the A4 ordinary Release build

- The A4 progress record at `62a97db` includes an ordinary arm64 Release APK rebuild after the Debug NodeProbe integration: SHA-256 `d094614f599d28da197c4b45a8b715a1f5bbd77101d7ecd4b2932d32314cade2`, unsigned, no NodeProbe DSO or `assets/a4-*`, seven arm64 DSO load segments statically aligned, and APK `zipalign -P 16` passed. This record does not claim an A8 cold-start run for that package.
- Compared product inputs from `62a97db` through current HEAD `085c66def076417883091863b0b9067c8f5fb14f`: `app/lib`, `app/android/app`, Android settings/build files, app/workspace manifests, `packages`, and committed root `pubspec.lock` have no changes. The committed lock SHA-256 is `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` at both endpoints. The user-owned working-tree lock (`9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`) is excluded.
- This is source-input continuity for the recorded unsigned Release static package checks only. It does not extend the older `ec06803` `.integration` cold-start result across the A4 product-source additions, and no new APK/AAB was built or installed here. Formal signing and physical 16 KB runtime remain open; no production Host behavior is established. No device/ADB, emulator, Host/LAN, Keychain or Keystore operation occurred.

## 2026-12-04 current HEAD `200c128` arm64 Release rebuild and static recheck

- **Source and dependencies:** built in a new detached worktree at `200c1280bf3156462071236ef04e4c2ae062918c`. `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` succeeded; the workspace-root `pubspec.lock` remained SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. Flutter 3.47.8.
- **Artifacts:** `flutter build apk --release --target-platform android-arm64 --no-pub` succeeded; APK SHA-256 `36739c4221003f1c5171865c6c68d1ed6ec5edc9915916673246244bf51c0d92` (27,847,624 bytes). `flutter build appbundle --release --target-platform android-arm64 --no-pub` succeeded; AAB SHA-256 `684fc3f7457630baeb9fa3752556ae0e79978b214817d3f901f088a6996961cf` (25,588,493 bytes). Both contain seven arm64 DSOs and no NodeProbe, NodeBridge, `libnode`, npm, or `node_modules` entries.
- **Static checks:** Build Tools 36.0.0 `zipalign -c -P 16 4` passed for the APK; APK and AAB ZIP CRC checks passed. The APK/AAB each contain 20 arm64 `PT_LOAD` segments; every segment has `p_align >= 0x4000` and congruent file-offset/virtual-address remainders modulo 16 KB. Bundletool 1.18.3 SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29` passed `validate`; `dump config` reports `PAGE_ALIGNMENT_16K`.
- **Boundary:** the product APK/AAB are unsigned (`apksigner verify` reports `DOES NOT VERIFY`; `jarsigner` reports the AAB has no manifest and is unsigned), as configured. This was a host build/static check only: the artifacts were not installed or run, and no 16 KB device is available. Formal signing and 16 KB system runtime remain open. No Keychain/Keystore, Host/LAN, ADB, emulator, or UI operation occurred.

## 2026-12-08 A8 普通 arm64 Release AAB 与离线分包

- 源码基线 `3495fd17c034db990d9c970834ae112767ef6821`，workspace 根锁 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。未启用 A3/A4 探针或隔离应用构建选项。沿用该基线的普通 Release APK，使用缓存离线生成 arm64 AAB。普通包名为 `io.github.guog962464.aggregate`。
- APK 27,913,224 bytes，SHA-256 `f82a9ac2211b5873bb11b4e7836db9e00aa679af0e4e54512fd79bcb9ee67b0a`。AAB 25,662,831 bytes，SHA-256 `9a3b8443171584a87d2b37b663e2347f6e29d38d4b5dd93b5975db36666b8f16`。两个普通产物均未签名。ZIP CRC、APK `zipalign -c -P 16 4` 通过。APK 和 AAB 各含七个 arm64 DSO，逐库哈希一致，20 个 `PT_LOAD` 均满足 16 KB 静态对齐和 offset/vaddr 同余。两包均无 Node 探针原生库或 A3/A4 资源。
- 固定 Bundletool 1.18.3 JAR SHA-256 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`。`validate` 通过，`dump config` 报告 `PAGE_ALIGNMENT_16K`。使用 arm64/API 35、476dpi、zh-CN/en 的离线设备配置生成五个分包（base、arm64、密度、中文、英文）。分包集 SHA-256 为 `7e69e84bc1722b69e41518bb3e273e28bf87feb25b91d13bfced64e9ad527690`。五个分包均通过 ZIP CRC、`zipalign -c -P 16 4` 和同一临时证书的签名验证，arm64 分包的七个 DSO 与普通 APK/AAB 完全匹配。临时签名密钥已移除。
- 本轮只覆盖宿主机离线构建、分包和静态检查。未安装产物，正式签名与 16 KB 实体设备运行仍待完成。

## 2026-12-08 A8 锁定依赖的离线回归

在 `0680e66` 的隔离源码副本运行 `flutter pub get --offline --enforce-lockfile`，根锁文件 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。沿用既有验收范围，排除 `accessibility_test.dart`、`workspace_search_semantics_test.dart` 和 `macos_dynamic_backdrop_text_contrast_test.dart`。基线 69 个 app 测试文件的 433 项全部通过。同步本次改动并加入新测试文件后，以 `flutter test --no-pub --concurrency=2` 运行同一范围，70 个文件的 437 项全部通过，无跳过。

共享包另有 18 项测试通过，其中 contracts 9 项、domain 3 项、runtime 2 项、connectors 4 项。connectors 首次从包目录运行，未能定位仓库根目录的 fixture，回到仓库根目录用 `dart test packages/aggregate_connectors/test` 运行通过。这些结果只覆盖宿主测试，不含无障碍验收、设备运行或生产 Host。

用同一隔离副本和提交锁在 app 目录运行 `flutter build apk --release --target-platform android-arm64 --no-pub` 和 `flutter build appbundle --release --target-platform android-arm64 --no-pub`。Gradle 使用离线缓存，两项退出码均为 0，未设置探针或隔离包选项。

| 普通 Release 产物 | 字节数 | SHA-256 |
| --- | ---: | --- |
| arm64 APK | 27,913,224 | `47d47ed3242e16623d542c540e958ae5251b592e270447feb53c6476fe959244` |
| arm64 AAB | 25,666,254 | `72ba9e4db49f2614f8c5caaccdab65bf34b0819f5da37d0bed1705c5adeb26ad` |

APK 包名为 `io.github.guog962464.aggregate`，通过 Build Tools 36.0.0 的 `zipalign -c -P 16 4` 检查。两包 ZIP CRC 均通过，七个 arm64 DSO 逐库哈希一致，各自 20 个 ELF 加载段均满足 16 KB 对齐和文件偏移同余。未发现 NodeBridge、NodeProbe、libnode 或 npm 资产。Bundletool 1.18.3 校验 AAB 成功，配置标明 `PAGE_ALIGNMENT_16K`。apksigner 和 jarsigner 检查确认普通 APK 和 AAB 均未签名。未运行设备测试，正式签名和 16 KB 真机验收仍开放。

### 2026-12-08 从干净检出验证应用回归和普通 Release

以 `5e408ec` 的 Git 归档为基线，使用提交锁离线恢复依赖（`flutter pub get --offline --enforce-lockfile`）。首次测试有 453 项通过，1 项失败：semver 安装内容校验用例试图从未纳入仓库的 NodeProbe npm 资产目录复制源码。修正后，宿主测试直接读取 `test/fixtures/npm/semver-7.8.6.tgz`，先检查固定 SHA-512 再解包。仍检查真实包的锁文件、bin、文件总数和内容摘要，并故意更改单个文件的一个字节验证能否被拒绝。实机用例继续单独检查手机上的实际安装目录。

在同一份干净检出中加入本次测试改动后，`flutter test --no-pub --concurrency=2` 运行既定范围内的 75 个应用测试文件，454/454 通过。沿用 A8 的三个排除文件：`accessibility_test.dart`、`workspace_search_semantics_test.dart`、`macos_dynamic_backdrop_text_contrast_test.dart`。四个共享包从仓库根运行 `dart test`，18/18 通过。应用 `flutter analyze --no-pub` 无问题。根锁文件 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。

另一份相同源码和测试输入的干净归档通过离线 Gradle 构建普通 arm64 Release（`flutter build apk` 和 `flutter build appbundle`，均使用 `--release --no-pub --target-platform android-arm64`）。应用 ID 为 `io.github.guog962464.aggregate`，版本为 0.3.7+8。

| 产物 | 字节数 | SHA-256 |
| --- | ---: | --- |
| APK | 27,978,760 | `6e9b33e686173710bf97eea6984ae943e43b461de0901dc66ac3cd714c943422` |
| AAB | 25,688,426 | `413f91dd4e9a0ff6ad5da2978bc098dc93c955a219709dad447ad7e17bf0add3` |

两包 ZIP CRC 正常，七个 arm64 原生库逐库相同，各自 20 个 ELF 加载段满足 16 KB 对齐与文件偏移同余。APK 通过 `zipalign -c -P 16 4`。Bundletool 1.18.3 的 `validate` 通过，BundleConfig 为 `PAGE_ALIGNMENT_16K`。两包均无本次 semver 源归档、实验用 Node 库、npm 资产或 Node 服务声明。apksigner 和 jarsigner 确认普通产物仍未签名。本次没有安装或启动这些包，生产 Host、正式签名、历史原生崩溃及 16 KB 实体设备验证仍开放。

### 2026-12-08 普通 Release 在最低、目标及现有手机配置上的分包选择

在 `4b59e01` 工作树从 `app/android` 运行 `./gradlew --offline :app:assembleRelease :app:bundleRelease -Ptarget-platform=android-arm64`。根锁文件 SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。普通 APK 和 AAB 均未签名。固定 Bundletool 1.18.3 校验 AAB 后用仅限本次的临时证书生成完整 APKS，再用三个本地 JSON 设备配置分别执行 `extract-apks`。未连接设备。产物均为 `io.github.guog962464.aggregate` 0.3.7+8 所用的普通 arm64 Release。

| 输入配置 | 选出的 APK | base 声明的最低 API |
| --- | --- | --- |
| API 24，160 dpi，中文 | base、arm64、mdpi、zh | 24 |
| API 35，476 dpi，中英文 | base、arm64、xxhdpi、zh、en | 32 |
| API 36，640 dpi，英文 | base、arm64、xxxhdpi、en | 32 |

三组 base 的 targetSdk 都是 36。API 35、36 选到了同一个较高 SDK 变体，不能要求其清单与最低版本分包逐字节相同。反向检查中，arm64/API 23 与仅支持 x86_64 的 API 35 配置分别因 SDK 和 ABI 不兼容被拒绝，两者都没有提取出 APK。

[离线比对工具](../app/tool/verify_android_release_payload.py)逐文件校验普通 APK、AAB 基础模块及每一组已选分包。23 个文件的完整集合与 SHA-256 全部一致，包括 1 个 DEX、7 个原生库、10 个 Flutter 资源、3 个扫码模型和 2 个基线配置文件。用法为 `python3 app/tool/verify_android_release_payload.py PRODUCT.apk PRODUCT.aab MIN24_DIR API35_DIR API36_DIR`。工具不比较分包时会重写的清单与资源表，也不检查签名。四个单元测试覆盖正常映射及缺失、多出、内容改变、重复和 DEX 放错目录。

另用 Build Tools 36.0.0 校验各选中 APK 的包名、版本号、签名与 ZIP 对齐。13 个选择结果（含跨配置复用的 APK）均通过 CRC、同一临时证书签名及 `zipalign -c -P 16 4`。未发现 NodeProbe 或本机 stdio Service 的清单声明。包内 7 个原生库的 20 个 PT_LOAD 均满足 16 KB 对齐和文件偏移与虚拟地址同余；AAB 为 `PAGE_ALIGNMENT_16K`。

| 产物 | 字节数 | SHA-256 |
| --- | ---: | --- |
| 普通 APK | 28,527,156 | `35db6ec21d54d34ef124c0f8d9aa1fca162f7420c400274885577fc581531df8` |
| 普通 AAB | 26,247,575 | `5aa10457bcf4fc697cdbe4c1d96ae71b6447b46a40210616b4fa25355f8766f7` |
| 临时签名的完整 APKS | 91,036,917 | `7661885d6c79754f8f3b9167395ab6469cbd5a94927b170a6861c5f73bb635ba` |

临时私钥已清理。这里验证的是离线分包选择及交付内容；没有执行安装、系统启动或线上分发。正式签名和 16 KB 实体设备运行仍待验收。

### 2026-12-08 arm64 原生库静态对齐复验

新增 app/tool/verify_android_native_alignment.py，用于逐库验证 APK/AAB 的 arm64 PT_LOAD 对齐、offset/vaddr 余数，以及 GNU_RELRO 页尾是否与后续可写数据共用一页。A4 隔离 runner 在 ZIP 对齐检查之后、允许安装之前调用同一检查。范围参见 [Android 16 KB 页面指南](https://developer.android.com/guide/practices/page-sizes)。

基于 a8383a5 源码和提交版 workspace lock，使用 flutter build apk 与 flutter build appbundle，均带 --release --no-pub --target-platform android-arm64，完成普通 Release 构建。APK 和 AAB 的 7 个 arm64 库字节一致，全部通过 ELF 检查。Build Tools 36.0.0 的 zipalign -c -P 16 4 通过，Bundletool 1.18.3 validate 通过并从 AAB 读到 PAGE_ALIGNMENT_16K。普通包 ID 为 io.github.guog962464.aggregate，仍未签名，包中没有 NodeBridge 原生及 npm 负载。

- 普通 APK SHA-256 9c1681774318186435c13152e38a8c0d8bb30339311d62645b0b272e06435d79
- 普通 AAB SHA-256 435819ac5783b86d7449b28a9a24f35ff584912bf015ebf19378e9dfd2d409ff
- A4 Node 26 stdio 隔离 APK build-only 通过，10 个 arm64 库和 APK ZIP 对齐通过，SHA-256 d8abebe77ccf21a2c18d977ea70c55c35e5efd5e60e2d7433d0173cb2da99713

新增检查器回归 4/4，A4 runner 单测 41/41。此轮只构建和检查工件。正式签名、普通 Release 接入本机 Node 以及实体 16 KB 运行仍待验收。

### 2026-12-08 隔离 Release 冷启动前置校验

冷启动 runner 在调用 ADB 前校验隔离 applicationId、非 debuggable、签名以及 16 KB ELF 和 APK ZIP 对齐；支持 --validate-only。真机阶段确认桌面处于前台再安装，并检查测试包卸载结果。现有 Node 26 隔离 Debug APK 作为负例，在 ADB 前被拒绝。

从 c8ecdcc 以 flutter build apk --release --no-pub --target-platform android-arm64 --android-project-arg=aggregateIsolatedIntegration=true 构建隔离 APK。SHA-256 b765fe486f74b0eea9be0a0bd9008315232a3049d0118c88bc32ee7463a24b30；测试证书 SHA-256 55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832。Build Tools 36.0.0 签名和 ZIP 对齐检查通过，7 个 arm64 库 ELF 对齐通过。Android 工具相关宿主测试 60/60。

LGE-AN10 在线且页面大小 4096 字节，但唤醒后仍显示锁屏。运行器在安装前拒绝继续，隔离包未安装。此轮冷启动尚未执行，待设备解锁并留在桌面。

### 2026-12-08 当前普通 Release 的交付分包对齐

将分包交付检查接到 app/tool/verify_android_release_payload.py 的 --zipalign 参数。先对比普通 APK、AAB 和每组已选分包的载荷，再检验 ELF 与每个实际可安装 APK 的 ZIP 对齐，避免仅检查 AAB 的对齐配置。

对 394d98e 当前分支重建普通 Release APK，SHA-256 仍为 9c1681774318186435c13152e38a8c0d8bb30339311d62645b0b272e06435d79。使用同一产品源码的既有 AAB（SHA-256 435819ac5783b86d7449b28a9a24f35ff584912bf015ebf19378e9dfd2d409ff），由固定 Bundletool 1.18.3 和临时测试证书生成 APKS。API 24 / 160 dpi / 中文，API 35 / 476 dpi / 中英文，以及 API 36 / 640 dpi / 英文分别选出 4、5、4 个 APK。三组各自与普通 APK 和 AAB 的 23 个载荷文件字节一致，原生 ELF 和每个 APK 的 16 KiB ZIP 对齐通过，13 个已选 APK 的签名均验证通过，为同一临时证书。APKS SHA-256 f90dfa5d24b4dbf672b96f5ff40cf19a6e38f852bd1b9f1cdb99b9912c8594d6。

Android 工具回归 61/61 通过，其中新增测试验证任何已选分包对齐失败都会使验收失败。本轮未安装分包，正式签名、当前隔离包的 4 KB 冷启动和 16 KB 实体机仍待验收。

### 2026-12-08 A4 的 16 KiB 实机入口准备

A4 真机 runner 保留原 LGE-AN10 / 4096 字节的默认路径。拿到实体 16 KiB arm64 设备后，在既有 Node 26 输入和 ALLOW_DEVICE_TEST=1 前提下，可使用 `python3 app/tool/run_android_a4_user_package_test.py --scenario stdio --run-device --device SERIAL --page-size 16384`。必须显式指定设备，检查该设备实际 PAGE_SIZE、arm64 ABI、模拟器标记以及设备当前桌面，再检查隔离包未安装。结束后按实际桌面校验前台恢复。A8 的 Release 冷启动共用同一桌面前置检查。

Android 工具测试 66/66 通过。LGE-AN10 实时读回 4096 字节，16 KiB 预检正确拒绝；其 4 KiB 和 Release 冷启动预检也因设备仍锁屏而退出，未安装测试包。此轮验证的是运行器前置行为，16 KiB 实体安装运行及当前隔离 Release 的 4 KiB 冷启动仍未执行。

### 2026-12-08 当前隔离 Release 的 4 KiB 真机冷启动

LGE-AN10 恢复并留在桌面后，从 adc39d5 重新构建隔离 Release：flutter build apk --release --no-pub --target-platform android-arm64 --android-project-arg=aggregateIsolatedIntegration=true。APK SHA-256 ed2c1ae47277e3f29ca9ce18fb135e46c31d008afc3c51a396c9251cb1fa2f28。runner 确认隔离 applicationId、测试签名、非 debuggable、7 个 arm64 库的 ELF 及 APK ZIP 对齐。

设备现场报 API 35、PAGE_SIZE=4096。运行结果为 Status: ok、LaunchState: COLD，TotalTime 1328 ms、WaitTime 1330 ms；3 秒后 PID 24572 仍活跃且 MainActivity resumed，启动检查窗口内未匹配到隔离包崩溃。隔离测试包已卸载，设备回到 HONOR Launcher。此结果关闭当前隔离测试签名包的 4 KiB 冷启动验证，正式签名、生产 Host 和实体 16 KiB 仍待验收。

### 2026-12-08 隔离 Release AAB 分包的 4 KiB 真机冷启动

以 `ea9f03f` 构建 `flutter build appbundle --release --no-pub --target-platform android-arm64 --android-project-arg=aggregateIsolatedIntegration=true`，退出 0。Bundletool 1.18.3 的 `validate` 通过，`dump config` 报告 `PAGE_ALIGNMENT_16K`。从 LGE-AN10 读取设备规格，按 API 35、560 dpi、zh-CN 和 arm64 优先生成测试签名 APKS，再用相同规格提取四个 APK：base、arm64-v8a、xxxhdpi 和中文资源。每个 APK 均是隔离 applicationId，通过 `apksigner verify` 和 `zipalign -c -P 16 4`。七个 arm64 原生库均通过 ELF 对齐检查，并与 AAB 对应文件逐字节相同。AAB 未包含 NodeBridge 的库或资源。

- 隔离 AAB SHA-256 `7e5daaa367803f8652a6766e76f59b02b2ff106a9eba6b141e42f2534230b5ad`
- 设备专用 APKS SHA-256 `4955a6bd02192c33123f4b0bed10d2fc220c59ba678334f5e0c45d70af41e2d1`

安装前实测 `PAGE_SIZE=4096`，确认桌面在前台、隔离包未安装。用 `adb install-multiple` 一次安装四片，设备上的 `pm path` 回读也恰好为这四片。用 `am start -W` 首次启动得到 `Status: ok`、`LaunchState: COLD`，`TotalTime=1246 ms`（单次观察）。三秒后 PID 仍存活，MainActivity 仍在前台，同一启动窗口的 crash buffer 未匹配到隔离应用崩溃。仅卸载本轮隔离包，普通包的安装路径前后一致，Launcher 恢复前台。现场核验日志保留于 `/private/tmp/aggregate-a8-isolated-splits.tIMWIn/device-run.txt`，SHA-256 `da6c99b80773329f2db75be34e0cfcefc9147361db4bf7b10a22f6a8f0b94e21`。

此轮覆盖由本地 AAB 生成的设备专用分包在 4 KiB 实机上的安装与冷启动。正式签名、应用商店交付、生产 Host、带本机 Node 的 Release 及 16 KiB 实体运行仍待验收。

### 2026-12-08 · b276563 普通 Release 与隔离冷启动复验

以 `b2765636adbadd9b2e8089512e249f75b8d37f12` 为基线，从 `app/` 用 `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` 恢复依赖。workspace 根锁 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` 未变。执行 `flutter build apk --release --no-pub --target-platform android-arm64` 和 `flutter build appbundle --release --no-pub --target-platform android-arm64`，均退出 0。

- 普通 APK SHA-256 `90592188edd66f06c4138c2d1c11d46c7567a83c4ec611a7a104753a8f3729cb`，普通 AAB SHA-256 `4dd4fef50abf93d027feb3e465bf3fdff09dac5e9fb1a579757e80cf7ceb0aad`。两包 ZIP CRC 通过、七个 arm64 库逐字节一致并通过 ELF 16 KiB 检查。APK 包名为 `io.github.guog962464.aggregate` 0.3.7+8，Build Tools 36.0.0 的 `zipalign -c -P 16 4` 通过。固定 Bundletool 1.18.3 的 `validate` 通过，AAB 配置为 `PAGE_ALIGNMENT_16K`。未发现 Node 服务声明、Node 桥运行库或 npm 资产。
- 普通 APK 的 `apksigner verify` 返回 `DOES NOT VERIFY / Missing META-INF/MANIFEST.MF`，AAB 的 `jarsigner` 报未签名。二者为未签名构建产物。另用同一 APK 命令加 `--android-project-arg=aggregateIsolatedIntegration=true` 生成测试签名隔离 APK，SHA-256 `1af5f2b76941a820d819260d15275f6d2d21c3bc1a20282dd23ebd3af0992273`，测试证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。
- 隔离 APK 经 `python3 app/tool/run_android_release_cold_start.py --device AEMN022427001360 --page-size 4096 --apk "$out/integration.apk"` 退出 0。LGE-AN10 页大小现场为 4096，`LaunchState: COLD`，MainActivity 恢复且 PID 22909 存活，单次启动 TotalTime 2276 ms，runner 未见新匹配崩溃。确认测试包移除及 HONOR Launcher 前台。产物和日志在 `/private/tmp/aggregate-a8-b276563.wSXaay`。

本轮未安装普通 APK 或 AAB，当前基线 AAB 分包未作设备复跑。正式签名、普通带 Node 产品 Release、生产 Host、历史 SIGABRT 根因及 16 KiB 物理设备运行仍待验收。

### 2026-12-08 · 带独立 Node Worker 的隔离 Release AAB

复用 `a481612` 的测试签名隔离 Release APK 和配对 AAB，SHA-256 分别为 `9de2d0aa667099fbdd755230102982ea38011b70aae0a7f24c9b67346c27e3a2` 与 `8a2daf9a2752d5b9d8bc2356707b3c5b1b7e99edc8cc3ec7185c6010d730ab99`。固定 Bundletool 1.18.3 从 LGE-AN10 获取 arm64 优先、API 35、560 dpi、zh-CN 设备规格，以测试证书依次执行 `build-apks --device-spec`、`extract-apks --device-spec`。四片 base、arm64、xxxhdpi、zh 均为 `io.github.guog962464.aggregate.integration`，版本号 8，使用相同测试证书，签名及 `zipalign -c -P 16 4` 通过。APKS SHA-256 `44f02cad07d9cb1e15a6fdce1f3240a8d5fb52c1d694744d35022e445dc8a2d6`。

`verify_android_release_payload.py` 验证 APK、AAB 与所选分包的 1,794 项 base module 载荷一致，并通过 ELF/ZIP 对齐检查。结果 JSON 的 SHA-256 为 `efcf3b7c07c59aad857909c0bd577aef2011eee16ef17e2f6f3915635dd65906`。载荷比较范围为代码、资产、原生库及 Java 资源；Android 编译资源、清单和签名另行核对。

真机 `run_android_release_cold_start.py --page-size 4096 --apk … --aab … --split-dir …` 退出 0，设备回读四片哈希一致，MainActivity 冷启动成功，PID 3800 存活，TotalTime 2772 ms。清理后再次安装同一组分包，回读哈希再度一致。临时同签 instrumentation 通过私有 Binder 获得应用 UID 11365、独立 Worker UID 99874、PID 6156、Node v26.14.0 与退出码 23。两个检查窗口未见新增匹配崩溃。隔离包、测试工具包均卸载，普通包安装状态一致、Launcher 前台。产物与两份运行日志在 `/private/tmp/aggregate-a4-release-uid-final.tBYi8L`。

本轮证明当前隔离 Release 分包的 4 KiB 安装、冷启动和独立 Worker 固定脚本。真实 registry CLI/MCP 界面由同载荷的整包验收记录覆盖，分包上的 registry 界面流程未重复运行。普通产品 Release、生产签名、应用商店分发、16 KiB 设备和历史 SIGABRT 根因仍开放。

### 2026-12-08 · 原生强制隔离 Release 分包的产品运行

以 `ce3f582` 的测试签名隔离 Release AAB（SHA-256 `5b92458ea3eb602ee9c3c8888d12256ce4aba0181e73dc47d3e8e29ae726536e`）为输入，用同一固定 Bundletool 1.18.3 和 LGE-AN10 现场设备规格生成 APKS，提取 base、arm64、xxxhdpi、zh。与配对 APK `e6c358aab168162e6cd0ab2b1858f7893d3039840d6614d9139c4df88104fece` 比较，1,794 项 base module 载荷一致，四片通过包名、非 debuggable、签名与 16 KiB 静态 ELF/ZIP 检查。APKS SHA-256 `2809d15c9546d7cb87f36be0b4802e06982a7ff7852736309c6a55f8d49ae667`，比对 JSON SHA-256 `54794119cfaa3223a9342ab4da1588d68b5f1c00be9d406d85fe7a42b11473ea`。

LGE-AN10 现场页大小 4096，Launcher 前台、普通与隔离包均未安装。安装完整分包集，回读四片哈希一致，MainActivity 冷启动成功（单次 1535 ms）。始终操作由这四片安装的真实产品界面：

- 新装 `semver@7.8.6`，保存命令入口，执行 `["1.2.3"]` 得 stdout `1.2.3` 和退出 0，界面无本机终端入口。系统记录 `NodeIsolatedCliService` PID 17131／UID 99895。
- 新装 `@modelcontextprotocol/server-everything@2.4.1`，原始 bin 以 `["stdio"]` 通过握手与发现、保存，工作台显示含 semver 在内的 36 项。Echo 返回 `Echo: strict-split-registry`，读取 `architecture.md` 显示 URI、Markdown MIME 与发布文档标题。应用 PID 15538／`u0_a1370`，MCP Worker PID 18306／`u0_i9897`。
- 仅停止并重启测试包。工作台恢复 36 项，应用 PID 18861，独立 Worker PID 18987／`u0_i9898`，确认重建了服务会话。重启后未另发工具调用。

比较安装前至恢复检查后的 crash buffer，未见新增隔离包匹配行。隔离包和临时 UI dump 已移除，普通包未安装且 Launcher 前台。证据位于 `/private/tmp/aggregate-a4-native-strict.0clbSb`。本轮覆盖当前严格内部 Release AAB 选定分包的 4 KiB 产品流程。普通产品 Release、正式签名及商店交付、独立 UID PTY、历史 SIGABRT 根因和 16 KiB 物理执行仍待验收。

### 2026-12-08 · 普通包名测试签名整包更新到 AAB 分包

在 LGE-AN10（现场页大小 4096、HONOR Launcher 前台）确认普通及隔离包均未安装。以 `de1a7f8` 的普通包名候选整包生成本地测试签名副本 `upgrade-seed.apk`，SHA-256 `e2ba8222e11e799b4b98d00c8faf3ab80d8d5230cfd5b951dd380d1b2d50b07f`。安装后通过真实界面新装 `semver@7.8.6` 和 `@modelcontextprotocol/server-everything@2.4.1`，保存 CLI 与 MCP，握手发现后工作台有 36 项。

以裁减后 `d0b67f1` 普通包名 AAB（SHA-256 `703cff9d8a589a5543109a6beecb80ddb4c3ae26302cc0e49da71472faa0b3c3`）生成相同本地测试证书签名的设备 APKS，SHA-256 `e59bf920bd3aa1691a0c785f96088beb2bd07e9c49af192fa04b269acfb94b48`。Bundletool 1.18.3 选择 base、arm64、xxxhdpi、zh 四片。普通包名、versionCode 8、同签名证书、静态 ELF/ZIP 及 APK/AAB/分包的 1,786 项载荷一致性均通过。载荷报告 SHA-256 `20c029fa7898e3052fcb0210093919a1cb30d5a89bcfedba0836b5c38363dab7`。

更新前回读已安装整包哈希，确认是本轮测试副本。以 `adb install-multiple -r` 替换为四片，同 versionCode、不清除数据，设备回读四片哈希均匹配。冷启动后两个连接及全部 36 项恢复，无需重新安装 npm 包。经恢复连接发起 `semver ["2.3.4"]`，stdout `2.3.4`、退出 0；MCP 返回 `Echo: retained-after-split-update` 并可读取 `architecture.md`。应用 UID 保持 `u0_a1372`，PID 27546 变为 30492，MCP 独立 Worker PID 29926 变为 30743／UID 99905，后续 CLI 启动异 UID PID 31359／99906。

崩溃缓冲区从种子包安装至分包实测结束未见新增普通包匹配行。清理前再核对四片哈希，仅卸载本轮测试包，Launcher 恢复。日志、UI XML、回读哈希和命令脚本位于 `/private/tmp/aggregate-node-product-assets.TE0my5`。证据覆盖同测试证书、同版本号、不同候选源码的整包到分包数据保留。正式签名、正式装机升级、商店交付、发行许可、独立 PTY 和 16 KiB 物理设备仍开放。

### 2026-12-08 · 隔离 Release 冷启动的崩溃判定

隔离 Release 冷启动 runner 复用 A4 的标记窗口崩溃审计。采集在安装前启动，审计覆盖安装到 Activity 首次启动观察期。即使 MainActivity 已恢复且 PID 存活，只要观察到目标包崩溃、标记缺失或审计结果未知，本轮冷启动即失败，并仍尝试清理本次安装的隔离包。APK 与 AAB 分包共用这条判定路径。

`PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s app/tool -p 'test_run_android*.py'` 通过 55 项，包括冷启动流程对干净审计、崩溃和审计未知的回归。本轮未运行设备；既有冷启动证据仍以各次记录的设备页大小和日志窗口为准。

用 `db47a86` runner 在 LGE-AN10 的 4 KiB 系统上复验既有测试签名隔离 Release 分包。同组 APK SHA-256 为 `9de2d0aa667099fbdd755230102982ea38011b70aae0a7f24c9b67346c27e3a2`，AAB 为 `8a2daf9a2752d5b9d8bc2356707b3c5b1b7e99edc8cc3ec7185c6010d730ab99`。现场回读四片 SHA-256 一致。MainActivity 报告 `LaunchState: COLD`、1564 ms，启动观察时 PID 5160 存活。标记日志窗口未见目标隔离包崩溃，runner 退出 0。结束后 user 0 无 Aggregate 包，HONOR Launcher 回到前台。留存 `/private/tmp/aggregate-a8-marked-cold.R0KDcq/cold-start.log` SHA-256 `55e48aa674b5b5ecfefdae69985588e75b5b48da04098cfe75958da612a3fc3c`。本轮仅验冷启动，正式签名、16 KiB 真机及历史 NodeProbe SIGABRT 的根因仍开放。

分包冷启动 runner 在连接设备之前验证整包及每片 APK 的签名，并比较当前签名者证书 SHA-256 集合。证书不同或验签工具未提供证书摘要时拒绝该组分包。56 项 runner 测试通过，覆盖同签、异签和摘要缺失。既有四片测试签名包与整包实际执行 `--validate-only` 通过，包含 payload parity 与 16 KiB 静态对齐。本轮验证同签一致性，正式签名和签名轮换仍需单独验收，未操作设备。

### 2026-12-08 · 含扫码通知的普通候选分包复验

以 `ea48766` 生成的普通包名 AAB 为输入，用 Bundletool 1.18.3、LGE-AN10 的既有设备规格及本机 Android Debug 测试证书生成四片。APK、AAB 与四片合计 1788 个 DEX、原生库、资产和 Java 资源条目匹配，包含两份原样交付的 ML Kit 通知。四片验签通过，APK ZIP 与 arm64 ELF 的 16 KiB 静态对齐通过。APKS SHA-256 `ae600b276779c351046022d95aea755cfb31a987dc8eda4f7cbbb8dc65711ade`，`split-parity.json` SHA-256 `df796ecc6decb6d353a9b7d406a9b3c282675ba10f53c919fa4f4a3323db39f0`。

LGE-AN10 现场页大小 4096，user 0 预检无 Aggregate 包。两轮安装均回读到预期四片哈希。首轮 Activity 已报告冷启动，脚本因只识别完整 Activity 类名而未通过前台断言。修正短类名匹配后复验退出 0，MainActivity 冷启动 1295 ms，PID 10645 存活且页面 resumed。两轮均卸载本次测试包并验证桌面恢复。日志分别为 `/private/tmp/aggregate-a3-mlkit-notices.1bxk5b23/device-cold-start.log` 和同目录的 `device-cold-start-retry.log`。本次仅覆盖同测试证书分包的全新安装及冷启动，未运行扫码业务或专门的标记窗口崩溃审计。正式签名与 16 KiB 真机仍开放。

冷启动 runner 现在以 `am start -W` 的 `LaunchState: COLD` 和主用户的精确前台 Activity 为通过条件。前台断言按 Android 组件语义解析完整类名和相对类名，并拒绝相似包名、相似 Activity 和其他 Android 用户。58 项 runner 自动化通过，含 warm launch 拒绝、短类名与错误组件回归。LGE-AN10 上既有隔离 Release 四片回读匹配，4 KiB 冷启动 1715 ms，PID 12112 存活，标记窗口未见目标包崩溃，runner 退出 0。测试后 user 0 没有 Aggregate 包，桌面恢复。日志 `/private/tmp/aggregate-a8-cold-status.TFATzU/cold-start.log`。本轮仅验隔离分包，不替代 16 KiB 和正式签名。

### 2026-12-08 · 普通 Node Release 候选重建与 4 KiB 冷启动

在 `86b3bde` 以固定 Node 26 输入、普通包名候选和严格隔离开关重建 arm64 Release APK/AAB，纳入 CLI 的 60 秒预算及 MCP 日志修正。APK SHA-256 `f76b0173fd8409480443a2cca7b36f2190e83bf0188cf88dd4ff9759c3f05bd4`、AAB `0c24691862b6fc084364a5ffac772ca998ec41bb09a6f550dca863b22d4706b8`，两件均为未签名构建产物。Bundletool 1.18.3 校验通过且声明 `PAGE_ALIGNMENT_16K`。用既有 LGE-AN10 规格生成测试签名 APKS，SHA-256 `6d4d66f546adf44f02ee81af374cce16cb8fda8d49c754aba247b59b410b8dcb`；四片验签与 16 KiB ZIP、10 库 ELF 对齐通过。APK、AAB 和四片的 1788 个载荷条目一致。与上一候选相比，比较范围内仅 DEX、Flutter AOT 及两个 baseline profile 条目改变，扫码通知和其余原生库一致。

新产物目录为 `/private/tmp/aggregate-product-runtime-refresh.0rcsfvhz`。APK/AAB SBOM 分别含 483/385 个组件，通过 CycloneDX 1.6 格式及引用检查，组成仍 `incomplete`。`product-apk.cdx.json` SHA-256 `3cbe9760e0c63754db48bc3c0f0cf60a67e7a9db8c62c030359d7789fea83e66`，`product-aab.cdx.json` 为 `666124f1313a1d81b152773fc1f5d4336864cf269e059171894beaff00f8088d`。`split-parity.json` 为 `ed6e86f87bc20d22af5807198afd27da536bec06dd79e25c038b59b41b20d233`。

LGE-AN10 现场 4096 bytes/page，确认普通与隔离包均不存在后以普通包名安装测试签名的四片，回读哈希均匹配。冷启动耗时 1835 ms，PID 11231 存活且 MainActivity 恢复。仅卸载本次安装包并确认桌面恢复，留存 `device-cold-start.log`。本轮没有在该候选上执行 npm 命令、超时或专项崩溃审计；正式签名、完整许可和 16 KiB 真机仍开放。

### 2026-12-08 · 当前 Android 候选分支离线回归

基线 `de46c84`，以 `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` 恢复提交锁定的依赖，锁文件 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。在 `app` 执行 `flutter test --no-pub --reporter expanded test/android_*_test.dart test/host_*_test.dart test/connection_setup_dialog_test.dart`，238 项通过；`flutter analyze --no-pub` 无问题。

同一基线下，`flutter test --no-pub --reporter expanded` 为 499 通过、1 失败，退出 1。失败发生在 macOS 变体的 `glass button labels remain readable over the live scene`，普通按钮样本对比度约 4.00，低于 4.5；单独重跑同一用例仍失败。日志留在 `/private/tmp/aggregate-current-flutter.OUG2Xy/`。本轮仅执行宿主测试与分析，Android 定向组通过，全量 Flutter 回归门槛仍开放，同时未新增设备、生产 Host 或正式签名证据。

补充对比度诊断：当前的 4.002652104649418 与 12 月 3 日 `2cd5a58` 的数值及采样条件一致；因此该失败早于当前 Android 候选的近期改动。以同一测试为对照，临时强制按钮走矢量绘制回退仍得到 4.002652104649418；在每个采样点额外推进一帧，失败提前至 daylight 0.551，约 3.99。像素探针还在标签水平范围内记录到与右侧间距接近的灰度。现有证据不足以确定合成层的根因，不能把问题单独归因于运行时 shader、单帧延迟或某一个边缘像素。诊断改动均已撤回，原断言和控件未改。日志位于 `/private/tmp/aggregate-contrast-diagnostic.IRVJvl/`。

后续通过失败帧确认采样误差。800×600、DPR 1 的复现图中，普通按钮已在设置滚动视口上缘之外，旧用例把其布局矩形仍在窗口范围内当成可见，读取了页面背景。测试现将每个样本滚到视口中部，并在采样前断言按钮可命中。阈值仍为 4.5，保留原 6 种尺寸与像素比例组合、明暗起始主题及 20 个过渡采样点。本次仅修改测试，定向 Dart 分析与全量 Flutter 500 项均通过。`/private/tmp/aggregate-contrast-frame.7p9zaz/` 保存失败帧、诊断及全量测试日志。本次没有新增设备验收。

### 2026-12-09 · Host 认证提示修复后的普通包名 Release 候选

在 c5f4b71 重新校验 Node 26.14.0 的固定库、源码归档、头文件和 NOTICE，使用普通包名候选的 a3Probe、a4Node26Probe、a4NodeProductCandidate、a4RequireIsolatedNpm 构建属性和 A4_REQUIRE_ISOLATED_NPM=true Dart 定义，分别执行 `flutter build apk --release --no-pub --target-platform android-arm64` 与同参数的 `flutter build appbundle`。未签名 APK SHA-256 02e400d204aeafd72224950b33a2edd2910239de64d62276be5a0c6c8c96e239，未签名 AAB SHA-256 386b641b8510e22e193c4fea3fde928c612f4f4b2b48cb5f04c90d497a9fb06f。

Bundletool 1.18.3 校验通过，报告 PAGE_ALIGNMENT_16K。沿用已存设备规格生成四个本地测试签名分包，逐片验签通过。APK、AAB 和分包集的 1788 项载荷匹配，各 10 个 arm64 库通过 ELF 静态检查，APK ZIP 16 KiB 检查通过。相对 fc29fa2 制品，APK 只改变 libapp.so，AAB 另改变其调试符号。证据目录 /private/tmp/aggregate-release-host-auth.BAIG9S/，内容对照报告 SHA-256 ce173bf05ce5afe57d1aabda589b886f07f9ac16a298794d894fe4c2f087d9bf。本轮分包以留存设备规格生成，未安装新制品；正式签名、4 KiB 新制品运行及 16 KiB 真机仍待验证。

同一源码工作树的全量 Flutter 自动回归 501/501（flutter-full.log），10 项打包与对齐检查器测试、30 项 SBOM 生成器测试通过。全量 Flutter 结果包含 macOS Widget 回归，不能扩大为新 Release 真机结论。

### 2026-12-09 · 新候选四分包普通包名冷启动

使用上节 c5f4b71 制品生成的四个分包，测试证书摘要 55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832。LGE-AN10 现场 4096 bytes/page，主用户桌面前台、普通与隔离包均不存在。安装不带替换标志，逐片从真机回读 SHA-256 并与对照报告匹配。普通包名 MainActivity 返回 COLD、2201 ms，PID 10742 在观察窗口内存活。只卸载本轮安装的候选，回读确认已卸载、桌面恢复。

实时标记窗口按普通包名及其进程归属，无目标崩溃记录。新增宿主回归验证普通包审计能归属该包的原生进程，并排除 .integration 包；62 项 runner 测试通过，默认隔离审计保持原目标。首轮虽冷启动成功，但事后日志缺起点标记，崩溃状态未知，单独保留。复验入口 /private/tmp/aggregate-release-host-auth.BAIG9S/product-cold-start.py，SHA-256 2fff93c25354b6da5ed80f7dbf17e8102d3f05ed848a2cb80783740db5ef736b，命令设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool。成功日志 product-cold-start.log SHA-256 179902f2fd78f285b4f4a55f6900a1864a59d973f69ecce8871289480545fe03。范围为这批测试签名分包的 4 KiB 冷启动，生产签名、16 KiB 实机、新候选业务流程及历史崩溃根因仍开放。

### 2026-12-09 · 新候选的 npm 安装和本机 CLI

沿用上节 c5f4b71 普通包名的四个测试签名分包。LGE-AN10 现场 4096 bytes/page，安装前无普通包、桌面在前台，安装后逐片回读哈希匹配。通过产品连接设置从 npm registry 安装精确版本 json5@2.2.3，测试连接通过并保存命令。通过正常运行页输入参数并确认，执行位置显示“此设备”。--version 显示 2.2.3、退出码 0；把同一命令指向预先确认不存在的文件，结果显示 ENOENT stderr、退出码 1。两次均检查结果页 XML 与截图。标记窗口覆盖安装、运行与卸载，无目标包崩溃记录，普通测试包已移除并恢复桌面。

命令从仓库根执行 ALLOW_DEVICE_TEST=1 PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=app/tool python3 -u /private/tmp/aggregate-release-host-auth.BAIG9S/product-npm-cli.py，退出 0。证据同目录，product-npm-cli.log SHA-256 3e76e607e1ef483a4be8a320ce42a0550f1315fa693db64096c3c43bd196c66c，cli-version-result.png SHA-256 f82c0545269ac55d11f695ef24b90dccd97db57e3ca90ad18fb546c48414fce2，cli-missing-result.png SHA-256 005e986966e529c1d5778ffa9d7c9cd0ea3e2a9abc9c8515b4728a4e021bb536。这一轮覆盖该版本 CLI 的产品入口与正负结果；新候选的 MCP、生产 Host、正式签名和 16 KiB 真机仍待验收。

### 2026-12-09 · 新候选的本机 stdio MCP 冷启恢复

同一普通包名四片测试签名候选在 LGE-AN10 4 KiB 安装，逐片回读哈希一致。产品设置从 npm registry 实际安装 @modelcontextprotocol/server-everything@2.4.1，经原始 mcp-server-everything bin 和 ["stdio"] 完成握手、发现并保存。冷启动后无需重新安装即恢复功能目录。设备应用用户保持 u0_a1448，PID 19696 变为 21956；独立 Worker 从 PID 21844 / u0_i9092 变为 PID 22066 / u0_i9093。重启后通过产品页运行 Echo，返回 Echo: host-auth-candidate-4k；读取 architecture.md，验证 URI、text/markdown 和正文标题。实时审计无目标包崩溃，测试包卸载并恢复桌面。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 -u /private/tmp/aggregate-release-host-auth.BAIG9S/product-npm-mcp.py，退出 0。日志 product-npm-mcp.log SHA-256 fe7f8f6fa79cd66f67a6ffc2ac453933d29e9dac20f5cc97e8c1ef1e39d9106a；同目录 mcp-echo.png 与 mcp-resource.png SHA-256 分别为 e116b04f0987b3d7caf237f8246b67981a671daf910ad769a0d4e93936c2ca5c 和 191812804add577cfa28570d48259f963b83563967689b19ebb937316a977d16。首轮恢复功能和 Worker 成功，但 Echo 结果未进入视口，保留 product-npm-mcp-first-viewport.log；复验收起输入法并滚动后确认结果。范围限所测 registry 包、冷启与两项业务结果；生产 Host、正式签名和 16 KiB 真机仍待验收。

### 2026-12-09 · 普通候选产品界面配对和 Wi-Fi 远程 CLI

使用 c5f4b71 的普通包名测试签名四片。在 LGE-AN10 4 KiB 安装并逐片回读，普通包冷启动后走产品设置页面输入邀请、请求配对和批准后连接，界面显示在线。通过产品工作台选择远程 CLI，确认执行页标明配对 Mac，结果显示 plain-cli:product-remote-cli 和退出码 0。Mac 独立检查真实进程只写入一次执行记录。WSS 走手机 wlan0 到 Mac en0，未创建 ADB reverse；无窗口 Mac 夹具用测试 TLS、独立 CryptoKit 和临时数据。此次只给测试设备的 CLI 连接授予业务权限。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，运行 /private/tmp/aggregate-release-host-auth.BAIG9S/product-remote-host.py，退出 0。同目录 product-remote-host.log SHA-256 5f990aff64283d422a421c9407e7c762d91d72588696a95c605ac40d757df5e9，结果截图 product-host-cli-result.png SHA-256 8f47a302a51f42a0e588fc2029b0a7bd12e87efd5d0ab89e06e51b119bde7908。实时崩溃审计和清理通过，Mac 夹具 Dart 分析通过。前两轮分别因在线状态定位和功能目录视口断言提前退出，单独保留日志。此次覆盖普通包名产品 UI 与测试 Host 的远程 CLI；生产 Mac 身份、真实音乐、正式签名以及 16 KiB 实机仍开放。

### 2026-12-09 · 普通候选经 Wi-Fi Mac Host 调用 HTTP 与 stdio MCP

沿用 c5f4b71 四片测试签名候选。LGE-AN10（4 KiB）逐片回读一致，普通包产品界面通过直连 Wi-Fi WSS 配对测试 Mac Host。夹具显式授予 HTTP MCP、stdio MCP 和 CLI 连接权限。工作台分别按连接来源筛选并调用 fixture_echo。HTTP 来源返回 tool-fixture:product-remote-http，stdio 来源返回 tool-fixture:product-remote-stdio，两页均显示执行端「配对 Mac」与「运行成功」。Mac 夹具同时验证 CLI 进程仅记录一次执行。标记窗口目标包崩溃审计与测试包清理通过，Launcher 恢复前台。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 /private/tmp/aggregate-release-host-auth.BAIG9S/product-remote-mcp.py，退出 0。该目录日志 product-remote-mcp.log SHA-256 87d78f136952fe5cb786747fae3200aaa7c314b6e7497205045b17956e3a7eeb。截图 product-HTTP-echo.png 与 product-stdio-echo.png SHA-256 分别为 69340dddd257691a38f8ffb5ce4dc0e3714aafcc30dea9a88668efcdca14b4e9 和 8538acdc969b866401a9611c1a3a643b5a6647dfdac9e4f3e5fbf189c897dca7。夹具定向 Flutter analyze 无问题。范围限普通包名候选、测试证书与 Mac 夹具；生产 Host、真实音乐、正式签名与 16 KiB 真机仍开放。

同一批分包随后完整复跑。工作台通过各自远程连接读取 aggregate://http-fixture/resource 和 aggregate://stdio-fixture/resource，分别核对正文 http-fixture-resource 和 stdio-fixture-resource、MIME text/plain 和「配对 Mac」执行端。两次 Echo 及 CLI 同轮复验，Mac 夹具通过，四片回读、实时崩溃审计及测试包清理通过。从仓库根设置相同环境变量，执行 python3 /private/tmp/aggregate-release-host-auth.BAIG9S/product-remote-resources.py，退出 0。同目录 product-remote-resources.log SHA-256 56c0a29d95daa6ce75522a0139e68e469b67685bf074592512b3077b1d124ce3。资源截图 product-resources-HTTP-read.png 和 product-resources-stdio-read.png SHA-256 分别为 c4867488bcb3be6719cd9f986ab8a9c69b66d40ce79e7a0d8ef29974e71e836d 和 30a015843918e1280f94d2691db01f5b8b27a13de302abb4c20c75bab3100bf8。远程提示、生产身份及真实服务另验。

### 2026-12-09 · 普通候选经 Wi-Fi Mac Host 预览带参数的 MCP 提示

沿用 c5f4b71 的四个普通包名测试签名分包，LGE-AN10 现场页大小为 4096 字节，安装后逐片回读哈希一致。产品工作台分别打开 HTTP 和 stdio 来源的 fixture_prompt，输入 product-prompt-http 和 product-prompt-stdio，点击「预览提示」。返回的文本包含各自夹具标记及提交值，执行端显示「配对 Mac」，状态为「运行成功」。Mac 夹具增加可选 value 参数，保留无参响应；同轮确认远程 CLI 由 Mac 实际执行一次。Mac 夹具和定向 Flutter analyze 通过，标记窗口无目标包崩溃，测试包卸载并确认桌面前台。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，运行 python3 /private/tmp/aggregate-release-host-auth.BAIG9S/product-remote-prompts.py，退出 0。同目录 product-remote-prompts.log SHA-256 ca7acc92466c639230ceaefa97ab7cbf36e9b77800399e9383ab22cd1e22ae4f，HTTP 与 stdio 截图 product-HTTP-prompt-result.png 和 product-stdio-prompt-result.png SHA-256 分别为 bea6813ddd72912d9e9f0ae4028165a57c3a8ee01a5e0ec5f501ee33cfacd03a、619462d6471c09f0d600cebb03256fd34a447c6955ccc471f4c4267ce5826136。范围限测试 Host、测试证书和两个单字符串参数场景；生产身份、真实音乐、正式签名及 16 KiB 真机仍开放。

### 2026-12-09 · 分包签名绑定到静态载荷报告

在 `verify_android_release_payload.py` 中同时使用 `--apksigner` 和 `--split-signer-sha256`，逐片验签并要求每片的签名证书集合只包含预期摘要。启用时，报告在每个分包归档哈希之外保存 `verifiedSplitSignerSha256`。普通 APK/AAB 仍可作为未签名载荷对照输入。

对 c5f4b71 的留存普通候选，使用 Android Build Tools 的 `zipalign` 和 `apksigner`，传入已有 APK、AAB、`splits/` 及测试证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`，1788 项载荷、16 KiB 静态对齐及四片证书全部通过。报告 `/private/tmp/aggregate-release-host-auth.BAIG9S/product-split-signer-parity.json` SHA-256 `3ef37264d48c1e9656ef9eaf8006f4c90b3af95646423bfc0f36910f344382f5`。同批制品用全零预期摘要复验，首片即拒绝，退出 1，没有生成报告。对齐及载荷校验 13 项、冷启动 runner 6 项通过。本轮未重新签名、构建或安装，正式发布签名和 16 KiB 实机仍开放。

### 2026-12-09 · 分包安装身份核验

载荷工具新增 `--aapt`，冷启动 runner 在安装前启用。每个分包集必须恰有一个 base，且 split 名唯一。各片的包名与 versionCode 须和单独 APK 一致，base 另核对 versionName 与 debuggable。报告把读取到的 APK 清单身份绑定到各归档哈希。AAB 的清单身份仍由 Bundletool 独立检查，载荷报告不比较完整清单或资源表。

沿用上节制品，在同一载荷、对齐及证书命令中增加 `--aapt`。普通候选包名 `io.github.guog962464.aggregate`、versionCode 8、base versionName 0.3.7，三个 split 名为 `config.arm64_v8a`、`config.xxxhdpi`、`config.zh`，全部通过。报告 `/private/tmp/aggregate-release-host-auth.BAIG9S/product-split-manifest-parity.json` SHA-256 `ea766decfaeeeb152d1739ee14a65403af6fc99802858367cab686c4b1d14b4a`。15 项载荷/对齐和 6 项冷启动工具测试通过；负例覆盖错误包名、错误版本、重复 split 名、缺 base、base 调试标记不一致和缺失版本。此次没有重新安装或运行应用。

### 2026-12-09 · 分包身份预检接入后的真机冷启动

使用 `efb8316` runner 和既有测试签名隔离制品，从仓库根执行：

```sh
d=/private/tmp/aggregate-a4-release-uid-final.tBYi8L
python3 -u app/tool/run_android_release_cold_start.py --device AEMN022427001360 \
  --page-size 4096 --apk "$d/app-release.apk" --aab "$d/app-release.aab" \
  --split-dir "$d/device-splits"
```

运行前重新核对留存 SHA-256（APK `9de2d0aa667099fbdd755230102982ea38011b70aae0a7f24c9b67346c27e3a2`、AAB `8a2daf9a2752d5b9d8bc2356707b3c5b1b7e99edc8cc3ec7185c6010d730ab99`，四片匹配原 `device-split-parity.json`）。LGE-AN10 现场 4096 字节页。通过安装前清单身份、签名、静态对齐及载荷校验，四片安装后哈希回读一致。MainActivity 报告 `LaunchState: COLD`、1964 ms，观察时 PID 19294 存活，标记窗口未见隔离包崩溃，runner 退出 0。测试包清理后确认不存在，普通包路径前后一致，HONOR Launcher 恢复前台。日志 `/private/tmp/aggregate-split-identity-cold.DzZtWR/cold-start.log` SHA-256 `36a407ac8463d119044a0333c47d40033049bf9777b6e91f1a2ba398eb92f1a9`。范围为同批隔离包冷启动，未复跑业务、正式签名或 16 KiB 实机。

### 2026-12-09 · 普通候选冷启后恢复已保存 Mac Host

沿用 c5f4b71 测试签名普通包名四片。LGE-AN10 现场 4096 字节页、四片安装回读一致。通过产品 UI 配对 Wi-Fi 测试 Mac Host，先调用远程 CLI，随后强停并冷启动 Android 应用（PID 10439 → 12023）。设置仍列出原 Host，从「Host 操作」点「连接 Mac Host」后恢复在线，无需邀请或再次批准。工作台恢复远程工具，显示「配对 Mac」、运行成功和 `plain-cli:product-cli-after-restart`。Mac 夹具验证冷启前后两个独立执行标记各一次、顺序正确。标记窗口内无目标包崩溃，测试包卸载且 Launcher 回到前台。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 /private/tmp/aggregate-release-host-auth.BAIG9S/product-remote-restart.py，退出 0，夹具定向 analyze 通过。日志 `product-remote-restart.log` SHA-256 `b9b60f50d7603243bfe8fd5df9fedfe89743a7cf554df0c501520a942ef9f434`，同目录结果截图 `product-restart-cli-result.png` SHA-256 `9c0787f966f8b5a960a8e5bcd1d77df6ffd73f1e58f28807bd0f4f7b5777edd1`。

保留早期失败：等待自动上线未达到预期，显式重连首轮遇到夹具 TCP reset；单独处理监听器错误未让夹具通过，预先手动断开试验停在 UI 定位。最终夹具处理转发 socket 写入侧的异步终止错误并回收两端，复验通过。结论限冷启后手动重连测试 Host。生产身份、自动冷启连接、生产发现、正式签名和 16 KiB 真机仍未由本轮验收。

### 2026-12-09 · 普通候选冷启后自动恢复 Mac Host

成功配对或手动连通后保存冷启动恢复偏好；用户主动断开时清除该偏好。旧记录缺少该字段时保持原有手动连接方式，首次成功连通后启用恢复。恢复在运行时加载之后异步执行，沿用 Host 证书固定、身份认证和有限重试，只恢复连接。定向运行 `flutter test --no-pub test/android_host_pairing_client_test.dart test/android_host_setup_wss_e2e_test.dart test/android_runtime_port_test.dart` 60 项通过，新增用例验证恢复、重复调用不会建立额外会话及主动断开后冷启动保持离线。三个相关文件定向 analyze 通过。

以 bd90110 加本次产品源码修改构建普通包名候选，沿用 Node 26.14.0 固定输入和上文的四个 Gradle 属性、Dart 定义及 APK/AAB 构建命令。APK SHA-256 `47b71f2b32c45941f7be19d246f057f8feccfeb8e9c19ebe2ebb9958095eb1df`，AAB `8ced14e31d1f26532951abb9ac1d95e6992a5af428a63cf0746a1d47f2f4d069`。Bundletool 1.18.3 校验及 AAB 对齐配置通过。四片测试签名、清单身份、1788 项载荷及 ELF/ZIP 对齐通过；`split-parity.json` SHA-256 `9781ddb96429f88cd92b4abe63938eb8bdeae6ae51990ad452bd337462600ef4`。

在仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，运行 python3 /private/tmp/aggregate-host-autostart-product.1Y6F3k/product-auto-restart.py。LGE-AN10 现场页大小 4096 字节，四片安装回读一致。普通 UI 配对 Wi-Fi 测试 Host 并执行远程 CLI，强停后 PID 从 15259 变为 16864。打开设置只读取在线状态，未点击重连或重新配对；恢复的远程 CLI 返回预期标记，Mac 夹具独立核对重启前后各一次执行。标记窗口无目标包崩溃，测试包卸载、Launcher 前台，runner 退出 0。日志 `product-auto-restart.log` SHA-256 `50d4f1dbfc5ece6d3bd467af508fea60c92be3293c058f499cb7e1657752fcff`，同目录截图 `product-restart-cli-result.png` SHA-256 `de9e2eecbae2ae365f3f61ac81d6eced4b6ef7d0845e717ed412b6bc2966cda7`。主动断开持久化由自动测试覆盖；该候选的生产 Host、其他业务、正式签名及 16 KiB 真机仍开放。

### 2026-12-09 · 用户主动断开后的冷启动对照

复用 8e743cc 的同一普通包名测试签名候选。LGE-AN10 现场页大小 4096 字节，四片安装回读匹配。先配对测试 Mac Host 并执行远程 CLI；第一次冷启动（PID 18871 → 20523）恢复在线。从设置中的「Host 操作」选择「断开连接」，再次强停冷启动（PID 20523 → 21056），已保存 Host 连续 20 秒观察均显示离线，未见连接中或在线。随后通过原 Host 记录手动连接，无需新邀请，远程 CLI 再次成功。Mac 夹具核对两条命令各执行一次。标记窗口无目标包崩溃，测试包卸载，Launcher 恢复前台。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，运行 python3 /private/tmp/aggregate-host-autostart-product.1Y6F3k/product-explicit-disconnect.py，退出 0。日志 `product-explicit-disconnect.log` SHA-256 `cca710ebc44e0b2ce960425f0a117a815f380364df29bb55ee7a8509e5377f50`；同目录离线与手动恢复后运行截图 `product-disconnect-cold-offline.png`、`product-disconnect-cli-result.png` 分别为 `d12f52ef21543c1ad0e665b22ad8149ffe486cc6fd86dd160a7c8045d90ad2f2` 和 `2e87e5bb81614c271ad69a866176363a712171d955655e0d4f9d32c309f170d3`。此项补足主动断开后的 4 KiB UI 验收，生产 Host、正式签名及 16 KiB 实体仍待验收。

### 2026-12-09 · 自动重连候选的本机 registry MCP 回归

复用 8e743cc 普通包名候选四个测试签名分包（`split-parity.json` SHA-256 `9781ddb96429f88cd92b4abe63938eb8bdeae6ae51990ad452bd337462600ef4`）。LGE-AN10 现场 4096 字节页。四片安装后逐片回读哈希一致。在产品 UI 从 npm registry 安装 `@modelcontextprotocol/server-everything@2.4.1`，以原始 bin 和 `["stdio"]` 完成发现和保存。冷启动后应用 PID 从 24429 变为 26168，应用 UID 保持 `u0_a1464`，独立 Worker 由 `u0_i9097 / 26045` 变为 `u0_i9098 / 26274`。无需重装包，Echo 返回 `Echo: host-autostart-candidate-4k`，读取 `architecture.md` 核对 URI、MIME `text/markdown` 与标题。标记窗口内无目标包崩溃，测试包清理并回到 Launcher。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 -u /private/tmp/aggregate-host-autostart-product.1Y6F3k/product-npm-mcp.py，退出 0。同目录日志 `product-npm-mcp.log` SHA-256 `82f49cb90c1de34e6861992d2773b2d4acedc831648f0876588bf761275782f9`，截图 `mcp-echo.png` 和 `mcp-resource.png` 分别为 `e97b0cccc919d8df7828b51d165291340ed6a08e40453182542b5c2d372e6637`、`458b42a4a9d5b053dac27cf3482b80da5b1b6b2d4b317840cdfa8e396d5cb016`。此次覆盖所测 JS 包及本机执行路径；生产 Host、正式签名和 16 KiB 实体仍开放。

### 2026-12-09 · 普通候选经 Wi-Fi 操作 Mac 交互终端

同批 8e743cc 普通包名测试签名四片在 LGE-AN10 4 KiB 真机安装且逐片哈希回读一致。产品 UI 经 Wi-Fi WSS 配对测试 Mac Host，先通过普通 CLI 调用，再从该连接的原始命令进入「终端」。页面显示「配对 Mac」和「交互会话」。Mac 夹具确认 stdin/stdout 均为 TTY，PID 37924 活着时从手机输入并提交 `product-pty-input`，Mac 读到完整一行。退出终端页后同 PID 不再存在，Host 夹具通过。标记窗口内无目标包崩溃，测试包卸载，Launcher 恢复。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 /private/tmp/aggregate-host-autostart-product.1Y6F3k/product-remote-pty.py，退出 0。日志 `product-remote-pty.log` SHA-256 `d49b1f3c550c5a228b56b45d81b7146ab30a667b09ceef55dd225887314b6ddb`，产品页面语义存于同目录 `product-pty-live.xml` 和 `product-pty-returned.xml`。定向 analyze 通过。设备截图命令返回捕获失败，本轮没有手机终端回显的视觉证据；记录限 UI 打开、Mac PTY 接收输入和离页回收。生产 Host、复杂 TUI、独立 UID 本机终端和 16 KiB 实体仍开放。

### 2026-12-09 · 交互终端单独确认与真机复验

运行页的「确认打开终端」显示执行目标、初始命令权限和参数，并说明会话内后续输入会发往执行端、可能修改其数据。普通单次执行的确认文案和 Host 授权判断保持原语义。运行页、终端页 20 项测试及定向 analyze 通过。

以 c4d56fd 加本次 Flutter 修改重建普通包名 arm64 APK/AAB，沿用固定 Node 26 输入和既有严格候选开关。APK SHA-256 `d7b732c35b5f0dac2bb6e8dafe00dec9f5884d0709d4f2c66aba08108ef507bf`、AAB `219199b5f81e96a740dcea5bbb66ff40e20db28a84b6e4d8244fe41b3de670a7`。Bundletool 校验与 16 KiB 配置通过，四个测试签名分包、清单身份、1788 项载荷和静态 ELF/ZIP 通过，`split-parity.json` SHA-256 `35f7fe282731f388362398eec3c8835f96fde6e51609483af22f43ee3a787af1`。

在仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 /private/tmp/aggregate-terminal-confirmation.nnie4w/product-remote-pty.py，退出 0。LGE-AN10 现场 4 KiB，四片安装后回读一致；实际确认对话框显示「配对 Mac」、初始命令权限、参数和会话输入提示。确认后远程 PTY PID 40425 接收完整测试输入，离页后进程结束，Mac 夹具、标记窗口审计及清理通过。日志 `product-remote-pty.log` SHA-256 `01c427af5ba9c93a98917033b27e4dd15e302054263f514a623b8ff850373125`，确认页 XML `product-pty-confirmation.xml` SHA-256 `3bb358da6427f4915a200b7566453eaa7888170d12d66026287a4054325ba369`。范围为测试 Host 上的确认、终端输入和回收，未验生产 Host、正式签名或 16 KiB 实机。

### 2026-12-09 · 缺少 Mac 终端授权的普通候选失败路径

Android 将 terminal.open 的 Host 拒绝码 -32002 映射为检查设备及连接终端授权的提示。终端页启动失败后显示「启动失败」，不会一直显示「正在启动」或直接展示这一 RPC 异常。Android RuntimePort、运行页和终端页共 53 项定向测试及 5 文件静态分析通过。

以 0690f60 加本次产品源码修改构建普通候选 APK/AAB，沿用固定 Node 26 输入、arm64 与严格隔离开关。APK SHA-256 `6b3dd72685cfea45d55343ed326f2f89441b5c080a48a2922b57e3127a8acf6a`，AAB `03684238f4abd60214d2397faf0aee2706335c3325c37fe4889a18aed4a990cb`。Bundletool 校验及 16 KiB 配置、1788 项载荷、四片清单身份和测试签名及静态 ELF/ZIP 对齐均通过，`split-parity.json` SHA-256 `c488260988bce18c1f8205e1bd8645d65eb73b6bafeca061bec85ee8d48f2ff8`。

LGE-AN10 现场 4 KiB，四片回读一致。普通 UI 经 Wi-Fi 配对测试 Mac Host；设备具有 CLI 运行权限，远程 CLI 运行成功，但未授予终端范围。点击确认打开终端后，页面显示「配对 Mac」「启动失败」及检查终端授权的提示；没有「正在启动」「交互会话」或原始 RPC 异常。Mac 夹具核对获准 CLI 仅执行一次，未产生终端进程标记；目标包实时审计通过，测试包卸载并返回桌面。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 /private/tmp/aggregate-terminal-denied.AdQykr/product-denied.py，退出 0。同目录日志 `product-denied.log` SHA-256 `a3548a95ec9ff8a7d797faf32f7ccff52ebe73dde386ab2971a93e4328d7fcb8`，界面 `product-pty-denied.xml` SHA-256 `1efd41f0bbea11711dc0a231942b7241f9bb7d958c536675f817b0c58e36d7b4`。这是测试 Host 的终端范围拒绝；生产 Host、正式签名及 16 KiB 实体仍待验收。

### 2026-12-09 · 4423f35 全量 Flutter 与 Android 工具回归

当前工作树在 `app/` 执行 `nice -n 19 flutter test --no-pub --reporter expanded`，退出 0，503/503 通过，含最后一组 macOS 玻璃对比度回归。日志 `/private/tmp/aggregate-terminal-denied.AdQykr/flutter-full.log` SHA-256 `459bdd764ea74069e18a8a3c97af9e8166a94c877be23f739c69d7f3e8614e9e`。另外，62 项 Android runner、15 项制品校验工具及 30 项 SBOM 生成器测试通过。[新 APK/AAB 清单与制品绑定](android-a3-bom-license-research.md#2026-12-09--终端授权诊断候选-sbom)另行归档。此次为全量自动化和静态制品证据，未重新运行设备。

### 2026-12-09 · AAB 配置纳入分包核验

运行 `verify_android_release_payload.py` 时可传 `--bundletool <jar>`，对同一 AAB 执行 validate 和 dump config，要求原生库配置为 `PAGE_ALIGNMENT_16K`，并把该值记录到报告的 AAB 摘要旁。与 `--zipalign` 合用可分别记录容器配置、APK ZIP 和 ELF 对齐。23 项定向测试通过，包含配置缺失、4 KiB 值拒绝及报告绑定。用 bundletool 1.18.3 离线复核 873ca26 记录的留存制品，四分包与 1788 项载荷再通过，报告 SHA-256 为 `d55cf24e6c630a35c9f827777204c7119327a2ce3304a65a91e9650a749fdcf6`。本轮只读取留存制品，实体 16 KiB 和正式签名继续待验。

从仓库根目录运行以下命令。将 APK、AAB、目标分包目录、SDK 工具和证书摘要设为本轮输入，`report` 指向尚不存在的文件。

```sh
python3 app/tool/verify_android_release_payload.py "$apk" "$aab" "$splits" \
  --bundletool "$bundletool_jar" --zipalign "$zipalign" --aapt "$aapt" \
  --apksigner "$apksigner" --split-signer-sha256 "$expected_signer_sha256" \
  --report "$report"
```

Bundletool 拒绝 AAB 时，核验退出失败，不读取配置或生成报告。此失败路径已加入离线回归。

同时传入 `--bundletool` 和 `--aapt` 时，工具还读取 AAB 基础模块清单，要求包名和 `versionCode` 与普通 APK 一致。报告将两项值记录在 AAB 摘要旁。25 项离线测试通过，包含包名和版本错配拒绝。留存候选的 AAB、APK 和四分包均为 `io.github.guog962464.aggregate`、`versionCode=8`，复核报告 SHA-256 为 `5317eb3f73aa35fc61f7fb1295fccfd20e628cb7aeffd72409e772dc97ac2bf0`。本次未重建或安装。

### 2026-12-09 · b752a44 全量离线回归

在 `app/` 运行 `flutter test --no-pub --reporter expanded`，退出 0，506 项通过，含运行页、Android RuntimePort 与 macOS 玻璃对比度。日志 `/private/tmp/aggregate-a7-target-full.gWdc3g` SHA-256 `cd07344c8164c8b1d03c00f6bfdbc6f238a39ee7dc7d28a17909dee785ca68cf`。分别在 `app/tool` 与 `tool/android` 执行 `python3 -m unittest discover`，92 项和 64 项通过。此次为当前源码的离线回归，未重新构建或运行设备。

### 2026-12-09 · 运行恢复提示候选制品

基线 `ba6f047`，包含 `b752a44` 的运行恢复提示。固定 Node 26.14.0 归档输入，普通包名候选开启 `a4NodeProductCandidate` 与严格 npm 隔离。分别执行 `flutter build apk` 与 `flutter build appbundle`，均使用 `--release --no-pub --target-platform android-arm64 --dart-define=A4_REQUIRE_ISOLATED_NPM=true`，退出 0。

使用 Bundletool 1.18.3 和留存 LGE-AN10 规格离线提取四个测试签名分包。应用 ID、版本号、分包名称、签名证书核验通过，1788 项载荷一致，AAB 配置、16 KiB ELF 与 APK ZIP 对齐通过。制品与报告位于 `/private/tmp/aggregate-a7-recovery-release.mNtQey`。APK SHA-256 `292e19da264cdfe4b1e4d8e9f23817d20e47682862c8b41abb6981444e726a24`，AAB `bc926aa0bd41d64339c0b74322b515d08a4fd57a7c5dfefca4cbcf415a1a1e12`，对照报告 `7d45910f914be27d786d8c4b862472040add0e0a760882e3ab55a4c9d83c4f72`。本轮未连接设备，四片采用测试签名；新版 4 KiB 业务、正式签名及 16 KiB 实体仍待验证。

### 2026-12-09 · 隔离分包冷启动安装前核验

`run_android_release_cold_start.py` 接受 `--bundletool` 与既有 `--aab`、`--split-dir` 合用。在任何 ADB 操作前校验 AAB 基础清单身份及 `PAGE_ALIGNMENT_16K`。运行器仍只接受测试用 `.integration` 包，普通候选不适用。21 项定向工具测试通过；对 5742c19 记录的留存同组隔离制品用 Bundletool 1.18.3 和 `--validate-only` 运行，退出 0，10 个 arm64 库静态对齐与 AAB 配置通过。日志 `/private/tmp/aggregate-cold-aab-preflight.2GGzN5` SHA-256 `a39ae7c068d5d4bac28d0154e01f38f9d0184fa3616bbb4922d50ad6bc0974ed`，本轮无设备操作。

随后使用 `8fdd734` runner 和同一留存制品执行真机复验，将 `--validate-only` 替换为 `--device <LGE-AN10 序列号> --page-size 4096`。预检先校验 AAB 身份和 `PAGE_ALIGNMENT_16K`，真机现场读到 4096 字节页。四片安装回读一致，MainActivity 冷启动 1243 ms，PID 19585 在观察结束时仍存活，标记窗口无隔离包崩溃记录，runner 退出 0。清理后普通包和隔离包均不存在，Launcher 前台。日志 `/private/tmp/aggregate-cold-aab-live.9LqD9o` SHA-256 `41f5574ea626c0884b190817d72908bdb66fa42096169e12d086e9d8a1d5d89f`。范围限该组隔离测试签名分包冷启动，不覆盖新版普通候选业务。

### 2026-12-09 · 16 KiB 真机兼容模式取证

现有工具检查 AAB 的 `PAGE_ALIGNMENT_16K`、ELF、各交付 APK 的 ZIP 对齐，以及设备的 `getconf PAGE_SIZE`。Android 还可能在 16 KiB 内核上以页大小兼容模式运行应用。系统指南说明显式设置 manifest 的 `android:pageSizeCompat` 可使启动警告不出现。发布验收须分开记录内核页大小和被测包的实际兼容模式状态。[Android 官方指南](https://developer.android.com/guide/practices/page-sizes#backcompat)

取得实体设备后，先按制品摘要核对待测 APK 或四个分包，并记录 `getconf PAGE_SIZE=16384`。在设备支持该开关时，通过被测包的应用信息页面确认「Run app with page size compat mode」关闭，并保存有效状态证据。若使用专用验收设备的官方全局关闭设置，记录适用系统版本和回读状态。现有 runner 不改设备兼容设置。状态无法确认时，冷启动和业务结果注明「16 KiB 内核，兼容模式未确认」，原生 16 KiB 运行门槛仍开放。

在同一制品与设置下记录冷启动、关键 npm CLI 和 stdio MCP 操作、崩溃审计及清理。静态对齐、4 KiB 真机与原生 16 KiB 结果独立归档。本轮只核对官方说明和已有工具，未操作手机或运行模拟器。

对 `24425ac` 留存普通 APK 和 base-master split 使用 Build Tools 36.0.0 的 `aapt2 dump xmltree <APK> --file AndroidManifest.xml`，对 AAB 使用 Bundletool 1.18.3 的 `dump manifest --module=base`。三份最终应用清单均未声明 `android:pageSizeCompat`，均声明 `android:extractNativeLibs=true`。APK 和包含 arm64 库的 split 各有 10 项 `.so`，均以 DEFLATE 压缩。该候选的 ZIP 检查通过只说明通过容器检查，原生库走提取路径。ELF LOAD 对齐和未来的实体运行仍分别验收。清单输出与摘要见 `/private/tmp/aggregate-24425ac-manifest.zK5NXF/`，AAB 清单输出 SHA-256 为 `1fd6a6149df83b0db74e209f64087b4ca757a69047fa3f10e6822519c75f622d`。

以 `7464ede` 工作树为基线，对 `app/android` 和 `app/tool` 中 Git 跟踪的 7 个 C/C++ 源及头文件核对页大小假设。使用 `git ls-files` 确定范围，再以 `rg` 查找 `mmap|mprotect|munmap|madvise|sysconf|getpagesize|PAGE_SIZE|4096|0x1000`。匹配的内存映射和保护调用均位于信号诊断夹具 `app/tool/android_node26_sigchain_probe_addon.c`，长度取自运行时 `sysconf(_SC_PAGESIZE)`。仓库自有的桥接、stdio 和启动器代码在该范围内未命中。此项覆盖显式源码假设，预编译依赖、其他实现语言、间接调用及实体 16 KiB 运行另计。

载荷验证器在同时传入 `--zipalign` 和 `--report` 时，现为 APK 与各分包报告 `nativeZipStorage.stored` 和 `nativeZipStorage.compressed` 路径。该字段随同归档哈希核对，原有 ELF、ZIP 检查与载荷匹配要求不变。16 项定向工具测试通过。对 24425ac 留存 APK/AAB 与四片重跑，1788 项同字节，ELF/ZIP 检查通过。APK 与 arm64 split 各有 10 项压缩库、0 项存储库，其余分包无库。新报告为 `/private/tmp/aggregate-a8-native-zip-report.hANfdi/report.json`，SHA-256 `96d3ea381f2a049349394979495491d30b6988c09799f43eb0521100f895cd49`。未替换旧验收报告或制品，未操作设备。

基线 `10eb5b3` 的 Android 工具全量回归共 157 项通过，分别在 `app/tool`（93 项）和 `tool/android`（64 项）运行 `PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover`。对 24425ac 留存制品同时启用 `--zipalign`、`--aapt`、`--bundletool`、`--apksigner`、`--split-signer-sha256` 和 `--report` 复核，1788 项载荷、16 KiB ELF/ZIP、四片测试证书、APK/AAB 身份及 AAB `PAGE_ALIGNMENT_16K` 均通过。仅去掉新报告的五个 `nativeZipStorage` 字段后，JSON 对象与旧报告完全一致。完整报告 `/private/tmp/aggregate-a8-full-preflight.UtC7wr/report.json` SHA-256 `b10b993e26b43245612777b446314c98884f41e7a869353792747e3013946f5f`。本轮未重签、重建或操作设备。

### 2026-12-09 · 普通候选跨制品替换的静态前置

用 `a64619a` 上节的联合参数重跑 `ba6f047` 留存 APK/AAB 和四分包，并和 `24425ac` 完整报告逐字段比较。两批的四片均匹配同一测试证书，包名、版本号 8、版本名 0.3.7、非 debuggable/base 和 split 身份一致。1788 项逻辑载荷路径相同，两批之间仅 `lib/arm64-v8a/libapp.so` 摘要变化。静态证据支持以这两批制品准备同版本测试签名替换，仍缺该配对实际安装与保留数据的结果。正式版本递增、生产签名和商店升级分别待验。未操作设备。

制品与完整报告绑定见 `/private/tmp/aggregate-a8-upgrade-evidence.kQSz9w/evidence.json`，SHA-256 `3339c482509ff2940adbdbe7dd8bcb4b2f687c759dafeea14c875658cf501e0b`。

### 2026-12-09 · 普通候选同版本替换真机首轮

用户释放分屏后，先校验当前安装的 24425ac 测试四片，回桌面并仅卸载该测试包。LGE-AN10 实测 4096 字节页。以 ba6f047 四片无覆盖安装，安装并保存 `json5@2.2.3` 本机 CLI，版本命令退出 0。然后使用 `install-multiple -r --user 0` 替换为 24425ac，四片回读摘要匹配，`firstInstallTime` 保持一致，冷启动后工作台仍显示此前保存的 json5 功能。

首轮退出 1。冷启动后「最近使用」与「全部功能」同时出现相同项目，脚本在点选之前因匹配两项中止。首次替换与工作台数据恢复已观察到，替换后 CLI 重跑尚未验证。仅测试包被卸载，桌面前台，标记窗口未匹配目标包崩溃。正式签名、版本递增和 16 KiB 设备仍待验。

日志 `/private/tmp/aggregate-24425ac-replacement.PJhrC8/check.log` SHA-256 `138fd26ed1cc5afba81cdc4d6a7b94ef69d4feb2e56b5c21c9ce6a57f3546e3e`，冷启动 UI `restored.xml` SHA-256 `e2ec8fdb85a8f248359833d9374b8d57aff92b2acbe15e6f1f2994b782957437`。

后续尝试按设备交接暂停，退出 130。仅安装并冷启动了旧候选，未执行替换。清理确认本轮测试包已卸载并回到桌面。由于采集流在结束标记前停止，该轮崩溃审计状态为未知。修正选取「最近使用」组中的 JSON5 项，用首轮 `restored.xml` 离线回放确认只生成一次点击。回放未连接设备，替换后实际运行仍开放。证据目录 `/private/tmp/aggregate-24425ac-replacement-retry.eQa0H3/`，中止日志 SHA-256 `bb55ccc0ed37ba2ec4ff918235de65d9a4ed6b3bcce204d2a3f1b08b4843e51c`，定位回放摘要 `a641b6178b135ba7e1f22cb42c324bb1fd0670330fe3292a741d2c84f52e33b2`。

复跑在用户明确移交手机后完成。LGE-AN10 实测 4096 字节页，从桌面且同名包不存在开始。以 ba6f047 四片安装并执行 json5 版本命令，然后使用同测试证书的 24425ac 四片原位替换。四片读回摘要匹配，`firstInstallTime` 保持，冷启动后从「最近使用」打开保留的功能，无需重新安装 npm 包。界面显示 json5 2.2.3、运行成功、退出码 0。运行器退出 0，标记窗口崩溃审计通过，仅卸载此测试包，恢复桌面。此轮验证同版本替换与指定 CLI 数据保留，正式签名、版本递增与 16 KiB 实体运行仍开放。

证据目录 `/private/tmp/aggregate-24425ac-replacement-final.buBQba/`。日志 SHA-256 `f654e47d6aa965a10214e60d491d3102470e18ae33b6f9638b687a6f8ec9cc28`，替换后结果 XML `a32196462acbdb9fca2eb4779d5a9dbf5fc5a3876757be1de467be8ab99bbcbf`。

### 2026-12-09 · 普通候选版本号 8 → 9 的测试签名升级

源码基线 `bb40cad`，沿用严格隔离 Node 26 产品候选配置及固定 Node 输入，以 `flutter build apk --release --no-pub --target-platform android-arm64 --build-number=9 --dart-define=A4_REQUIRE_ISOLATED_NPM=true` 临时构建。普通包名与 versionName 0.3.7 保持，未修改项目版本设置。未签名 APK SHA-256 `cf75d12989402beea66e96e7ede96bba9393b46e75719e840cc7c8fb96fd60f1`；原测试证书签名后为 `adaf6a036b8ceee829f2caf1ef7f506f4f2d7324c57fc42f4de579625a2598bd`，验签、ZIP 对齐及 10 个 arm64 ELF 检查通过。与 24425ac 标准候选 APK 对照，验证器覆盖的 1788 项载荷逐字节一致。

4 KiB LGE-AN10 从同名包不存在、桌面起步。先装 ba6f047 版本 8 四片，安装并运行 json5 2.2.3。然后用 `adb install -r --user 0` 装版本 9 单 APK。现场回读版本号 9、APK SHA-256、首次安装时间保持；冷启动后未重装 npm 包，从保留入口再次运行 json5 2.2.3，退出 0。运行器退出 0、标记窗口崩溃审计通过，仅清理测试包并恢复桌面。首轮用整段 stdout 比较 `Success` 被中止，未核对安装终态；通过轮记录完整 `Performing Streamed Install\nSuccess` 并核对设备状态。正式签名、商店分发及 16 KiB 实体运行仍开放。

构建与首轮 /private/tmp/aggregate-a8-version9.mCMZsH/，首轮日志 SHA-256 `3307d685bf6d83f2daedac976390a352d17bd5a6ad0e6443e5631a38600be07f`。复跑 /private/tmp/aggregate-a8-version9-retry.jJvfsy/，日志 `26c2890b4b3a226456e76e0a5337924de304d998a256a0d3e1f1c044783cbe0b`，结果 XML `afacc66822fb9ff35d2e676003e060b14338d3a0f74f7392f158beab49c33ded`。
