# Aggregate Android 适配规划

## 当前验收状态（2026-12-09）

最新留存的普通包名 arm64 Release 候选基线为 `24425ac`，显式启用严格隔离 Node 构建选项。它在 4 KiB 真机复验了本机回环 HTTP MCP 的 401／403 调用结果指引，以及本机 json5 正常和 ENOENT 退出、npm 引用和移除保护、npm stdio MCP 冷启动恢复、Echo 和文本资源读取。上一批 `ba6f047` 候选保有回环 HTTP 成功和工具失败、本机 npm CLI 和 stdio MCP 的独立真机证据。两批四分包均为测试签名，制品摘要和验收边界见 [A8 候选对照](android-a8-acceptance.md)。默认 Release 及发行范围以当前产品说明为准。

| 阶段 | 已核实 | 仍开放 |
| --- | --- | --- |
| A0–A2 | 范围、共享契约与 Android 宿主已建立；本机 HTTP MCP 在 `ba6f047` 4 KiB 候选跑通工具发现、Echo 和明确工具失败提示。 `24425ac` 另复验明确工具失败后，同一连接手动再次调用成功。 | 对应新版的 [真机证据](android-a5-a7-targeted-acceptance-2026-12-03.md) 限已测回环场景。 |
| A3 | Node 26.14.0 候选可构建，APK/AAB 有各自绑定哈希的 SBOM；候选 ELF 与 ZIP 通过 16 KiB 静态对齐。 | 完整来源、NOTICE 与发行许可；两份 [SBOM](android-a3-bom-license-research.md) 均保持 incomplete。 |
| A4 | `ba6f047` 4 KiB 候选通过 json5 成功／失败退出、npm 引用保护和移除、独立 UID MCP 冷启动恢复、Echo 及 Markdown 文本读取。`24425ac` 复验这些场景，并通过指定 npm stdio MCP 安装、冷启动恢复、Echo 和资源读取。 | 严格隔离本机 PTY、历史 SIGABRT 根因及更广泛的 npm 兼容性。细节见 [A4 验收记录](android-a4-progress.md)。 |
| A5–A6 | 测试 Host 已有 4 KiB 配对、权限、业务调用、重连和远程终端证据。 | 当前生产 Host 的配对／撤销与业务、真实音乐账号与播放；生产凭据和操作需在可用窗口验证。 |
| A7 | 短窗滚动与回顶已有实体证据；本机与配对 Mac 的恢复提示有 Widget 覆盖，`ba6f047` 已复验回环 HTTP 工具失败提示，`24425ac` 已复验 401／403 直接指引。 | 短窗系统 IME 下的输入、滚动、本地校验及有效回环连接保存已在 4 KiB 通过，生产 WSS 错误矩阵仍待验。首次派发回执丢失恢复未取得真机结果。 |
| A8 | 留存回归为 506 项 Flutter，最新 Android 工具回归为 157 项。两批普通候选各自的 APK/AAB 与目标四分包均有 1788 项载荷一致记录。另有带 AAB 预检的隔离分包 4 KiB 冷启动证据。同版本替换和版本号 8 → 9 的测试签名升级均在 4 KiB 真机验证 json5 数据保留。 | 正式签名、16 KiB 实体设备和最终分发仍开放。参见 [A8 检查记录](android-a8-acceptance.md)。 |

下方保留各阶段的历史证据与当时的构建口径。首次派发回执专项记录为自动安全审核中断，现有回环 HTTP 和冷启动证据不覆盖这个场景。

> 2026-12-02 下午 A5 生产直连/NSD 补验：普通 Android 产品包（`0.3.7`/versionCode 8）先经邀请携带的 WSS endpoint 完成只读配对；之后把手机保存记录中的 endpoint 临时改为未监听端口 `47323`，重启 App 并从已保存 Host 执行“连接”。Android NSD 发现 Host 后，认证成功，UI 显示在线，保存 endpoint 自动回到实际 `192.168.8.4:47321`；若仅走缓存回退端口则不可能成功，因此证明本次 Android NSD 返回并使用了匹配的 Host 地址。配对时 Mac UI 确认码匹配且批准了一个 read-only grant；首次打开连接页还自动发出只读 `capability.search`，不能描述为只调用 `connection.list`。Mac 运行的 Release executable 是 2026-11-23 旧构建（SHA-256 `77256f65cf6036cc003627cd910c7ebedfcb03954a31e9100eabce23318e1b4e`），不是当前 HEAD 构建。无 Keychain 提示/密码输入；Host 已停止、端口关闭，grant 和正确手机记录保留，Mac 与手机原前台均已恢复。A5.4/A5.5 仍未完成，详见 [A5 真机记录](android-a5-android-client.md)。

> 2026-12-02 11:35 A5 Release Host 状态更新：Release Aggregate PID 11391 的 Host 已启动，UI 显示“运行中”；本机 `192.168.8.4:47321` 正在监听，`47322/47323` 无 listener。`dns-sd -B _aggregate-host._tcp local.` 于 11:32 发现 `Aggregate-93cc2b18`。没有可见钥匙串弹窗，也没有检查/修改 identity ACL。设备侧未操作，未生成新 grant、邀请、配对或 RPC；A5.4/A5.5 仍开放，Host 当前保持运行，等待继续只读配对验收。
>
> 2026-12-02 较早的 A3.6 Node release-key 状态快照：Node v26.14.0 README 与 `nodejs/release-keys` active-key 列表均将 fingerprint `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356` 列为 active；当时本机没有 GnuPG，且只做了公钥 packet 结构检查。该快照对 self-signature 和证书内 revocation 的“未验证”状态已由下方 18:59 OpenPGP.js 6.3.3 复核部分取代；外部/后续吊销渠道、本机 GPG disabled 状态、ownertrust 与第三方身份认证仍未验证。A3.6/A4.7 gate 不变。

> 2026-12-02 18:59 A3.6 Node release-key OpenPGP 独立复核：在隔离临时目录用 OpenPGP.js 6.3.3 检查 Node 26.14.0 原始发布密钥；primary certificate validity/revocation check 与 2/2 User ID self-signatures 均通过，签署 `SHASUMS256.txt.asc` 的 key ID 与 fingerprint 匹配，cleartext 签名有效，源码归档 SHA-256 与已签清单匹配。该复核只覆盖提供的公钥材料和检查时点，不查询外部吊销渠道、不建立 ownertrust/身份信任、不检查本机 GPG disabled 状态。2026-12-02 对官方页面的再次回查发现，Node v26.14.0 release 页显示签名 tag verified 且 Key ID 为 `20B1A390B168D356`，[当前 `nodejs/release-keys` README](https://github.com/nodejs/release-keys/blob/main/README.md)仍列出匹配的 primary fingerprint；页面回查不构成新的密码学或外部吊销审计。Node/npm 法律闭包、正式构建证明、产品集成/签名及 16 KB 设备门槛仍开放。证据见 [独立签名复核 JSON](android-a3-node26.14.0-openpgpjs-cross-verification.json)与[密钥状态研究](android-a3-node26.14.0-signing-key-status-research.md)。

> 2026-12-02 11:20 Asia/Shanghai A5 实时状态回读：Mac `en0=192.168.8.4`，LGE AN10 `wlan0=192.168.8.7/24`，当前地址同属 `192.168.8.0/24`；本次只读取地址，未做 ping/TCP 探测。Mac `47321/47322/47323` 均无 listener。Release Aggregate 进程仍运行但没有可见窗口；尝试 `open -g` 后仍无窗口，前台保持 ChatGPT。为遵守不切换用户当前页面的桌面约束，本次未触发 Host 按钮、Keychain、邀请、配对或 RPC。该状态回读不改变 A5.4/A5.5 开放结论；启动与只读 RPC 验收需在 Aggregate 窗口可被后台语义控制时继续。

> 修订日期：2026-12-04。A0–A2 已完成；A3.6 已核对 fellow99 Node 26.13.0 Android `libnode.so` AAR；Termux Node 26.13.1/npm 12.2.3 另经隔离子进程 APK 在 4 KB 真机启动，11 个库静态 16 KB 对齐，但该方案不是 `libnode.so`，来源/许可闭包、正式集成及 16 KB 真机仍未闭合；A4 已完成 Debug 能力评估，Android 本地 `ncm-cli` 不支持；Termux npm 12.2.3 在隔离 APK 中已完成一次 app-private `npm install --ignore-scripts`（41 个包）和纯 JavaScript `cowsay@1.6.0` CLI 真机运行，发现并绕过 AAPT 默认忽略 npm `__generated__` 目录及需打包 CA bundle；已在临时 APK 的 4 KB 真机验证固定本地 tarball lifecycle deny/精确 allowlist 与预编译 N-API addon，任意 npm/CLI 仍未作为产品能力开放；A5 Host/配对/RPC 继续验收，4 KB 真机此前已通过隔离只读 RPC；隔离 Host fixture 的 Android 真机直接 LAN WSS/setup 曾于 2026-11-27 08:06 在 Mac/手机同网段时通过；14:22 实时回读为 Mac en0 192.168.8.4、手机 192.168.31.136/24，手机探测 Mac 丢包，当前连通性未通过。后者使用临时证书和隔离 MacRuntime，不能替代生产 Host `active-identity` Keychain、Bonjour/NSD 或业务验收。隔离 Release 诊断显示生产 Host 启动在 generic-password `active-identity` 的 `SecItemCopyMatching` 中等待超过 30 秒，调用栈停在 Security.framework 解密等待；默认登录钥匙串报告已解锁、可读写，但 SecurityServer 未返回的具体原因未知。生产 Host 尚未启动；Touch ID 尚未接入当前 Keychain 项。A6 代码与基础启动验收完成，真实音乐账号/播放未验收；A7 手机界面完成，无障碍/TalkBack 按用户决定排除；A8 已提交产品输入具有 Release 静态 16 KB 对齐和 4 KB 冷启动证据，但正式签名与 16 KB 真机仍缺。Node/npm 生产入口在 A3.6 的运行时来源和许可门槛关闭前保持受限。阶段证据见 [A3.6 上游发行状态](android-a3-upstream-android-runtime-status-2026-11-20.md)、[A5 客户端记录](android-a5-android-client.md)和 [A8 验收记录](android-a8-acceptance.md)。
> 2026-12-02 A3.6/A5 当前状态补记（优先于下方较早快照）：Node 26.14.0 官方源码归档 checksum 与 OpenPGP 签名已本地核对通过，签名指纹与 Node 两份官方发布密钥清单一致；PGPy 本身未检查密钥自签名、吊销或禁用状态；同日稍后的 OpenPGP.js 6.3.3 二次核验通过了所提供证书的 self-signature 与证书内 revocation 检查，但外部/后续吊销和本机 GPG disabled 状态仍未验证。macOS host adapters 下的 Node Android arm64/API 24 全量构建成功，ELF PT_LOAD 静态 16 KB 对齐、API 24 强导入静态核对及 1,291 项生成输出哈希匹配通过。12/01 原隔离 static-tree `mksnapshot`（`5de278c8…`）与 12/02 fresh full-build（`b381a13d…`）的差异已归因于构建根路径引起的字符串布局、DWARF 和对应地址重定位；12/02 candidate-config replay（`2544241b…`）与 generated-source map baseline（`5de278c8…`）的差异原因仍未知。上述静态比较都不是原始 Linux host 复现、formal attestation、语义/运行时等价或产品验收。A3.6/A4.7 仍开放：完整 license/NOTICE 与法律复核、正式构建来源证明、产品集成/签名仍未完成；当前 DSO 已在 Android 15/API 35/4 KB 真机通过隔离 `node::Start`/固定 `probe.js` 最小冒烟，完整 runtime/Node 功能验收与 16 KB 真机仍未完成；其中受控 signal-chain fault-observation 子项于 2026-12-04 在隔离 runner 中通过一次；Node/npm 生产入口保持受限。用户报告 Mac 与 Android 当前网络已一致，但本轮 no-Keychain 时段没有重新读取地址或做实时探测，不能据此宣称 production Host/WSS/Bonjour/RPC 通过。详见[源码签名证据](android-a3-node26.14.0-release-signature-verification.json)、[全量构建证据](android-a3-node26.14.0-full-build-evidence.json)、[mksnapshot relocation manifest](android-a3-node26.14.0-mksnapshot-relocation-attribution.jsonl)和[A5 客户端记录](android-a5-android-client.md)。
> 历史 A5 实时回读（2026-11-23 23:27 Asia/Shanghai）：Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网段，双向 ping 均 2/2。临时 Apple Development 签名的 Debug 副本（TeamIdentifier 已存在、`codesign --verify --deep --strict` 通过）启动 Host 时仍出现登录钥匙串私钥导出提示；输入已提供凭据并选择“始终允许”/“允许”后提示仍在，最终拒绝。临时副本关闭并删除；原 Debug app 仍在待机，`47321/47322` 无 listener。稳定签名副本也重现提示，故 ad-hoc 签名不是已证实的唯一原因；没有生产 WSS、配对或 RPC。此前 21:24 隔离测试签名 WSS 与只读 RPC 结果保留为历史证据，不外推至当前 production Host 状态。
> 2026-11-26 19:31 A3.6/A5 增补：Termux stable APT 现列出 Node 26.13.1（四 ABI）和独立 npm 12.2.3。aarch64 两个 `.deb` 的下载 SHA-256 与 Packages 索引一致；Node 是 16 KB 对齐 standalone PIE，仍依赖 Termux 绝对 RUNPATH 与外部 `.so`，不是 `libnode.so`。A5 直连 TCP 已通过，但 Release Host 的钥匙串安全弹窗没有获得可验证的授权完成结果；退出本轮 app 后弹窗关闭，Host 端口及 ADB reverse 均空，没有新增 WSS/NSD/配对/RPC。
> 2026-11-27 A4.4 补验：本地 Node 26.13.1 `libnode.so` JNI 候选在 LGE AN10 4 KB 真机完成一次 npm 12.2.2 registry 安装 `supports-color@7.2.0`（依赖 `has-flag@4.0.0`，lockfile 含 registry resolved 与 SHA-512 integrity，`--ignore-scripts`）；仅为隔离 Debug 探针证据，不开放产品 npm，A3.6/A4.7 门槛不变。
> 2026-11-27 A3.6/A5 增补：Node 26.13.1 现有目标对象的 3,654 份编译命令已闭合系统头文件/预处理输入；NDK `libunwind.a` 与 `libclang_rt.builtins-aarch64-android.a` 的 296 个成员按 Clang fork commit `9f872551` 和 CMake 选源规则建立了带哈希 source map。它是精确归档成员到源码的重建关联，不是干净构建、正式供应链证明或法律审核；Node 生成器闭包、发行/法律审查、正式签名及 16 KB 实机仍未闭合。A5 本轮双向 ping 2/2，但 Host Keychain 身份读取未解决，配对/RPC 仍无新证据。详见 [A3.6 runtime 研究](android-a3-runtime-research.md)和 [A5 客户端记录](android-a5-android-client.md)。
> 2026-12-01 A3.6 最新 LTS 静态候选：官方 Node 26.14.0 LTS / npm 11.21.3 在 NDK r30、API 24、arm64 上完成本机交叉构建，静态 ELF/16 KB 与 API 24 stub 检查通过；官方 checksum 匹配，但 GPG 签名未本地验证。精确 DSO 已进入无 JNI/Node 入口的临时封装 APK/AAB，静态链接图及 APK 绑定 CycloneDX 共 70 个组件/42 个依赖节点；另补齐 3,654 个目标对象的 8,760 个编译输入、517 个生成源与 5 个 host 生成工具的依赖图。许可证文本哈希可复核，但没有定稿 SPDX 表达，临时 APK 没有许可证/NOTICE 资产。正式构建证明、法律/许可闭包、产品集成与签名、该 DSO 的 4 KB 运行和 16 KB 真机仍未完成；A3.6/A4.7 保持开放。详情见 [Node 26.14.0 静态构建记录](android-a3-runtime-research.md#2026-12-01-node-26140-lts-fresh-android-build-and-static-audit)、[编译与生成器闭包](android-a3-runtime-research.md#2026-12-01-node-26140-compile-input-and-generator-tool-closure)和[许可证据核对](android-a3-node26.14.0-license-research.md).
> 2026-12-02 A3.6 全量构建补证：固定 Node 26.14.0 源码在 NDK r30、API 24、arm64 下完整 make node 退出码为 0；未剥离 libnode.so 与 node 均为 AArch64 ELF，所有 PT_LOAD 均为 16 KB 对齐。NDK API 24 系统 stub 静态符号集检查未发现缺失强导入；fresh icupkg/iculslocs host tools、icutrim、rename 与 genccode 全链成功，Trim 数据和生成 C 文件哈希均匹配既有候选。临时剥离 DSO 为 87,183,792 字节。此证据没有设备运行、正式 APK/AAB、产品 JNI/Flutter 集成、签名、SPDX/NOTICE 法务结论或正式构建证明；A3.6/A4.7 仍开放。详情见 [全量构建与静态 ELF 证据](android-a3-node26.14.0-full-build-evidence.json)与 [A3.6 runtime 研究](android-a3-runtime-research.md#2026-12-02-node-26140-full-android-arm64-build-and-static-elf-audit)。
> 本文响应本轮 Android 目标；[原 macOS 方案](architecture.md)中的“本版仅 macOS”是上一阶段范围，不限制本轮规划。桌面界面背景见 [UI 设计](ui-design.md)，当前连接首页见[阶段 5](phase5-contextual-ui.md)。

**统一开发原则：仍然只有一个 Flutter/Dart 工程。** macOS 和 Android 共用领域模型、`RuntimePort` 契约、业务状态及适合复用的设计元素和 Widget；手机端可以按实际使用场景在 Flutter 中重新设计信息架构、导航、页面结构和操作流程，无须与桌面保持同一页面树。`AggregateApp` 仍是共同入口，可按平台能力与窗口形态组装不同 Flutter 界面。`app/android/` 只承载 Flutter 宿主、构建配置和必要的系统桥接，不另写 Kotlin/Compose 页面；Kotlin/C++/JNI 负责 Node、Service、凭证/文件等平台能力，结果经 Dart 适配器进入手机界面。macOS 继续使用现有界面与原生适配层。

~~~text
一个 Flutter 工程 + 共享领域/状态/设计元素
       ├─ macOS 场景界面（Flutter）
       └─ Android 场景界面（Flutter）
             ↓ RuntimePort（Dart 契约）
   macOS 适配器          Android 适配器（Dart）
   现有 MacRuntime       ├─ HTTP MCP（Dart）
                       ├─ Node 系统桥（Kotlin/C++，仅运行能力）
                       └─ Mac Host 客户端（Dart）
~~~

## 1. 先明确“在手机上运行 CLI”的三个层次

| 层次 | 例子 | Android 首版建议 |
| --- | --- | --- |
| App 自带的 JavaScript 功能 | 随 APK 打包、经验证的 JS 模块 | 可以用嵌入 Node 探针验证；也可以优先用 Dart/Android API 实现。 |
| 用户在设备上安装 npm 包并运行其 CLI | `npm install -g @music163/ncm-cli` | 不承诺通用支持；先验证纯 JS 包、安装脚本、可执行入口及版本管理。 |
| 任意本机 CLI、TUI、stdio MCP | Git、Python Server、mpv 等 | 默认通过配对的桌面 Host 执行；本地只开放经逐项适配和真机验证的能力。 |

这三个层次不能由“Node.js 可以启动”推导为“npm 与所有 CLI 可用”。当前 macOS `MacRuntime` 用 `Process.start`、PTY、系统可执行文件、钥匙串和本机路径；Android 需要另一套适配器。现有 `RuntimePort.features` 可准确报告该运行端支持的连接类型和终端能力，公共页面应继续依赖它，而不是根据手机外形推断执行能力。

## 2. `nodejs-mobile` + JNI/FFI 的判断

**结论：可作为“内嵌 JS 运行器”的验证路线，不能直接作为“完整 npm/CLI 环境”的交付方案。** `nodejs-mobile` 官方提供 Android `libnode.so`，原生示例通过 JNI 调用 `node::Start`。Android 原生层仅承担运行时桥接：用 Kotlin/Java 负责生命周期和平台通道、C++ JNI 薄层调用 Node；Dart FFI 只有在导出稳定的 C ABI 后才接入，不直接绑定 C++ `node::Start`。优先在独立的 Android `:node` Service 进程中运行，以隔离 Node 崩溃和单实例限制，再通过 Binder/平台通道向 Dart `AndroidRuntimePort` 传递请求与事件，最终由 Flutter 手机界面呈现；是否需要本机回环服务留给探针比较。

对原设想的修正：

1. `libnode.so` 必须按 ABI 打包，并核查其头文件、链接方式、许可证、来源与校验值。不能只复制 `.so` 后假定 `dlopen` 能找到并调用 C++ 入口。
2. Node 应在工作线程启动，应用需要明确初始化、就绪、超时、退出、重启和 App 后台行为。官方 FAQ 说明同一进程通常只能启动一个 Node 实例。
3. JS 入口和已锁定的纯 JS 依赖在构建时打包；`esbuild` 可以减少文件数量，但动态 `require`、资源文件、原生 `.node` 扩展和外部命令不能假定都能压入单文件。
4. npm **包依赖可在开发机安装并随 App 发货**，这不等于 Android 设备具备可交互的 npm CLI 或能在手机上执行安装脚本。设备端安装包要另外验证下载、完整性、依赖脚本、二进制插件、存储和升级回滚；首版不把它作为基础能力。
5. Android 10 起，面向 API 29+ 的 App 不能直接 `execve()` 执行可写 App 私有目录中的文件。当前 fogtape Node 24.22.1-0 真机样本能导入 `child_process`，且 `spawn('/system/bin/sh', ...)` 成功；但启动 app-private JS 的 `app_process64` 子进程和 `fork()` 均因 `Error changing dalvik-cache ownership : Permission denied` 以 `SIGABRT` 结束。nodejs-mobile 文档将 `child_process` 列为不支持，与该样本的部分行为不一致，需按具体构建继续验证。将 `node` 嵌入 App 并不会让 Git、Python、ffmpeg 或 mpv 自动可用。
6. `nodejs-mobile` 官方仓库当前最新 Android 预编译发行仍标为 Node 18.20.4（`process.versions.mobile=18.17.3`）；Node 官方将 Node 18 维护线标为 2025-03-27 EOL。fogtape fork 的 `24.22.1-0` 是预发布，当前 `recipe` 分支仍固定 Node `v24.22.1`；Node 官方已于 2026-11-11 发布 Node 24.22.3 安全更新。A3 使用 Node 24.22.3 的本地重建样本完成过 arm64/4 KB 真机实验与静态 16 KB ELF 检查，但它不是维护方发布的匹配 Android binary。详见 [当前候选复核](android-a3-runtime-research.md#2026-11-15-移动端-node-候选维护分支复核)。在取得可审计的维护方构建、确认完整分发许可及真实 16 KB 页设备验收前，不把这条路线作为正式发布运行时。

传输优先级：进程内 JNI/消息队列，或独立进程的 Binder；若使用 `127.0.0.1`，随机端口、一次性令牌、仅回环绑定、就绪握手和关闭清理都必须验证。不要固定 `8080`，也不要将本地服务暴露到网络接口。

## 3. 路线比较与推荐组合

| 路线 | 能做什么 | 主要限制 | 计划中的位置 |
| --- | --- | --- | --- |
| 纯 Dart/Android Runtime | 远程 HTTP MCP、连接目录、表单、结果、Android 文件与凭证适配 | 不能直接运行桌面 CLI | **首个可交付基础**，先做通。 |
| 内嵌 `nodejs-mobile` | 经验证的本地纯 JS 模块、部分不启动子进程的 Node 能力 | Node 版本/16 KB、单实例、原生插件和 `spawn` 限制 | **并行技术探针**，通过门槛后才接入产品。 |
| 配对 macOS Host | 任意已登记的 Mac CLI、TUI、stdio MCP 和现有网易云路径 | 需要在线 Mac、配对协议和跨设备权限 | **通用 CLI 的默认扩展路径**；复用现有执行语义。 |
| 安卓本地命令环境或第三方终端 | 有机会覆盖更多真实 CLI | ABI、可执行文件、沙箱、依赖、分发与生命周期均复杂 | 研究分支，不作为首版承诺。 |

推荐的产品表述是“Android 可连接远程 MCP，并可使用已适配的本地功能；通用 CLI 由配对 Host 运行”。连接详情必须明确显示“在手机执行”或“在 Mac 执行”，并根据运行端能力显示可用功能。跨端同名能力继续使用来源 ID 区分。

### A0 后源码变化对计划的影响

| 已落地的 macOS / 共享能力 | Android 计划调整 |
| --- | --- |
| `ConnectionSetupPort` 提供适配器目录、程序检测、草稿测试、保存和丢弃；`ConnectionsPage` 已优先打开共享 `ConnectionSetupDialog`。 | A1 不再从零设计连接向导。先补齐执行位置、平台能力和文件来源语义；A2 Android HTTP 实现同一测试/保存流程，A5 Host 透传该流程。 |
| `ConnectionSetupDialog` 原为宽 520 的 `AlertDialog`；非 HTTP 类型展示“程序绝对路径”，文件按钮取 `file.path`。 | A1 已提供可浏览的手机全屏表单；A7 可按手机连接场景重组向导页面和步骤。仅在真正拥有文件的运行端显示程序路径，Android 文档 URI 与 Mac 文件路径不能互用。 |
| `ConnectionSetupDraft.values` 可能含私钥，约定只在内存中；测试成功后 UI 清空密文字段。 | A1/A2/A5 明确测试与保存时的秘密归属、传输、草稿 TTL 和取消清理；Android 生命周期恢复不得序列化敏感草稿。 |
| macOS 网易云在独立 `profileId` 下配置 CLI，测试后登录与搜索权限可处于 `actionRequired`；自动检测只查 Mac 上的官方 `ncm-cli`。 | A4 不继承 macOS 可运行结论；A5 Host 模式把检测和配置留在 Mac，A6 按连接显示执行设备、配置所在设备和未完成检查。 |

这些变动只改变 A1 起的实施顺序与接口设计，不推翻 [A0 技术基线](android-a0-baseline.md)中的设备、依赖和 T1/T2/T3 目标。当前共享向导的测试覆盖 macOS 流程；Android HTTP、Host 与手机本地 CLI 均未验证。

## 4. 阶段关系与交付边界

~~~text
A0 范围与基线 → A1 Flutter Android 宿主与可浏览的手机界面壳
                    ├→ A2 Android HTTP MCP + 连接预检 ─┐
                    ├→ A3 Node 原生桥 → A4 npm/CLI 门槛 ─┤（A4 通过的本地能力才接入）
                    └→ A5 macOS Host + 向导协议 ────────┤
                                                       ↓
                                          A6 Android 执行路由与终端/账号
                                                       ↓
                                          A7 手机场景界面/网易云整合 → A8 发布验收
~~~

A3/A4 是手机本地 Node 路线，A5/A6 是通用 CLI 的 Host 路线；A5 可以在 A3 进行时开始。A4 未通过时，A6 仍可交付 Host 功能，但不算 T3 已完成。若产品验收条件是“任意 npm CLI 都必须脱离 Host 在手机运行”，而 A4 无法证明该能力，**Android 版本不能按此条件验收**，需要重新确定产品范围或继续研究本地执行环境。

每阶段结束都记录实际设备、Android/API/ABI、依赖版本、通过与失败的样本，以及仍未知的项目。每个阶段的改动要单独验证并按仓库约定提交；不把探针成功写成完整产品能力。

### 当前普通包名候选与发布门槛（2026-12-09）

候选以 `c5f4b71` 构建，显式开启 Node 26 和独立 npm Worker。到 `a5e525e` 为止，`app/lib`、Android Gradle/工程、共享 packages、Flutter manifests 和提交锁文件的差异为空，相关变更限于测试夹具、测试运行器及文档。当前验收仍绑定该批 APK/AAB 和四个测试签名分包。

| 门槛 | 已有证据 | 仍需验收 |
| --- | --- | --- |
| A3.6 / A8 静态与来源 | 当前分支重跑 APK、AAB 和四分包比对，1788 项字节一致；16 KiB ELF/ZIP 均通过，留存 AAB 声明 `PAGE_ALIGNMENT_16K`。 | 整体构建来源、SBOM 缺项与发行许可/NOTICE；独立复核正式签名产物及 16 KiB 实体运行。 |
| A4 手机本地 npm/CLI | 当前候选在 4 KiB 真机实际安装 json5，验证成功与 ENOENT；实际安装 registry stdio MCP，验证冷启动后的独立 Worker、Echo 和资源读取。 | 扩大包与负载覆盖；历史 event-reader SIGABRT 尚无根因；独立 UID 交互式 PTY 仍待验证。 |
| A5.4 / A5.5 配对和业务 | 当前候选的普通包名产品 UI 经直连 Wi-Fi WSS 配对测试 Mac Host，运行远程 CLI，完成两种传输的 MCP 工具、资源与带参提示。撤销和 NSD 另有隔离夹具证据。 | 当前源码生产 Host 与日常身份的配对、轮换、撤销及业务调用，和真实音乐账号及播放。 |
| A7.6 / A8 手机体验、错误与交付 | 短窗滚动、回顶与测试 Host 错误路径已有独立证据。当前候选四片通过 4 KiB 冷启动、业务 UI 及所测窗口的目标包崩溃审计。 | 生产 WSS 错误矩阵和真机截图，正式签名/升级，16 KiB 实体机的加载和业务。 |

复跑使用 `app/tool/verify_android_release_payload.py` 的 `--zipalign` 与 `--report`，输出与原始报告逐字节相同，SHA-256 `ce173bf05ce5afe57d1aabda589b886f07f9ac16a298794d894fe4c2f087d9bf`。相关工具测试 10/10。四个分包均通过验签，证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`；原始 APK 未签名。制品、命令和产品结果见 [A8 普通包名候选](android-a8-acceptance.md#2026-12-09--host-认证提示修复后的普通包名-release-候选)；测试 Host 证据见 [A5/A7 定向验收](android-a5-a7-targeted-acceptance-2026-12-03.md#2026-12-09--无窗口-wi-fi-直连-wss)。

### A0：确定范围、样本和技术基线

**前置：**现有 macOS 工程与两份历史方案。
**状态：**已完成静态盘点与设备信息采集；证据、版本和未覆盖项见 [A0 基线报告](android-a0-baseline.md)。

- [x] A0.1 记录当前 Flutter/Dart、Android SDK、锁定依赖版本及 Gradle/AGP/NDK 的缺失状态；检查 `mcp_dart`、`flutter_pty2`、`terminal_view` 的 Android 构建条件。当前仓库尚无 `app/android/`。
- [x] A0.2 逐个列出 `RuntimePort` 方法的 Android 去向：手机本地、Host、暂不支持。另列 `ConnectionAccountPort`、文件导入导出、凭证、通知、活动记录和终端。
- [x] A0.3 定义验收样本：一个远程 HTTP MCP、一个普通 CLI、一个交互式 TUI、一个 stdio MCP、一个不启动子进程的纯 JS npm 包、一个依赖原生/外部程序的 npm 包，以及网易云样本。
- [x] A0.4 定义设备矩阵，记录现有真机、目标/最低 API 候选、ABI、4 KB/16 KB 页与分发渠道待定状态；16 KB 真机列为 A3/A8 前置缺口。
- [x] A0.5 把“npm 支持”拆为构建时随包提供、手机上安装纯 JS 包、手机上运行此前未知的 npm/本地 CLI 三档；以完整本地使用为目标，是否可交付由 A4 验证。

**交付物：**能力矩阵、样本清单、设备/版本矩阵、Android 首版范围与不支持项。**通过门槛：**每项能力有负责人层（Dart、Android 原生、Node 或 Host）与可观察的验收结果；未知项保留为未知。

### A1：共享契约、连接向导与 Flutter Android 宿主

**状态：**已完成 A1 宿主、契约与 UI 壳；验证见 [A1 实施记录](android-a1-report.md)。

**依赖：**A0。把现有连接向导作为跨端基线；先解决执行位置和文件语义，再连接 Android Runtime。

- [x] A1.1 记录 A0 后接口增量并为 `ConnectionSetupPort`、`ConnectionSpec.profileId`、`ConnectionAccountPort` 制作 Android/Host 去向表；明确 `profileId` 只标识运行端自有配置，不是可跨设备使用的文件路径。
- [x] A1.2 设计连接的执行目标（手机/指定 Host）、连接级能力与稳定 ID；测试、保存、调用、终端、活动、账号和清理必须指向同一目标。定义已有连接 JSON 的迁移与缺失目标时的处理，避免单个全局 `RuntimeFeatures` 把 Host 能力误报给手机连接。
- [x] A1.3 扩展/约束连接适配器目录：只列出当前目标可用的类型；程序检测返回值与“程序绝对路径”只属于拥有该程序的设备；文件字段区分 Android 文档 URI、内存内容与 Host 路径。`ConnectionSetupDialog` 仍是一份 Flutter Widget，不在手机上让用户挑选 Mac 可执行文件。
- [x] A1.4 定义草稿状态机：输入变化、关闭、超时、进程重启、保存失败和重复保存时怎样失效/清理；敏感 `values` 和 Token 只短暂驻留内存，错误/日志/活动不得包含其内容；Host 草稿 ID 需绑定配对设备和执行目标。
- [x] A1.5 创建 `app/android/` Flutter 宿主，安装并锁定首次构建所需 NDK，记录 Gradle/AGP/ABI；`main.dart` 用平台工厂连接 `LocalRuntimePort` 或 `AndroidRuntimePort`，继续共用 `AggregateApp`、路由和主题。
- [x] A1.6 让同一套导航、连接页和向导在窄屏可浏览：表单改为手机可滚动页面/全屏弹层，处理系统返回、状态/手势栏、输入法、安全区和触控。未实现的本地 CLI/stdio/终端不出现在可操作入口。

**交付物：**Android 开发包、执行目标与文件语义契约、草稿生命周期表、手机可浏览的共享界面壳。**通过门槛：**现有 API 35 真机能启动并浏览基础界面；手机尺寸的向导测试无溢出；仅可用适配器可选；已有 macOS 连接/向导测试不回退。实际输入法的人工验收归入 A7；无障碍/TalkBack 专项测试不列入本版验收范围。A2 已验证键盘 inset 下按钮可见。A1 的页面结构只是启动和能力验证基线，不限制 A7 重新设计手机界面；此阶段不宣称 Android MCP/CLI 已可用。

### A2：Android HTTP MCP 与共享连接预检闭环

**状态：**已完成；实现与验证范围见 [A2 验收记录](android-a2-progress.md)。

**依赖：**A1。Android Runtime 实现 `RuntimePort` 和 `ConnectionSetupPort` 的 HTTP 子集，无需 Node 或 Mac。

- [x] A2.1 在应用私有存储保存连接、偏好与脱敏活动，配置文件保存凭证引用；使用 Android 安全存储处理 Bearer Token，验证写入失败、重启、撤销、删除和迁移。
- [x] A2.2 `connectionAdapters` 先只发布 `mcp-http`；复用共享向导的“填写 → 测试 → 检查结果 → 保存/丢弃”。测试使用临时 MCP 客户端做握手与发现，保存前不进连接列表；失败报告 `canSave=false`，及时关闭客户端。
- [x] A2.3 实现草稿过期、输入变更、弹层关闭、后台/进程重启后的清理。保存与删除串行化；保存中丢弃回滚连接和凭证，重复保存明确失败。状态转换有契约测试。
- [x] A2.4 接 `mcp_dart` Streamable HTTP：能力发现、工具、资源、提示、超时、取消、断网与恢复、认证失败；搜索/运行/活动沿用公共 `RuntimePort` 结果模型。
- [x] A2.5 审计 Android 当前开放的文件入口：HTTP 向导无文件字段，CLI 动作清单编辑器及本地结果预览/显示被能力开关关闭，Mac 路径不会在手机上打开。Android 当前没有文档导入/导出/预览功能；未来首次开放此类功能时须先实现系统文档选择器及内容 URI/授权语义，不能直接传 `file.path`。
- [x] A2.6 在真机用本机回环和外部可达 HTTPS MCP 服务测试连接、预检、保存、搜索、调用、结果、重启恢复和删除，并测 Wi-Fi 断开/恢复、错误 Token、服务器无响应和调用取消。

真机无 SIM，本次网络验收是同一 Wi-Fi 的断开与恢复，未覆盖 Wi-Fi 与蜂窝网络之间切换。向导的键盘安全区由手机尺寸 Widget 测试验证；整套手机场景 UI 仍属于 A7 验收；无障碍/TalkBack 专项测试按 2026-11-20 用户决定排除。调用取消表示客户端停止等待，远端执行结果仍可能未知。

**交付物：**不依赖 Host 的 Android HTTP MCP 功能包和真机记录。**通过门槛：**完整闭环通过，预检失败不产生已保存连接/凭证；Android 仅展示 HTTP 适配器；macOS 连接向导回归通过。

### A3：`nodejs-mobile` 原生桥探针

**状态：**进行中；候选库核验、4 KB 真机 Service/JNI 实验及可选 Flutter Debug 通道见 [A3 探针记录](android-a3-probe.md)。固定 JS 脚本的就绪、事件、取消、入口校验、60 秒运行中后台、20 次重入、后台 `am kill` 后重启及升级后陈旧文件替换已在真机通过；真实 LMK、可发布原生库与 16 KB 真机仍未验收。2026-11-13 的 arm64 Debug APK/AAB 静态检查通过；三 ABI 实验确认 armeabi-v7a 的 `libc++_shared.so` 仍是 4 KB 对齐。仓库 NodeProbe 仍锁定 fogtape 24.22.1-0 预发布包；Node 24.22.3 是本机重建候选；其 `process.versions.mobile` 已在临时源码中从 `24.22.1-0` 修正为 `24.22.3-0`，并于 2026-11-15 在 LGE AN10 4 KB 真机通过五轮隔离 NodeProbe 生命周期验收；候选仍未经维护方发布。A3.6 保持开放。详见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。

**依赖：**A1，可与 A2、A5 并行。探针保持独立，不先绑定完整 UI。

- [x] A3.1 核验 `libnode.so` 来源、许可证、校验值、头文件、Node 版本、ABI、NDK/AGP 要求；评估维护中的 Node 构建和 16 KB 页支持。旧 Node 18 和 digidem 24.20.0 保留历史基线；仓库 Debug 探针仍使用 fogtape 24.22.1 预发布；本机 24.22.3 重建只作为审查候选，不能代替维护方发布。Termux stable APT 当前另有 Node 24.22.3 四 ABI 包，但配方使用 `--without-npm` 并依赖 Termux 私有 prefix，未声明 Flutter/JNI 嵌入 SDK；详见 [Termux 运行时调查](android-a3-maintained-runtime-survey-2026-11-20.md)。稳定维护/分发审查与 16 KB 真机验证仍是 A3.6 门槛。
- [x] A3.2 在独立 `:node` Service 进程使用 Kotlin/Java + C++ JNI 薄层加载库、调用 `node::Start`，在工作线程运行；为固定探针定义启动、就绪、请求、事件、失败和关闭协议。尚未支持任意包入口。
- [x] A3.3 通过 Binder/平台通道把固定探针的 `console`、文件读写、网络请求、异常与取消事件返回 Dart。实验用应用私有 JSONL 文件在 Service 内转发事件，不对外开放回环通信端口；进程级取消仍报告结果未知。
- [x] A3.4 把固定探针的运行端能力查询与唯一受控入口列成桥接协议；不把 `ConnectionSetupPort` 的 `cli`/`mcp-stdio` 适配器暴露给用户。新 Service 代际拒绝旧代际请求及任何草稿/profile 引用；真实包与 profile 语义留待 A4。
- [x] A3.5 在现有 4 KB arm64 真机测冷启动与内存单次样本、进程崩溃和恢复、20 次进入/退出、60 秒运行中后台、`am kill` 后重新进入及升级后陈旧探针资源替换。真实内存压力 LMK、产品配置迁移和更长后台策略属于后续目标环境验收，不能由本次模拟。
- [ ] A3.6 静态部分于 2026-11-13 复核通过：默认 arm64 Debug APK/AAB 的三个 `.so` 全部 `PT_LOAD` 均为 `p_align=0x4000`、offset/virtual address 余数相符，GNU_RELRO 边界符合 Android 指南；探针与普通 Flutter Debug APK 均通过 `zipalign -c -P 16 4`，Bundletool 1.18.3 AAB `validate` 通过并报告 `PAGE_ALIGNMENT_16K`。三 ABI Debug 试包的 APK/AAB 容器对齐通过，但 armeabi-v7a NDK `libc++_shared.so` 仍为 `0x1000`，故默认范围只含 arm64。`prepare.sh` 固定校验 Node archive、同标签 LICENSE、NDK LLVM NOTICE 和 NDK 根 NOTICE，并随 APK/AAB 打包三份声明。2026-11-14 对照官方 Node 24.22.3/26.13.1 再核候选：官方 nodejs-mobile、fogtape 和 digidem 当前都没有同步到这些安全补丁的 Android 成品；fogtape recipe 提供源代码重基/构建路线，但不是已发布二进制。其 README 的 16 KB Pixel 9 实机说法与 NOTICE、实际 release workflow/run 不符，Aggregate 也没有 16 KB 实体设备。之后在 Linux Docker + NDK r27d 从重放 20 个移动补丁的 Node 24.22.3 源码构建了临时 arm64 `libnode.so`；树 hash 仍不匹配 recipe 预期，但隔离 Debug APK 的 3 个 native libraries 均通过 16 KB ELF/ZIP 检查，并在 LGE AN10 4 KB 真机通过 Node 生命周期、文件和 loopback 验证。Node `LICENSE` 与 NDK r27d LLVM `NOTICE` 的文件 SHA-256 与临时 APK 使用的对应资产匹配；Node 24.22.3/NDK r27d 根 NOTICE 的 cpufeatures 专属文本与源码 BSD 条款已随旧实验包打包；这仅记录资产/打包事实，不是许可范围裁定，候选 LICENSE 已确认是官方 v24.22.3 的 44 项上游 LICENSE 加 polywasm MIT 条目；recipe 39 项与候选 45 项差异及主要 Android 依赖已在最新记录中分类，但完整二进制 SBOM 与发行许可复核尚未完成。隔离 NodeProbe Release APK 与修正后的 AAB（`894c53047f657adf62a66852254d0f3351ae35fbff99b45431a544c37fb08045`）单 arm64 的 ELF/ZIP 对齐与 Bundletool `PAGE_ALIGNMENT_16K` 检查通过；2026-11-17 用 Bundletool 1.18.3 从 AAB 生成 connected-device splits，在 LGE AN10 4 KB 真机安装并以 Node v24.22.3 运行 smoke。此前 AAB `fed05b12efcdb295981997ae12f8487a4a908567a56753e9c54a9a4066565698` 实际含 Node 24.22.1，已弃用其候选结论。修正后的 AAB 本体仍未签名，split 使用非生产测试签名，不代表 Aggregate 产品 Release gate。产物仅留在 `/tmp`；修正后的 Node 24.22.3-0 候选在 LGE AN10 4 KB 真机通过五轮生命周期、240 项 curated 集及 3,790 项 Android `parallel sequential` 配置子集复验；后者四片分别 948/948/947/947 全通过（见 A3.6 研究记录）。Node mobile patches 已于 2026-11-14 完成 20/20 静态审阅，但不能替代跨平台回归；2026-11-15 又运行默认 Android Node 测试配置：总计 5,586 项，998 项被配置排除，4,588 项进入执行；Node 工具退出码 1。工具截断了最终进度输出，最后可复核状态为 99%、4,181 通过、403 失败，不代表精确终态分项。失败集中在 Android 沙箱内的子 `app_process64` 启动权限/SIGABRT/FORTIFY、watch/pseudo-tty 交互和依赖子进程的 ESM/WASI/client-proxy 用例。2026-11-15 完整 `message` suite 的历史结果为 11 项中 4 通过、7 失败；后续 2026-11-19 串行重跑已更新为 7 通过、4 失败；同期 `es-module` 136/236、`pummel` 58/65。三类均为维护方 Android device gate 之外的扩展诊断，不改变 gate verdict；失败分项与范围见研究记录。默认运行结果进一步确认当前宿主代理无法支持完整子进程/交互测试契约；不把这些结果归因为已确认的 `libnode.so` 缺陷，也不把候选作为产品候选。FORTIFY 和 stack/diff 根因未定位，未过滤或重写预期输出。仍需完成 Node candidate 的发行级二进制 SBOM/许可复核和签名成品审查，并在 16 KB 真机加载；x86_64/32-bit 真机加载也未验证。证据与哈希见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。A3.6 保持未关闭。
  - 2026-12-01 Node 26.14.0 LTS 本机 arm64/API 24 clean-source build、NDK r30 16 KB ELF、API 24 stub symbol 检查通过；官方 checksum 内容匹配但未本地验证 GPG 签名。极简临时 APK/AAB 仅封装新 `libnode.so` 与 `libc++_shared.so`，APK zipalign、AAB `PAGE_ALIGNMENT_16K`、debug 签名与包内哈希检查通过；没有 JNI/Node 入口、npm、产品代码，也未安装设备。package-only CycloneDX 仅 2 个组件并明确 incomplete，无静态依赖图或完整许可证映射。正式候选仍缺完整 SBOM/许可、正式 attestation、4 KB 当前哈希运行和 16 KB 真机；A3.6/A4.7 继续开放。详见 [Node 26.14.0 静态构建记录](android-a3-runtime-research.md#2026-12-01-node-26140-lts-fresh-android-build-and-static-audit)。
  - 2026-12-01 补齐 Node 26.14.0 的 APK 哈希绑定静态链接图：[静态清单](android-a3-node26.14.0-static-link-inventory.json)、[逐对象来源明细](android-a3-node26.14.0-static-link-objects.jsonl)、[NDK 隐式归档源映射](android-a3-node26.14.0-ndk-runtime-source-map.json)和[包级 CycloneDX](android-a3-node26.14.0-packaging-only-static-link.cdx.json)。逐项核对 37 个显式薄归档、3,653 个成员、对象与归档字节、源文件哈希和 link-map section；另绑定 2 个 NDK 静态归档的 296 个成员。BOM 为 70 个组件/42 个依赖节点，精确匹配仅用于封装检查的临时 APK，composition 仍 incomplete，许可证和法务结论未完成。头文件/编译器/生成器闭包、正式 build attestation、此 DSO 哈希的 4 KB 运行、16 KB 真机、产品集成和签名仍开放；A3.6/A4.7 继续开放。详见 [Node 26.14.0 静态链接记录](android-a3-runtime-research.md#2026-12-01-node-26140-exact-static-link-inventory-and-apk-bound-cyclonedx)。
  - 2026-12-01 Node 26.14.0 编译与生成器闭包续验：[编译输入清单](android-a3-node26.14.0-compile-input-inventory.json)覆盖 3,654 个目标对象、3,078,498 条依赖关系及 8,760 个唯一输入；[生成源码图](android-a3-node26.14.0-generated-source-map.json)绑定 517 个源输出、11 个生成动作、826 条声明输入且 0 项未解析，并与编译输入清单复跑逐字节一致；[host 生成器工具图](android-a3-node26.14.0-generator-tool-source-map.json)覆盖 5 个工具、2,172 个对象、13 个归档/2,153 个成员及 6,456 个编译输入文件。定向单测 5/4/4 全通过。许可证报告确认 38 条文本证据哈希匹配，但旧记录也无 SPDX 可继承；临时 APK 无许可证/NOTICE 资产。NDK 隐式归档完整编译命令、五个 native 生成器的干净重建、9 份 GYP makefile 差异复核、Node 源码 OpenPGP 签名与许可法律审查、正式构建证明和设备验收仍开放；Python configure/生成器导入闭包已哈希记录，A3.6 不关闭。
  - 2026-12-03 Node 26.14.0 许可候选范围复核：原表 23 条根 LICENSE/元数据候选中，独立审查仅将 11 条保留为所列源码范围候选，11 条仍需补充/确认混合来源范围，另 1 条仅有 BSD-3-Clause 明示可选分支且实际发行选择未知。`libv8_zlib.a` 的 `cpu_features.c` 与 `google/compression_utils_portable.cc` 头部指向 Chromium 根 LICENSE；后续在 Node `deps/v8/DEPS` 核到 Chromium zlib 子仓库 pin `980253c1…`，但它不固定父仓库根 LICENSE，因此 whole-archive 仍 unresolved。CycloneDX 仍为 70 个组件、42 个依赖节点、0 个 licenses、`composition=incomplete`；法律/NOTICE 闭包、产品集成/签名与 16 KB 实机门槛未关闭。详见[候选范围审计](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md)、[结构化证据](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.json)及[许可研究补核](android-a3-node26.14.0-license-research.md)。
  - 2026-12-02 上游发行新鲜度回查：Node 官方 LTS 已更新为 26.14.0 / 24.23.0（均含 npm 11.21.3）；官方归档未列 Android 预编译包，Node 构建文档仍标记 Android 不受支持且未进入当前 CI。此前列出的命名渠道中，最新独立 Android runtime 为 26.13.1，带配对 npm/CLI 资料的候选为 26.13.0；此范围不代表穷举所有供应方。该回查不关闭 A3.6 的许可、构建证明、产品集成/正式签名与 16 KB 真机门槛，详见 [2026-12-02 上游发行更新](android-a3-runtime-upstream-update-2026-12-02.md)。
  - 2026-11-27 Node 26.13.1 静态链接增补：[摘要清单](android-a3-node26.13.1-static-link-inventory.json)与[逐对象 JSONL 明细](android-a3-node26.13.1-static-link-objects.jsonl)覆盖 37 个显式 whole-archive 输入、3,653 个成员和 3,653 个对象文件/源码或生成源码哈希；归档成员 payload 与对象文件逐项字节一致，3,644 个唯一链接图标签均有输出段，9 个额外条目已证实是 Brotli、Abseil、V8 中的同名成员。另记录 2 个 NDK 隐式归档的 60 个映射成员、NDK cpufeatures 逐字节来源和 28 个组件许可证文本哈希。头文件/编译器/生成器闭包、NDK 隐式成员源码、ncrypto 归属推断、法律审查、干净重建和 16 KB 真机仍未闭合；A3.6/A4.7 继续开放。
  - 2026-11-27 Node 26.13.1 CycloneDX 静态图：`generate_nodeprobe_sbom.py --static-link-inventory` 新增该候选格式支持，校验精确 APK 与包内 `libnode.so` 哈希、逐对象 JSONL 的哈希/大小/行数、归档成员顺序和来源计数，并将 28 个源码组件、37 个显式归档、2 个 NDK 隐式归档及 `node_snapshot_stub.o` 纳入依赖图。临时 BOM 为 376 个组件、192 个依赖节点、443 条边，引用完整；CycloneDX 1.6 Draft 7 schema/format 检查 0 errors，定向单测 19/19。许可与 SPDX 仍全部未决，composition 仍 incomplete；不代表法律审查、干净源码构建或 16 KB 真机验收，A3.6/A4.7 继续开放，详见 [Node 26 静态链接 CycloneDX 记录](android-a3-runtime-research.md#2026-11-27-node-26131-static-link-graph-in-cyclonedx)。
  - 2026-11-26 Termux stable APT freshness audit: `nodejs` 26.13.1 is indexed for aarch64/arm/i686/x86_64 and separate `npm` 12.2.3 is indexed as `all`. The aarch64 Node `.deb` hash matched the index; its 51,010,000-byte standalone PIE has three 16 KB-aligned `PT_LOAD` segments, Termux `RUNPATH`, twelve `DT_NEEDED` entries, and no bundled `.so`/npm. The separate npm `.deb` hash also matched the index. This is a current Android Node+NPM distribution lead, not an Aggregate-ready `libnode.so` or app integration; no package was installed or executed. See [2026-11-26 package audit](android-a3-maintained-runtime-survey-2026-11-20.md#2026-11-26-node-26131-and-npm-1223-termux-package-audit).
  - 2026-11-20 Termux stable APT 发布 Node.js 24.22.3 的 aarch64/arm/i686/x86_64 包；配方固定官方 Node 源码 SHA-256，但以 `--without-npm` 构建、把 npm 作为独立推荐包，并安装到 `$TERMUX_PREFIX`。这是当前 Android Node 二进制分发线索，不是 Flutter/JNI `libnode.so` SDK；包内容、仓库签名、完整溯源、SBOM/许可闭包、Aggregate APK 对齐和 16 KB 设备运行均未验收。产品 npm/CLI 入口仍关闭。详见 [Termux 运行时调查](android-a3-maintained-runtime-survey-2026-11-20.md)。
  - 2026-11-23 发行新鲜度与 aarch64 包静态复核：Node v24.22.3 仍是官方列出的 24 LTS 最新安全版；nodejs-mobile 最新 Android 成品仍为 v18.20.4。Termux 稳定 APT 四 ABI 索引仍发布 24.22.3；下载的 aarch64 `.deb` 与索引 SHA-256 相同，含 Termux-prefix Node 可执行文件而不含 `libnode.so`、npm 实现或共享库；其三个 ELF LOAD 段均为 16 KB 静态对齐。Android SDK 36 app-data 执行限制也排除“复制到可写私有目录后直接 `execve`”作为免改造方案。该包未安装/运行；不构成 Aggregate APK/AAB、npm、CLI、16 KB 真机或发布验收。产品 npm/CLI 入口仍关闭。详见 [A3.6 runtime freshness and package inspection](android-a3-maintained-runtime-survey-2026-11-20.md#2026-11-23-release-freshness-and-package-inspection)。
  - 2026-11-20 对精确 NodeProbe arm64 test-signed APK（`b13c9446…`）做 NDK r28c API 24 stub symbol audit：三项 ELF 的强未定义符号均可在其递归 `DT_NEEDED` 闭包及 API 24 `libc`/`libdl`/`liblog`/`libm` stubs 中找到；按库为 159/160/568 项、0 缺失。该静态检查不固定 Android OS 实际库版本，也不验证真实系统加载器或 16 KB 设备；平台运行时闭包仍开放。详见 [API 24 symbol audit](android-a3-api24-symbol-audit-2026-11-20.md)。
  - 同日补充精确 Android OS 构建核对：test-signed NodeProbe APK SHA-256 `f16497c63370c0c191a76a507931e392464d252dc12d6cc112e8aeb20473093d`，在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB build 上的 3 个 APK ELF 共 887 个强未定义动态符号，在 APK 随包 DSO 与设备 `libc`、`libdl`、`liblog`、`libm`、`libc++`、`ld-android` 组成的递归依赖闭包中均找到匹配名称和版本；六个系统 DSO 自身的 strong imports 也全部解析。结论只适用于此 build fingerprint/库哈希，其他 OS build、API 24 实际系统与 16 KB 设备仍未验收；只做只读 ADB 查询与拉取，未启动 App。详见 [Android system-library audit](android-a3-api24-symbol-audit-2026-11-20.md#2026-11-20-android-15-system-library-closure)。
  - 2026-11-20 对四项未决许可证行补核源文件与 notice 边界：NodeProbe 候选源码树的 `src/LICENSE` 与随包移动 LICENSE 字节一致；它以前 157,609 字节匹配官方 Node v24.22.3 根 LICENSE，末尾追加 1,195 字节 mobile polywasm MIT notice，历史下载 URL 不构成内容差异。已识别的 fdlibm/V8 子范围、libc++ NOTICE 和 JNI bridge 权属边界有记录，但四项 BOM 行仍未解决，覆盖率仍为 66/70。未改 BOM，也未作法律批准。详见 [A3.6 license source follow-up](android-a3-license-source-followup-2026-11-20.md)。
   - 2026-11-20 V8 `libv8_libbase.a` 成员/notice 静态审计：40 个归档成员中 39 个在 linker map 有 retained section；V8 BSD-style 与 fdlibm/Sun notice 组合仍是条件性元数据候选。另发现 retained `stack_trace_android.cc` 的 Chromium 2012 attribution 未在样例包 notice 中精确出现；唯一 `platform-posix.cc` 源码差异是 Apple ARM64/iOS 的 16 KB mmap hint 对齐分支，Android 不会编入该代码，但该分支进入候选 V8 tree 的来源 revision 仍未查明。四项 BOM 许可行保持未解决，未改 BOM/inventory；详见 [V8 archive member audit](android-a3-v8-libbase-member-audit-2026-11-20.md)。
    - 2026-11-23 复核同一 archive/map 哈希与 39 个 retained source，并对 quoted local includes 做有限闭包扫描；除此前的 Chromium 2012 notice 缺口外，确认 GoogleTest `gtest_prod.h` 的 2006 BSD attribution 也未出现在样例 APK notice bundle。`glibc/trig.h` 是受宏保护的声明头；归档 `ieee754.o` 未引用 `glibc_sin/cos`。该审查不改 BOM，`libv8_libbase.a` 仍待 notice 交付、CycloneDX custom-reference 互操作验证和法律审查；详见同一 [V8 archive member audit](android-a3-v8-libbase-member-audit-2026-11-20.md#2026-11-23-quoted-header-and-packaged-notice-follow-up)。
  - 2026-11-14 主 App Release 干净构建补验：在提交 `82b49e42144b4c026456b265695da90e5a555349` 的隔离 worktree 中发现并修复根级 Flutter Release 会误构建独立 NodeProbe 的问题；普通 Flutter Debug、Release APK/AAB 现可在未准备 Node 库时构建。主 App Release 的 7 个 arm64 ELF `PT_LOAD` 均满足 16 KB 静态对齐，APK zipalign 与 Bundletool 1.18.3 校验通过；APK/AAB 不含 Node/npm 且均未签名。该结果不关闭 Node candidate 的 SBOM、签名或 16 KB 真机门槛。详情见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md#2026-11-14-aggregate-release-干净构建与原生库复核)。
  - 2026-11-15 能力边界补验：候选 Node 的 `process.execPath` 指向 Android `/system/bin/app_process64`；真机三次 self-spawn 均 `SIGABRT`，而 `/system/bin/echo` 子进程成功。结合 A4.4 受限 npm 安装和 A4.6 `ncm-cli@0.1.7` 固定包真机结果，确定 `nodejs-mobile` 是进程内嵌入 JS runtime，不等同于设备上的独立 Node 可执行文件或通用 CLI 环境。当前路径可探索固定入口/预打包或逐项适配的纯 JS 能力；需 TTY、子进程、原生工具或 mpv 的 CLI 使用 Host。该边界已厘清，但 A3.6 仍未关闭：维护版候选需跟进上游安全版本与发行 provenance、默认 Node suite 失败归因、发行级 SBOM/许可、签名产品成品和 16 KB 真机运行仍待验收。详见 [A3.6 运行时研究记录](android-a3-runtime-research.md)。
  - 2026-11-15 静态依赖补验：对修正后的 arm64 Node 24.22.3-0 候选生成并核验 linker map，映射输出对应 `libnode.so` SHA-256 `8282b0c698d6b0b78d986f5feccc418e2b1a66c9dba158825798e85ad1c44f40`；37 个静态归档输入含 3,608 个成员，map 显示 3,009 个 archive-object 对保留输出 section，并识别 NDK `compiler-rt` 与 `libunwind` 静态运行库。补验增加了候选链接输入追溯，但未完成静态组件版本/SBOM、法律审查、正式签名或 16 KB 真机验收，A3.6 仍开放。摘要和限制见 [A3.6 运行时研究记录](android-a3-runtime-research.md)。
  - 2026-11-15 许可来源补核：`ncrypto` README 与 Node 顶层 LICENSE 支持把该内部代码映射到 Node 项目许可范围；SQLite 3.54.1 amalgamation/header 自带作者版权免责声明与 blessing，并与官方公有领域说明一致。两项来源已补入候选静态审计摘要；这消除了“许可来源完全未查”的空白，但不代表法律批准、完整 SBOM 或签名/16 KB 发布验收。详见 [A3.6 运行时研究记录](android-a3-runtime-research.md)。
  - 2026-11-15 静态 SBOM 补验：`generate_nodeprobe_sbom.py --static-link-inventory` 现校验精确 APK/AAB、剥离 `libnode.so`、随包许可资产和 NDK NOTICE 的哈希，并把 26 个源码组件、37 个显式归档、2 个隐式 NDK 归档及 36 条实际静态链接边并入 CycloneDX。新 APK/AAB BOM 各 405 个组件、193 个依赖节点、398 条关系（358 npm、2 dynamic native、2 Gradle runtime、36 static）；官方 CycloneDX 1.6 schema 均为 0 errors。BOM composition 仍 incomplete，不代表法律批准/产品 Release；16 KB 实机与其他 A3.6 门槛仍开放，见 [A3.6 运行时研究记录](android-a3-runtime-research.md)。
  - 2026-11-14 补验：用候选 `libnode.so`、Node 24.22.3 headers 与 NDK r27d 编译 arm64 `crc-native` N-API addon，ELF `PT_LOAD` 为 16 KB 对齐；隔离测试 APK 在 LGE AN10 4 KB 真机成功 `dlopen`、调用 N-API、与 `zlib.crc32` 对照并通过错误参数抛错。额外运行 message 类 9 项：4 通过、5 输出不匹配；其中 4 个错误退出样例记录到 Android FORTIFY mutex 行，另一个环境变量样例未从宿主代理传递注释环境变量。两条 child-process `node_run_*` 用例未运行。该结果证明 4 KB 上一次 N-API addon 加载链路，不关闭版本标识漂移、发行候选、未覆盖 Node 类别/异常输出、许可闭包、正式签名 Release 或 16 KB 真机门槛。详情与日志摘要见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。

  - 2026-11-14 追加验收：Node `v24.22.1` 固定 recipe 重建 hash `59a1f9b50b39080936dc0e78838b3945da83d8e0` 精确复现；将上游切换至 `v24.22.3` 后 20 个移动补丁全部干净应用，得到候选 hash `5b1a23adddf4b698abcfa45cc8d22de930c01b32`，未更改旧基线的 `expected-tree.txt`。在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机运行 fork curated Node 集，240 项执行全部通过、0 失败，含 6 项 fork 移动测试；临时测试 APK 已卸载、Aggregate 主 App 未改动。此前隔离 NodeProbe APK 的 Node LICENSE 资产与物化源声明 SHA-256 相同，recipe 根 LICENSE 与物化源清单差异已精确记录。此结果只扩展 4 KB 单 ABI 候选验证，不关闭 A3.6：其它 Node 测试类别、全部补丁/许可闭包审查、Aggregate 产品 Release 签名和 16 KB 真机验收仍开放。详情见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。
  - 2026-11-14 静态补核：候选 `process.versions.node` 为 `24.22.3`，`process.versions.mobile` 却仍为 `24.22.1-0`；发布前须修正移动元数据并重建、重测。Android parallel/sequential status 含 590 条 `SKIP` 模式规则（不等于 590 项测试），且运行排除了 flaky 项；3,790 项只能描述该配置子集。另核实 Android 嵌入模式会读取 embedder 提供的 `NODE_OPTIONS`/`NODE_PATH`/CA 等环境变量、V8 trap handler 被补丁全局关闭、polywasm 仅作为 iOS 后备且有 MIT 声明。环境来源、跨平台影响、许可闭包、Node 其余测试类别和被跳过项仍未完成验收；A3.6 保持开放，Node/npm/CLI 不开放。具体证据见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。
  - 2026-11-14 更正 16 KB 链接配置：fogtape release workflow 使用 NDK r27d，并将 `ANDROID_LDFLAGS=-Wl,-z,max-page-size=16384` 映射到构建步骤的 `LDFLAGS`；因此 CI 已传入 max-page 参数。workflow 和移动 smoke/addon helper 均未配置 `-Wl,-z,common-page-size=16384`，而 Android 官方指南对 r27 及更早版本列出 max/common 两项。候选 ELF 静态对齐通过，但要先补齐 common-page 参数或固定 NDK r28+ 并重新检查真实 release 库；16 KB 实体机加载和运行验收仍未完成。
  - 2026-11-14 移动补丁语义复核：按 Node v24.22.3/recipe 固定 hash 逐段审阅 11/20 个 src、deps、GYP 与 test-harness patch；发现 Clone() 失败时继续的修改没有 Android 条件、message suite 无平台警告过滤范围、Android credentials setter 错误契约未固定，以及 Apple GYP 两处 or True 会绕过 CrossCompileRequested() 架构条件。recipe 另删除 Node upstream CodeQL/Scorecard/license-builder/OpenSSL-V8 update workflows，但保留自己的 verify/build/device/release-control 工作流；不能视为控制等价。上述为静态兼容/验收风险，不是已复现 Android 缺陷；其余 patch 及发行、16 KB 真机门槛仍开放。详情见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。
  - 2026-11-14 移动补丁静态审查完成：按 recipe `patches/series` 审阅 20/20 补丁，范围覆盖 configure/GYP、运行时代码、依赖、测试、CI/文档、ICU lite 与 polywasm。没有确认 Android runtime 缺陷；记录了 lite ICU 会缩小 locale 集、Headers/concurrency/watch-mode 部分测试无条件注释造成跨平台覆盖损失，以及 Android builtin JS 体积和上游扫描/依赖更新工作流差异。未运行 Node 测试或构建；这些是静态审阅结论，不关闭 Node metadata、发行级 SBOM/许可、message/环境转发、签名 Aggregate Release 与 16 KB 真机门槛。详见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。
  - 2026-11-14 message 输出溯源：复核既有 4 KB 设备日志及 test.py、Android proxy、MainActivity/JNI 环境入口源码；3 个异常输出失败的行数差额与额外 FORTIFY teardown 行精确对应，另一个 `assert_throws_stack` 仍有 35/26 行差异；环境变量用例因 proxy/JNI 未传递 `// Env:` 和 `NODE_SKIP_FLAG_CHECK`，触发变量缺失及不支持的 child Node 启动。未重跑测试，FORTIFY 根因与 assert stack 差异未定位。详情见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。
  - 2026-11-14 许可生成器复核：`tools/license-builder.sh` 会重建并覆盖根 `LICENSE`，但脚本清单没有移动补丁新增的 polywasm MIT 声明；它还从 `HEAD`/`master` 读取多项许可文本，上游 license-builder workflow 已被移动 patch 删除。未运行会覆盖文件并联网的脚本；A3.6 发行 SBOM/许可验收仍需维护方固定依赖来源/摘要并验证重建输出。详见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md)。
  - 2026-11-15 NodeProbe archive 清单补验：arm64 APK/AAB 各生成一份 CycloneDX 1.6 清单，每份 311 项，均通过官方 JSON Schema 校验；149 个 npm 组件的 license metadata 均被识别，qrcode-terminal 通过旧式 `licenses[]` 声明 Apache 2.0，包内 LICENSE 标题也匹配；144 个组件有相邻 license/notice 文件，5 个只在 manifest 有声明。npm CLI 的 148 个 manifest 声明 357 条 dependencies/optionalDependencies 与 2 条 peerDependencies；358 条已打包关系均可解析，使用候选自带 semver@7.8.6 检查后范围全部满足，另有 1 条可选 kerberos peer 缺包。BOM 同时记录 2 条已打包 ELF 动态依赖和 11 条 Android 系统库引用；151 个依赖节点共 360 条已打包关系，系统库版本与 libnode 静态链接闭包仍未建模。npm CLI 无 package-lock。首版归档清单当时未包含 Android Gradle runtime 图；后续已解析并纳入 NodeProbe Release runtimeClasspath，完整法律审查仍未完成；当时记录的候选 mobile version 漂移已由后续本地重建修正并经 4 KB 真机验证；无签名与无 16 KB 真机等门槛仍使 A3.6 保持开放。详见 [A3.6 NodeProbe archive inventory](android-a3-runtime-research.md#2026-11-15-nodeprobe-release-candidate-apkaab-archive-inventory)。
  - 2026-11-15 完整 message suite 真机补验：LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页，11 项 4 通过、7 失败。确认 FORTIFY 行、assert 输出差异、两项 node_run 子进程结果缺失及 test-env 转发缺口；未伪造通过。隔离测试包已卸载，Aggregate versionCode 8 仍安装，Node 临时仓库恢复干净。详见 [完整 message suite 记录](android-a3-runtime-research.md#2026-11-15-lge-an10-完整-node-message-suite-补验)。
  - 2026-11-15 `assert_throws_stack` 输出通道复验：隔离 harness 已按行拆分 pipe 输出并限制每条 3,000 字节，在 LGE AN10 真机单独重跑后仍截断于 `at strict.throws (node:ass`。带 tag 的记录将这些行标为 `nodejs`，临时 native pipe 捕获仅收到 71 字节 FORTIFY 收尾、stdout 为空，说明断言输出没有经过被修改的 harness `redirect()` pipe；此前“单条 harness logcat 过长”的猜测不获支持。libnode 导入 `__android_log_print`，但具体截断层仍未定位；测试包已卸载，临时源码与测试资产已恢复/清理。不归类为 runtime 缺陷或通过。详见 [A3.6 message suite transport 复验](android-a3-runtime-research.md#2026-11-15-lge-an10-完整-node-message-suite-补验)。
  - 2026-11-15 libnode 静态输入/许可补验：针对 Node 24.22.3 隔离候选核对精确目标构建图中的 37 个直接 `.a` 输入；均有唯一符号出现在最终 `libnode.so`，覆盖 23 个源目录，但该证据不是 linker map，也未证明逐对象抽取。将 25 份与源树 SHA-256 对照的许可文本和 JSON manifest 打入 Release APK/AAB；两个归档及新增 CycloneDX 1.6 清单均完成本地 schema、包对齐与 ELF 检查。BOM 扩至 337 项但仍 incomplete；`ncrypto` 与 SQLite 无独立许可文件，其中 SQLite 官方标为公有领域，法律/完整闭包仍需复核。未签名、无 16 KB 真机；A3.6 继续开放，产品 Node/npm/CLI 保持关闭。详见 [libnode 静态链接输入与许可资产补验](android-a3-runtime-research.md#2026-11-15-nodeprobe-libnode-静态链接输入与许可资产补验)。
  - 2026-11-15 NodeProbe Release Gradle runtime classpath 补验：Gradle 9.3.1 对 `:nodeprobe` 与 `:nodebridge` 的 Release runtimeClasspath 均解析出 Kotlin stdlib 2.2.10 → JetBrains annotations 13.0；source JAR/POM SHA、Apache-2.0 声明与 DEX package 已核验。SBOM 生成器读取归档内 manifest 并建模两个 Maven 组件及两条边；APK/AAB BOM 升至 340 项、362 条已打包关系，通过官方 schema、APK zipalign、Bundletool `PAGE_ALIGNMENT_16K` 和六个 ELF 静态 16 KB 检查。该旧候选当时未带精确静态 linker map（后续已对修正候选补齐），Gradle build/plugin graph、法律审查及 16 KB 真机仍缺；A3.6 保持开放。详见 [NodeProbe Release Gradle runtime classpath 补验](android-a3-runtime-research.md#2026-11-15-nodeprobe-release-gradle-runtime-classpath-补验)。
  - 2026-11-15 Node mobile 元数据修正与 4 KB 真机复验：在临时 Node 24.22.3 移动源码将 `NODE_MOBILE_PATCH_VERSION` 从 1 改为 3，以 NDK r27d 完整 GYP Release 目标重建；完整 195 对象归档成功链接并导出 JNI bridge 需要的 `node::per_process::cli_options`。隔离 NodeProbe APK 内 `libnode.so` 的 4 个 `PT_LOAD` 均为 16 KB 对齐，APK zipalign 和三份 arm64 ELF 静态检查通过。LGE AN10 / Android 15 / arm64 / 4 KB 真机五轮生命周期验收均返回 Node `24.22.3`、mobile `24.22.3-0`，文件/loopback、服务崩溃恢复、App 重启、重装和后台 kill 恢复通过。修正候选随后完成 240 项 curated 与 3,790 项 `parallel sequential` 配置子集真机复验，详见下条及 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md#2026-11-15-临时-node-mobile-元数据修正与-4-kb-真机复验)。不代表 16 KB 实机、维护方发行、签名产品 Release 或完整许可/SBOM 通过；A3.6 保持开放，产品 Node/npm/CLI 不开放。
  - 2026-11-15 修正后 Node 测试真机复验：使用 Node `24.22.3-0` 修正库，未剥离 `libnode.so` SHA-256 `8282b0c698d6b0b78d986f5feccc418e2b1a66c9dba158825798e85ad1c44f40`；测试 APK SHA-256 `cc3cbb4bbaa68608258b5016ea4a2a346a39d2affbea56e863fe9314d89afce3`，包内剥离库 SHA-256 `5835a04c5c99405e8b6ea7b887d2c0c24ae68e49abadb1102960aa17a4dd5f3f`。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上 curated 集 240 项全过；随后四分片执行 Android `parallel sequential` 配置子集，分别 948/948/947/947，全计 3,790 项通过、0 失败/挂起/崩溃，均无重试。测试日志及分片摘要 SHA-256 见 [A3.6 运行时研究与静态记录](android-a3-runtime-research.md#2026-11-15-临时-node-mobile-元数据修正与-4-kb-真机复验)。runner 启用 `--flaky-tests=skip`，fork status 还有 590 条模式规则，不能据此推断其它 Node 类别或跳过项通过。测试包已卸载，Aggregate 主 App 保持安装。message suite 的 7 个失败、16 KB 真机、其他 Node 类别、完整 SBOM/许可审查及签名产品 Release 仍未解决；A3.6 与产品 Node/npm/CLI 入口保持开放/关闭。
  - 2026-11-15 修正候选 Release 归档与静态依赖清单：发现此前未签名 APK/AAB 仍打包旧 `libnode.so` `7a7faf…`、mobile `24.22.1-0`；保留旧包后，以已在 4 KB 真机通过的修正库重新构建，APK/AAB 哈希为 `a8947195…`/`f07ad17d…`，包内库 hash `5835a04c…`。25 份静态许可文本逐份匹配源树，Node/NDK notice 哈希通过；静态 JSON 清单映射 37 个归档、3,608 个成员和 3,009 个保留 archive-object 对，并记录版本来源。新 CycloneDX BOM 各 340 组件、362 条关系且通过 schema，但仍 incomplete；修正 generator 的 Git tree 元数据命名。zipalign、Bundletool `PAGE_ALIGNMENT_16K` 和 11 个 ELF `PT_LOAD` 静态对齐检查通过。产物仍未签名、未作为 Aggregate 产品发布，16 KB 真机、法律审批、来源 revision 冲突和其他 Node 测试仍开放；A3.6 保持开放。详见 [修正候选 Release 与静态依赖版本映射](android-a3-runtime-research.md#2026-11-15-修正候选-release-归档与静态依赖版本映射)。


  - 2026-11-17 隔离 NodeProbe Release 补验：从已安装测试 APK 恢复 Node `24.22.3-0` 候选库，确认 stripped `libnode.so` SHA-256 为 `5835a04c…`；用官方 Node v24.22.3 headers、NDK r27d 根 NOTICE 和 LLVM NOTICE 重建独立 arm64 Release APK/AAB。APK 使用一次性本地非生产测试证书签名，并在 LGE AN10 / Android 15 / API 35 / 4 KB 真机安装启动；logcat 证实 Node `v24.22.3` ready、loopback HTTP、文件写读及正常退出。APK `zipalign -c -P 16 4` 通过，三个 `.so` 的全部 `PT_LOAD` 均为 16 KB 对齐；AAB Bundletool 1.18.3 `validate` 通过且配置为 `PAGE_ALIGNMENT_16K`。卸载了两个隔离测试包并恢复仓库忽略的 Node 24.22.1 构建输入，普通 Aggregate App 仍安装。此项仅关闭“隔离 NodeProbe Release 未签名/未在 4 KB 真机运行”这一窄缺口；测试证书不是产品签名，AAB 未签名，未证明 Aggregate 产品 Release、16 KB 设备或分发资格。默认 Node suite 的后续尝试仍被中断：最后可见约 85%、3,877 通过/63 失败，不是终态；此前完整工具退出码为 1 的运行也只留下 99%、4,181/403 的截断快照。A3.6 仍开放，详见 [2026-11-17 隔离 NodeProbe Release 4 KB 真机验收](android-a3-runtime-research.md#2026-11-17-隔离-nodeprobe-release-4-kb-真机验收)。

  - 2026-11-17 维护版来源时效复核：fogtape 已发布 Node 24 `24.22.1-0` Android 预发布，README pin 为官方 `v24.22.1`，支持 3 个 ABI/16 KB 对齐但发布验证使用模拟器；Node 官方于 11-11 发布含 HIGH 级安全修复的 `v24.22.3`。公开移动预发布落后两个 patch；不回退替换本地 `24.22.3-0` 候选，A3.6 provenance gate 仍开。详见 [A3.6 维护版来源与安全时效复核](android-a3-runtime-research.md)。
- 2026-11-18 供应包版本新鲜度复核：fogtape 当前 Node 24 LTS 移动包仍为 `24.22.1-0` 预发布，Node 26 移动包为 `26.12.1-0` 预发布；Node 官方当前安全版分别为 `24.22.3` 与 `26.13.1`。两条 Android 移动包均落后对应上游安全版本，且无维护方发布的匹配 Android 二进制；A3.6 结论不变，Node/npm/CLI 产品入口保持关闭。详见 [A3.6 版本新鲜度复核](android-a3-runtime-research.md#2026-11-18-android-node-供应包版本新鲜度复核)。

  - 2026-11-19 BOM 校验补验：对当前 NodeProbe Release APK/AAB 重新生成 CycloneDX 1.6 清单，并用 CycloneDX 官方 Draft 7 schema、`spdx`/`jsf` 引用 schema 和显式格式检查器校验，根 schema/引用 schema 有效且 APK、AAB BOM 均 `0` 个 schema 错误；产物身份与 BOM hash 及未完成的静态链接/来源闭包见 [A3.6 运行时研究记录](android-a3-runtime-research.md#2026-11-19-当前-nodeprobe-归档-bom-官方-json-schema-复验)。该项只补 schema 结构合规，BOM 仍标记 `composition=incomplete`，不关闭 A3.6。
  - 2026-11-19 安全线新鲜度复核：Node 官方 v24.22.3/v26.13.1 页面仍标为 11 月 11 日安全发布；fogtape Releases 中 Node 24/26 最新 Android 包仍分别为 `24.22.1-0`/`26.12.1-0` 预发布，原始 nodejs-mobile Latest 仍为已 EOL 的 `18.20.4`。未找到匹配当前官方安全线的维护方 Android binary，A3.6 仍开放；详见 [A3.6 发行时效复核](android-a3-runtime-research.md#2026-11-19-node-官方安全线与-android-mobile-发行时效复核)。

  - 2026-11-20 A3.6 许可映射与 4 KB 前台 smoke：精确 linker map 将 14 个未决 BOM 库行缩至 4 个（V8 aggregate、`libv8_libbase.a`、复合 `libnode.so`、JNI bridge）；ncrypto 为 Node-maintained source MIT 候选，V8 archive 按保留对象/notice 分别映射，V8 zlib notice 已进入 APK/AAB。重建 unsigned APK/AAB，CycloneDX BOM 各 96 个组件、70 个库、66/70 有许可字段，schema/reference 验证通过且 composition 仍 incomplete。LGE AN10 Android 15 / arm64 / 4 KB 前台 NodeProbe 返回 Node/mobile 版本、文件与 loopback 网络均通过；测试包卸载并恢复原应用。此验收不关闭法审、完整 OS 动态依赖闭包、维护方发行来源、产品签名或 16 KB 真机门槛。详见 [A3.6 许可映射](android-a3-bom-license-research.md#2026-11-20-linker-map-scoped-archive-candidates-and-refreshed-artifacts) 与 [运行时记录](android-a3-runtime-research.md#2026-11-20-nodeprobe-linker-map-license-scope-and-foreground-smoke)。

  - 2026-11-20 Android 运行时发行溯源补充：官方 Node 24 安全线为 `24.22.3`；官方 nodejs-mobile 仍为 Node `18.20.4` 且 Release API 未提供资产 digest；fogtape Node 24 Android 最新包为 `24.22.1-0`，没有发现匹配 `24.22.3` 的维护方制品。fogtape 提供 `SHA256SUMS`/GitHub asset digest，但没有制品签名、attestation 或 SBOM 发布步骤。范围只覆盖已核对的两个项目，不代表穷尽所有第三方维护方；本地 Node 24.22.3 重建仍不是维护方发行。A3.6 继续开放；详见[发行新鲜度与制品溯源](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-20-发行新鲜度与制品溯源补充)。

**交付物：**最小探针、版本/体积/性能表、原生兼容报告。**通过门槛：**目标设备上稳定启动、通信、失败恢复；能取得可维护的原生库且满足分发要求。**停止条件：**维护版本、16 KB、崩溃隔离或生命周期任一关键项无可行方案时，不进入本地 Node 产品化。

  - 2026-11-17 上游 suite/16 KB 证据对照：fogtape Node 24 当前预发布 `24.22.1-0` 按 Android 限制调整 child-Node 测试；Node 官方已发布含安全修复的 `24.22.3`。移动 full suite 只覆盖 `.status` 未跳过的 `parallel`/`sequential`，且公开 workflow 使用 x86_64 emulator；fork `build.yml` 明确移除 BrowserStack 16 KB 真机作业。成功 prerelease run #78 未列出真机 smoke。因此 4,588 项默认 suite 失败不能直接当作维护方移动 gate 的失败，供应包也不能据 README/TESTING 声称视为 16 KB 实机通过；此前 3,790 项子集的精确 runner 清单未保存，仍需在 `v24.22.3` 候选上重跑并保存逐项 verdict。设备当前未连接，本轮未重跑；A3.6 继续开放。详见 [上游移动测试套件与硬件证据对照](android-a3-runtime-research.md#2026-11-17-上游移动测试套件与默认-node-suite-对照)。

  - 2026-11-17 供应包静态构建基线：使用锁定的 fogtape `24.22.1-0` archive（SHA-256 `d6fd9f610fe5d81fede8f0d400c5a62723247725a19831835f15abf4f0604250`）和 NDK `28.2.13676358` 构建隔离 NodeProbe Release APK/AAB；Bundletool 1.18.3 validate、AAB `PAGE_ALIGNMENT_16K`、APK `zipalign -P 16` 以及 APK/AAB 内全部四个 arm64 `.so`/`.node` ELF 对齐检查通过。CycloneDX 311 项仅是明确不完整的归档级 inventory；APK/AAB 均未签名，本轮无 ADB 设备，未安装运行。该 `24.22.1-0` 仍是较旧预发布包，只证明可构建和静态容器/ELF 基线，不替代 Node 24.22.3 安全候选、完整移动 suite、许可/静态链接闭包审查或 16 KB 实机验收，A3.6 保持开放；详情见 [A3.6 运行时研究记录](android-a3-runtime-research.md#2026-11-17-fogtape-24221-0-release-apkaab-供应包静态基线)。

  - 2026-11-18 Android native Node launcher 4 KB 真机补验：targetSdk 36 的独立 Debug APK 在 LGE-AN10 / Android 15 / API 35 / arm64 / 4 KB 页上，由应用 ProcessBuilder 执行 APK 安装后的 PIE wrapper；Node v24.22.1 的 --version 与 process.execPath self-spawn 均通过，npm 12.2.2 --version 及使用 npm_node_execpath 的固定 npm run 通过。直接写 node --version 的脚本以 127 失败；将无扩展名 node 作为 jniLibs 输入后没有进入 APK。临时包已卸载，产品源未改；npm install/lifecycle、16 KB 实机、供应包安全版本/provenance、完整 suite 与法律审查仍未完成，A3.6 保持开放。详见 [A3.6 native Node launcher 探针](android-a3-runtime-research.md)。

  - 2026-11-18 npm `node` 命令别名补验：隔离 test-signed NodeProbe APK 中将 `nativeLibraryDir/libnode_cli.so` 通过 app-private 符号链接映射为 `node`，并以前置 PATH 的临时 Node 启动脚本执行固定 npm 本地授权生命周期 fixture；LGE AN10 4 KB 真机上的 child `node --version` 与 npm 安装均成功。修正了 `scriptAllowedMarker` 对 npm global prefix 路径的检查。该原型使用 Node v24.22.1，别名和 PATH 均由临时验收代码/ADB 手动配置，不是 NodeBridge 产品实现；A3.6 仍需当前安全版候选、自动化初始化、完整 mobile suite、SBOM/许可审查及 16 KB 真机。详见 [Node alias/npm lifecycle 验收](android-a3-runtime-research.md#2026-11-18-nativelibrarydir-别名与-npm-lifecycle-命令查找)。
  - 2026-11-18 NodeProbe 自动 alias 补验：NDK 脚本现在为三 ABI 构建带 `$ORIGIN`/16 KB 对齐的 PIE launcher；NodeProbe-only APK 自动建立应用私有 symlink 并前置 PATH。LGE AN10 4 KB 真机上固定 npm `script-allowed` 返回 npm exit 0，fixture marker 证明子 `node --version` status 0 / `v24.22.1`；Node `:node` service 随后在 Messenger `kind=3` 前触发 pointer-tag fatal，两次复现，稳定性未通过且根因未定位。验证器拒绝 emulator/预装 NodeProbe，并清理本轮测试包；普通 Aggregate 仍安装。仅证明实验路径可自动执行和问题可重复，不开放产品 npm/CLI，也不关闭 A3.6。见 [NodeProbe 自动 alias 验收](android-a3-runtime-research.md#2026-11-18-nodeprobe-自动-node-别名与-npm-lifecycle-验收)。
  - 2026-11-18 NodeProbe 复验：JNI 连续 argv 缓冲区修正后，`verify_node_alias.py` 与一轮完整 11 项 npm suite 在 LGE AN10 4 KB 真机通过；增加逐项等待 Node `kind=5` 之前一轮 suite 在 `script-allowed` 前超时，加入关闭等待后 lifecycle 转换与完整 suite 通过。错误 SHA-512 5 次隔离安装均被拒绝，但 2/5 在 Node 关闭后仍留部分 `json5/lib` 文件。npm 稳定性仍未通过；Node 24.22.1-0、维护方当前安全版来源、完整 mobile suite、SBOM/许可和 16 KB 实机门槛继续开放，产品 npm/CLI 保持关闭。见 [NodeProbe 后续复验](android-a3-runtime-research.md#2026-11-18-nodeprobe-argv-修正与-npm-稳定性复验)。

  - 2026-11-18 上游安全版时效复核：Node 官方 `v24.22.3` 为 11 月 11 日 LTS security release；fogtape 最新 Node 24 Android prerelease 仍是 10 月 22 日的 `24.22.1-0`（基于官方 `v24.22.1`），原始 nodejs-mobile 最新 Android 库是 Node 18.20.4。仓库 Docker daemon 未运行且临时 24.22.3 构建材料缺失，本轮未下载/重建/安装旧包；A3.6 仍缺安全版本匹配 Android SDK、完整 suite/SBOM/legal 与 16 KB 真机。来源见[上游发行复核](android-a3-runtime-research.md#2026-11-18-上游-android-node-发行时效复核)。
  - 2026-11-18 官方发行材料复核：Node `v24.22.3`、`v26.13.1` 均于 11 月 11 日作为 LTS 安全版本发布；Node 官方仍不支持或 CI 测试 Android。原始 nodejs-mobile Latest 仍为 2024-10-07 的 Node 18.20.4 Android 包；fogtape 当前 Node 24/26 Android 预发布分别停在 24.22.1-0 与 26.12.1-0（2026-10-22）。fogtape recipe、源码树校验和 SHA256SUMS 可见，但本次查到的发布资产未列出 Android archive 的签名/attestation 或 SBOM；完整归档 notices 仍未知。A3.6 继续开放，见[官方发行材料复核](android-a3-runtime-research.md#2026-11-18-官方-android-node-发行材料复核)。

  - 2026-11-18 NodeProbe Release AAB split 补验：从当前锁定输入重建 APK/AAB，修正旧 AAB 缺少 `libnode_cli.so` 的产物错配；5 个 ELF 的 16 KB 静态布局、APK zipalign、Bundletool `PAGE_ALIGNMENT_16K` 及 AAB connected split 均通过。测试签名 split 在 LGE AN10 4 KB 真机执行固定 npm `script-allowed`，Node child 与 Messenger 终态均为 exit 0；测试包已卸载。结果只覆盖 Node `24.22.1-0` 的单 ABI/单设备/本地 fixture，不改变完整 npm integrity 不稳定结论。A3.6/A4.4 继续开放，产品 npm/CLI 仍关闭；详见 [Release AAB split 与 npm lifecycle 验收](android-a3-runtime-research.md#2026-11-18-当前-nodeprobe-release-aab-split-与-npm-lifecycle-验收)。

  - 2026-11-18 当前 NodeProbe Release 供应包更新了 APK/AAB CycloneDX 归档清单（各 312 个组件、152 个依赖节点、362 条边），npm 必需依赖声明边全部解析且引用闭合；两份 BOM 明确为 incomplete。当前 archive 是 Node 24.22.1-0；24.22.3 静态链接清单哈希不匹配，故未复用。Node source/static link 闭包、schema-validator、平台库版本、法律审查和 16 KB 真机仍未完成，A3.6 保持开放。详情见[当前 Release BOM 记录](android-a3-runtime-research.md#2026-11-18-当前-nodeprobe-release-apkaab-cyclonedx-归档清单)。

  - 2026-11-19 NodeProbe Release Gradle 图补核：当前 `:nodeprobe:releaseRuntimeClasspath` 离线报告通过，只含 Kotlin 标准库 2.4.0、传递 annotations 13.0 和 `:nodebridge` 项目边；它不覆盖 CMake/NDK/native 链接或 Android 平台库，不能补齐二进制 SBOM。完整范围与命令见 [A3.6 Gradle 图记录](android-a3-runtime-research.md#2026-11-19-nodeprobe-release-gradle-runtime-graph-补核)。
  - 2026-11-19 NodeProbe Release BOM 补齐 Gradle Maven runtime 图：生成器新增外部 manifest 输入，按实际 DEX、JAR/POM、许可证文件校验后，为当前 unsigned APK/AAB 各增加 2 个 Maven 组件和 2 条依赖边，同时保留原始 archive SHA。BOM 各 314 组件、dependency refs 闭合，但 `composition=incomplete`；Node 静态链接、Android 平台库、法律批准及安全版 Android archive 仍未关闭 A3.6。详见 [Release Gradle runtime BOM](android-a3-runtime-research.md#2026-11-19-nodeprobe-release-gradle-runtime-bom)。

  - 2026-11-19 Node 24.22.3 arm64 Release 探针补验：使用官方 Node `v24.22.3` 源码与 fogtape recipe（源码提交 `93d89692fe87ca2ed7895285a2d38f6a1bd3b3a4`、tree `f693fe78e1540052404756a6c83c1b12e4c01315`、recipe `d4aedf536d035bf4eeab7a7a6e18b73d154d0ea5`），在 macOS 主机以 NDK r28c 本机构建；只对临时生成的 Makefile 做 Darwin host 兼容改动，Node 源码未改。本机 `libnode.so` 经 16 KB 链接选项构建，37 个显式静态归档、3,608 个成员及 2,954 个保留 section 的 archive-object 对纳入 map 清单。unsigned Release APK/AAB 的 zipalign、Bundletool、11 个 ELF `PT_LOAD`、24 份 native 许可、Node/Gradle manifest 与 3 份 NDK NOTICE 哈希检查通过；CycloneDX 1.6 schema/ref 校验通过，各 95 个组件、40 条依赖边，composition 仍 incomplete。隔离 NodeProbe 在 LGE AN10 / Android 15 / 4 KB 真机通过五轮生命周期；AAB split 启动和 Node 文件/loopback smoke 通过。未重跑当前候选的完整 Node suite；无 16 KB 真机，产物未签名且不是维护方发行版，法律许可审查和平台动态依赖闭包仍开放，A3.6 不关闭。新的清单为 [Node 24.22.3 静态链接清单](android-a3-node-static-link-inventory-2026-11-19.json)；旧清单保留为 NDK r27d/旧源码候选历史记录。

  - 2026-11-19 Node 24.22.3-0 Android `parallel sequential` configured mobile suite：四片 `0/4`–`3/4` 每片 948 项（`--flaky-tests=skip`），合计 3,792 项通过、0 失败/挂起/崩溃。后三片用低优先级后台 Service runner，testnode Activity 未抢前台；2/4 首次运行的 32 个 `MODULE_NOT_FOUND` 是 APK 测试资源拷贝不完整，临时 runner 改为直接枚举 APK ZIP 后复制 11,147 项资源，单用例与完整 2/4 重跑通过。该 runner 修改仅在 `/private/tmp`，不进入产品代码。其他 Node 测试类别、flaky/status 排除项与 16 KB 真机仍未覆盖；维护方发行 provenance、BOM/许可、签名和产品门槛未关闭，A3.6 继续开放。详情见 [Android mobile suite 后台验收](android-a3-runtime-research.md#2026-11-19-node-24223-android-mobile-suite-后台验收)。
  - 2026-11-19 `message` / `es-module` / `pummel` 扩展诊断：同一精确 Node `24.22.3-0` 候选、LGE AN10 4 KB 真机串行运行，分别 7/11、136/236、58/65 通过；这些 suite 不属于 fogtape Android device gate。`pummel` 的 7 个失败集中在 Android 子进程、dalvik-cache/堆快照和缺少 `python3`；没有统一归因给 `libnode.so`。后台低优先级 Service、PID/tag 过滤日志继续生效，不启动测试 Activity、不清空共享 logcat；结束后当前用户 testnode 已卸载。一次错误入口、错误 ABI 构建和 `--report` 默认并发尝试都未启动有效测试，不计入结果。message/es-module 的终态日志哈希、失败项和准确命令见 [扩展诊断记录](android-a3-runtime-research.md#message-与-es-module-扩展分类-2026-11-19)；pummel 诊断见 [pummel 扩展分类](android-a3-runtime-research.md#pummel-扩展分类-2026-11-19)。
  - 2026-11-19 Android `parallel`/`sequential` 已跳过 FLAKY 项补验：在当前候选、LGE AN10 4 KB 真机对照 `.status` 后，8 条 Android arm64 `PASS, FLAKY` 规则中 4 项同时有 Android `SKIP`、1 项在当前源码树没有匹配文件，实际可运行的 3 项用 `--flaky-tests=dontcare` 串行执行并全部通过：`test-fs-read-stream-concurrent-reads`、`test-worker-cleanup-handles`、`test-http2-large-file`。该增量补验不改变维护方 gate verdict；其他 `.status` skip 和 Node suite 仍未覆盖。日志 SHA-256 `e0235e10bee03dddddfaa160d2a3e9dcd2f2f36e2ce3d00dcc6ddeb8dc80fdca`，位于 `/private/tmp/aggregate-node24-darwin-2026-11-19/android-bg-shards/flaky-arm64-selected-final.log`；详细命令、测试分类和边界见 [A3.6 研究记录](android-a3-runtime-research.md#2026-11-19-android-flaky-status-补验)。
  - 2026-11-19 Node 24.22.3 来源与动态依赖补核：Highway `ppc_vsx-inl.h` 单文件差异已追到 Google Highway GCC 15 修复及 Node 官方 V8 cherry-pick；旧 README/DEPS 元数据仍未同步。Abseil 的 1,546 个 vendored 文件与 V8 Chromium pin 逐文件一致。NodeProbe Release APK 的 11 条 Android 系统 `DT_NEEDED` 边现已映射到三个 ELF 和四个 OS 库名；OS build/version 与符号/API 全闭包仍未固定。更新的静态清单 SHA-256 为 `bfe0b2a19027f1411f2d77bad920c346009e9d1dd10f72b9f45f6465f9c0d64a`，含逐 ELF hash、Highway 来源证据；法律审批、维护方匹配安全版本 Android archive、正式签名和 16 KB 真机仍未完成，A3.6 保持开放。详见 [A3.6 运行时研究记录](android-a3-runtime-research.md#2026-11-19-nodeprobe-release-android-平台依赖映射)。
  - 2026-11-19 NodeProbe BOM 候选许可证映射：生成器按精确源文件/NDK NOTICE 证据为 23 个源码组件、28 个静态 archive 和 libc++ ELF 写入候选 SPDX 表达式；compiler-rt 与 libc++ 使用 NCSA OR MIT，libunwind 使用 Apache-2.0 WITH LLVM-exception。新的 APK/AAB BOM 各 95 项、70 个库；54 个库有许可字段（含 2 个 Maven），52 个为待法律审查的候选表达式，16 个未解决；45 个 dependency nodes、40 条边闭合，官方 CycloneDX 1.6 schema 0 错误，composition 仍 incomplete。清单 SHA-256 `733b13ac5e88a33cf5d90f79dea687f140ba2f7aafff6b8819ba8e8e0c8c4a69`。法律审批、Android 系统库完整闭包、维护方发行来源、正式签名和 16 KB 真机仍开放，A3.6 不关闭。详见 [NodeProbe BOM 候选许可证映射](android-a3-runtime-research.md#2026-11-19-nodeprobe-bom-candidate-license-mapping)。

   - 2026-11-23 18:46 V8 notice 交付补验：NodeProbe 资源现包含 V8 BSD、fdlibm/Sun、Chromium 2012 与 GoogleTest 2006 四项精确来源许可/notice，`prepare.sh` 对四项均做 SHA-256 固定校验；当前 checkout 的 arm64 NodeProbe unsigned Release APK 构建成功，四个 assets 均在包内，APK ZIP CRC 与 Build Tools 36.0.0 的 16 KB zipalign 检查通过。仅关闭这四项 notice 拷贝缺口；aggregate V8/Node 许可字段、法律审查、正式签名与 16 KB 真机门槛仍开放。详见 [当前 checkout V8 notice 打包复验](android-a3-v8-libbase-member-audit-2026-11-20.md#2026-11-23-current-checkout-v8-notice-bundle-verification-1846-asiashanghai)。

  - 2026-11-23 扩展第三方 Android runtime 发行核查：`lakutata/libnode` 最新 `24.20.0` 虽声明 API 24+ 与 16 KB，但早于 Node `24.22.3` 安全发行；fogtape Node 24 最新为 `24.22.1-0` 预发布，capawesome 仍为 EOL Node 18，DSH-Android 仓库已归档且使用 Node `24.22.1`。本轮未发现满足当前安全版本且经过本项目溯源验收的可嵌入候选；供应范围仍是有限的公开仓库调查。详见 [第三方 Android 发行源复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-23-扩展第三方-android-发行源复核)。

  - 2026-12-01 Android runtime/npm/CLI 发行新鲜度复核：官方当前 LTS 已更新至 Node `24.23.0` 与 `26.14.0`；本次调查的 nodejs-mobile、fogtape、fellow99 runtime/CLI 与 Towartz 发行中，没有找到与当前 LTS 同版的 Android `libnode.so` 和 npm/CLI 配对工件。最近的已发布配对仍为 fellow99 `26.13.0`；Towartz `26.13.1` 是 standalone 且不带 npm 的预发布工件。此为有界来源核对，不推断未调查渠道，也不推断新 LTS 版本未包含安全修复。A3.6 维护方发行门槛保持开放。详见 [Android Node runtime 与 npm/CLI 发行复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-12-01-android-node-runtime-与-npmcli-发行复核)。

### A4：npm 包与 CLI 兼容性实验及选型决定

**依赖：**A3 固定探针已在现有 4 KB 真机运行，可先做隔离的 Debug 包兼容性实验；A3.6 的 16 KB 真机、稳定维护库与许可门槛必须在本地 Node 产品化或 A4 发布判断前通过。把“Node 能运行”与“npm/CLI 能运行”分开验收。当前进度见 [A4 实验记录](android-a4-progress.md)。

- [x] A4.1 在开发机锁定安装一个纯 JS 包，随 App 打包，验证 `require`/`import`、动态加载、资源文件、配置路径与升级；比较原文件树与 esbuild bundle。JSON5 2.2.3 的源码、动态加载、包分发文件、ESM、私有配置和 esbuild bundle 对照在 4 KB 真机通过；force-stop 后重启成功，并确认旧包目录标记被清理。另完成 JSON5 2.2.2/versionCode 1 到 2.2.3/versionCode 2 的 APK 原位升级，确认新包加载、旧包文件清理及用户配置保留。仅代表此 Debug 真机样本。
- [x] A4.2 验证其 `package.json` 的 `bin` 脚本能否**以 Node 入口函数方式**执行；记录参数、退出码、stdout/stderr、取消和并发语义，不依赖 shebang 自动执行。JSON5 2.2.3 `lib/cli.js` 的 `--version`/`--help`、非法输入的 stderr 与退出码 1 在 4 KB 真机通过；运行期间第二个请求收到 busy，处理 4 MiB 校验输入时取消会终止隔离 Node Service 且不回终态结果，重启新 generation 成功。仅覆盖此 Debug 样本，取消是进程级终止。
  - 2026-11-17 test-signed Node 24.22.3 arm64 Release APK 在同一 4 KB 真机上再次运行固定 JSON5 2.2.3 `lib/cli.js`：`--version` 和 `--help` 均收到 Messenger `kind=3`，stdout、空 stderr、退出码 0 符合预期。只扩大到该固定 Release 样本，不代表通用 CLI 或产品入口通过；详见 [A4.2 Release JSON5 CLI 补验](android-a4-progress.md)。
- [x] A4.3 为“内置包 + 已知入口”定义不同于绝对可执行文件路径的标识；profile/配置/缓存保存在应用私有目录，`profileId` 只作 Runtime 引用。隔离 Debug 探针通过草稿丢弃、保存重启、2.2.2→2.2.3 APK 升级、损坏索引备份、伪造入口拒绝、孤儿清理、双连接删除隔离和卸载清空验收。记录见 [A4.3 内置包入口契约](android-a4-bundled-package-contract.md)。仅 LGE AN10 Android 15/API 35、arm64、4 KB 页；中断保存通过合成 staging/orphan 残留验证，未在精确提交点强杀进程；未实现或开放产品 Android 适配器，16 KB 与 A4.7 决策仍待完成。
- [x] A4.4 单独实验“手机上 npm 安装”：固定 npm 12.2.2 在 LGE AN10 Android 15/API 35、arm64、4 KB 页真机通过 CLI 启动、纯 JS 包下载/依赖解析/SHA-512 lockfile、错误完整性拒绝、缓存离线重装、json5 升级/卸载和 cache verify。npm 12 默认阻止未授权生命周期脚本；精确授权本地 tarball 后 `sh -c node install.js` 以 127 失败，marker 未生成。首轮 `0/11` Messenger 终态统计是验证器时序竞争，修正后已确认普通 registry/离线安装和 npm CLI 资源重拷贝收到 `kind=3`；2026-11-18 已修复隔离 NodeProbe 生命周期样本触发的 `node::Start` argv 存储 fatal，但原始 npm integrity 拒绝仍偶发留下部分解包文件。随后新增仅限 NodeProbe Debug 的 staging 清理原型，在本机 loopback 错误 SRI fixture 上捕获实际暂存残留、清理暂存并保留预置旧包；2026-12-03 又以单次 promotion-only 真机样本验证成功安装后的版本目录晋升和 `active.json` 指针替换（见本节后续记录），均未改产品 npm 行为。同期完成 Google Play/Android 官方动态代码政策文本复核，未取得 Play Console 个案审查；不表示产品资格通过，16 KB 真机未覆盖。完整记录见 [A4 npm 安装研究与真机结果](android-a4-npm-install-research.md#2026-11-18-debug-npm-暂存失败回滚原型)。
  - 2026-11-17 Node 24.22.3 test-signed Release 补验：LGE AN10 Android 15/API 35/arm64/4 KB 真机上的 npm 12.2.2 `version`、registry/预热 cache 离线安装、SHA-512 错误完整性拒绝、json5 2.2.2→2.2.3 升级/卸载及 cache verify 均收到终态并通过；固定 `script-ignored` fixture 两次都只回报 npm exit 0，随后 service 断开且无 Messenger `kind=3`，crash buffer 出现 fatal pointer-tag 文本，完整 fixture 结果未知、根因未定。此补验不是产品签名、不覆盖默认/允许脚本或 16 KB；不改变 A4.4 “Debug 可行性实验完成、任意 npm 不开放”的结论。详见 [A4.4 Release npm 补验](android-a4-npm-install-research.md)。
  - 2026-11-18 Debug NodeProbe 补验：JNI argv 存储问题已在隔离探针修正；一轮完整 npm suite 与 lifecycle alias 通过，但错误 SHA-512 五次重复有两次在关闭后留下部分包文件，另一次完整 suite 超时。A4.4 仍只作为受限 Debug 可行性评估，稳定性和产品资格未通过。详见 [A4.4 后续复验](android-a4-npm-install-research.md#2026-11-18-nodeprobe-argv-修正与-npm-复验结论)。
  - 2026-11-18 integrity 根因补验：在相同 APK/4 KB 真机将单个 `integrity-bad` 动作重复两组各 8 次并逐轮清理 workspace/cache，分别 1/8 与 2/8 留有部分 `json5/lib` 文件；残留在 NodeProbe finalize 时已存在，延迟 3 秒仍在，同 UID 可删除。固定 npm 12.2.2 pacote 解包失败路径不回滚目标目录；该项原始 npm 诊断保持失败。详见 [integrity 诊断](android-a4-npm-install-research.md#2026-11-18-npm-integrity-部分解包诊断)。
  - 2026-11-18 NodeProbe staging 回滚原型：新增固定 Debug action 和 loopback tarball fixture；npm exit 1 后记录到部分解包，再删除 staging，并确认预置 0.9.0 包及标记未变。单次验收在第 1/16 次尝试观察到 `fixture-059.d.ts` 至 `fixture-063.d.ts`；不覆盖成功 promotion 或产品安装，也不改变原始 npm 失败断言。详见 [staging 回滚原型](android-a4-npm-install-research.md#2026-11-18-debug-npm-暂存失败回滚原型)。
  - 2026-11-18 NodeProbe argv 修正后重复回归：当前隔离 Debug APK（SHA-256 `6f508baeb617840dc645bb2056113942fe5854ee376e39bf18d1a172bba2635e`）的固定 npm lifecycle + child `node --version` 验收在 LGE AN10 4 KB 真机连续 3 次通过，均收到 Messenger `kind=3`，未复现旧 pointer-tag fatal。仅更新该固定 argv 修正版样本；npm integrity 残留、完整 mobile suite、产品 npm 资格和 16 KB 门槛仍开放。详见 [重复 lifecycle 回归](android-a4-npm-install-research.md#2026-11-18-nodeprobe-argv-修正后的重复-lifecycle-回归)。
  - 2026-11-26 Termux Node/npm app-process follow-up：隔离 arm64、targetSdk 36 APK 将 Termux Node 26.13.1、npm 12.2.3 和其动态库打入 `nativeLibraryDir`，并在 app-private 目录安装 `cowsay@1.6.0`。首轮失败定位为 APK 静默漏掉 `@sigstore/protobuf-specs/dist/__generated__`：Android AAPT 默认忽略 `<dir>_*`。显式保留其余默认 ignore 模式并取消该条过滤后，缺少的 16 个生成 JS 文件进入 APK；再随包携带 Termux `ca-certificates` 的 `cert.pem` 并设置 Node 官方支持的 `NODE_EXTRA_CA_CERTS`，HTTPS 验证保持开启。LGE AN10 Android 15/API 35/arm64/4 KB 真机单次 `npm install --ignore-scripts --no-audit --no-fund cowsay@1.6.0` 成功（41 个包，13 秒），Node 启动该包 CLI 输出预期文本且 exit 0。CA `.deb` SHA-256 与当次 APT `Packages` 索引一致，仓库签名未验证。这条记录只覆盖上一轮 ignore-scripts 的 npm/CLI 样本；随后另以固定本地 tarball 补验 lifecycle 与 N-API，见 [Termux lifecycle 与 N-API follow-up](android-a4-progress.md#2026-11-26-termux-npm-lifecycle-and-prebuilt-n-api-addon-follow-up)。两轮均为临时 repackage 子进程实验，不是产品集成或正式发行；任意 npm/CLI 仍不开放，16 KB 真机仍未覆盖。
  - 2026-11-26 Termux Node/npm lifecycle 与预编译 N-API follow-up：临时 arm64 debug APK 将 Node 26.13.1、npm 12.2.3、Termux 动态库及自编译 addon 打入应用；LGE AN10 Android 15/API 35/arm64/4 KB 真机上，npm --offline 安装同一个 APK 内的本地 tarball。无 allowScripts 时 npm exit 0、脚本 marker 不存在；根项目以 package-lock 中匹配的 file:../fixture.tgz 精确授权后 install lifecycle exit 0，Node v26.13.1 / android / arm64 子进程加载预编译 N-API addon 并返回 42。addon 的 PT_LOAD p_align=0x4000，APK zipalign 16 KB 校验通过。该结果只覆盖一个自有 N-API fixture，未验证 node-gyp、第三方/V8 addon、registry 包脚本、产品集成或 16 KB 实机；不改变 A3.6/A4.7 发布门槛。详见 [详细记录](android-a4-progress.md#2026-11-26-termux-npm-lifecycle-and-prebuilt-n-api-addon-follow-up)。
  - 2026-11-24 当前 JNI argv 代码与 Node 24.22.3 `libnode.so` 的 test-signed arm64 Release 候选，单次本地 `script-ignored` 返回 npm 0、marker false，并收到 `kind=3`/`kind=5`；当前候选未复现 2026-11-17 历史 pointer-tag fatal。原失败 APK 本轮未在当前 checkout 与已检索的临时产物中找到，单次结果不能确认历史根因或稳定性；完整记录见 [当前 Release 复验](android-a4-npm-install-research.md#2026-11-24-当前-jni-代码下的-node-24223-release-script-ignored-复验)。
  - 2026-11-27 Node 26.13.1 registry install smoke：新安装的隔离 arm64 APK 在 LGE AN10 / Android 15 / API 35 / 4 KB 真机以 JNI 启动 npm 12.2.2；固定 `supports-color@7.2.0` 安装成功，依赖 `has-flag@4.0.0`，lockfile 记录 registry URL 与 SHA-512 integrity，包从 app-private workspace 加载。使用 `--ignore-scripts`，无网络包捕获；仅证明这一候选的单次无脚本安装，不代表通用 npm、产品支持或 16 KB 设备通过。详见 [Node 26.13.1 registry smoke](android-a4-npm-install-research.md#2026-11-27-node-26131-jni-npm-registry-install)。

- [x] A4.5 在 LGE AN10 Android 15/API 35、arm64、4 KB 页的 Node v24.22.1-0 Debug 探针完成 8 个固定边界样本：Node `child_process` 可导入、系统 shell `spawn` 成功；启动 app-private JS 子进程与 `fork()` 的 `app_process64` 因 dalvik-cache 所有权权限错误 `SIGABRT`；ffmpeg/ffprobe/mpv 不存在；桥接未向 stdin 提供 MCP 输入且无 TTY/raw mode；自编译最小 N-API addon 依赖 `libnode.so` 后加载成功、报告 N-API 10。与 nodejs-mobile 文档对 `child_process` 的“不支持”声明保留为版本/构建差异，不推广单机结论。仅表示边界样本完成，不代表通用 CLI、本地 TUI、任意 addon 或产品能力通过；未覆盖 16 KB 真机。完整记录见 [A4 实验记录](android-a4-progress.md)。
- [x] A4.6 **兼容性评估已完成，能力结论为不支持**。2026-11-13 在 LGE AN10 / Android 15/API 35 / arm64 / 4 KB 页测试固定 `@music163/ncm-cli@0.1.7`、Node 24.22.1、npm 12.2.2 和 lockfile，禁用安装脚本；首次 `npm ci` 安装完成。`--version` 返回 0.1.7；帮助动作同时报 API key 未设置、`Unsupported platform` 并退出 1；`configure` 因非 TTY 无法交互；`login --help` 只验证帮助；README 搜索示例在实际包中报 `unknown command 'search'`；TUI 报缺少 mpv。结合 `ffprobe-static@3.1.0` 不支持 Android/arm64 的平台清单及 A4.5 对子进程的边界，音频链路当前不能在该 Node Service 上成立。未提交用户凭证，也未运行真实登录、播放控制或出声。**此复选只表示该包样本评估完成，不代表 Android 本地 npm/CLI 总目标被放弃；该音频工作流仍需单独评估。**复现和原始结果见 [A4 实验记录](android-a4-progress.md)。
- [x] A4.7 Android 本地 npm/CLI 的产品范围决策已按[ADR 0004](decisions/0004-android-local-npm-cli-target.md)收敛：设备端本地执行是目标，Mac Host 是独立能力而非替代；ADR 0003 中 Node/TTY/平台失败样本仍作为技术证据，不再作为放弃本地目标的决定。此复选表示范围决策已完成，不表示产品实现完成。当前 `.integration` Debug NodeProbe 的固定 semver 安装/bin 样本仅是可行性验证；`AndroidRuntimePort` 后续已通过可选 `LocalNpmPackagePort` 实现 Debug NodeProbe 下的包管理子集，但普通产品 UI/Release 及 `ConnectionSpec.cli` 的本地 CLI/stdio MCP 调用路径仍未接入，任意安装、通用 CLI/TUI/stdio MCP 和生命周期脚本仍未开放。`@music163/ncm-cli` 作为单个音频样本仍不支持。Node 26 + NDK r30 的运行时/许可/NOTICE 闭包、包与脚本信任边界、Google Play 动态代码政策适用判断、正式签名及 16 KB 系统运行仍是产品化门槛；官方政策复核见 [A4 npm 研究](android-a4-npm-install-research.md#2026-11-18-google-play-动态代码政策复核)，不构成 Play Console 对本应用的批准。
- 2026-12-04 增加平台无关的可选 `LocalNpmPackagePort` 与 pathless `NpmCliReference`，以 exact semver 请求、opaque package ID/bin、可取消安装/删除事件表达后续产品接缝；旧 RuntimePort 和旧连接 JSON 保持兼容。2026-12-04 后续纵切已让 AndroidRuntimePort 经 opt-in Debug NodeProbe 实现包列表/安装/删除操作，但 CLI/stdio MCP 连接、普通产品 UI/Release 与操作重启恢复仍未闭合，不能关闭产品集成门槛。


- **2026-12-08 隔离 Release：**显式启用的非 debuggable `.integration` APK/AAB 已接入 Node v26.14.0。在 4 KiB LGE-AN10 验证本机 npm 安装与保存、CLI 退出码 0/1、PTY 输出、本机 stdio MCP 发现和调用，以及 AAB 分包更新后冷启动恢复及再次调用。普通 Release 仍不打包 NodeBridge；分发许可、正式签名、独立权限边界和 16 KiB 实机运行仍开放。证据见 [A4 隔离 Release 验证](android-a4-progress.md#2026-12-08-隔离-release-验证本机-nodenpm-和-cli)。

- **当前隔离 Release 交付证据（2026-12-08）：** `67eec35` 校验 AAB、独立 APK 和设备分包的 1793 项载荷一致，16 KiB 静态对齐通过。`8555962` 在 LGE-AN10 的 4 KiB 系统安装四个分包，逐片核对哈希并完成冷启动。`f795da2` 在同组分包从真实界面安装并保存 npm stdio MCP，读取 Markdown 资源并预览提示词。`f7b70e1` 使用同组分包在运行页验证 semver 的标准输出及退出码 0/1。上述证据均对应测试签名的隔离包。最新记录见 [A4 进度](android-a4-progress.md#2026-12-08-npm-晋升中断恢复)。
- **普通 Release 验收仍开放：**当前 Gradle 仅在 `a4IsolatedNodeRelease=true` 时将 NodeBridge 接入 Release。普通产品交付需完成 A3.6 来源与许可审查、包和脚本信任边界及分发策略，再对正式签名的产品产物验证本机 npm、CLI、stdio MCP、PTY、升级与清理。16 KiB 实体设备运行单独验收。生产 Host 的 A5.4/A5.5 和 A7.6 错误矩阵仍按各节要求验收。

- **A4 独立 Node 26 候选复核（2026-11-24）：**Towartz/nodejs-arm 的 v26.13.1 arm64 预发布 ZIP 与发布 SHA-256 一致，ZIP 完整；Node 与 libc++ ELF 的 PT_LOAD 静态 16 KB 对齐通过。在 LGE AN10 4 KB 设备上，ADB shell 下 node --version 和进程架构/平台短表达式通过，临时文件已删除。资产不含 npm，测试不在 Aggregate 应用进程或私有目录中；未验证 app-private 执行、后台服务、npm、CLI/TUI、JNI/FFI 或正式分发。此候选不是 A3 libnode SDK，GPLv3 附加条件和 provenance/法律审查待完成，不改变 A4.7 的现行产品边界。详细记录见 [A4 独立运行时复核](android-a4-progress.md#2026-11-24-towartz-node-26-standalone-candidate-archive-elf-and-4-kb-shell-smoke)。

**交付物：**包兼容矩阵和明确的“本地 / Host / 不支持”决策。**通过门槛：**至少一个真实纯 JS 包完成调用、取消和重启；每个向用户开放的 npm/CLI 行为都有真机结果。**停止条件：**不能安全、可维护地支持设备端安装时，首版仅提供构建时打包的受控包；任意 CLI 走 Host。

### A5：macOS Host 服务、配对与连接向导协议

**依赖：**A1 的执行目标契约，可与 A3/A4 并行。

**状态：**进行中。2026-11-13 已完成 [A5 Host 模块与配对协议设计基线 v0.1](android-a5-host-design.md)、A5.1 生命周期模块和 A5.2 协议核心；A5.3 的适配器 allowlist/向导草稿安全核心及 setup dispatcher 已实现，生产 Mac WSS/Bonjour 组合、Mac 配对管理 UX、Android 配对客户端/UI、Host 本地记录管理及 NSD 发现已实现。`LocalRuntimePort` 将同一个 `MacRuntime` 注入 `MacHostModule`；start/stop 串行化，启动失败回滚，停止 Host 不释放本机运行时。当前 36 方法 JSON-RPC v1 catalog 含只读 `operation.read`；幂等账本记录设备范围状态，setup dispatcher 注入 grant authorizer 后在副作用前记账，重复请求只返回记录状态。A5.3 coordinator 通过 opaque 引用绑定设备与适配器、分离秘密、清理草稿并对不确定保存禁止重试。A5.4 的 Android Keystore、Mac Keychain Host 身份、本机 loopback WSS pin、CryptoKit P-256 签名校验均有独立真机/集成验证；配对客户端验证短期邀请和证书 pin，逐请求签名并校验 Host 身份，Host 元数据在应用私有目录持久化，私钥留在 Android Keystore。自动化、macOS/Android Debug 构建和现有 4 KB 真机启动检查通过。2026-11-13 已通过 USB ADB 隧道在 4 KB 真机完成 Android Keystore→Mac CryptoKit 签名、人工批准、challenge/`host.hello` 认证、重连与撤销；2026-11-14 先以已授权手机在直连 LAN 完成 NSD/WSS/`host.hello`/只读 `connection.list`，再以独立 `.integration` 包生成的新 Android Keystore 身份在直连 LAN 完成申请与 Mac 人工只读审批。NSD 找到 1 个与原始邀请匹配的端点，WSS challenge/`host.hello` 成功，`connection.list` 返回 1 项“网易云音乐”；Mac 撤销临时授权后，复连得到带正确 JSON-RPC request ID 的 unauthorized 响应，Android 转为 `approvalRequired`，并新增了回归测试及 WSS 错误关联修复。隔离包真实 Android Keystore 别名轮换通过，随后撤销临时 grant、卸载隔离包；日常 App 身份及已有“这台手机 · 读取连接”授权保留。2026-11-14 在隔离 `.integration` 包中关闭并恢复 Wi-Fi 后，NSD 重发现 1 个 endpoint，WSS 重连及只读 connection.list 成功；随后撤销临时 grant、关闭 Host。Flutter integration runner 清理时也移除了普通包，故重新构建并安装普通 Debug APK；当前 app-private 目录没有 hosts.json，先前本地数据是否存在未知，Mac 原有只读 grant 保留。2026-11-14 Mac 设置页补上显式 TLS 身份轮换：确认后先撤销全部配对授权，再停止 Host，最后调用 Keychain 轮换；Mac 原生实现先生成并验证候选身份，再更新单条活动身份记录，失败时保留旧身份。Widget 测试覆盖确认/取消、授权撤销失败保护和调用顺序；本轮未对当前用户 Keychain 执行真实身份切换。A5.5 已开始：生产 WSS 已接入 Host runtime dispatcher，连接/能力/运行/资源/提示/账号/终端 RPC 的 Mac 侧 handler 和授权复核已有本地测试；Host CLI 动作编辑仍由 Mac 本机连接页提供，现有 Widget 回归测试保证该入口不会出现在 Host CLI；Android v1 不提供远程动作编辑 UI 或通用 Host 文件传输；Android RemoteRuntime 跨端验收仍待完成；已配对设备权限修改 UI 已实现并覆盖权限更新后的会话清理；新设备的 manifest.get/save 已有 Host handler；Mac 新设备审批已能配置连接向导、连接管理、账号、终端、活动清理及逐连接 read/localControl/externalWrite。Release/signed app 权限也待验收。Keychain grant 注册表已通过 macOS 集成用例覆盖保留已有记录、保存、加载与删除。状态机用例采用确定性 fake verifier；CryptoKit 算法兼容仍由 OpenSSL test fixture 单独覆盖。Keychain TLS 私钥为满足 `dart:io` TLS API 会导出到 Host 进程内存，不证明 Secure Enclave 硬件保护；不能把本机 TLS 或状态机测试当成 LAN Host 已可用。实施和验收记录见 [A5.4 Android 客户端记录](android-a5-android-client.md)。

**2026-12-01 no-Keychain 离线验收：**6 个 A5 fake/protocol/lifecycle 测试文件共 67 项通过，覆盖配对授权、幂等、setup、runtime dispatch 与 Host 模块状态；未访问系统 Keychain、未启动 production Host/WSS。该项只验证纯 Dart 控制逻辑，A5.4/A5.5 仍待生产身份、配对、发现与业务验收，详见 [离线 fake 回归记录](android-a5-android-client.md#2026-12-01-a5-no-keychain-离线-fake-回归)。

- [x] A5.1 在现有 `MacRuntime` 外增加 Host 服务入口；沿用同一进程、PTY、MCP 和连接存储，只允许后续 dispatcher 访问已登记操作，不接收任意 shell 字符串。Mac 继续拥有 CLI 程序、工作目录、独立 profile 和密钥配置。控制状态和生产 listener 已接入；测试覆盖并发 start、状态变更、启动失败回滚、配对未就绪时拒绝启动、停止 Host 后本机 CLI 仍可用，以及生产传输组合的惰性装载。
- [x] A5.2 已实现封闭的 JSON-RPC v1 方法/参数目录（初始 33 个方法）、稳定错误码、Host 路径不出线的 setup/manifest DTO、运行/终端事件序号游标、1 MiB 双向帧限制、64 层请求 JSON 深度限制、重复 JSON key 拒绝、JCS 操作 payload 哈希和文件型幂等账本。相同 `(deviceId, operationId, payloadHash)` 不重复执行；同 ID 不同参数拒绝；进程重启时遗留 `started` 标为 `outcomeUnknown`。A5.3 后续增加只读 `operation.read`，A5.4 增加配对/认证入口，当前目录共 36 项；setup dispatcher 已接入向导操作和幂等账本，WSS loopback 测试已验证 authenticated dispatcher path。生产 Host factory 已在 Host 显式启动时将 pairing authorizer、dispatcher 和 operation ledger 接入传输；runtime dispatcher 已覆盖连接、能力、运行、资源/提示、账号、终端及 `manifest.get/save`；`manifest.get/save` 通过受 1 MiB RPC 帧限制的结构化 JSON 传输动作清单。现有连接页不会为 Host CLI 暴露动作编辑器；v1 不提供通用 Host 文件传输。
- [x] A5.3 固定 adapter allowlist、secret/public 字段分离、按设备与适配器绑定的 opaque executableRef、10 分钟 draftHandle、授权、过期/撤销清理、操作幂等及保存结果未知保护已实现。2026-11-17 的 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机验收中，Android Keystore 客户端经 loopback WSS 与 Mac CryptoKit 验签完成 `setup.adapters`、`setup.detectExecutable`、Netease `setup.test` 和 `setup.save`；Mac 使用真实 `MacRuntime` 与临时 HOME/dataDirectory，运行 fake Node/npm/mpv/ncm-cli，将合成 PEM 保存到 `0700`/`0600` connector profile。Mac `connections.json`、Android `hosts.json`、RPC 检查内容与日志不含 PEM，Android 只获知连接位于 Mac Host。未启动 production Host、未使用真实账号或生产 CLI；完整远程 CLI/TUI/MCP 业务验收归 A5.5。详见 [A5.4 Android 客户端记录](android-a5-android-client.md)。
- [ ] A5.4 实现首次配对、Mac 上确认、设备身份、密钥轮换/撤销与重连；限制输出、并发、超时和资源占用。连接删除同步清理 Mac 自有的独立配置，不能把 profile 目录复制到手机。**进度：**Android `AndroidKeyStore` P-256 私钥及 MethodChannel 签名适配器已在 LGE AN10 真机通过；Mac Keychain P-256 身份、证书 SHA-256 pin 和本机 loopback WSS 回环在本机集成测试通过。Dart 配对 authority、一次性邀请/签名申请/本机批准/最小 grant、challenge 认证、逐请求签名/时钟窗口/nonce 防重放、会话资源上限和撤销清理已实现；Keychain grant 注册表覆盖保留已有 grant、增删读写。Mac 生产 factory 已将固定端口 WSS 与 MacHostModule 生命周期接通，listener 仅绑定指定私有 IPv4 接口，原生 DNS-SD publisher 广告稳定 Host ID，Info.plist 与 Release 网络服务 entitlement 已配置；Mac 设置页提供显式启停、邀请二维码、审批、拒绝、修改已配对设备权限及撤销。Android 侧现有严格邀请解析、证书 SHA-256 pin、Keystore 签名申请/认证/RPC、Host 元数据持久化、Bonjour/NSD 地址刷新、手动粘贴回退和按需 QR 扫描界面；新增单测覆盖协议/持久化/发现/UI。134 项 Flutter 测试、analyze、macOS/Android Debug 构建与 LGE AN10 4 KB 真机应用启动通过，APK 七个 native library 均为 arm64 且 `PT_LOAD p_align >= 0x4000`，`zipalign -c -P 16 4` 通过。**2026-11-13 真机补验：**因手机 VPN/LAN 隔离，邀请端点临时改为 `127.0.0.1` 并经 USB ADB 反向转发到 Mac production WSS；Host ID、证书 pin、nonce、有效期未修改。Android Keystore 配对签名由 Mac CryptoKit 接受，Mac 验证码与手机一致；Mac “批准只读”后，Android challenge、签名及 `host.hello` 成功，UI 显示已连接。断开后通过保存记录重连成功；Mac 撤销授权和 Android 移除记录均通过。测试 grant/本地记录、ADB reverse 与临时代理随后清理，CAMERA 权限保持 denied。此闭环验证了真实 Keystore→CryptoKit 和配对状态，不代表直接 LAN/Bonjour 或 NSD 地址发现通过。无 16 KB 实体设备，静态对齐不能代替该设备实测。Android 全局设备身份轮换确认 UI、原生 Keystore 别名切换和清理流程已实现，Flutter fake/Widget 覆盖通过；本轮未对真机 Keystore 执行轮换。2026-11-14 Mac 设置页增加 TLS 身份轮换操作，要求用户确认后按“撤销所有授权→停止 Host→更换 Host ID/证书”执行；native Keychain 将候选密钥和证书验证后再切换单条活动身份记录，切换前失败会保留旧身份。新增 Widget 用例验证取消无副作用、授权撤销失败不会停止 Host 或轮换身份、成功时调用顺序正确；全量 Flutter 测试 217 项、`flutter analyze --no-pub` 和 macOS Debug 构建通过。由于会更改当前 Mac Host 身份并使已保存 pin 失效，本轮未对生产 Keychain 执行轮换。**2026-11-14 直接 LAN 新设备验收：**在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页实体机上，以隔离 `.integration` Android 包创建新 Keystore 身份并使用 Mac 原样短时邀请；NSD 发现 1 个邀请匹配端点，首次配对申请在 Mac 获“读取连接”人工批准，随后 challenge/`host.hello` 成功，且仅调用 `connection.list`（1 项“网易云音乐”）。Mac 撤销该临时 grant 后再次请求收到带原请求 ID 的 unauthorized，Android 映射为 `approvalRequired`；为此修复 WSS pairing error 的 request ID 关联并添加撤销回归测试。真实 Android Keystore 别名轮换在该可卸载隔离包通过，日常 App 身份和既有“这台手机 · 读取连接”授权未动。隔离包卸载、临时授权撤销、Host 停止（`47321` 无监听）、临时邀请/剪贴板文件删除，普通 App 仍安装且相机权限未授予。日常 Android 身份轮换仍未验证；Mac TLS 身份轮换已在独立临时 macOS Keychain 中完成真实集成测试，断言 Host ID 与证书指纹变化且回读稳定，退出后恢复登录 Keychain 默认项/搜索列表并删除临时 Keychain，未轮换当前用户身份。测试要求显式设置 `aggregateMacKeychainIsolated=true`，避免默认写入用户 Keychain。Release/signed 权限和 16 KB 实体运行仍未验证；Mac TLS 私钥为适配 `dart:io` 暂时导出到 Host 进程内存，未验证 Secure Enclave。2026-11-17 当前网络复验补充：本轮手机与 Mac Host 所在 Wi-Fi 不可直连，直连端口超时；为限定验收范围，测试邀请端点经 Mac 本机 loopback 代理和 ADB 反向转发，TLS 指纹保持 Host 原值；隔离 `.integration` 身份与 Mac 验证码核对后仅获“读取连接”批准，随后 `host.hello` 与 `connection.list` 成功（1 条）。这是 USB 隧道下的真实配对及只读 RPC 复验，不是本轮 LAN/NSD 通过，也不推翻 2026-11-14 既有直连 LAN 结果。测试包、ADB 转发和临时代理已清理，Host 已停止。Mac UI 显示两条相同“这台手机 · 读取连接”记录且无可见 ID，因此未盲目撤销；测试创建的只读 grant 仍待明确识别和清理。A5.5 跨端验收仍开放；通用 Host 文件传输不是 v1 范围。2026-11-19 19:54 当前工作树 Debug Aggregate 的 Mac 设置页尝试启动 Host 时弹出登录钥匙串授权框；按用户既有授权输入凭据后提示仍未关闭，最终取消本次请求，Host 回到关闭状态，47321 无监听。当时 Mac 与 Android 仍处于不同子网；未进行配对、NSD、WSS 或 RPC，临时 Debug App 已退出。
  - 2026-11-18 Release 权限静态核验：当前 arm64 APK SHA-256 `7ec10656e50f27869dcbd5f384015aa4296d16cd0cea9db7631a3e82b7193273`、AAB SHA-256 `3b8769328aac58e3563c45fac2d852885f1219b4a098fddaa8952668cc712aae`。Build Tools 36.0.0 `aapt` 和 manifest-merger blame 确认 `INTERNET` 来自主清单，`CAMERA` 来自 `mobile_scanner 7.5.0` 且硬件 feature optional，`ACCESS_NETWORK_STATE` 来自 `transport-backend-cct 2.3.3`；另有 AndroidX signature 级动态接收器权限。APK/AAB 未签名，本项仅覆盖权限声明，不覆盖签名安装或运行时提示。`flutter test --no-pub test/android_host_pairing_client_test.dart test/android_host_settings_panel_test.dart` 在 11 项中全通过；仅为 fake/Widget 轮换流程，未轮换日常 AndroidKeyStore 身份。A5.4 仍待日常身份真机轮换、签名 Release 设备权限验收及 16 KB 设备加载/运行。
  - 2026-11-18 production Host 隔离身份配对补验：LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机以临时 `.integration` 包和独立 Keystore 身份，经 USB `adb reverse` 连接 production macOS Release Host。真实 `LocalRuntimePort`、`MacHostModule`、WSS 与 runtime dispatcher 通过 `AndroidHostPairingClient.authenticate()` 完成 challenge/`host.hello`，然后只调用 `connection.list` 并返回 1 项。临时验收钩子只按指定设备名、`android` 平台和精确 `readConnections` scope 自动审批；独立回环控制通道核对 Android 回传确认码与 Host pending code 一致，没有逐连接权限。未触碰日常包/身份；grant、Host、临时包、reverse 和带邀请信息的工件均已清理。直连 LAN、日常身份轮换、签名 Release 权限及 16 KB 实机仍未验收。详见 [production Host 只读 RPC 记录](android-a5-android-client.md#2026-11-18-production-mac-host-经-usb-adb-反向转发完成只读-rpc-验收)。
  - 2026-11-18 隔离 test-signed Release 权限真机补验：在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 设备，以临时 `.integration` 后缀和一次性测试证书安装 targetSdk 36 Release APK。点击“扫描二维码”触发系统 CAMERA 权限提示；选择“仅使用期间允许”后扫码页正常运行，Package Manager/app-op 显示前台授权且无崩溃；通过 ADB 撤销后重试并选择“禁止后不再提示”，应用显示清楚的拒绝与粘贴邀请回退提示，`CAMERA granted=false`/`USER_FIXED`。临时包、证书、APK 和 Gradle 后缀均清理，日常包保留。只证明测试签名隔离 Release 上的 Android 15 相机权限路径；正式签名、日常身份及权限、16 KB 系统行为仍开放。详见 [隔离 Release 相机权限补验](android-a5-android-client.md#2026-11-18-隔离-test-signed-android-release-相机权限补验)。
  - 2026-11-19 当前主线复核：`app/` 全量 Flutter suite 328 项通过、analyze 无问题；arm64 Debug APK 构建和 `zipalign -c -P 16 4` 通过，7 个 native library 的 21 个 LOAD 段均满足 16 KB 静态对齐；普通包在 LGE AN10 4 KB 真机以同一 Debug signer 更新后正常启动。正式 Release 未配置签名密钥；日常身份轮换会删除旧 Android Keystore 别名，且历史只读 grant 无法区分，未在普通身份上执行；16 KB 真机仍缺。详见 [当前工作树 Android 构建与 4 KB 真机启动复核](android-a5-android-client.md#2026-11-19-当前工作树-android-构建与-4-kb-真机启动复核)。
  - 2026-11-19 后续同网段补验：Mac `192.168.8.4/24`、LGE AN10 `192.168.8.7/24` 直连 `192.168.8.4:47321`，普通 `io.github.guog962464.aggregate` 包完成 read-only pairing、`host.hello` 和唯一的 `connection.list`（“网易云音乐”）。无 ADB reverse；只证明当前邀请/已保存 endpoint 的直连 WSS，不把结果归因于 NSD。授权和本机记录已清理，原有两条 grant 保留。A5.4 的正式签名/日常身份轮换/16 KB 门槛及 A5.5 更广业务链路仍开放。详见 [2026-11-19 同网段只读验收](android-a5-android-client.md#2026-11-19-当前同网段-production-mac-host-直连只读验收)。
  - 2026-11-19 后续 NSD 复验未进行：重启 Mac Debug Host 后 listener 绑定 `192.168.10.144:47321`，而本轮成功直连时是 `192.168.8.4:47321`；Android 最后观测为 `192.168.8.7/24`，随后 ADB 设备消失，当前手机 IP 无法复核。没有执行 NSD、配对或 RPC；Host 已停止、app 已退出、端口无监听。NSD 发现仍待同网段稳定时单独验收。详见 [NSD 复验状态](android-a5-android-client.md#2026-11-19-nsd-复验准备时网络状态变更)。
  - 2026-11-19 22:15 Mac Host Keychain 复核：正式 Debug 入口构建成功；独立签名 Debug 副本通过深度签名验证，但登录钥匙串仍拒绝读取 TLS 身份，`securityd` 记录 `ObjectAcl REJECTS access using ACL`。无 Host listener、配对或 RPC；遗留请求已清理并恢复 Profile 预览。该结果不证明密码错误，A5.4/A5.5 继续开放。详见 [签名 Debug Host 钥匙串复核](android-a5-android-client.md)。
  - 2026-11-20 最新网络复读：Mac `en0=192.168.10.144/24`、LGE AN10 `wlan0=192.168.31.135/24`，处于不同子网；`47321/47322` 无 listener、ADB reverse 为空。手机其他应用处于前台，未切换、未启动 Host 或提交配对；详见 [异网段与前台保护记录](android-a5-android-client.md#2026-11-20-最新异网段复核与前台保护)。
  - 2026-11-20 同网段直连与只读配对复验：Mac `192.168.8.4/24`、LGE AN10 `192.168.8.7/24`，Android TCP 直连、Bonjour/NSD endpoint 发现（1 个）、WSS 配对、Mac 人工只读批准、`host.hello` 和只读 `connection.list`（1 项）均通过；无 ADB reverse。临时 grant 已撤销，Mac Host 已停止，隔离 `.integration` Debug 包已移除，手机前台已恢复。该证据仅覆盖隔离 Debug 只读链路；正式 Release 网络权限、日常身份轮换和 16 KB 真机仍待完成，A5.4/A5.5 不因此关闭。详见 [同网段 Host 直连验收](android-a5-android-client.md#2026-11-20-同网段-mac-host-直连与只读配对复验)。
  - 2026-11-26 Release Host restart attempt: secure-field `SetValue` and one-time “允许” actions returned success but remained unverified; the same Keychain dialog persisted until the Release PID started for this attempt was stopped, after which SecurityAgent was no longer running. Ports 47321/47322/47323 and ADB reverse were empty; no new WSS, Bonjour/NSD, pairing, or RPC evidence. Keychain item read/write outcome remains unknown. See [secure-field recheck](android-a5-android-client.md).
- [ ] A5.5 使用普通 CLI、TUI、stdio MCP、HTTP MCP 与网易云向导检查“检测 → 测试 → 保存 → 调用/登录 → 断线/丢弃”；验证未配对、越权和重复保存。**进度：**Host runtime dispatcher 已接入 production WSS，Mac 侧连接、能力、运行、资源/提示、账号、终端与活动 RPC handler 已实现；精确 permissionLevel 会由 Mac 二次核验，输出会脱敏，运行/终端资源按设备与会话隔离，撤销时清理。此前 2026-11-14 复跑 8 个 A5.5 相关测试文件共 72 项通过；2026-11-14 后续按当前 checkout 再次运行 Host runtime/setup dispatcher、Android RuntimePort、配对授权/协议/WSS、setup coordinator 与连接配置向导共 8 个测试文件，78 项全部通过；`flutter analyze --no-pub` 通过。该组本地自动化测试不替代 Android→production WSS 的完整端到端验收。Mac 新设备审批和已配对设备权限修改可选择连接向导、连接管理、账号、终端、清理活动和逐连接 read/localControl/externalWrite；保存动作清单需连接管理和目标连接 externalWrite，权限变更会断开旧 WSS 会话并清理授权变化前的运行资源。manifest.get/save 已实现并以短期 executableRef 隐藏 Mac 可执行文件路径；Host connection.list 现按逐连接 read 权限过滤。现有连接 UI 明确不向 Host CLI 暴露本机动作编辑器，因此 Android v1 不增加远程动作编辑界面；manifest 模型无附件，v1 文件传输方法已从 RPC catalog 移除，不提供通用 Host 文件读写。Android RemoteRuntime 已具备本地 RPC/运行事件适配测试；2026-11-14 已通过 direct LAN 真机的最小 `host.hello`/`connection.list` 只读链路，但尚未覆盖 Android RemoteRuntime 的普通 RPC、CLI/TUI/MCP/向导完整跨端业务闭环；当日权限编辑 UI、Host grant 更新、会话失效和 WSS 断连测试定向 12 项通过；全量 Flutter suite 212 项通过、flutter analyze 通过，macOS Debug build 成功。2026-11-17 另以隔离 `.integration` 客户端经 USB loopback 隧道直连 production WSS，只调用 `host.hello` 与只读 `connection.list`；临时诊断入口避开 `ConnectionsPage` 初始化时的 `capability.search`，诊断改动随后已回滚。未调用 setup、能力搜索、CLI/TUI/MCP、账号或终端 RPC；所以这次只补足只读 Host RPC 的真实配对路径，不能代替 Android RemoteRuntime 普通业务页面或向导闭环。2026-11-17 隔离真机 setup fixture 随后经同一 HostRuntimeRpcDispatcher 验证 AndroidRuntimePort 的 `connection.list` 与 `capability.search`，两者均在 `readConnections` 授权下返回刚保存的 Host 连接/能力；这是远端只读路由证据，不执行 CLI action，也不覆盖 TUI/MCP/账号/终端。2026-11-17 当前 checkout 的全量 Flutter suite 289 项通过，`flutter analyze --no-pub` 无问题，Android arm64 Debug APK 与 macOS Debug app 构建成功；这些只确认本地回归与构建健康，不替代 Host 业务端到端验收。本项仍未达到端到端门槛。
  - **2026-12-03 当前 checkout MacRuntime 定向回归：**HEAD `6b38b5c` 下从 `app/` 运行 `nice -n 19 flutter test --no-pub test/mac_runtime_test.dart --reporter expanded`，18/18 通过，退出码 0。该测试文件用临时目录、默认 `NoCredentialStore`/内存凭据及 loopback HTTP fixture；没有调用真实钥匙串或 production Host。只覆盖本地 Host runtime 行为，不覆盖 production WSS、Android 跨端业务或真实账号，A5.5 仍开放。
  - **2026-12-02 A5.5 当前 checkout 直连 LAN fixture 补验：**LGE AN10 / Android 15 / API 35 / arm64 / 4 KB，Mac `192.168.8.4/24` 与手机 `192.168.8.7/24`；运行 `python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360 --host-address 192.168.8.4` 后，Mac LAN WSS fixture 与 Android physical Keystore/WSS setup flow 均 PASS。临时证书、隔离 HOME/MacRuntime、fake Node/npm/mpv/CLI/MCP；不是 production Host 或真实账号验收。runner 已清除 `.integration` 包及 ADB reverse，普通包保留并重新启动；手机当前为 Aggregate 全屏、News task 隐藏，原双应用分屏未恢复。A5.5 仍开放。详见 [当前 checkout 直连 LAN fixture 复验](android-a5-android-client.md#2026-12-02-a55-当前-checkout-直连-lan-fixture-真机复验)。
  - 2026-11-19 当前工作树复核：同一轮全量 Flutter suite 328 项通过且普通包 4 KB 真机启动成功；当前 Android 与 Mac 仍在不同网段，production Host 端口 `47321` 无监听，普通包没有 `hosts.json`，本轮没有新建 production 配对/RPC。A5.5 仍待 direct LAN/NSD 与限定范围的 production Host 业务验收；详见 [当前工作树 Android 构建与 4 KB 真机启动复核](android-a5-android-client.md#2026-11-19-当前工作树-android-构建与-4-kb-真机启动复核)。
  - 2026-11-18 current checkout recheck at HEAD `90abf20`: `run_android_host_setup_e2e.py --device AEMN022427001360` reported Mac loopback fixture and Android physical Keystore/WSS setup PASS on LGE AN10 4 KB. Integration packages/reverse mapping were removed; ordinary Aggregate remained installed and production port 47321 had no listener. This is isolated fake-business coverage only; production account/playback, unexpected network recovery and 16 KB hardware remain open. See [A5.5 recheck](android-a5-android-client.md#2026-11-18-a5-5-current-checkout-runner-recheck).
  - 2026-11-18 physical unexpected TCP drop补验：扩展 loopback fixture 的 WSS TCP 代理/独立断流控制端点，LGE AN10 真机经 USB reverse 配对后，销毁活动 TCP sockets 且不发 WebSocket close frame；Android 状态转 offline，4 个 Host 连接转 unavailable，按保存 endpoint 手动重连后恢复 ready。普通 Aggregate 保留，隔离包/reverse 清理，生产 Host 端口未监听。覆盖真机 abrupt TCP drop + 手动重连，不代表 Wi-Fi/路由/OS 掉线、自动重试、direct LAN/NSD、production RPC 或真实账号；A5.5 仍开放。详见[物理断流验收](android-a5-android-client.md#2026-11-18-a5-5-physical-abrupt-tcp-drop-and-reconnect)。
  - 2026-11-18 physical automatic reconnect：`AndroidHostManager` 增加 1/2/4/8/16 秒有界重试，仅重建认证会话，不重放 RPC；显式 disconnect/remove、重新配对、身份轮换和 dispose 会取消待重试。fake 状态单测、loopback WSS/TCP 断流集成测试和 LGE AN10 Android 15/API 35/arm64/4 KB 真机 runner 均通过；真机 fixture 销毁双向 TCP sockets、不发送 WebSocket close frame，观察 offline/unavailable 后自动重新认证并恢复 ready，随后显式 disconnect/manual reconnect 用例仍通过。仅为隔离 loopback/USB reverse 和 physical Keystore 证据，不覆盖 Wi-Fi/路由/OS 断开、direct LAN/NSD、production business、真实账号或 16 KB 系统。A5.5 仍开放；详见[自动重连真机验收](android-a5-android-client.md#2026-11-18-a5-5-physical-automatic-reconnect)。
  - 2026-11-18 direct LAN preflight：Android 与 Mac 当前分属 `192.168.31.0/24`、`192.168.10.0/24`，手机经网关到 Mac 的 ICMP 无回复；仅绑 Mac 私有接口的临时 TCP listener 也未收到连接，Android `toybox nc` 超时后 listener 即关闭。Production Host 未启动，因此这不是 WSS/NSD 验收；当前网络状态下暂不能进行 direct LAN 补验，不能据此推断全部路由 TCP 永远不可达。

- 2026-11-17 随后新增两项 isolated WSS Android pairing-client→Host setup loopback tests，第二项经 AndroidRuntimePort 路由；覆盖 setup adapters/executable/test/save 且不访问生产数据。两项通过，全量 Flutter suite 291 项通过、`flutter analyze --no-pub` 与 `git diff --check` 通过。合成 fixtures 不关闭 Android 真机/生产 Host 业务验收。
  - 2026-11-18 当前工作树复验：全量 Flutter suite 316 项通过、analyze 无问题；arm64 Release APK/AAB 重建及 APK zipalign、Bundletool 1.18.3 `PAGE_ALIGNMENT_16K`、APK/AAB 七个 arm64 ELF 的 16 KB `PT_LOAD` 检查通过。首次隔离真机 runner 被 Mac headless fixture 的 `SemanticsHandle` 泄漏判失败；关闭该 fixture 未使用的语义采集后，LGE AN10 / Android 15 / 4 KB 重跑时 Mac loopback Host fixture 与 Android physical Keystore/WSS flow 均 PASS。隔离包/reverse 清理，普通包保留；Release 工件未安装。参见 [A5.5 实机复验](android-a5-android-client.md#2026-11-18-current-worktree-a55-physical-rerun-after-fixture-correction) 与 [A8 当前工作树 Release 检查](android-a8-acceptance.md#2026-11-18-current-worktree-android-release-rebuild-and-static-checks)。不覆盖生产账号/音乐、direct LAN/NSD、正式签名或 16 KB 实机；A5.5/A8 保持开放。

  - 2026-11-17 A5.5 隔离真机业务链路验收：`python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360` 在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机通过。真实 Android Keystore 身份经 loopback WSS 连接隔离 Mac `MacRuntime`；完成 Netease setup 检测/测试/保存，二次保存拒绝、另一个草稿 discard；调用 fake Netease `music.state` 与账号登录终端；固定 `/usr/bin/printf` 普通 CLI 在缺少连接 `externalWrite` grant 时由 Host 拒绝，第二隔离身份获得逐连接 grant 且 Android 显式确认后成功；HTTP MCP 与 stdio MCP 的 resources/prompts 可读，工具未确认被拒、确认+grant 后成功；Python TUI fixture 验证 TTY/raw mode/ANSI/input/96×32 resize/echo；首个会话在 PTY 运行时显式断开，Mac fixture 读取子进程 PID 并用 `kill -0` 确认其退出；第二身份显式 disconnect 后连接变 unavailable，按已保存 Host 记录重连后恢复 ready。全程使用 loopback 测试证书、临时 HOME/dataDirectory、fake Node/npm/mpv/ncm-cli 与 MCP 服务，不触碰生产 Host/真实账号；临时包和 reverse 清理，普通 App 保留，设备 PAGE_SIZE=4096。`flutter test --no-pub --reporter expanded` 294 项通过、analyze 通过、Android arm64 Debug APK 和 macOS Debug app 构建通过；APK zipalign 与 7 个 arm64 ELF 的 16 KB 静态对齐检查通过。该验收不代表真实 Netease 登录/播放、真正产品 TUI、意外网络掉线恢复、production Host 业务或 16 KB 真机；A5.5 保持开放。详见 [A5.5 Android 真机验收记录](android-a5-android-client.md)。

  - 2026-11-18 4 KB 实机证据新鲜度复核：从 `aecbd0c` 到当前 `c2bb4b0`，Android 原生项目与 `app/lib/platform/android` 未改；共享 Flutter App shell、主题、玻璃控件/页面框架，以及 `android_host_setup_wss_e2e_test.dart` 和 E2E runner 有改动。316 项 Flutter 全量测试和 analyze 通过，但当前 ADB 设备列表为空，不能重跑更新后的 4 KB 实机流程。此前真机结果按原代码版本保留，不外推至当前全部 UI/runner；A5.5 继续开放。详见 [A8 当前代码新鲜度复核](android-a8-acceptance.md#2026-11-17-当前主线-release-构建复验)。

  - 2026-11-18 当前工作树 A5.5 隔离真机复验：`python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360` 在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页完成并通过；runner 输出 Mac loopback Host fixture、Android physical Keystore + WSS setup flow 均 PASS。当前工作区 HEAD 为 `ba7da5b`，测试同时包含未提交的 Flutter UI/theme 与 `pubspec.lock` mirror 改动；Android runner/test/bridge 文件无未提交差异。覆盖 setup/CLI/TUI/HTTP+stdio MCP/权限与断连重连合成夹具，不访问 production Host 或真实网易云账号；runner 删除临时日志，因此不记录无法复核的用例数量。`.integration` 与 `.integration.test` 清理、普通包保留、ADB reverse 为空、Host 无监听。该结果刷新当前工作树的隔离 4 KB 证据；直接 LAN/NSD、production 业务、真实账号/播放、意外掉线自动恢复和 16 KB 系统仍开放。详见 [A5.5 当前 checkout 真机复验](android-a5-android-client.md)。

  - 2026-11-18 production Mac Host 可达性复核：从干净 detached `519d99a` 构建的 Release Host 成功启动并监听 `192.168.8.4:47321`。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机恢复 ADB 后，`wlan0=192.168.31.135/24` 且没有默认路由，手机无法到达 Mac 所在的 `192.168.8.0/24`；日常包也没有 `hosts.json`。Mac 页面已有两条无法区分的只读 grant，没有 pending pairing；本轮未碰身份或授权，未调用 `host.hello`/`connection.list`。Host 已停止且端口无监听。A5.4/A5.5 不因此关闭；详见 [production Host 只读可达性记录](android-a5-android-client.md#2026-11-18-production-mac-host-只读可达性复核)。

  - 2026-11-18 production Host 只读 RPC 补验：在上述直接 LAN 失败后，通过 USB `adb reverse` 和仅绑定回环的 TCP 桥接，从隔离 `.integration` Android 包连入同一 production WSS Host；Host ID、证书 pin、nonce 和邀请有效期未改。临时 Mac 验收钩子仅按指定设备名、`android` 平台及 `readConnections` scope 自动审批，独立控制通道核对了 Android 回传确认码与 Host pending code；grant 无逐连接权限。Android 真实 Keystore 签名通过后，`host.hello` 与只读 `connection.list`（1 项）成功。未触发 `ConnectionsPage` 的能力搜索，也未调用向导、CLI/TUI、MCP、账号、终端或任何写 RPC。grant 已撤销，临时 app/桥接/反向转发和含邀请的构建产物已清理，普通包保留。此结果只关闭“production Host 最小只读 RPC 完全未跑”的证据缺口；不代表 direct LAN、RemoteRuntime 页面或业务闭环通过，A5.5 保持开放。详见 [production Host 只读 RPC 记录](android-a5-android-client.md#2026-11-18-production-mac-host-经-usb-adb-反向转发完成只读-rpc-验收)。

**交付物：**可由测试客户端连接的 Mac Host、协议文档及配对/草稿失败样本。**通过门槛：**已授权手机能对 Mac 已登记适配器完成向导与调用；Mac 路径只由 Mac 使用；未授权设备和越权命令被拒绝；断线后的草稿/进程可清理，外部写入显示“结果待确认”。

  - 2026-11-17 Android Host 掉线状态单测：新增 `android_host_pairing_client_test.dart` 用例，令已认证会话的 fake socket message stream 在未调用 `manager.disconnect()` 时结束；验证 Host 状态转 offline、会话不可用，并经显式 `connect()` 重新认证恢复 online。该文件 9 项 Flutter 测试通过；随后全量 Flutter suite 295 项通过，全量 `flutter analyze --no-pub` 无问题。它只覆盖 fake connector 的状态机，不覆盖实际 TCP/WSS、Android 真机或 Wi‑Fi 中断，A5.5 意外网络掉线验收仍开放。详情见 [A5.5 真机与重连验收记录](android-a5-android-client.md#2026-11-17-android-host-session-stream-结束后的手动重连单元测试)。

  - 2026-11-17 loopback WSS Host restart 集成补验：AndroidHostManager 经临时证书/真实 pinned TLS/WSS 配对后，Host transport 停止会使 Android session stream 结束并转 offline；同端口、同证书重启隔离 Host fixture 后，利用保存 endpoint 显式 connect、重新认证 host.hello 并恢复 online。该文件 3 项通过；当前全量 Flutter suite 296 项及 analyze 通过。范围仅为同进程 loopback Host stop/start，不含 Android 系统、Wi‑Fi/TCP abrupt drop、NSD 自动发现/重连、production Host 或 16 KB 设备；A5.5 仍开放。详见 [A5.5 WSS 生命周期验收记录](android-a5-android-client.md#2026-11-17-loopback-wss-host-stopstart-手动重连集成测试)。

  - 2026-11-17 loopback WSS 突然断流补验：新增 TCP 透传夹具，在不终止 TLS/WSS 的前提下销毁两端 loopback TCP socket，不发 WebSocket close frame；验证 AndroidHostManager 转 offline，再通过保存 endpoint 显式连接、重新认证并恢复 online。该文件 4 项通过，全量 Flutter suite 297 项、全量 analyze 通过。此项只证明隔离 loopback 传输断流与手动重连，不断言 TCP RST、Wi‑Fi/Android OS/NSD 行为或自动重连；A5.5 意外网络中断实机验收仍开放。详见 [A5.5 突然断流记录](android-a5-android-client.md#2026-11-17-loopback-wss-突然断流与手动重连集成测试)。

  - 2026-11-19 NSD 用户反馈后复验：Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.31.135/24`，并非同一子网；手机到 Mac 的临时 TCP listener 超时。Mac `dns-sd` 可发布并本机解析 `_aggregate-host._tcp`，但隔离 `.integration` 真机调用产品 `MethodChannelAndroidHostDiscovery` 返回空 endpoint。没有配对或调用 RPC；Mac Host 已停止并退出，隔离包已卸载，普通包保留，ADB reverse 为空。NSD/direct WSS 仍待可达网络复验，A5.5 保持开放。详见 [Android NSD 实机复验记录](android-a5-android-client.md#2026-11-19-nsd-用户反馈后实机复验)。
  - 2026-11-19 地址反馈后再次只读采样：Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.31.135/24` 仍不在同一子网；Android 到 Mac 经 `192.168.31.1`，Mac 到手机按默认路由经 `192.168.8.1`，一次 ICMP 无响应。此采样未启动 Host 或配对、未调用 RPC；此前 NSD/direct TCP 失败仍为最近的端到端证据，A5.4/A5.5 未通过。详见 [网络地址再次读回](android-a5-android-client.md#2026-11-19-用户反馈后网络地址再次读回)。
  - 2026-11-19 19:05 网络与临时 runner 清理复核：Mac `en0=192.168.8.4/24`；手机 `wlan0=192.168.31.135/24`。当时未指定路由表的 `ip route` 输出只列直连网段，尚未检查 Wi-Fi 策略表；Mac 到手机的 ICMP 无响应，Host 端口 `47321` 无监听。本轮未启动 Host、未配对或调用 RPC。pummel 临时 Service 已 force-stop 并卸载；无 testnode 进程，前台仍是 `hg.zp.mengnews/...LoginPasswordActivity`，Aggregate 普通包保留。
  - 2026-11-19 Android Wi-Fi 路由表解释更正：`ip rule` 显示 Wi-Fi policy table `1026`；该表有 `default via 192.168.31.1 dev wlan0`，ConnectivityManager 也显示相同默认路由，故更正“手机没有默认路由”的结论。Mac `192.168.8.4/24` 与手机 `192.168.31.135/24` 仍不同子网；双向 ICMP 无响应，Mac 未监听 47321，之前 Android 到 Host 的 TCP 探针超时且 NSD 返回空。未启动 Host、未配对或调用 RPC；这些可达性证据仍不支持当前网络下完成 direct LAN/NSD 验收。详见 [Android 默认路由策略表复核与更正](android-a5-android-client.md#2026-11-19-android-默认路由策略表复核与更正)。

  - 2026-11-20 同网段复核：Mac `en0=192.168.10.144/24`、LGE AN10 `wlan0=192.168.10.195/24`，但 Android 邻居项保持 `INCOMPLETE`、TCP 探针为 `No route to host`，Mac 侧 ICMP/ARP 也无返回。Host 正监听期间，普通 Android 邀请请求未抵达配对层；没有新增 grant 或 RPC。USB reverse 的 loopback TCP 探针通过，但未继续配对。临时桥接、ADB reverse 与 Host 均已清理；A5.4/A5.5 状态不变，2026-11-19 直连成功证据仍按其网络环境保留。详见 [同网段直连复核](android-a5-android-client.md#2026-11-20-1002-同网段直连复核与邻居解析失败)。
  - 2026-11-20 前台 Host 补验：正式 `main.dart` Debug Host 成功监听 `192.168.8.4:47321`；Mac loopback TCP 桥与 `adb reverse tcp:47321 tcp:47322` 仅通过 TCP 探针。设备 UI 自动化读到用户项目更新界面节点，Aggregate 前台状态不再确定，因此未生成邀请、配对或调用 RPC；Host、桥与 reverse 均已清理。A5.4/A5.5 继续开放，不能将 TCP 预检计作 WSS/配对验收。详见 [前台 Host 启动与 ADB reverse TCP 预检](android-a5-android-client.md#2026-11-20-前台-host-启动与-adb-reverse-tcp-预检)。
  - 2026-11-23 当前工作区 A5 本机协议/配对/向导核心回归：6 个测试文件共 47 项通过，含 Android RuntimePort、Host RPC dispatch、配对授权/客户端及 setup runtime；按用户要求跳过包含语义断言或无障碍特征注入的两个 UI 测试文件。没有启动手机 App、Mac Host 或 production WSS，不替代实机业务验收；A5.4/A5.5 保持开放。详见 [A5 本机协议与向导核心测试复验](android-a5-android-client.md#2026-11-23-a5-本机协议与向导核心测试复验)。
  - 2026-11-23 18:33 用户反馈网络一致后的 ADB 实时复核：设备已恢复 USB ADB；手机 `192.168.8.7/24`（SSID“我没网”），Mac `192.168.10.239/24` 且系统报告 Wi-Fi 未关联；手机到 Mac ping 2/2 无响应，Mac 当时无 `47321` listener。手机仍在用户项目前台，未启动 Host、配对或调用 RPC；A5.4/A5.5 保持开放。详见 [ADB 实时网络复核](android-a5-android-client.md#2026-11-23-最新网络反馈后的-adb-实时复核1833-asiashanghai)。
  - 2026-11-23 19:02 Release Host 启动与网络复核：当前 checkout 的 macOS Release 构建成功，但本地未提交 `pubspec.lock` 将 `objective_c` 提升到 9.6.4（HEAD 锁定 9.6.3）；不能当作干净锁文件基线。Host 启动触发 TLS 私钥 Keychain 提示，使用已提供凭据并尝试“始终允许”后仍未关闭，取消访问后 App 显示启动失败；ACL 是否改变未知。手机 `192.168.8.7/24`、Mac `192.168.10.239/24`，双向 ICMP 各丢失 2/2，Host 无 listener；没有配对/RPC。A5.4/A5.5 继续开放。详见 [Release Host 启动与 Keychain 复核](android-a5-android-client.md#2026-11-23-release-host-启动与-keychain-复核1902-asiashanghai)。

### A6：Android 多运行端路由、Host 连接与账号/终端

**依赖：**A2 + A5；若 A4 通过，可附加白名单本地 JS 执行器。

- [x] A6.1 实现 Android RemoteRuntime 首段与配对状态 UI：列出指定 Host 的远端连接并赋予稳定 `ExecutionTarget.host(hostId)` / 来源 ID；支持 capability.search、远端 invoke/事件订阅/取消、resource.read、prompt.get；通过签名会话通知流接收 Host run.event。配对区分在线、离线、认证失效、版本不兼容、权限拒绝、超时和结果未知，并将 Host 状态变化通知 Flutter shell 刷新目录。Mac Host connection.list 按逐连接 read 授权过滤。自动化覆盖 Android RPC 路由、Host event 映射、错误状态、授权过滤和配对面板状态；本项只证明客户端适配与 Host dispatcher 单测，不代表 production WSS 跨端真机已验收。活动历史恢复、账号/终端和 A6.3–A6.5 留待后续。
- [x] A6.2 合并 Android HTTP 与 Host 的适配器目录；先选执行设备，再显示该设备的字段。Android 先展示本机 HTTP MCP 与已配对 Mac Host；Host CLI 由 Mac 按程序名查找并签发短期 opaque `executableRef`，手机文件选择器和连接草稿均不接收 Mac 路径。适配器元数据、保存结果和 Host 检查项均经 schema 校验。Host `connectionSetup` 与 `readConnections` 权限分离；单项权限拒绝不再禁用仍有其他授权的 Host 功能。当前没有开放本地 JS 产品适配器：固定 `json5.bin` 仍只是 A4.3 Debug 契约，待 A3.6 运行时/16 KB/分发门槛通过后另行启用。自动化覆盖 target-first 流程、Host 引用与字段路由、结果未知禁止重试、权限隔离和小屏/横屏放大字体布局；4 KB 真机发现的首个表单标签裁切已修正并复验。完整验收记录见 [A6.2 Android 连接向导](android-a5-host-design.md#a62-android-连接向导进度2026-11-13) 小节。
- [x] A6.3 搜索、调用、取消、活动、终端和账号 API 按连接执行目标路由；连接 ID 包含 Host 来源，终端会话固定到创建时的 Host。Host 活动历史按当前设备获准连接合并显示；Android“清空活动”只删除手机记录，不调用会清除 Mac 全局历史的 `activity.clear`。账号 read/login/wait/logout 使用原始 Mac connection ID，并保留账号/终端分级授权。`terminal.open` 现在传递经过长度、数量和 NUL 限制的参数向量；终端输出采用 PTY event sequence 契约，订阅前先监听并缓冲有界的重放事件，Host 断线结束当前会话，副作用超时不自动重试。未缓存的 Host opaque 能力 ID 不直接显示。自动化覆盖活动合并、来源映射、账号句柄和终端打开/订阅/输入/尺寸/中断/关闭/断线；全量 159 项 Flutter 测试、analyze 和 Android arm64/macOS Debug 构建通过；LGE AN10 / Android 15 / API 35 / 4 KB 真机安装并启动，MainActivity resumed，最近 250 条 logcat 无崩溃。尚未通过 production WSS 实际调用 Mac CLI、登录与远程 PTY 输出验收，也没有 16 KB 真机。
- [x] A6.4 Host 网易云沿用 Mac 独立 `profileId` 配置、账号状态与扫码登录；Android 音乐页标明“声音由配对 Mac 输出”，Host 播放/控制仍经 Mac Runtime 执行。`actionRequired` 账号/搜索检查以信息状态展示，不冒充通过；搜索先经手机会话确认，再由 Mac 按能力声明权限复核；account API 同时检查账号 scope 与连接 read 权限，登录还需 terminal scope。音乐流程只传文本关键词和歌曲 ID，不传 Mac 文件路径/`file://`；Android 文件预览与定位明确不支持，Host 内容传输未开放。回归覆盖 actionRequired、Mac 输出提示、同机 QR 限制提示和登出权限。全量 Flutter 161 项通过、analyze 无问题、Android arm64 与 macOS Debug 构建通过；LGE AN10 Android 15/API 35/4 KB 真机安装启动正常，MainActivity resumed，最近 300 条日志无崩溃。未在本轮用真实账号完成 production WSS 登录、搜索或实际听音，也无 16 KB 真机；当前二维码要求另一台设备扫码，同机替代流程留给 A7 重新设计。详情见 [A6.4 Android 网易云 Host 账号](android-a5-host-design.md#a64-android-网易云-host-账号进度2026-11-14)。
- [x] A6.5 终端复用现有 PTY 事件契约，并以 `TerminalPage` 为初始界面；增加 Ctrl、Esc、Tab、四向键、独立中断和横向工具栏；提供有选择复制与显式粘贴，剪贴板传输限制 256 KiB。输出、尺寸同步或输入失败及 PTY 流结束时转为只读并尽力关闭会话；断线后保留已有输出。4 个 widget 用例覆盖控制字符、按键序列、中断、方向变化时的 PTY 尺寸、375×812 深色/1.8 倍文字、844×390 横屏、复制/粘贴/超限拒绝、流结束、写入失败及销毁清理。全量 Flutter 165 项通过，analyze 无问题，Android arm64 与 macOS Debug 构建通过；LGE AN10 / Android 15 / API 35 / 4 KB 真机更新安装、启动，MainActivity resumed，最近 300 条 AndroidRuntime/Flutter 错误日志为空；Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。未在 production WSS 远程 PTY 上进行真实 Host CLI 交互，未手工验收 Android 系统 IME 的具体键盘布局，也没有 16 KB 真机；静态对齐不替代 16 KB 设备运行验收。A7 可重组手机终端界面；本地 JS 可用不意味着本地 TUI 可用。

**交付物：**Android 上统一展示手机与 Host 连接的功能包。**通过门槛：**真机可调用本地 HTTP MCP、Host 普通 CLI/TUI/stdio MCP；向导、账号、取消、断线、重连和执行位置正确；若 A4 未通过，本地 CLI 不可选。

### A7：按使用场景设计 Flutter 手机界面

**依赖：**A7.1 的手机场景研究与流程设计可在 A1 后启动；完整界面实施和验收依赖 A2、A6，本地音乐分支还依赖 A4 的单独验证。

- [x] A7.1 从手机任务绘制功能查找/调用、添加/测试连接、活动摘要与重新打开、Host 终端和网易云播放流程；明确四项手机主导航、页面层级、执行端、网络依赖、失败恢复、活动结果不持久化边界及窄屏/大屏/IME 行为。建议手机默认进入跨来源“功能”，连接详情承载特定 CLI/MCP/网易云体验；Mac 桌面 shell 保持现状。完整流程图、导航图、执行端表、线框和 A7.2–A7.6 交接见 [Android 移动场景与流程（A7.1）](android-mobile-experience.md)。
- [x] A7.2 在 Flutter 内实现手机专用的导航和页面组合：功能、连接、活动、设置四项主导航；手机默认进入跨来源功能工作台；连接详情走独立返回栈，网易云连接进入专属播放器。`<600 dp` 使用底部导航，`600–839 dp` 使用 NavigationRail，`≥840 dp` 扩展 Rail；IME 弹出时隐藏底部导航和迷你播放器。共享领域模型、RuntimePort 与能力页面，macOS 原桌面导航、连接首页和侧栏保持原状。验收：Flutter 全量 168 项通过、analyze 无问题、Android arm64 与 macOS Debug 构建通过；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机安装启动，MainActivity 可见且 APK `zipalign -P 16` 检查通过。没有 16 KB 实体设备；本轮未连接 production WSS Host，端到端远程连接流程留待后续阶段。
- [x] A7.3 重组手机连接向导：第一步选择执行设备，第二步在表单内确认适配器、目标和对应字段，再预检/保存；目标不可用时解释恢复方式。必填项、URL、Host opaque 程序引用和 JSON 参数在字段附近给出校验；检查结果明确标注“已通过 / 待完成 / 未通过”，`actionRequired` 不呈现为完成。IME 下测试/保存固定可达，关闭入口保留；测试时可返回并清理草稿，保存中拦截系统返回，保存结果未知不自动重试。Android 不展示本机程序路径选择器，Host 文件与命令查找仍由 Mac 运行端处理。验收：Flutter 全量 172 项通过、analyze 无问题、Android arm64 与 macOS Debug 构建通过；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机实际走通目标选择、配置页、空表单校验与系统 IME，测试/保存操作在键盘上方可见，返回后回到连接页。没有 16 KB 实体设备；本轮未连接 production WSS Host。
- [x] A7.4 实现手机调用与结果流程：常驻显示来源、执行端和权限；运行期间锁定参数并提供进度、取消与活动恢复；复杂 JSON 可格式化/展开，长输出有界预览并可查看/复制全文；密码字段与常见 CLI 密钥参数脱敏；未知结果明确要求先查活动，不自动重跑；错误提供按类型的恢复建议；Host 终端显示执行端/权限并隐藏常见密钥参数。定向调用、表单、活动、终端 Widget 测试和 analyze 通过；Android arm64 Debug APK、macOS Debug app、`zipalign -c -P 16 4` 通过；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机安装启动，确认手机活动页与运行状态筛选可见。未连接 production WSS，未在实体设备完成实际调用/终端/IME 交互；没有 16 KB 真机，静态对齐不等于 16 KB 系统运行验收。
- [x] A7.5 按手机播放场景适配播放器与迷你播放器：`<600 dp` 时迷你栏分为曲目/来源与主控制两行，将停止/刷新收进菜单，提供返回完整播放器入口；Host 输出位置在完整播放器显示“声音由配对 Mac 输出”，迷你栏用“Mac 输出”短标签；IME 出现时隐藏迷你栏，音乐页搜索滚动到键盘上方。桌面宽度保留直接控制布局。定向音乐与手机导航测试、全量 Flutter 185 项、analyze、Android arm64/macOS Debug 构建和 Build Tools 36.0.0 `zipalign -c -P 16 4` 检查通过；LGE AN10 Android 15/API 35/arm64/4 KB 真机更新安装启动成功。设备无 Host/真实账号，因此未验收远程实际播放和音频输出；手机本地音频仍不开放，16 KB 设备运行未验收。
- [ ] A7.6 手机界面与运行态验收矩阵（divider resize 实机验证通过；短窗离线 Widget（CLI 与 HTTP-only、resize，3/3）通过；新增工作台至 HTTP MCP 配置/测试/保存流程后整文件 4/4 通过；短窗真机内容区滚动与回顶通过（未点击按钮）；production WSS 矩阵及总体验收仍未完成；无障碍专项按用户决定排除）；无障碍/TalkBack 专项测试按用户 2026-11-20 的决定不纳入本版本范围。长连接名、复杂对象/数组/枚举 schema、中英文、错误 Token、Host 离线、Host CLI/Node 缺失及大输出均有运行时或界面错误态覆盖；两种主题 × 320/393/700/900 dp 与横屏 844×390 dp 的布局矩阵通过。此前浅深色正文对比度核对仅为历史记录，不构成当前验收门槛。全量 Flutter 189 项、analyze、Android arm64/macOS Debug 构建、APK `zipalign -c -P 16 4` 与 LGE AN10 Android 15/API 35/arm64/4 KB 真机启动、连接设备选择、HTTP MCP 配置及输入操作走查通过；系统字体和主题截图记录见[手机体验验收记录](android-mobile-experience.md)与 `docs/screenshots/android-a7.6/`。过往语义与触控自动化检查仅作历史记录，不构成本版门槛，也未进行实体读屏验收。2026-12-03 新增回环 TLS/WSS fixture：真实 HostRuntimeRpcDispatcher、AndroidHostManager 与 AndroidRuntimePort 覆盖 Host 授权拒绝（Host runtime 未执行）、Host 断线预检（run.invoke 未派发）及 fake runtime 的 executableMissing run.event；android_host_setup_wss_e2e_test.dart 整文件 7/7 通过，定向 analyze 无问题。该 fixture 不运行实际 Node/CLI、不启动 production Host，也不生成设备截图；生产 Host 下真实错误 Token、离线、Node 缺失流程及截图仍待完成。2026-12-02 LGE AN10 / Android 15 / API 35 的 ActivityTaskManager 曾报告 task mode 3（AOSP 定义的分屏主容器）与 bounds `[138,578][1449,2718]`；后续尝试 Recents 自由窗、卡片上拖、底边手势和侧边栏仍未形成稳定的双应用会话，底部左侧边缘内滑仅打开 HONOR 服务中心推荐页，系统设置中的 `multiwindow` 搜索无结果，且未找到指南所述“辅助功能 > 智慧多窗”开关入口。尝试直接启动其设置 Intent 时受厂商签名权限限制，未绕过。强制启动分屏的 shell 调用则触发厂商系统类型转换异常。上述内容记录了早期未能建立稳定分屏的尝试；随后用户手动开启稳定分屏并完成 divider resize：LGE-AN10 / Android 15 / API 35，物理 1312×2848、density 476；Aggregate task 47407 从约 1417px 高调整到 1653px，News task 47381 上边界移动到 y=1667，两个 task 始终 visible/multi-window，恢复比例后 News 起始 y=1462。基线首屏未显示空状态，较高窗口截图显示空状态；源码确认其位于可滚动工作台的搜索/筛选内容之后。新增 [短窗 Widget 测试](../app/test/android_workspace_short_pane_test.dart)，以 1312×1417 物理视口、DPR 2.976、顶部 viewPadding 模拟设为 141px 物理高度（Android statusBars frame；DPR 2.976 折算 47.38dp；Flutter MediaQuery 实际 inset 未读回）、64dp AppBar 和 80dp NavigationBar 覆盖默认 runtime 的 CLI 空状态与 `RuntimeFeatures.httpOnly` 空状态；HTTP-only 场景断言精确文案、按钮滚入视口和 `ConnectionKind.mcpHttp` 回调，该测试文件最初 3/3 通过；补加配置流程后全文件 4/4 通过；1653px 增高用例在 141px statusBars frame 模拟、初始 offset=0 下仍只显示空状态文案开始进入视口、下缘超出；该 Widget 结果不解释截图中完整文案，也不代替 HONOR 真机手势。随后复核本线程原始执行日志，确认 2026-12-02 17:59:49 的内容区手势 `adb shell input swipe 656 1120 656 500 650` 退出码 0，17:59:50 截图成功；18:00:02 的反向回顶手势 `656 500 → 656 1120` 与 18:00:03 截图也均退出码 0。已归档的两张 1312×1417 裁剪图显示 HTTP-only 空状态/按钮进入短窗视口及随后恢复标题/搜索/筛选。此前“手势未执行”的结论与原始执行 trace 冲突，现由同一会话的命令状态和连续截图更正；这通过短窗真机滚动与回顶子项，但没有点击按钮，也不能把 resize 截图差异单独归因于 divider resize。A7.6 总体验收仍待 production WSS Host 下真实错误 Token、Host 离线、Node 不可用等端到端情景及截图补齐；详见[手机体验记录](android-mobile-experience.md)。
  - ADB 恢复后的首次复试未建立稳定分屏：全屏打开 Aggregate 后，最近任务页可见应用卡片，但右边缘内滑没有出现智慧多窗栏；该次已恢复 Home，未改应用/设备设置或数据。此前曾有一条“指定内容区手势未执行”的中间更正，援引 ADB `no devices/emulators found` 及固定导航栏手势记录；2026-12-03 复核本线程原始执行记录后，确认精确的 y=1120→500 上滑和反向回顶命令都已退出码 0，裁剪截图与滚动前后状态吻合，故短窗真机滚动/回顶子项现已通过。先前 y=1250/1300 的导航栏手势仍不作内容滚动证据。两张裁剪图见[空状态画面](screenshots/android-a7.6/11-short-pane-empty-state-visible.png)与[顶部画面](screenshots/android-a7.6/12-short-pane-restored-to-top.png)；按钮未点击。原始日志与其余边界见本节末尾的后续执行日志复核。A7.6 总体验收仍待 production WSS Host 下真实错误/运行态全流程及截图，详见[实机记录](android-mobile-experience.md)。2026-12-02 18:48 重跑调用页 Widget 文件，9 项非无障碍回归通过；整文件运行还意外包含一个正文对比度专项，该项按用户决定排除，不计入本版验收且不再运行。

- 2026-12-03 A7.6 补测：短窗 Widget 测试 `android_workspace_short_pane_test.dart` 3/3 通过，覆盖 CLI 与 HTTP-only 空状态滚动点击及 1653px 增高视口的部分可见性；HONOR 最近任务“启动悬浮窗”入口拖至上半屏仍为 freeform，最大化后 Aggregate task 47418 恢复全屏并释放设备。未触碰 News 协议、未修改设置或应用数据。短窗真机内容区滚动与回顶子项已由 2026-12-03 原始执行日志复核为通过；A7.6 整体验收仍开放，production WSS 错误矩阵未完成，详细边界见[手机体验记录](android-mobile-experience.md)。
- 2026-12-03 A7.6 底边短程停留复试：Aggregate 功能页从底边中心 `DOWN(656,2835) → MOVE(656,2580)` 停留 700ms 后 `UP`，进入 HONOR 最近任务卡片视图而未显示可确认的分屏提示或形成双应用会话。通过 BACK 返回 Launcher 后重新将原 Aggregate task 47418 置前，恢复功能页。未操作任何 Recent 卡片图标、未启动第二应用、未更改协议/设置/应用数据；含其他应用预览的截图留在 `/private/tmp` 未入库。该轨迹只说明本次进入 Recent，不证明设备或应用不支持分屏；A7.6 稳定分屏短窗滚动及 production WSS 错误矩阵仍开放，详见[手机体验记录](android-mobile-experience.md)。

**交付物：**手机场景流程图、Flutter 手机界面与必要的共享组件、截图和真机操作记录。**通过门槛：**快速调用、连接设置、结果查看及已开放的 Host/播放流程在真机可完成；常用操作单手触控可达，关键操作在输入法上方保持可见，界面清楚显示执行设备和检查状态；Mac 回归截图与操作无明显退化。

### A8：稳定性、发布与文档

**依赖：**A7；发布声明只能包含已过门槛的能力。

- [x] A8.1 跑公共契约测试、Widget 测试、Android 构建、macOS 回归；在 LGE AN10 真机完成 versionCode 8→9 覆盖升级、进程强停/冷启动、清除数据/首次启动；用无凭证旧版连接记录验证 Android Runtime 读取缺少 `executionTarget` 的数据，现有契约测试确认默认迁移到设备端。15 项契约/领域/连接器/Runtime 测试、189 项 Widget 测试、analyze、边界检查、Android arm64/macOS Debug 构建和 APK `zipalign -P 16` 均通过。限制：真机原有配置为空，迁移使用合成记录；未重启整台设备。全量 `tool/check.sh` 的格式步骤会触及当前未提交主题切换文件，故拆开运行剩余门禁，跟踪中的 Dart 源格式检查通过。
- [x] A8.2 覆盖 arm64 目标 ABI、4 KB 真机与 16 KB 静态兼容性、Node 长后台/崩溃恢复、Wi‑Fi 断开/恢复、Host 离线/撤销测试、凭证与运行资源清理、大结果处理。普通 arm64 APK 的 7 个 `.so` 与固定 Node Debug 探针 APK 的 10 个 `.so` 均通过 NDK `llvm-readelf` 的 16 KB `LOAD`/GNU_RELRO 检查及 Build Tools `zipalign -P 16`；LGE AN10 上真实 4 KB 页，真实 16 KB 系统运行仍待设备。70 秒 Node 请求在 HOME 后运行并于 60 秒后回前台成功；Wi‑Fi 下本机 MCP 服务断线后恢复并再次调用成功。Host 退出/撤销由 Android 运行时与 WSS/配对测试覆盖，未连接 production Host。
- [x] A8.3 覆盖连接向导草稿过期/重复保存/进程被杀、Host 撤权、文档 URI 授权及 profile 清理。LGE AN10 上选择系统文档后只把 ≤32 KiB 内容读入内存；无持久 URI grant、Android app cache 无测试内容副本。强停仍持有未保存 HTTP MCP 草稿的进程后，应用私有目录没有 `connections.json` 或 profile 文件。自动化验证 Host 撤权不回落到手机执行、Android 拒绝 Mac `profileId`/Host 目标落为本机配置；Mac NCM 连接删除后 profile 目录与测试密钥文件清理。200 项 Flutter 测试、15 项共享包测试、analyze、公共层边界、Android arm64/macOS Debug 构建通过。限制：本阶段未连接 production Mac Host；Host 撤权由协议/WSS 测试和 Android Runtime fake 覆盖。受控杀进程测试按设计被 ADB 强停，测试进程报告未完成；强停前后私有存储检查通过。
- [x] A8.4 已审查原生库与 npm 版本/许可证/漏洞、密钥与日志、动态代码分发政策、APK/AAB 体积、构建和签名边界。修复非回环 HTTP、MCP 响应资源上限及 Host 不存在草稿 discard 账本放大；Host 全局账本仍有 10,000 条/4 MiB 上限，并在验收文档定义人工恢复步骤（未做生产演练）；新增临时账本容量单测验证满额拒绝不改写原账本及重启时 `started`→`outcomeUnknown`。Release 注册表用 release-only no-op integration_test 插件修复，APK/AAB 构建成功并保持未签名；Bundletool 1.18.3 validate、APK zipalign 与 APK/AAB 7 个 arm64 原生库 ELF 16 KB 静态对齐通过。后续增加 Android 全局 16 项 MCP POST 上限，MCP 请求 deadline 超时会中止 HTTP 请求并关闭会话；Stream/并发/取消回归测试覆盖这些边界。LGE AN10 真机 Android HTTP MCP 集成文件现有 5 项（含外部 HTTPS）全部通过；外部用例连接公开只读 Bommel Bot MCP 的 `get_site_info`，未启用 Wi-Fi 切换，也不代表生产服务验收。Flutter 全量 211 项、analyze、格式/边界/共享包门禁通过。Codex Security 原差异审查为 0 项可报告漏洞但 coverage partial；Host 管理员账本恢复流程尚未实机演练。无正式签名、16 KB 真机或 production Host/音乐闭环；Node 24.22.1-0 仍为预发布 fork，`a4-ncm` 样本 npm audit 有 8 条 advisory 且不进入主 App Release。详见 [A8 验收记录](android-a8-acceptance.md)。
- [x] A8.5 新增 [Android 内部测试指南](android-user-guide.md)，并更新[故障排查](troubleshooting.md#android-内部测试)；记录 Android 手机能力、Mac Host 配对、Debug 安装、各能力执行位置、网易云 Mac 音频输出和 A8 实测/未测边界。当前无正式 Android 发布包，文档不能视为发布声明。

  - 2026-11-17 当前主线 Release 构建复验：在 `ea23879034fa8c7bd2a81ff45a98c966f818f152` 重建 arm64 APK/AAB；Bundletool 1.18.3 `validate`、AAB `PAGE_ALIGNMENT_16K`、APK `zipalign -P 16` 与两种产物内 7 个原生 ELF 的 16 KB `PT_LOAD` 对齐均通过。APK/AAB 未签名且不含 Node/npm；未安装运行。尺寸、哈希与签名结果见 [A8 验收记录](android-a8-acceptance.md#2026-11-17-当前主线-release-构建复验)。
  - 2026-11-18 基于 `34d9c9e` 及本轮共享主题修复重新构建 arm64 Release APK/AAB。APK 27,708,052 bytes、AAB 25,481,449 bytes；7 个 arm64 ELF 的 16 KB `PT_LOAD` 对齐、APK zipalign、Bundletool validate 与 `PAGE_ALIGNMENT_16K` 均通过，产物未签名且不含 Node/npm。全量 Flutter 316 项通过、analyze 无问题。ADB 列表为空，未运行新包；缺少 16 KB 真机与正式签名仍是 A8 发布门槛。详细哈希和主题对比度修复见 [A8 验收记录](android-a8-acceptance.md#2026-11-18-当前主线-release-与主题对比回归)。
  - 2026-11-18 当前工作树再构建 arm64 Release APK/AAB：APK 27,779,264 bytes（`3d46271c…c825ec2`），AAB 25,521,790 bytes（`2fe1f90d…e5858f`）；两包各有 7 个 arm64 ELF，`PT_LOAD` 16 KB 对齐、APK zipalign、Bundletool 1.18.3 `validate` 与 `PAGE_ALIGNMENT_16K` 通过。APK/AAB 均未签名且不含 Node/npm；未安装 Release 包。当前工作树全量 Flutter 316 项通过，4 KB 真机隔离 runner 另见 A5.5 记录。详细结果见 [A8 当前工作树 Release 检查](android-a8-acceptance.md#2026-11-18-current-worktree-android-release-rebuild-and-static-checks)。正式签名、16 KB 真机和 production Host/音乐仍是分发门槛。
  - 2026-11-18 在 detached worktree 临时构建 `.integration`、Android Debug 测试签名的 arm64 Release APK；`apksigner` v2、`zipalign -P 16` 通过，并在 LGE AN10 / Android 15 / 4 KB 真机安装、冷启动到 resumed MainActivity 后卸载清理。此项仅补充 test-signed Release 冷启动证据，正式签名、16 KB 真机、Node/npm 资格与 production Host/音乐门槛仍开放；详见 [A8 验收记录](android-a8-acceptance.md#2026-11-18-isolated-test-signed-release-smoke-on-4-kb-hardware)。

  - 2026-11-18 当前主线 Release 首次隔离启动时，Activity 退出且进程消失。随后读取 crash buffer 发现两次原生 `SIGSEGV`：`libdartjni.so` 的 `FindClass` 路径报告 `JNI is not initialized`；原记录只检查 AndroidRuntime buffer，已在 [A8 验收记录](android-a8-acceptance.md#2026-11-18-android-release-startup-sigsegv-correction-and-recheck)更正。
  - 2026-11-18 修复启动存储目录查询：Android 通过项目自有 MethodChannel 返回 `Context.filesDir`，避免 bootstrap 期间首次触发 `path_provider_android` JNI 调用。Flutter 全量 320 项通过，`flutter analyze --no-pub` 无问题，Release APK/AAB 重建及 16 KB 静态 LOAD/zipalign/Bundletool 检查通过。LGE AN10 / Android 15 / 4 KB 实体机上的 test-signed `.integration` Release 冷启动连续 3 次通过，进程存活且 MainActivity resumed，隔离包每次均卸载；普通 Aggregate 保留安装。A8 的 4 KB 冷启动项通过，正式签名、16 KB 真机与 production Host/music 验收仍开放，详见 [冷启动修复与复验](android-a8-acceptance.md#2026-11-18-android-release-startup-sigsegv-correction-and-recheck)。

  - 2026-11-19 当前主线 Release arm64 APK/AAB 重建：APK 27,713,728 bytes（`e89b25d4…eeaffe1`），AAB 25,471,282 bytes（`8b5d9160…c51c00`）；两者各 7 个 arm64 原生库，21 个 `PT_LOAD` 通过 16 KB ELF 对齐，APK zipalign、Bundletool 1.18.3 `validate` 与 `PAGE_ALIGNMENT_16K` 通过。产物未签名、不含 Node/npm、未安装运行；ADB 无设备。正式签名、16 KB 真机和 production Host/音乐端到端仍开放。详见 [当前主线 Release 静态门禁](android-a8-acceptance.md#2026-11-19-当前主线-release-重建与静态门禁)。

  - 2026-11-20 `fbe9fce` 当前主线 Release 干净工作树重建：arm64 APK/AAB 均构建成功，Bundletool 1.18.3 validate、AAB `PAGE_ALIGNMENT_16K`、APK zipalign 和 21 个 ELF `PT_LOAD` 的 16 KB 静态对齐通过；未签名、未安装运行。哈希及精确范围见 [A8 Release 静态复验](android-a8-acceptance.md#2026-11-20-fbe9fce-主线-release-apkaab-静态复验)。正式签名、16 KB 真机和 production Host/音乐闭环继续开放。

  - 2026-11-20 `fbe9fce` test-signed `.integration` Release 在 LGE AN10 4 KB 真机冷启动复核：一次初次检查未看到 MainActivity resumed，随后受控观察与官方 runner 连续 3 次通过；未找到 crash-buffer 记录，初次瞬时偏差原因未知。只补充 4 KB 测试签名运行证据，不代表正式签名/16 KB 系统通过；详情见 [A8 Release 4 KB 冷启动复核](android-a8-acceptance.md#2026-11-20-fbe9fce-test-signed-release-4-kb-cold-start-recheck)。

  - 2026-11-20 `6507c92` 当前主线产品 Release APK/AAB 在干净 worktree 重建，analyze、zipalign、Bundletool `PAGE_ALIGNMENT_16K` 和 21 个 ELF LOAD 静态对齐通过；产物未签名且未安装。随后基于文档提交 `df0ddfd` 的同一应用源码，隔离 `.integration` test-signed Release 在 LGE AN10 4 KB 真机冷启动通过（`LaunchState: COLD`，进程存活、MainActivity resumed）；runner 卸载隔离包并保留普通包。此项不代表正式签名或 16 KB 系统运行通过；哈希和范围见 [当前 Release 静态复建](android-a8-acceptance.md#2026-11-20-6507c92-当前提交-release-apkaab-静态复建)及 [当前提交 4 KB 冷启动](android-a8-acceptance.md#2026-11-20-df0ddfd-当前提交-test-signed-release-4-kb-冷启动)。无障碍/TalkBack 测试按用户决定排除。
  - 2026-11-20 当前 HEAD `86aab89`（含 `3dc5dac` 连接/活动 UI 更新）重新构建 arm64 Release APK/AAB；动作编辑器几何 1 项、Host CLI/动作保存与取消 3 项、activity page 7 项、connections page lazy-list 4 项功能测试通过，`analyze`、zipalign、Bundletool `PAGE_ALIGNMENT_16K` 与 21 个 ELF LOAD 静态对齐通过。产品工件 unsigned。隔离 `.integration` Release 最初两次未观察到 MainActivity resumed（当时设备 asleep/Keyguard 显示）；随后相同 test-signed APK 在设备 Awake、Keyguard `showing=false` 时重跑，`LaunchState: COLD`、MainActivity resumed 且进程存活，故当前 UI 源码 4 KB 真机冷启动已通过。详情见 [当前 UI 提交后的 Release 复建与 4 KB 冷启动检查](android-a8-acceptance.md#2026-11-20-当前-ui-提交后的-release-复建与-4-kb-冷启动检查)及 [4 KB 冷启动补验](android-a8-acceptance.md#2026-11-20-当前-ui-提交后的-4-kb-release-冷启动补验)。未运行无障碍测试；正式签名、16 KB 真机和 production Host/音乐仍未验收。
  - 2026-11-20 在当前应用代码（`86aab89`；本次检验提交 `4c76011` 仅更改文档）上，以隔离 `.integration` Debug 包重跑 `android_http_mcp_test.dart`；使用公开只读 HTTPS MCP endpoint 验证 setup、保存、能力发现和 `get_site_info` 调用，整文件 5 项通过。普通 Aggregate 包测试前后均未安装，隔离 `.integration` 包测试后清理，ADB reverse 为空。未设置 `A2_WIFI_SWITCH_TEST`，不覆盖 Wi-Fi 切换/恢复；不代表生产服务验收。详见 [A8 当前 UI 提交后的 Release/HTTPS 复验](android-a8-acceptance.md#2026-11-20-当前-ui-提交后的-https-mcp-集成复验)。
  - 2026-11-20 Host operation ledger 单测新增临时文件容量保护场景（`maxEntries=1`）：满额后 `operationLedgerFull` 拒绝第二 mutation 且账本内容不变；重开后保留原操作为 `outcomeUnknown`，不生成拒绝操作。`host_rpc_protocol_test.dart` 全文件 22 项通过。该测试不演练生产 Host 管理员撤权/换钥/归档流程；详见 [A8 ledger 容量保护单测](android-a8-acceptance.md#2026-11-20-host-operation-ledger-容量保护单测)。

**交付物：**A8 验收记录、能力/限制说明和用户/故障指南已完成；Release APK/AAB 可构建但未签名，不是分发候选包。**阶段状态：**A8.4 安全缓解与构建检查完成，A8.5 文档完成；2026-11-27 在 HEAD `ae407a8` 的隔离干净 worktree 按提交锁文件重建，APK/AAB 静态门禁与 LGE AN10 4 KB test-signed 冷启动均通过；66 个非无障碍 app 测试文件中 376 项通过、7 项 Mac Host/macOS UI 测试失败，详情见 [A8 验收记录](android-a8-acceptance.md#2026-11-27-committed-lock-release-build-4-kb-cold-start-and-app-test-status)。Android 分发验收仍等正式签名、16 KB 实机和 production Host/音乐端到端验证；Mac 测试失败也需复核；未通过的 npm/CLI/本地播放能力不进入发布说明或可操作入口。

- 2026-12-02 当前 HEAD `ff9bfa5` 重新构建 arm64 Release APK/AAB：APK `e6cdbf07…c3606c9b`（27,847,624 bytes），AAB `8410416a…14e365a`（25,581,029 bytes）。以提交锁文件恢复依赖后，`flutter analyze --no-pub lib`、APK `zipalign -P 16`、Bundletool 1.18.3 validate / `PAGE_ALIGNMENT_16K`、ZIP CRC 和两包 20 个 ELF `PT_LOAD` 的 16 KB 静态对齐均通过；两包各含相同的 7 个 arm64 DSO，不含 Node/npm。该构建未签名，未安装或访问设备、Host、Keychain；正式签名与 16 KB 真机仍开放。详见 [当前 HEAD A8 Release 复验](android-a8-acceptance.md#2026-12-02-current-head-ff9bfa5-a8-arm64-release-rebuild-and-16-kb-static-recheck)。
- 2026-12-02 在同一当前产品输入上继续执行 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 隔离 Release 冷启动：`.integration` 测试签名 APK v2 校验、APK 16 KB zipalign、7 个 arm64 DSO/20 个 `PT_LOAD` 静态对齐通过；runner `Status: ok`、`LaunchState: COLD`、耗时 1815 ms。runner 只卸载隔离包，普通 Aggregate 进程保留，原 News task 47386 恢复，ADB reverse 为空、LockTask 为 NONE。此结果补齐当前源码的 4 KB Release 冷启动；正式产品签名和 16 KB 真机仍开放。详见 [当前 HEAD 4 KB Release 冷启动](android-a8-acceptance.md#2026-12-02-current-head-9d5a443-isolated-release-4-kb-cold-start-recheck)。

## 5. UI 验收矩阵

| 场景 | 重点 | 首次检查阶段 | 最终验收 |
| --- | --- | --- | --- |
| 快速调用功能 | 从手机入口找到功能、确认执行设备、填写参数、查看结果 | A2/A6 | A7 |
| 运行与恢复 | 进度、长结果、失败后的重试、活动恢复 | A2/A6 | A7/A8 |
| 窄屏竖屏 / 横屏 | 连接切换、导航、全局搜索、返回 | A1 | A7 |
| 连接向导 | 执行设备先选、字段与文件来源正确、测试/保存/丢弃、`actionRequired` | A1/A2 | A7/A8 |
| 大屏 / 分屏 | 侧栏、表单与结果并列、窗口变化 | A1 | A7 |
| 输入法和手势导航 | 表单提交、终端输入、迷你播放器不遮挡 | A1/A6 | A7 |
| 长文本与复杂数据 | 路径、MCP schema、JSON、大输出不溢出 | A2 | A7 |
| 无障碍专项测试 | 不列入本版本验收范围（用户决定于 2026-11-20 确认） | — | — |
| 离线与故障 | Host 离线、Node 失败、权限拒绝、结果未知 | A2/A6 | A8 |

当前 `AppShell` 有 760 逻辑像素抽屉断点，`TerminalPage` 已复用 `terminal_view`；这只是 A1 技术起点。Android 的页面结构、导航方式、断点和终端输入控件须由手机任务与真机交互决定，不能仅用桌面窄窗口截图验收。

## 6. Skillpilot 结果如何取舍

本次修订重新调用 Skillpilot `plan`（review、security、docs、design、testing、strategy）。它推荐 CodeRabbit、Semgrep、Context7 作为可选工具；均未安装，项目现有测试与源码核对优先。它的 UI/测试清单里“真实设备、表单状态、秘密不入库、失败路径、能力回归”可用于 A1/A2/A7/A8。返回的 React/CSS 组件、Playwright 浏览器测试、Stripe、Vercel 和商业分析是通用模板，不适用于此 Flutter/Android 工程；无需其 `TWENTY_FIRST_API_KEY`。完整可执行的阶段任务、依赖和门槛以本文件 A0–A8 为准。

## 依据与待验证事实

- 当前源码：`app/lib/main.dart`、`app/lib/platform/macos/mac_runtime.dart`、`app/lib/features/connections/connection_setup_dialog.dart`、`app/lib/features/connections/connections_page.dart`、`app/lib/app/app_shell.dart`、`app/lib/features/invocation/terminal_page.dart`、`packages/aggregate_contracts/lib/src/connection_setup.dart`、`packages/aggregate_contracts/lib/src/runtime_port.dart`；历史阶段见[公共层准备](phase4-common-layer.md)。
- [nodejs-mobile 官方仓库与发布包](https://github.com/nodejs-mobile/nodejs-mobile)、[官方 FAQ](https://github.com/nodejs-mobile/nodejs-mobile/blob/main/doc_mobile/FAQ.md)、[Android JNI 示例](https://github.com/JaneaSystems/nodejs-mobile-samples/blob/master/android/native-gradle/README.md)。
- [Android 10 可执行文件限制](https://developer.android.com/about/versions/10/behavior-changes-10)、[16 KB 页要求](https://developer.android.com/guide/practices/page-sizes)、[动态代码加载建议](https://developer.android.com/privacy-and-security/risks/dynamic-code-loading)、[Google Play 开发者政策](https://support.google.com/googleplay/android-developer/answer/18265346)。
- [Node.js 版本维护状态](https://nodejs.org/en/about/previous-releases)、[Flutter 自适应布局](https://docs.flutter.dev/ui/adaptive-responsive/general)、[Media3 后台播放](https://developer.android.com/media/media3/session/background-playback)、[flutter_pty2 支持情况](https://pub.dev/packages/flutter_pty2)。
- [网易云 CLI npm 包](https://www.npmjs.com/package/%40music163/ncm-cli)的发布版本/依赖来自 npm registry 元数据，Android 行为按 2026-11-13 的 LGE AN10 真机固定样本记录于 [A4 实验记录](android-a4-progress.md)；不外推到其他设备、ABI、Node 构建或 16 KB 页。


## 2026-11-23 验收增量

- **A3.6 minSdk 24 native imports 静态补验（19:34，符号版本续核 19:46）：**在精确 Node 24.22.3-0 候选 APK/AAB 上，NDK r28c API-24 系统 stubs 与三条打包 ELF 的递归 `DT_NEEDED` 闭包中，895 个非空 undefined dynamic-symbol 条目零缺失 strong import，695 个带版本的导入均按符号名和版本精确匹配；所需 `LIBC`/`LIBC_N` 版本命名空间在 API-24 stub 中存在。6 个 weak import 仍未解析；`getentropy` 在 API-24 stub 缺失、API 28 以 `LIBC_P` 导出，API-24 fallback 未运行。详见 [NodeProbe minSdk 24 dynamic symbol closure static check](android-a3-runtime-research.md#2026-11-23-nodeprobe-minsdk-24-dynamic-symbol-closure-static-check-1934-asiashanghai) 和 [API-24 ELF symbol-version follow-up](android-a3-runtime-research.md#2026-11-23-nodeprobe-api-24-elf-symbol-version-follow-up-1946-asiashanghai)。A3.6 仍因许可/SBOM、维护方发行、正式签名和 16 KB 真机门槛开放。
- **A5 用户最新网络反馈后的 TCP 路由核验（19:38）：**Mac `192.168.10.239/24` 与 LGE AN10 `192.168.8.7/24` 仍不同子网；双向 ICMP 各丢失 2/2。Mac 临时 listener 绑定 `192.168.10.239:47321` 后，Android 到该地址的 TCP 探针超时，listener 自动超时退出；当前无 Host listener。本轮未启动 Host、配对或执行 RPC。详见 [用户再次反馈网络一致后的只读连通性复核](android-a5-android-client.md#2026-11-23-用户再次反馈网络一致后的只读连通性复核1938-asiashanghai)。
- **A5 路由与过滤状态续核（19:57）：**Mac 与手机路由表都含指向对端网段的默认网关项，但不是同一 `/24`。当前双向 ICMP 各丢失 2/2；系统 Python 在 Mac `192.168.10.239:47321` 的临时 listener 未收到手机连接，手机 TCP 探针超时。macOS Application Firewall 显示 disabled，PF 状态因权限不足无法读取；因此记录端到端不可达，不推断过滤来源。listener 自动退出、`47321/47322` 无监听；未启动 Host、配对或 RPC。详见 [A5 路由与过滤状态续核](android-a5-android-client.md#2026-11-23-a5-路由与过滤状态续核1957-asiashanghai)。
- **A5.4 Mac Host TLS identity 当前 HEAD 复验：**隔离临时 macOS Keychain 下运行 `macos_host_tls_identity_test.dart`，退出码 0、1 项通过；身份稳定读取/轮换、配对签名校验、证书 pin WSS 回环及临时 grant 恢复均通过。测试后原 Keychain 默认项与搜索列表一致恢复，临时 Keychain 已删除。该证据不覆盖 production Host 对登录 Keychain 的访问、Android LAN/NSD/RPC 或正式 Release；此前登录 Keychain ACL 提示状态仍未知。详见 [A5.4 Mac Host TLS identity isolated integration rerun](android-a5-android-client.md#2026-11-23-a54-mac-host-tls-identity-isolated-integration-rerun-1917-asiashanghai)。
- **A5 隔离真机链路：**LGE AN10 实体设备使用 Android Keystore，经 USB ADB reverse 连接本机 loopback Host fixture；当前 setup/CLI/TUI/HTTP+stdio MCP/权限/断连重连集成 runner 通过。另有 1 项实体 Keystore 创建、签名、删除与隔离新身份轮换测试通过。fixture 使用隔离 MacRuntime/HOME 和假 Node/npm/mpv/ncm-cli，不访问生产 Host、钥匙串或音乐账号。测试包、临时 fixture 与 reverse 已清理，普通 Aggregate 包未操作。Mac `192.168.8.4/24` 与手机 `192.168.31.136/24` 仍不同网段，因此本轮不覆盖 production direct LAN/NSD；A5.4/A5.5 的真实生产验收仍开放。
- **A5 当前提交 production LAN / Bonjour / NSD 只读复验：**LGE AN10 `192.168.8.7/24` 与 Mac `192.168.8.4/24` 同网段。隔离 `.integration` Android Keystore 与当前 production Mac Host 完成确认码匹配、仅 `readConnections` 批准、真实 Bonjour/NSD 重连；`host.hello` 通过，`connection.list` 返回 1 项。Android runner 1 项通过；Mac Host helper 的业务断言、临时 grant 撤销（原 2 条 grant 保持不变）和 Host 停止均完成，但 Flutter teardown 报 `SemanticsHandle` 未释放而退出码为 1，不记为 Mac runner 全绿。详见 [当前提交 production Host LAN 与 NSD 只读复验](android-a5-android-client.md#2026-11-23-当前提交-production-host-lan-与-nsd-只读复验)。该项只补当前提交的 production direct LAN/NSD 最小只读链路。
- **A5.5 当前 HEAD 隔离真机业务夹具复验：**`python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360` 退出码 0；真实 Android Keystore + Mac loopback WSS 隔离夹具覆盖向导、普通 CLI、TUI、HTTP/stdio MCP、权限拒绝/确认、假音乐状态/登录失败、断连与自动/显式重连。测试经 USB ADB reverse，不依赖两端当前异网段，也不触碰 production Host/真实账号；隔离包和 reverse 已清理，普通包保留。详见 [当前 HEAD A5.5 隔离真机业务夹具复验](android-a5-android-client.md#2026-11-23-当前-head-a55-隔离真机业务夹具复验)。A5.5 production 业务仍开放。
- **A5 用户反馈网络一致后的最新实测：**Mac 与手机的当前地址已分属 `192.168.10.0/24`、`192.168.8.0/24`；普通 Android 客户端的配对申请超时，Host 没有待审批设备。重启 Host 刷新绑定后，Android 到新地址 `192.168.10.239:47321` 的 TCP 探测仍超时；本轮未完成配对认证、未批准或变更 grant、未执行 `host.hello`、`connection.list` 或业务 RPC。详见[最新网络回读](android-a5-android-client.md#2026-11-23-用户反馈网络一致后的最新实测)。历史同网段通过结果不被本轮覆盖。
- **A5 后续同网段 TCP 复验与设备连接中断：**17:25 时 Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网，手机 ping 与 TCP/47321 均成功；邀请未提交，未发生配对或 RPC。约 18:03 后 Mac 变为 `192.168.10.239/24`，18:09 的 USB ADB、ADB mDNS 均无设备，无法读取手机当前地址。Host 已停止且端口关闭；这只证明先前地址下的 TCP 可达，不证明当前 NSD/WSS、配对或 RPC 通过。详见 [A5 同网段 TCP 复验与配对中断](android-a5-android-client.md#2026-11-23-同网段-tcp-复验与配对中断)。
- **A5.4 普通包身份轮换：**在当前提交 `62a1ee5` 的普通 applicationId Debug 包中，LGE AN10 真实 Android Keystore 验证身份创建/签名/删除后重建；设置页取消不轮换，确认后 device ID 改变且新身份稳定，2 项 integration tests 通过。测试前无 Aggregate 包和 Host 记录；未连接 Host。普通 Debug 包已卸载。详见 [普通 Android 包 Keystore 身份轮换验收](android-a5-android-client.md#2026-11-23-普通-android-包-keystore-身份轮换验收a54)。该结果不覆盖正式签名 Release 权限或有既有配对记录时的清理。
- **A5.4 测试签名 Release LAN / NSD：**在普通 applicationId 的 arm64 Release probe APK 上用独立临时证书签名，`apksigner` v2/v3 验证通过；LGE AN10 上真实 Android Runtime 经 NSD/WSS 连接当前 Mac Host，断连后 NSD 重连，`host.hello` 和只读 `connection.list`（1 项）通过。Mac 仅授予 `readConnections`，测试 grant 已撤销且原有 grant 集合不变；Mac runner 与 Android probe 均通过。自定义 entrypoint 不启动产品主 UI，测试签名不代表正式签名。详见 [测试签名 Release 普通包 LAN 与 NSD 只读验收](android-a5-android-client.md#2026-11-23-测试签名-release-普通包-lan-与-nsd-只读验收a54)。
- **A5.4 CAMERA 真实拒绝：**普通 `applicationId` Debug 包在 LGE AN10 Android 15 上首次触发系统 CAMERA 弹窗并实际选择“禁止”；Package Manager `granted=false`、AppOps `ignore`，扫码 UI 显示 `permissionDenied` 和粘贴邀请回退。测试后已卸载，详见 [普通包名 Debug 真实 CAMERA 弹窗拒绝](android-a5-android-client.md#2026-11-23-普通包名-debug-真实-camera-弹窗拒绝)。
- **A7 当前 UI 前台 smoke：**2026-11-23 在 LGE-AN10 4 KB 真机以隔离 `.integration` Debug 包检查功能、连接、活动、设置/Mac Host 面板与连接向导；冷启动进入 resumed `MainActivity`，IME 打开时向导“测试连接”仍可见，空邀请显示校验错误。没有保存连接、请求配对、调用 RPC 或执行无障碍专项测试；隔离包已卸载，手机回到 Launcher。详细范围见 [A5 Android 客户端记录](android-a5-android-client.md#2026-11-23-lge-an10-前台-android-ui-smoke)。
- **A8 当前源码发布检查：**当前 HEAD `226c5b2` 的 arm64 Release APK/AAB 构建、Bundletool `validate`/`PAGE_ALIGNMENT_16K`、APK zipalign 与每个工件 7 个原生库的 21 个 ELF LOAD 段 16 KB 静态检查均通过。普通 applicationId 的测试签名 Release 在 LGE AN10 4 KB 真机冷启动产品 `MainActivity`，CAMERA 允许分支与通过 Package Manager 构造的 user-fixed 拒绝回退状态均通过；拒绝不是由弹窗点选验证。产品工件仍未正式签名。详见 [A8 验收记录](android-a8-acceptance.md)。
- **A8 当前 HEAD Release 静态复验：**HEAD `7e7add1` 重建的 APK/AAB 哈希与 `226c5b2` 已通过 4 KB 冷启动的工件完全一致；zipalign、42 个 ELF LOAD 段 16 KB 对齐、Bundletool 1.18.3 `validate`/`PAGE_ALIGNMENT_16K` 再次通过。构建 `--no-pub` 未改写用户 lockfile。此项复核静态工件同一性，不新增真机运行证据；正式签名和 16 KB 真机仍是发布门槛。详见 [A8 工件同一性复验](android-a8-acceptance.md#2026-11-23-当前-head-release-工件同一性复验)。
- **A3.6 `libnode.so` 许可候选推导：**依据静态链接 inventory 从 36 个有保留对象的归档中推导出 11 项组合表达式，排除 3 个零保留归档；候选表达式与证据边界见 [A3.6 运行时研究](android-a3-runtime-research.md)。由于当前工作区没有哈希匹配的 notice-updated APK/AAB，且 96 MB linker map 不在仓库中可供独立复核，未回写当前 CycloneDX BOM；三条 unresolved library、CycloneDX 1.6 自定义 LicenseRef 文本互操作、法律审查和 `composition.aggregate=incomplete` 状态保持不变。
- **A3.6 候选工件找回与复核：**在既有 detached worktree `/private/tmp/aggregate-nodeprobe-release-24.22.3-2026-11-19` 找回前述哈希匹配的 notice-updated APK/AAB；主 checkout 的 `app/build/nodeprobe` 中仍没有这两份文件。28 项许可资产、APK zipalign、Bundletool `PAGE_ALIGNMENT_16K`、11 个 ELF `PT_LOAD` 和两份 98 组件 BOM 的官方 schema 检查均通过；JNI bridge、复合 Node runtime、聚合 V8 三条许可候选仍 unresolved，BOM composition 仍 incomplete。旧记录中的“当前工作区没有”限定为主 checkout 输出目录；完整复核及限制见 [Detached NodeProbe 候选复核](android-a3-runtime-research.md#2026-11-23-detached-notice-updated-nodeprobe-candidate-recheck)。未做法律签字、产品签名或 16 KB 实机运行，A3.6 不关闭。
- **A3.6 当前 notice-updated 候选 4 KB 真机 smoke：**精确 APK 内容经临时测试签名后，在 LGE AN10 Android 15 / arm64 / 4 KB 真机冷启动通过；Node `v24.22.3`、mobile `24.22.3-0`、应用文件读写与本地 loopback HTTP 均通过。签名、APK zipalign、清理及前台恢复通过。此项不代表产品正式签名或 16 KB 运行；A3.6 许可、维护方发行、平台闭包和 16 KB 门槛仍开放。详见 [A3.6 notice-updated 候选真机 smoke](android-a3-runtime-research.md#2026-11-23-notice-updated-nodeprobe-release-apk-4-kb-device-smoke)。
- **A3.6 维护方发行状态复核：**截至 2026-11-23，nodejs-mobile 官方 Releases 页面 Latest 仍为 Node `18.20.4`（官方 Node 18 已 EOL）；已检查的 fogtape fork 最新 Node 24 预发布为基于 `24.22.1` 的 `v24.22.1-0`，Node 26 预发布为 `v26.12.1-0`。所查三个公开发行仓库均未找到匹配 Node `24.22.3` 的维护方 Android 包；JaneaSystems/nodejs-mobile 的 Latest 为 2021-08-16 的 `v0.3.3`（Node `12.19.0` / mobile `0.3.3`）。检查范围不代表所有第三方或分发渠道。未下载新制品、构建或运行设备测试；A3.6 的维护来源、许可/SBOM、法律审查及 16 KB 真机门槛仍开放。详见 [A3.6 上游发行状态复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-23-维护方发行复核)。
- **A3.6 JNI bridge 许可再核：**当前源码与 NodeProbe detached 候选中的 `node_probe.cpp` SHA-256 相同（`986ef089614486768f59b39d37c21dc0c19ddf77f266e1541d3645d2927796f3`）；仓库没有项目根或 app/android/nodebridge 许可文件，也没有 SPDX 头，唯一跟踪的 `packages/mcp_dart/LICENSE` 不覆盖该 JNI bridge。精确候选 APK/AAB BOM 仍有 JNI bridge、Node mobile runtime、V8 三个无 licenses 字段的 unresolved 组件，并标记 `composition.aggregate=incomplete`。未自行赋予许可；需先确立项目许可再进行法律审核。A3.6 保持开放，详见 [JNI bridge 许可复核](android-a3-license-source-followup-2026-11-20.md#2026-11-23-aggregate-nodeprobe-jni-bridge-repository-license-recheck)。
- **A3.6 当前候选静态复验（18:24）：**精确 Node 24.22.3-0 APK/AAB 哈希与已记录候选一致；APK zipalign、Bundletool 1.18.3 `validate`/`PAGE_ALIGNMENT_16K`、28 项许可资产哈希、两包 11 个 ELF LOAD 段 16 KB 对齐及 CycloneDX 1.6 schema 全通过。BOM 仍有三个 unresolved 许可行，故此项只关闭当前候选的静态工件复验，不关闭许可、签名、维护方发行、平台闭包或 16 KB 真机门槛。详见 [当前候选静态复验](android-a3-runtime-research.md#2026-11-23-current-nodeprobe-candidate-static-revalidation-1824-asiashanghai)。
- **A5 用户反馈网络一致后的实时预检：**当前手机 `192.168.31.136/24`（`ws-5g`），Mac `en0=192.168.8.4/24` 且 Wi-Fi 未关联；相互直连探测失败，Mac Host 端口无监听。本轮未启动 Host 或配对，故不记录为 production LAN 通过。详见 [A5 实时网络预检](android-a5-android-client.md#2026-11-23-用户反馈网络一致后的实时预检)。
- **A5 最新网络反馈后的再次复核（16:38 Asia/Shanghai）：**手机仍为 `192.168.31.136/24`，Mac `en0` 仍报告 `192.168.8.4/24` 且 Wi-Fi 未关联；Mac 路由走 `192.168.8.1`，手机直连网段为 `192.168.31.0/24`。Mac 到手机的 ICMP 与 `47321/TCP` 探测超时，Mac Host 端口无 listener。本轮未启动 Host、配对或调用 RPC；网络尚不可达，A5.4/A5.5 production LAN 验收继续开放。详见 [A5 客户端网络记录](android-a5-android-client.md)。
- **A5 16:50 网络复读：**Mac 全部硬件端口中只有 Wi-Fi `en0` 配置 IPv4 `192.168.8.4/24`，系统报告 Wi-Fi 未关联；LGE AN10 仍为 `192.168.31.136/24`。Mac 到手机的两次 ICMP 和 TCP/47321 再次超时。本轮未改变网络、启动 Host 或发起配对；production 网络验收仍需等直连恢复。详见 [A5 客户端网络记录](android-a5-android-client.md)。
- **A5 17:04 网络状态变化后的复核：**Mac `en0=192.168.10.239/24`、接口 active，macOS Wi-Fi 查询仍显示未关联；LGE AN10 `wlan0=192.168.31.136/24`。Mac 到手机的 ICMP 和 TCP/47321 超时，Mac Host 端口无 listener。本轮未改网络、启动 Host、配对或调用 RPC；production LAN 验收继续开放。详见 [A5 客户端网络记录](android-a5-android-client.md)。
- **A5 同网段直连只读复验（21:24）：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网段；隔离 `.integration` Debug runner 经短时邀请端点建立直接 WSS，验证码两端均为 `084241`，Mac 仅批准“读取连接”。认证完成，`host.hello` 成功；唯一后续 RPC `connection.list` 返回 1 条 CLI 连接、状态不可用。grant 已撤销，Mac Host 停止且端口无 listener，临时 Keychain 已删除并恢复原搜索列表/默认项，隔离包已卸载；普通包保留。没有使用 NSD、业务/写入 RPC、testnode 或无障碍测试。详见 [A5 Android 客户端记录](android-a5-android-client.md)。
- **A8 当前 HEAD Release 复建与 4 KB 冷启动（49c2e7a）：**主 App arm64 Release APK/AAB 重建通过，哈希与已通过静态门禁的先前工件一致；zipalign、APK/AAB 的 42 个 ELF LOAD 段、Bundletool `PAGE_ALIGNMENT_16K` 均复核通过。隔离 `.integration` test-signed Release 在 LGE AN10 4 KB 真机冷启动成功并存活；正式签名与 16 KB 真机仍是发布门槛。详见 [A8 验收记录](android-a8-acceptance.md)。
- **未关闭门槛：**A3.6 的运行时许可/法律审查、完整 native/platform 依赖闭包、维护方 Android 发行与 16 KB 真机仍未解决；产品 Release 没有正式签名，正式签名安装/升级行为未验收。A5.4 的普通 Debug 身份轮换、测试签名普通 Release LAN/NSD 只读链路、主界面冷启动、CAMERA 允许/拒绝回退，以及本轮同网段隔离配对、`host.hello`、`connection.list` 均有真机证据；本轮不代表 Bonjour/NSD 新验收。A5.5 production CLI/TUI/MCP/setup/网易云账号与播放完整闭环仍开放；当前 production Host 验收仍限于 `host.hello` 和只读 `connection.list`。无障碍/TalkBack 专项测试按用户要求排除。
- **A3.6 lakutata Node 发行包静态复核：**`lakutata/libnode v24.20.0` arm64 归档 SHA-256 与该发行的 `SHA256SUMS`、manifest 一致；归档含 `libnode.so`/头文件/Node LICENSE/版本元数据，NDK r28c `llvm-readelf` 显示 4 个 `PT_LOAD` 均 `0x4000` 对齐，但依赖未随包提供的 `libc++_shared.so`，且未见 SBOM。Node `24.20.0` 落后项目 `24.22.3` 安全基线，本轮未安装或运行。此项增加一个来源与 ELF 静态对齐的核查样本，不关闭 A3.6 维护来源、安全、许可/依赖闭包或 16 KB 实机门槛。详见 [发行归档复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-23-lakutatalibnode-v24200-arm64-归档静态复核)。
- **A5 用户确认网络一致后的现场复读（22:05）：**Mac `192.168.8.4/24`、LGE AN10 `192.168.8.7/24`；双向 ICMP 各 2/2 成功。Android 15/API 35/arm64/4 KB。Host 端口 `47321/47322` 无 listener，SecurityAgent PID 16829 仍在；本轮未操作系统授权界面，未启动 Host、配对或调用 RPC。因此只确认双向网络可达，不新增 production WSS/RPC 验收。详见 [A5 网络复读](android-a5-android-client.md#2026-11-23-用户确认网络一致后的现场复读2205-asiashanghai)。
- **A5 同网段 Host 端口 TCP 探针（22:09）：**一次性 Mac listener 收到手机 `192.168.8.7` 发来的 10 字节并回 `ok`；探针退出后 Host 端口无 listener、ADB reverse 为空。补足直连 TCP 可达证据，不代表 production Host/WSS/配对/RPC。详见 [TCP 探针记录](android-a5-android-client.md#2026-11-23-同网段-host-端口-tcp-探针2209-asiashanghai)。
- **A5.4 普通包名 Debug Keystore 轮换（22:18–22:22）：**真实 Android Host Manager/Android Keystore 轮换返回新 device ID，回读稳定，前后签名成功，`localHostRecordsCleared=true`；用例 1 项通过。Flutter 清理同时卸载普通包，已重新安装当前源码 Debug APK 并完成冷启动；卸载重置了 Android 私有数据与旧 Keystore 身份，卸载前未见保存的 Host/连接 JSON。A5.4 的正式签名 Release、升级路径、生产 Host 启动和 16 KB 真机仍未通过。详见 [身份轮换与应用恢复](android-a5-android-client.md#2026-11-23-普通包名-debug-身份轮换与应用恢复2218-2222-asiashanghai)。
- **A5 production Host 再启动（22:28）：**同网段 Mac/手机地址与 ping 已验证；Aggregate 设置页显示“正在启动”，macOS `SecurityAgent` PID 19955 出现，Host 端口仍无监听。本轮未进入授权、配对或 RPC。详见 [production Host 重试](android-a5-android-client.md#2026-11-23-同网段-production-host-重试2228-asiashanghai)。
- **A8 测试签名 Release 8→9 覆盖升级：**LGE AN10 4 KB 真机上，隔离 `.integration` Debug v8 到相同 Android Debug test signer 的 Release v9，证书 SHA-256 相同；`adb install -r` 成功，`firstInstallTime` 未改变，Release 冷启动正常。隔离包已卸载，普通包保留。此项验证测试证书更新路径，不代替正式证书升级；正式签名和 16 KB 真机仍开放。详见 [A8 test-signed upgrade 验收](android-a8-acceptance.md#2026-11-23-isolated-test-signed-release-version-8-to-9-upgrade-on-4-kb-device)。
- **A5 production Host Keychain 阻塞复核（22:44）：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网段、ping 2/2 通过；已按用户授权在系统钥匙串提示中输入已提供的凭据并选择“始终允许”，但提示未关闭，授权状态无法确认。随后拒绝该次悬挂请求；Host 回到待机、端口无监听，未配对或调用 RPC。生产 Host 仍受 Keychain 授权阻塞。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A5 Keychain 路径诊断（22:52）：**当前运行的 Aggregate Debug bundle 为 ad-hoc 签名；`HostTlsIdentityChannel` 使用默认 Keychain ACL 项并在专用队列读取，未直接阻塞 Flutter 主线程。历史 `securityd` 曾对同一 service 记录 `ObjectAcl REJECTS access using ACL`，但当前重试没有对应日志，故 ACL 与构建身份不匹配仅是可能原因，不能据此判断凭据错误或当前 ACL 结果。没有修改 Keychain/identity/签名或源码。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A3.6 维护方 Node 24 Android 发行复核（22:58）：**Node 官方仍将 `24.22.3` 标为 2026-11-11 安全版本；已检查的 nodejs-mobile Releases Latest 为 Node `18.20.4`、fogtape Node 24 最新项为 `24.22.1-0` 预发布、JaneaSystems Latest 为 Node `12.19.0`。这些公开来源未发现 Node `24.22.3` Android `libnode.so` 发行。本轮仅检查发行页，未下载、构建或运行；范围不代表穷尽所有第三方。A3.6 供应来源/许可闭包/法律审查/16 KB 实机仍未关闭。详见 [A3 Android Node 上游发行状态](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-23-maintained-node-24-android-release-recheck-2258-asiashanghai)。
- **A5 当前网络与 Host 状态（23:00）：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网段，ping 2/2；Host UI 待机、端口无监听，SecurityAgent 已退出。未重试启动或执行配对/RPC；Keychain 授权仍未完成。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A8 正式签名配置复核（23:00）：**当前 `app/android/app/build.gradle.kts` 仅在隔离 `.integration` 条件下配置 Android Debug test signer；Release 仍明确保持未签名。`app/android` 下没有 `key.properties`、JKS 或 keystore 文件。未创建、读取或拷贝发布密钥，正式签名与正式证书升级仍是分发门槛。详见 [A8 验收记录](android-a8-acceptance.md)。
- **A5 同网段后重试 Host 启动（23:06）：**Mac 与 LGE AN10 地址相同且 ping 2/2；已提交一次私钥访问钥匙串请求，登录凭据输入后“始终允许”和“允许”均未关闭提示，最终拒绝以解除挂起。Host 回到待机，端口无监听，没有配对、grant 或 RPC。未据此判断凭据是否有效；生产 Host 仍受 Keychain 访问阻塞。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A5 Keychain 导出/签名路径复核（23:13）：**Debug/Profile/Release macOS app bundles 均 ad-hoc 且无 TeamIdentifier，Xcode 项目对三种配置显式设 `CODE_SIGN_IDENTITY = "-"`；Host TLS channel 会用 `SecKeyCopyExternalRepresentation` 导出私钥 PEM 供 Flutter TLS 使用。再次以用户提供凭据尝试授权后提示仍在，已拒绝结束请求；Host 待机、无 listener，双向 ping 2/2。签名身份与重复提示间的因果关系、凭据有效性和失败身份创建后的 Keychain 清理状态均未知。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A5 临时稳定签名复验（23:27）：**在 `/tmp` 临时副本上用本机 Apple Development identity 签名，保留 Debug entitlements；`codesign --verify --deep --strict` 通过。签名副本启动 Host 时仍出现私钥导出提示，输入用户提供凭据并选“始终允许”/“允许”未关闭，最终拒绝；临时副本关闭并删除，端口无监听。ad-hoc 签名不是已证实的唯一原因，Keychain 凭据/ACL/候选项状态仍未知。无 production WSS/配对/RPC。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A5 同网段 Host 与 Keychain 候选项复核（23:32–23:41）：**Mac `192.168.8.4/24` 与手机 `192.168.8.7/24` 双向 ping 各 2/2。再次启动 production Host 后，使用用户已提供凭据尝试“始终允许”与“允许”，钥匙串私钥导出提示仍未关闭；拒绝后 Host 待机、端口无 listener。登录钥匙串只读元数据计数发现 3 条匹配 TLS tag 前缀的密钥记录，2 条为 `.candidate.`；源码使用随机 candidate tag 且失败清理为 best-effort，记录关联与活动身份未知，未读取私钥数据或改动 Keychain。未发生 production WSS/配对/RPC。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A3.6 digidem/nodejs-mobile provenance 补充：**`v24.20.0-0` 固定 recipe pin Node `v24.20.0` 与重建树哈希；同一 commit 的 README 仍称当前线为 `v24.18.0`，版本说明有滞后。release attestation statement 列出 Android full/lite asset digest，DSSE 可用随附 leaf certificate 验签，但未验证其信任链/身份，也未下载 ZIP 独立重算。该版本落后于 Node `24.22.3` 安全基线，未下载、构建或运行 Android 资产，不关闭维护方当前安全线、许可/SBOM、平台闭包、法律审查或 16 KB 真机门槛。详见 [digidem release provenance 复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-23-digidemnodejs-mobile-v24200-0-release-provenance-follow-up)。
- **A5 同网段连通性现场复核（23:58）：**Mac Wi-Fi `en0=192.168.8.4/24`、手机 `wlan0=192.168.8.7/24`，直接路由/ARP 成功且双向 ping 各 2/2；macOS 查询未确认 AirPort SSID 关联。Host 端口无 listener；因 Keychain 状态未变化未重复启动，故无新增 production Host/WSS/配对/RPC 证据。详见 [A5 当前连通性复核](android-a5-android-client.md#2026-11-23-a5-同网段连通性现场复核2358-asiashanghai)。
- **A5.4 production Host 网络恢复后复核（2026-11-24 00:07–00:12）：**Mac 与 LGE AN10 同为 `192.168.8.0/24`，双向 ping 各 2/2；Wi-Fi SSID 关联仍未知。Debug `HostTlsIdentityChannel` 增加脱敏操作/OSStatus 日志并成功构建；macOS SecurityAgent 对两个 Aggregate Debug 进程分别出现 Host TLS Keychain 提示，其中一实例启动失败、另一仍显示“正在启动”。Host 端口无 listener，没有本轮 production WSS、配对或 RPC；OSStatus 仍未知，A5.4/A5.5 production 验收开放。详见 [A5 客户端记录](android-a5-android-client.md)。
- **A3.6 维护方 Node 24 Android 发行复核（2026-11-24）：**Node 官方 v24.22.3 仍是当前检查到的安全发行，Node 24 为 LTS、Node 18 为 EOL；fogtape Node 24 Latest 仍是基于 v24.22.1 的预发布，digidem Latest 为 v24.20.0-0，官方 nodejs-mobile Latest 为 EOL 的 18.20.4。没有在这些已检查的来源中找到同步到 24.22.3 的 Android `libnode.so` 发行；未下载或运行制品，调查范围不穷尽全部第三方渠道。A3.6 发行来源、许可证/SBOM 与 16 KB 门槛继续开放。详见 [维护方 Android 运行时发行复核](android-a3-upstream-android-runtime-status-2026-11-20.md)。

## 2026-11-24 验收增量

- **A3.6 Node 当前安全线与移动发行差距（2026-11-24）：**Node 官方 Node 26/24 均为 LTS，当前检查到的安全版本为 26.13.1/24.22.3；指定移动 libnode 发行仍落后，未找到这两个精确版本对应的 Android libnode SDK。Towartz v26.13.1 是独立可执行文件预发布，不含 npm，不是 libnode SDK；其 ZIP 哈希、ELF 16 KB 静态布局与 4 KB ADB shell 运行已实测，但不能关闭 A3.6 的来源、许可/SBOM、法律审查及 16 KB 真机门槛。详见 [A3 发行状态复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-24-current-lts-security-baselines-and-towartz-standalone-candidate-follow-up) 与 [A4 独立运行时复核](android-a4-progress.md#2026-11-24-towartz-node-26-standalone-candidate-archive-elf-and-4-kb-shell-smoke)。
- **A5 网络一致后现场复核（01:00–01:01 Asia/Shanghai）：**Mac 192.168.8.4/24 与手机 192.168.8.7/24 经 en0 直连，双向 ping 各 2/2；47321/47322 无 listener，ADB reverse 为空，Aggregate Debug 设置页仍显示 Host“正在启动”。只确认网络恢复，没有再次触发启动或操作 Keychain；没有新的生产 WSS/NSD/配对/RPC 证据。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A5 Host 启动卡点与超时收敛（01:15–01:18 Asia/Shanghai）：**双向网络当前仍可达；两个旧 Debug 进程样本分别停在 `SecItemCopyMatching` 与 `SecKeyCopyExternalRepresentation`。新增 listener 绑定前 30 秒服务准备超时，使超时经既有生命周期发布 `failed/startupFailed`，迟到的服务加载结果不会继续打开 listener；Future 超时不取消原生 Keychain 调用。定向 Host 测试 8 项通过，目标 Dart analyze 无问题；production Host 仍未启动，系统授权/Keychain 根因未解决。详见 [A5 启动诊断与超时记录](android-a5-android-client.md)。
- **A5 超时修复 macOS 构建（01:26 Asia/Shanghai）：**提交 `618e0d7` 在独立 detached worktree 中 `flutter build macos --debug --no-pub` 成功，arm64 产物生成；未启动副本或影响当前 app。只验证编译，不验证 Keychain 对话框或生产 Host 行为。详见 [A5 隔离构建记录](android-a5-android-client.md)。
- **A5 超时后重试闸门（01:30–01:33 Asia/Shanghai）：**若原生 Keychain 请求仍挂起，重复 start 返回 `transportFailure` 且不会再调用 loader；Future 完成后允许重试。Host 定向测试 8 项、Dart analyze 与含此变更的 macOS 隔离 arm64 构建通过。原生调用仍不可取消，实际授权/production Host 未验收。详见 [A5 重试保护记录](android-a5-android-client.md)。
- **A8 当前 HEAD Release 与 4 KB 冷启动（2026-11-24）：**HEAD 952d87e 的 arm64 APK/AAB Release 构建通过；ZIP/zipalign、Bundletool 与两个工件各 21 个 PT_LOAD 的静态 16 KB 布局通过。隔离 test-signed Release 包在 LGE AN10 4 KB 页冷启动成功并保持 MainActivity/PID 存活。产品 APK/AAB unsigned；无 16 KB 真机、正式签名和 production Host/音乐闭环证据。详见 [A8 验收记录](android-a8-acceptance.md#2026-11-24-当前-head-952d87e-release-重建与-4-kb-隔离冷启动)。
- **A8 当前 HEAD 36d0bff Release 与 4 KB 冷启动刷新（01:40–01:45 Asia/Shanghai）：**当前 HEAD arm64 产品 APK/AAB 重新构建；zipalign、ZIP CRC、42 个 `PT_LOAD` 的静态 16 KB 对齐、Bundletool validate 与 `PAGE_ALIGNMENT_16K` 均通过，产品工件无签名且不含 Node 载荷。隔离 `.integration` test-signed Release 在 LGE AN10 Android 15/4 KB 真机冷启动 `Status: ok`，`MainActivity` top-resumed 且进程存活；隔离包卸载，普通包恢复。16 KB 实机和正式签名仍开放。详见 [A8 当前 HEAD 验收](android-a8-acceptance.md#2026-11-24-当前-head-36d0bff-release-重建与-4-kb-隔离冷启动)。
- **A3.6 候选 BOM 未决许可行复核：**APK/AAB 候选 BOM 都是 98 个组件、70 个库，67 个库有 `licenses` 字段，composition 仍为 `incomplete`；缺字段的三行仍是 JNI bridge、Node mobile runtime composite binary、aggregate V8。Node/V8 上游文本只支持有限范围的元数据候选，不能替代静态对象闭包、许可证/notice 消费者验证或法律审查；JNI bridge 也没有从当前仓库确认到适用的项目许可。精确 mobile source commit 未能通过公开 fogtape 记录解析，linker map 未能独立复核，三行保持未解决，没有修改 BOM、依赖或产物。详见 [未决许可行来源复核](android-a3-unresolved-license-research-2026-11-20.md#2026-11-24-a36-unresolved-row-upstream-metadata-recheck)。
- **A5 网络一致性现场回读（00:32 Asia/Shanghai）：**Mac `192.168.8.4/24` 到 LGE AN10 `192.168.8.7/24` 为 `en0` 直连，ARP 已解析，双向 ping 各 2/2；Android 主界面仍在前台。Host 端口 `47321/47322` 无 listener。本轮只回读网络/端口，没有再次启动 Host 或操作 Keychain 系统授权；生产 WSS/NSD/配对/只读 RPC 仍未由本次检查验证。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A3.6 候选 BOM schema 补验（2026-11-24）：**系统 Python 未安装 `jsonschema`，但保留的候选目录提供 `jsonschema 4.26.0` 和 CycloneDX 1.6 Draft 7 schema。`validator_for()` 选择 `Draft7Validator`，`check_schema()` 通过；精确候选 APK/AAB BOM 各自 schema errors 为 0，SHA-256 与许可证复核记录一致。该项关闭这两份候选 BOM 的 schema 验证缺口；不关闭三条许可证行、source/linker map 闭包、法律审查或产品 Release 门槛。详见 [候选 BOM schema 补验](android-a3-unresolved-license-research-2026-11-20.md#2026-11-24-a36-candidate-bom-schema-validation-follow-up)。
- **A3.6 候选 linker 证据可用性检查（2026-11-24）：**保留的精确候选目录没有原始 linker map、静态 `.a` 或 `.o`；仅保留最终 `libnode.so` 和部分编译命令。已有 inventory 中记录的 map 哈希与 archive/object 配对属于派生证据，无法在该目录独立复算。JNI bridge、Node mobile runtime composite binary、aggregate V8 三条 BOM 许可行继续未解决，BOM 仍为 67/70 且 composition incomplete；未修改 BOM 或许可元数据。后续候选需连同源码修订、link command、map、archives 和成员映射一起留存。详见 [候选 linker 证据检查](android-a3-unresolved-license-research-2026-11-20.md#2026-11-24-a36-candidate-linker-evidence-availability-check)。
- **A5 最新 Debug Host 超时现场验收（2026-11-24）：**在提交 `60aaace` 的隔离 macOS arm64 Debug 构建启动 Host；同网段及双向 ping 2/2，Android 为 15/API35/4 KB。点击后约 32 秒 UI 从“正在启动”转为“启动失败”；快速重试约 0.5 秒返回失败态，符合 30 秒准备超时和重试闸门预期。新进程栈样本显示等待在 `readSecret → SecItemCopyMatching` 通用密码读取阶段，未到私钥导出或 listener 绑定；未拿到 OSStatus，不能归因到密码或 ACL。端口仍无 listener，无 production WSS/NSD/配对/RPC。`SecurityAgent` 存在，但 CUA 禁止控制该系统应用，本轮未输入密码或授予 Keychain 访问。详见 [A5 最新 Debug 现场验收](android-a5-android-client.md#2026-11-24-a5-当前-debug-包现场验证服务超时与重试闸门)。
- **A8 已提交产品代码延续核对（2026-11-24，基线 `b8cdfea`）：**`b8cdfea` 与已构建/验收的 `36d0bff` 之间只有文档变更；`app/` tree 和提交内 `pubspec.lock` blob SHA-1 一致，故既有 Release/4 KB 记录适用于 `b8cdfea` 的已提交产品代码，但没有在该提交重新构建工件。当前用户工作区未提交的 `pubspec.lock` 修改不在该结论内。16 KB 真机、正式签名、A3.6 法律/来源闭包及 A5 Host 仍开放。详见 [A8 提交源码延续核对](android-a8-acceptance.md#2026-11-24-b8cdfea-a8-产品源码与锁文件延续核对)。
- **A8 当前 Release 与锁文件复现性收敛（2026-11-24）：**在不改动用户工作区锁文件的前提下，基于当前约束只更新 5 个包版本并保持标准 `pub.dev` URL，锁 SHA-256 `7f704955…`；联网 `flutter pub get --enforce-lockfile` 成功。用该锁重建的 arm64 产品 APK/AAB、16 KB zipalign/ELF/Bundletool 静态检查及 4 KB 真机隔离 Release 冷启动全部通过。锁更新作为任务文件提交；用户工作区的 `pubspec.lock` 修改仍原样留在未暂存工作树。产品 APK/AAB 未签名；16 KB 实机、正式签名、A3.6 来源/许可闭包、A5 production Host/RPC 与 CLI/音乐业务仍开放。详见 [A8 标准锁更新与 Release 最终复验](android-a8-acceptance.md#2026-11-24-a8-标准-pubdev-锁更新与-release-最终复验)。

- **A3.6 `libnode.so` 复合许可元数据候选（2026-11-24）：**基于 36 个有保留对象的静态归档推导 provisional SPDX expression，更新后的 98 组件候选 BOM 仅改变 `Node.js mobile runtime` 一行；70 个库中 68 个有 license 字段，JNI bridge 与 aggregate V8 两行仍未解析，composition 仍 incomplete。原始 linker map 未独立重读、LicenseRef 文本互操作和法律审查仍开放；A3.6 不关闭。详见 [A3.6 BOM 许可映射](android-a3-bom-license-research.md)。
- **A5 网络一致性现场复读（本轮）：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网段，双向 ping 各 2/2，ARP 邻居已解析；`47321/47322` 无 listener、ADB reverse 为空。确认 IP 层可达；未启动 Host 或操作 Keychain，因此没有新增 production WSS、NSD、配对或 RPC 证据。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A5 最新网络复读（2026-11-24 10:10 Asia/Shanghai）：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.31.136/24`，跨网段路由分别经过 `.8.1` 和 `.31.1`，两端网关各自 ping 2/2，但设备间双向 ping 0/2；ADB USB 在线，reverse 为空，Host `47321/47322` 无 listener。Mac Wi‑Fi 查询称未关联，但 `en0` 仍 active 并有 `.8.4`，AP 状态保持未知。此现场覆盖先前 02:23 的同网段快照；未启动 Host 或操作 Keychain，production WSS/配对/RPC 仍无当前验收证据。详见 [A5 当前客户端现场记录](android-a5-android-client.md)。
- **A8 当前 HEAD `7c1fa64` Release 与 4 KB 冷启动（10:15–10:20 Asia/Shanghai）：**提交内 app tree `ca68074c` 与锁 SHA-256 `7f704955…` 的 arm64 产品 APK/AAB 重新构建成功；zipalign、ZIP CRC、各 21 个 ELF `PT_LOAD` 静态 16 KB 对齐、Bundletool `validate`/`PAGE_ALIGNMENT_16K` 全通过。产品工件未签名、不含 Node/npm 载荷。隔离 test-signed Release 在 LGE AN10 Android 15/4 KB 真机 `Status: ok`、`LaunchState: COLD`、WaitTime 1,629 ms；进程存活且无匹配 fatal/error，验收后隔离包卸载并恢复原前台 app。16 KB 真机、正式签名、A3.6 许可/法律闭包、A4 Node/npm/CLI 生产集成、A5 Host/RPC/音乐业务仍开放。详见 [A8 当前 HEAD 验收](android-a8-acceptance.md#2026-11-24-当前-head-7c1fa64-release-重建与-4-kb-隔离冷启动)。
- **A5 用户确认网络一致后的最新回读（10:19–10:21 Asia/Shanghai）：**Mac `en0=192.168.10.239/24`、手机 `wlan0=192.168.31.136/24`；两端仍属不同 IPv4 子网，双向 ping 均 0/2；macOS Wi-Fi 状态查询称未关联，虽 `en0` 有 IPv4 地址。Host `47321/47322` 无 listener，ADB reverse 为空；本轮没有启动 Host 或操作 Keychain。保留用户确认，同时未把 L3 可达性记录为通过；A5 production WSS/配对/RPC 仍开放。详见 [A5 最新客户端现场记录](android-a5-android-client.md)。
- **A5 当前 Wi-Fi 与路由复核（10:32 Asia/Shanghai）：**Mac Wi-Fi `system_profiler` 报 Connected（网络名 redacted），Android Wi-Fi 报 connected；Mac `en0=192.168.8.4/24`、手机 `wlan0=192.168.31.136/24`，默认网关各自 ping 2/2，设备间双向 ping 0/2。macOS `networksetup` 对关联状态给出相反结果；Host 端口无 listener、ADB reverse 为空。只确认无线连接状态，不确认两端 SSID相同或 Host TCP 可达；本轮未启动 Host/Keychain/配对。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A8 当前 HEAD `1d1f66c` Flutter UI 验收：**当前 `app/` tree 与 `7c1fa64` Release/4 KB 设备验收相同；在干净 worktree 按已提交锁严格恢复依赖后，`flutter analyze` 无问题，玻璃动效、Android 主题过渡与手机导航三个定向文件 21 项测试全部通过。主工作区用户锁未改动；未运行无障碍测试或操作手机前台。详见 [A8 静态分析与 UI 回归记录](android-a8-acceptance.md#2026-11-24-当前-head-1d1f66c-flutter-静态分析与-ui-回归)。
- **A5 Host 逻辑与 macOS Debug 构建（当前 app tree `ca68074c`）：**9 个身份、MacHostModule、WSS、配对、协议及 RPC/setup 测试文件 75 项全部通过；当前源码 `flutter build macos --debug --no-pub` 成功，只有 mobile_scanner 弃用 API 和脚本 outputs 声明警告。单测使用 fake，未启动 app/Keychain 或做 production 网络验收，因此生产 Host、Bonjour/NSD、LAN WSS、配对/RPC 仍开放。详见 [A5 Host 逻辑与构建复验](android-a5-android-client.md#2026-11-24-a5-host-逻辑回归与-macos-debug-构建)。
- **A5 用户再次确认网络一致后的双向 TCP 复核（11:22–11:23）：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.31.136/24` 分属不同子网，Mac 与 Android 当前 SSID 比对不一致；两端网关各 ping 2/2，手机→Mac ICMP 0/2，双向临时 TCP 均超时，Mac 防火墙关闭。Host `47321/47322` 无 listener、ADB reverse 为空；未启动 Host 或操作 Keychain。当前直连路径仍未建立，production Host/NSD/配对/RPC 未新增验收证据。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A3.6 JNI bridge 与 aggregate V8 来源复核（11:38 Asia/Shanghai）：**Node 官方 `24.22.3` commit 与 V8 `13.6.233.17`/notice 哈希已复核；移动端 source commit 的公开链接返回 404，候选移动源码 provenance 未能独立确认；原始 linker map 不在现有树中，JNI bridge 也无项目授权文本。两行许可仍 unresolved，BOM 未修改，A3.6 不关闭。详见 [A3.6 BOM 许可来源复核](android-a3-bom-license-research.md)。
- **A8 当前 HEAD `086c7aa` 输入身份复核（11:43 Asia/Shanghai）：**已提交 `app/` tree 与 A8 UI/Release 验收记录相同，提交锁 SHA-256 仍为 `7f704955…`；此前 Release 静态检查与 4 KB 冷启动对应当前提交输入。本轮只核对 tree/hash，没有重建或重跑真机；工作区未提交的测试与锁文件修改未计入。正式签名、16 KB 真机仍开放。详见 [A8 验收记录](android-a8-acceptance.md)。
- **A8 非无障碍 app/test suite 与 A5 Host 面板回归（11:44–11:51）：**锁定依赖恢复通过；`mac_host_settings_panel_test.dart` 的可见文案定位修正后 5/5 通过。显式排除 `accessibility_test.dart` 的 app suite 为 368 通过、5 失败；剩余失败均是 macOS 玻璃/宽屏 UI 断言，本次没有 Android 目标测试失败。首次未过滤命令误纳入一项已排除的无障碍测试，后续未重跑。没有产品代码或 APK/AAB 改动；全量 suite 仍未全绿。详见 [A8 验收记录](android-a8-acceptance.md)。
- **A5 用户再次确认网络一致后的手机至 Mac TCP 复测（11:55–11:57）：**Mac `en0=192.168.8.4/24`、Android `wlan0=192.168.31.136/24`，手机→Mac 临时 TCP 连接 `192.168.8.4:53987` 超时，两侧 endpoint ICMP 均 0/3；Host `47321/47322` 无 listener、ADB reverse 为空。系统的 Mac Wi‑Fi 工具对关联状态仍有冲突，本轮无法确认同 SSID。没有启动 Host、操作 Keychain、配对或 RPC；A5 直连/production Host 验收继续开放。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A8 当前 HEAD `9a7e50c` 产品输入身份复核（11:55）：**已验收的 `app/lib`、`app/android`、`app/pubspec.yaml` 与根 `pubspec.lock` 均与 `094c6a5` 构建基线一致；`app/` 唯一差异是 A5 面板测试文案定位修正。未重建或重跑真机；既有 Release/4 KB 证据只沿用于相同产品输入。全量 suite 余 5 项 macOS 目标失败；正式签名、16 KB 真机、A3.6 闭包与 A5 production Host 仍开放。详见 [A8 验收记录](android-a8-acceptance.md)。
- **A5 Debug Host UI 自动化受窗口 UI 树限制：**从提交 `10c3478` 隔离构建 macOS Debug app 成功；新窗口 `accessible=false`，快照不受支持，窗口截图/CUA 观察超时。本轮没有点击 Host 或操作 Keychain，Host 无 listener；隔离 app/worktree 已清理。不能把此项算作 Keychain/production Host 启动验收。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A8 当前用户 UI 测试输入复验（13:26）：**将当前未提交的 `widget_test.dart`、玻璃文本对比测试复制到隔离 worktree，并按连续设置页适配测试定位后，显式排除 `accessibility_test.dart` 的 66 文件套件为 372 通过、1 失败；Android 目标用例无失败。剩余 macOS 玻璃文字样本对比为 4.4288，低于 4.5 断言；未改产品代码或门槛，隔离测试改动未合入仓库。A8 套件仍有 1 项 macOS 失败，16 KB 真机/正式签名等发布门槛保持开放。详见 [A8 验收记录](android-a8-acceptance.md)。
- **A5 用户再次确认网络一致后的最新路径复核（13:33 Asia/Shanghai）：**Mac `192.168.8.4/24` 经 `192.168.8.1`，LGE AN10 `192.168.31.136/24` 到 Mac 经 `192.168.31.1`；Android→Mac ping 0/3，一次性 TCP 端口 `60685` 超时。Mac 系统网络工具对 Wi‑Fi 关联状态冲突、SSID 无法比较，故只记为当前直连未证实。发现并清理了早前测试遗留的 Android `toybox nc` listener（设备 PID `8264` / 端口 `50872`），已确认退出；Host 端口及 ADB reverse 均空。没有启动 Host、操作 Keychain 或配对/RPC。详见 [A5 客户端现场记录](android-a5-android-client.md)。
- **A8 当前 HEAD `a03e849` arm64 Release 与 16 KB 静态复核：**干净 worktree 严格恢复提交锁后 APK/AAB 均构建成功；zipalign、ZIP CRC、Bundletool `validate`/`PAGE_ALIGNMENT_16K` 与两个工件 42 个 ELF LOAD 段静态对齐全部通过。产品输入与 `7c1fa64` 的 4 KB 真机冷启动基线一致，故沿用该输入的 4 KB 设备证据，但本轮未安装手机包。产品 APK/AAB 未签名；无 16 KB 真机，A3.6 许可/来源和 A5 production Host/RPC 等保持开放。详见 [A8 当前 HEAD 验收](android-a8-acceptance.md#2026-11-24-当前-head-a03e849-arm64-release-重建与-16-kb-静态复核)。
- **A5 当前 Debug 窗口输入受限（13:52 Asia/Shanghai）：**窗口 ID 截图可看到 Aggregate，但 Flutter AX 树只有窗口外框。一次全局 headed 点击返回 `delivered_unverified`，之后 Aggregate 窗口不可见、微信获焦，无法确认命中对象；未继续输入。Host/Keychain/配对/RPC 均未启动，临时 Debug PID 与截图已清理。A5 production 验收仍开放。详见 [A5 Debug 窗口复核](android-a5-android-client.md)。

## 2026-11-26 验收增量

- **A5 当前 Host 真机只读 RPC：**在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机通过 USB ADB reverse 完成当前 Android Keystore 配对与 production Host WSS 认证；`host.hello`、只读 `connection.list`（1 条）通过。临时授权仅含 `readConnections`，原有 3 条授权按验收前快照恢复，测试授权已撤销，Host、relay、ADB reverse 和隔离测试包已清理。当前提交 `c68d944` 与构建祖先 `e0fdc4a` 的 Host/Android 运行时代码相同；Android 端使用隔离 Debug 集成测试包，Mac Host 使用隔离 Release runner。该证据不覆盖直连 LAN/Bonjour/NSD、产品配对 UI、CLI/TUI/MCP/向导/账号业务，也不关闭无 16 KB 真机的运行门槛。详见 [A5 当前 Host 真机只读 RPC](android-a5-android-client.md#2026-11-26-a5-当前-host-真机只读-rpc-的-usb-reverse-验收)。
- **A5 状态：**增加了当前 production WSS 的真实设备只读 RPC 证据；A5.4/A5.5 仍进行中，直连网络与完整业务验收保持开放。

## 2026-11-26 A8 验收增量

- **当前产品输入身份：**提交 `1658785` 的 Android 发布输入（`app/lib`、`app/android`、`app/pubspec.yaml`、提交锁文件）与 `a03e849` 完全一致；当前工作树未提交的 lock/UI 测试及设计变化已排除。沿用 `a03e849` 的 Release APK/AAB 与 16 KB 静态检查、`7c1fa64` 同一产品输入的 4 KB 冷启动证据，不声称本轮重建或重新运行真机。正式签名和 16 KB 实机仍为发布门槛。详见 [A8 当前 main 产品输入延续复核](android-a8-acceptance.md#2026-11-26-当前-main-1658785-a8-产品输入延续复核)。
- **当前 HEAD `fca0102` Release 与 4 KB 真机复验：**隔离构建基线 `2b288c3` 与当前 HEAD 的 Android 产品输入相同；arm64 APK/AAB 构建、zipalign、Bundletool `PAGE_ALIGNMENT_16K` 与 21 个 `PT_LOAD` 的 16 KB 静态检查通过。`flutter analyze` 无问题，动作编辑器定向测试 5/5 通过；隔离 `.integration` Release 在 LGE AN10 Android 15/4 KB 真机冷启动后 `MainActivity` top-resumed 且进程存活，验收包已卸载并恢复新闻 App。产品 APK/AAB 未签名；16 KB 真机、A3.6/A4/A5 剩余验收门槛仍开放。详见 [A8 当前 HEAD 验收](android-a8-acceptance.md#2026-11-26-当前-head-fca0102-a8-release-与-4-kb-真机复验-1821-asia-shanghai)。
- **当前 HEAD `64e6a0d` 非无障碍 app/test 全量回归：**隔离 worktree 按提交锁运行 66 个 `app/test` 文件（跳过 `accessibility_test.dart`），370 项通过、5 项失败；5 项均为 macOS 目标的玻璃文字、减弱动态效果和布局断言。未纳入用户未提交测试更改，未运行无障碍/TalkBack 测试或操作手机。A8 测试集不能标记全绿；详细失败名见 [A8 验收记录](android-a8-acceptance.md)。
- **当前 HEAD `5eba508` 输入连续性：**与 `2b288c3` 比较，`app/lib`、`app/android`、`app/pubspec.yaml`、`app/test` 和提交锁对象相同；此前 Release/4 KB 真机及 370/5 非无障碍套件结果适用于当前提交输入，本轮仅做身份比较未重跑。用户未提交的测试与 lock 改动未纳入。详见 [A8 当前 HEAD 输入连续性](android-a8-acceptance.md)。

## 2026-11-26 A3.6 与 A5 现场复核

- **A3.6 fellow99 与其他维护运行时发行复核（2026-11-26）：**Node 官方 26.13.1 LTS 是 11 月 11 日安全发行，包含多项高危 TLS 修复；fellow99 Runtime Releases、main `runtime.lock.json` 仍显示 Node 26.13.0 为 Latest/active。配套 CLI Releases 仍为 v26.13.0，README 明确尚未发布 Maven Central。Microsoft NuGet 有 Node 26.13.1 `libnode`，但当前依赖清单只有 Linux/macOS/Windows 原生包，没有 Android 变体；页面计算出的 `.NET net10.0-android` 兼容性不等于 Android ELF 制品。Runtime README 写 NDK r28/`--with-intl=none`，而活动 runtime lock 记录 NDK r30/`small-icu`、关闭 Temporal；此前检查的 AAR 与 lock 哈希/元数据一致，故这是上游文档差异待澄清。没有下载或构建新资产；本次只核对官方与维护方发行元数据，仍未找到可直接给 Aggregate Android 使用且满足安全版本的 `libnode.so`。A3.6/A4 不关闭。详见 [运行时与 CLI 发行新鲜度复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-26-fellow99-android-runtime-and-npm-cli-release-freshness-recheck)。

- **A5 Release Host 钥匙串输入边界复核（19:06–19:08 Asia/Shanghai）：**既有 Release `Aggregate.app` 的设置页可经 `agent-desktop` 操作；点击“启动 Host”后，macOS `SecurityAgent` 为 Host TLS 密钥弹出登录钥匙串授权。`agent-desktop` 可读该弹窗，但安全文本框输入返回 `POLICY_DENIED / delivery=not_delivered`；CUA `getState()` 再次超时。未输入密码或选择任何授权按钮；关闭本轮 Release 实例后弹窗消失，47321/47322/47323 均无监听、ADB reverse 为空。没有 WSS、Bonjour/NSD、邀请、配对或 RPC 新证据；A5 仍开放。详见 [Release Host 与钥匙串输入边界复核](android-a5-android-client.md)。

- **A3.6 发行新鲜度：**官方当前安全线为 Node 26.13.1 与 24.22.3；已核对的 nodejs-mobile/fogtape 移动发行仍落后于对应安全线或处于预发布状态，Termux 24.22.3 包不是嵌入式 `libnode.so` SDK，Towartz 26.13.1 是无 npm 的独立可执行文件。没有找到可据此关闭 A3.6 的维护方 Android 嵌入发行；本轮仅复核公开发行元数据，没有下载、构建或运行设备。详见 [A3.6 发行复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-26-maintained-android-node-runtime-freshness-recheck)。
- **A5 当前网络与 Host：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`，同属 `192.168.8.0/24`；4 KB 手机仍在用户新闻 App 前台。尝试启动本机已有的 Release Host 构建后，界面停在“正在启动”，系统出现 Keychain 授权请求；桌面自动化工具因安全限制拒绝操作 `SecurityAgent`，没有输入密码或点选“始终允许”。本轮只终止了自己启动的 Release 进程，Host 端口和 ADB reverse 均为空；未生成邀请、配对或调用 RPC。因此同网段已由当前读数确认，但当前 direct LAN/WSS 仍无新通过证据。详见 [A5 当前同网段 Host 启动记录](android-a5-android-client.md#2026-11-26-a5-当前同网段现场与-keychain-授权阻塞)。
- **A5 Touch ID 可行性：**源码读取/创建 Host identity 的 Keychain 项没有设置生物识别 access control、`LAContext` 或 `kSecUseDataProtectionKeychain`；当前系统 ACL 对话框不能直接切换为 Touch ID。本机能力探测显示 Touch ID 可用，但只检查能力，未执行认证。按 Apple macOS Keychain 说明，若实现，需设计迁入 Data Protection Keychain 并创建受 `SecAccessControl` 保护的项目；迁移需保留 Host ID、证书 pin 与既有 grant，并处理 Host 无前台时无法完成交互认证的情况。此改动也不保证修复当前原因未知的 `SecItemCopyMatching` 挂起。本轮未改代码或用户 Keychain。详见 [Keychain Touch ID 核对](android-a5-android-client.md#2026-11-26-keychain-touch-id-可行性核对)。
- **A5 网络反馈后的当前路由/TCP 复核（18:22–18:26 Asia/Shanghai）：**Mac `en0=192.168.10.239/24` 与 Android `wlan0=192.168.8.7/24` 属于不同 IPv4 子网，双方路由各经本地网关；Mac 临时 TCP listener `192.168.10.239:57355` 未接受来自 Android 的连接，手机端 4 秒超时，listener 15 秒后退出。Host `47321/47322/47323` 无 listener、ADB reverse 为空；未启动 Host 或触发 Keychain。该结果不能证明 SSID 是否相同，也不提供 WSS/配对证据，A5.4/A5.5 继续开放。详见 [A5 当前路由与 TCP 复核](android-a5-android-client.md)。
- **A5 最新双向网络/TCP 预检（18:57 Asia/Shanghai）：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网段，Mac 和 Android 各自 ping 对方 2/2；Android 直连 Mac 一次性端口 `60968` 并收到探针回包，listener 随后退出。Host 未启动、`47321` 无 listener、ADB reverse 为空；没有 Keychain、邀请、配对或 RPC 新结果。该证据更新本轮网络可达性，但不关闭 A5 Host/WSS/Bonjour/NSD 或业务验收。详见 [A5 双向 ping 与直连 TCP 预检](android-a5-android-client.md#2026-11-26-a5-网络再次一致后的双向-ping-与直连-tcp-预检-1857-asia-shanghai)。
- **A3.6 fellow99 Node Android 候选：**Maven Central 上的 `io.github.fellow99:node-runtime:26.13.0` AAR 已下载并独立检查。包大小 `29,219,362` bytes 与维护方 `runtime.lock.json` 一致；AAR SHA-256 为 `463ecc10e317a834ed2d4ba067c01ce0f44a74241fd9a141cb55569a07df284d`，其中 `libnode.so` SHA-256 `bc5d15f825a74ad089087cb4f5eaddb1c178d6152de7171270483e31651094d5`、`libc++_shared.so` SHA-256 `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f` 均与上游锁相符；两库都是 arm64 ELF，所有 `PT_LOAD` 的 `p_align=0x4000`，offset 与 virtual address 对 16 KB 取模相同，`libnode.so` 无 `PT_INTERP`，并依赖包内的 `libc++_shared.so`。AAR 要求 `minCompileSdk=36`，当前 Aggregate compileSdk 为 36；实际 Gradle 集成及与本项目 NDK r28 的共存未验收。上游还发布 `aosp-node-cli` v26.13.0，仓库描述包含 `node`/npm/corepack shim 与 npm JS assets，但该版本 README 明确列为尚未发布 Maven Central，需从 GitHub Release 另行消费；本轮未下载或运行 CLI。候选低于 Node 官方当前安全版 26.13.1；其第三方 NOTICE 文件仍描述 Node 18.20.4 bring-up 并注明发布前需补许可证原文，而 AAR 中未包含 NOTICE/许可证文件。结论：这是值得后续做隔离集成的运行时与 npm/CLI 候选，尚不能关闭 A3.6/A4；需获得安全版本的维护方发行、补齐原生依赖与许可/SBOM/法律审核，再做产品构建和 16 KB 真机验收。制品、来源、局限及本轮静态检查详见 [fellow99 候选复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-26-fellow99-node-android-runtime-and-cli-candidate-review)。
- **A3.6/A4 Termux Node/npm 4 KB app-process smoke（19:49–19:51 Asia/Shanghai）：**在 `/tmp/aggregate-node-apt-26.13.1/apk-probe` 构建隔离 arm64、targetSdk 36 的 debug APK；APK 43,238,536 B，含 Node 26.13.1 executable 与 npm 12.2.3 CLI，以及 11 个原生库（合计 99,180,528 B 解压体积）。Gradle `jniLibs` 忽略 Termux `.so.*` 文件名，本探针临时将其改为 `.so` 并改写 ELF `DT_NEEDED`/`DT_SONAME` alias；设置 `LD_LIBRARY_PATH=nativeLibraryDir`。11 个 ELF 的全部 `PT_LOAD` 均为 `p_align=0x4000` 且 16 KB offset/vaddr 余数相符，APK `zipalign -c -P 16 -v 4` 通过。LGE AN10 Android 15/API 35、页大小 4096 真机单次冷启动成功（492 ms）；child Node 输出 `v26.13.1 / android / arm64`、exit 0；使用 app-private npm assets 的 `npm-cli.js --version` 输出 `12.2.3`、exit 0。未访问网络、运行 `npm install` 或产品 CLI；临时包已卸载并返回启动器。该结果证明的是经改名/ELF alias 处理的 standalone child-process 路径，不是 JNI/in-process `libnode.so` 或 Flutter 产品集成；APT 仓库签名、来源/许可/SBOM、正式发布与 16 KB 真机仍未验收，A3.6/A4 保持开放。详情见 [Termux Node/npm APK 子进程 smoke](android-a3-maintained-runtime-survey-2026-11-20.md#2026-11-26-isolated-android-app-process-smoke)。
- **A5 exact-lock Release Host 启动重试（2026-11-26 20:04 后）：**在 detached worktree `/tmp/aggregate-a5-host-20d1b7e`、提交 `20d1b7e171e8c2f9deb427b1b75188613b376806` 上以已提交锁构建 macOS Release；`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 与 `flutter build macos --release --no-pub` 均成功，锁 SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。App 为 ad-hoc 签名、无 Team ID，`codesign --verify --deep --strict` 通过。Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 同网段，双向 ping 各 2/2。把该临时 Release 窗口明确聚焦后再次从设置页启动 Host；约 25 秒后界面显示通用“Host 启动失败”，未见 SecurityAgent 授权窗口。没有 Host TLS identity 日志；不能确定失败根因。Host `47321/47322/47323` 无 listener，ADB reverse 为空，没有 WSS、Bonjour/NSD、邀请、配对或 RPC。只终止本轮 PID `24664`；另一个 Profile Aggregate 进程未触碰，Android 手机保持启动器前台。没有输入钥匙串密码或更改 Keychain/ACL/身份。此为隔离 Release 启动结果，A5.4/A5.5 仍开放。
- **A5 同网段干净 Release Host 重试（2026-11-26 20:35–20:38）：**Mac `.4/24` 与 LGE AN10 `.7/24` 双向 ping 各 2/2，Android 到 Mac 临时 TCP `55043` 传送固定 payload 成功。以 exact-lock 在 detached worktree `debb10f` 构建 Release，`codesign --verify --deep --strict` 通过，ad-hoc/无 Team ID。设置页启动后先显示“正在启动…”，约 21 秒后显示通用 Host 启动失败；无 SecurityAgent 窗口、相关统一日志记录或 `47321/47322/47323` listener，未产生 WSS、Bonjour/NSD、邀请、配对或 RPC。Host 根因仍未知；手机回到 launcher、ADB reverse 为空，临时 worktree 已清理。A5.4/A5.5 继续开放。完整记录见 [当前同网段 Release 重试](android-a5-android-client.md#2026-11-26-a5-current-network-clean-release-host-retry)。

## 2026-11-26 A3.6 上游来源、许可证与 SBOM 复核

- 核对的 fellow99 Android runtime/CLI 最新配套版本为 Node `26.13.0` 与 npm `11.20.0`，低于当前 Node `26.13.1` 安全版本。上游锁文件固定了许多输入/产物哈希，但没有签名构建证明；runtime README 与锁文件的 NDK/Intl 配置互相矛盾。AAR/发行包的 NOTICE 文件和许可证材料也有缺项或与包内容不一致，未发现绑定发行物的 CycloneDX/SPDX SBOM。
- 该来源可作为后续隔离探针候选，尚不满足产品采用条件。A3.6/A4 保持开放；需继续满足安全版本、可核验来源、完整 native/许可证依赖闭包、产品集成及 16 KB 真机门槛。详细证据见 [A3.6 运行时、CLI 来源与 SBOM 复核](android-a3-runtime-research.md#2026-11-26-maintained-android-node-release-provenance-and-sbom-follow-up)。

## 2026-11-26 A8 当前 HEAD 验收复核

- 当前 HEAD `452ffb0` 的 Android 产品源码、Gradle 配置、manifest、pubspec 与提交锁和已验收基线 `25b405e` 相同；Release APK/AAB 静态 16 KB 检查及 LGE AN10 4 KB 真机冷启动证据可沿用。正式签名及 16 KB 真机运行仍未验证。
- `452ffb0` 非无障碍 app/test 全集为 **373 通过、4 失败**：3 项 macOS UI 断言、1 项共享玻璃 halo 对比阈值。测试不全绿；TalkBack/accessibility 按用户决定排除。详细输入、失败名称和发布门槛见 [A8 验收记录](android-a8-acceptance.md#2026-11-26-当前-head-452ffb0-a8-输入延续与非无障碍套件复验)。

## 2026-11-26 A5 当前提交 Release Host 复验

- 在 `e619f5e` detached worktree 上按提交锁重建 macOS Release 并验签后，从设置页启动 Host。现场采样再次定位在 `active-identity` generic-password 的 `SecItemCopyMatching`/SecurityServer 解密等待；没有 Host listener、WSS、Bonjour/NSD、配对或 RPC。
- 安全弹窗对应已经退出的旧 worktree PID `24664`；按用户先前授权输入凭据并尝试一次性允许，但结果未知，未设“始终允许”或更改 ACL。手机仍在 Launcher，ADB reverse 为空，本轮 Host PID 已关闭。A5.4/A5.5 继续开放；详见 [A5 当前 HEAD Release Host 复验](android-a5-android-client.md#a5-current-head-e619f5e-release-host)。
- **A5 同网段现场回读（2026-11-26）：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 双向 ping 各 2/2；当前没有 Aggregate Host 进程、`47321/47322/47323` listener 或 ADB reverse。SecurityAgent 无可见窗口，但保留一个隐藏的旧 Host TLS Keychain 请求；请求者 PID 已退出，未输入密码或授权，尝试语义关闭后仍无法验证请求消失。未产生 WSS/Bonjour/NSD/配对/RPC 新证据，A5.4/A5.5 继续开放。详见 [A5 同网段现场回读与隐藏钥匙串请求](android-a5-android-client.md#2026-11-26-a5-同网段现场回读与隐藏钥匙串请求)。
- **A3.6 发行状态再核对（2026-11-26）：**Node 官方当前安全版为 `26.13.1`；fellow99 最新 runtime/CLI 仍为 `26.13.0`，nodejs-mobile 官方最新为已 EOL 的 Node `18.20.4`，fogtape 当前 `26.12.1-0` 仍为预发布，所查发行说明没有提供实体设备运行证据。没有一项达到安全版本、来源/许可闭包和 16 KB 实机条件；A3.6/A4 继续开放。详见 [A3.6 维护运行时发行状态刷新](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-26-a36-maintained-android-runtime-release-refresh)。
- **A8 当前 HEAD `9b7c310` Release/4 KB 复验（2026-11-26）：**当前提交的 arm64 产品 APK/AAB 重建、ZIP/zipalign、Bundletool `PAGE_ALIGNMENT_16K`、42 个 ELF `PT_LOAD` 静态检查通过；产品工件未签名。隔离 test-signed `.integration` Release 在 LGE AN10 4 KB 真机冷启动通过，随后卸载并恢复 Launcher；定向目标选择测试 6/6、analyze 通过。本次没有 16 KB 真机，不声明 16 KB 实机通过；正式签名、A3.6/A4/A5/A6 发布门槛继续开放。详见 [当前 HEAD `9b7c310` A8 记录](android-a8-acceptance.md#2026-11-26-当前-head-9b7c310-a8-release-与-4-kb-真机复验)。

## 2026-11-26 A5 非交互 Keychain 诊断与 A8 安全复扫

- **A5 数据读取诊断：**对当前 Host generic-password 的 `active-identity` 执行只读对照：属性查询以 `kSecReturnAttributes` 3 ms 返回；完整数据读取即使使用 `LAContext.interactionNotAllowed=true`、禁止认证界面，仍在 2 秒/25 秒超时；探针没有产生新的认证 UI。结合已有 Release 栈，该阻塞落在 `SecItemCopyMatching` 的数据解密/取值路径；具体根因仍无法区分条目状态/访问策略与 SecurityServer 等待。Touch ID 需要另行设计 Keychain 迁移，不能由此推断能解决该挂起。A5.4/A5.5 未通过；本探针未输入密码或修改 Keychain，本轮仍无 Host listener、WSS、配对或 RPC 新证据。
- **A8 安全复扫与修复：**`app/` 的扫描输入与 `dcdb196` 相同；Codex Security Standard 扫描（`825e1492-7867-4870-be4e-8052a43d22a5`）报告低严重度、高置信度 CWE-400：Android Host WSS 客户端原先未限制入站单帧长度。共享 WSS 协议现在提供 1 MiB 上限，Android 客户端应用该限制，Mac Host 继续使用同值；针对合法、边界、超限文本和二进制帧的回归及相邻配对测试 15/15 通过。详见 [A8 WSS 安全复扫与单帧修复](android-a8-acceptance.md#2026-11-26-当前-android-host-wss-安全复扫与单帧修复)。
- **A8 分片消息边界（2026-11-26）：**已通过共享帧前置检查器在 Android 客户端与 Mac Host 服务端拒绝 WSS 分片/压缩帧，并按 Host WSS 约定限制为单一数据帧、不超过 1 MiB。SDK 解码器收到内容前即拒绝，Android 配对/RPC 与 Mac Host WSS 回归通过。详见 [A8 WSS 分片边界闭合](android-a8-acceptance.md#2026-11-26-wss-分片边界闭合)。该帧策略的第三方分片兼容性仍是明确协议约束，若将来需要支持分片，需先加入有界重组器。
- **A8 当前提交 Release 复验（2026-11-26，`d8c82b0`）：**exact-lock detached worktree 下产品 arm64 APK/AAB Release 构建、16 KB zipalign/ELF 同余/Bundletool `PAGE_ALIGNMENT_16K` 静态检查通过；同一锁的 WSS/配对/RPC 定向测试 49/49、`flutter analyze` 通过。test-signed `.integration` APK 在 LGE AN10 / Android 15 / 4 KB 页真机冷启动通过并自动卸载。产品 APK/AAB 保持 unsigned；本机没有 16 KB 真机，16 KB 运行仍未验收。工件和验证边界见 [A8 当前提交 Release 与 4 KB 真机复验](android-a8-acceptance.md#2026-11-26-当前-head-d8c82b0-release-静态与-4-kb-真机复验)。
- **仍开放：**A3.6 来源/安全版本/许可与 SBOM 闭包、A4 产品端 npm/CLI 选型与集成决策、A5 当前生产 Host 读取/直连 LAN/NSD/配对/RPC、A6 真实音乐账号与播放、正式签名和 16 KB 真机。TalkBack/accessibility 按用户决定不纳入验收。

## 2026-11-26 A5 当前 LAN TCP 前置条件复核

Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 双向 ping 各 2/2；从 Android ADB shell 到绑定 Mac Wi‑Fi 地址的一次性 TCP listener 完成请求/响应，证明当前直连 TCP 可达。该探针不经过 Aggregate App，也不代表 Host/WSS、NSD、配对或 RPC 验收。当前没有 Host listener；`active-identity` Keychain 数据读取/解密挂起仍是 A5 的实际阻塞。详见 [A5 同网段 TCP 直连预检复核](android-a5-android-client.md#2026-11-26-a5-同网段-tcp-直连预检复核)。

## 2026-11-27 A3.6/A4 fellow99 Node + npm/CLI 隔离集成验收

- 在 detached 基线 `b7d2a26` 的临时 arm64 APK 中，fellow99 Node 26.13.0 runtime 与匹配 CLI AAR 的 Gradle 集成构建通过；APK 79,830,343 B，SHA-256 `ab0a6883f786e3a16387f78eb1e639026e4728e6b1d57f2be3dff4eee5253438`。4 个 ELF 的全部 `PT_LOAD` 静态 16 KB 对齐及 `zipalign -c -P 16 4` 通过。
- LGE AN10 Android 15/API 35、arm64、4 KB 真机上，JNI `node::Start`、standalone Node CLI、npm 11.20.0，以及一项预置本地 fixture + 精确 `file:` allowlist lifecycle 均成功。结果只适用于临时 probe、该固定 fixture 和该设备；不构成 Aggregate 产品集成，也没有验证 16 KB 系统运行。
- 候选仍比 Node 官方 26.13.1 安全发行落后一补丁；provenance、NOTICE/许可证/SBOM 闭包、正式签名、包体成本审查及 16 KB 真机仍开放。**A3.6/A4 不关闭，A4.7 的产品端 npm/CLI 能力边界不变。**详见 [A4 详细记录](android-a4-progress.md) 和 [运行时调查](android-a3-maintained-runtime-survey-2026-11-20.md)。

## 2026-11-27 A5 Touch ID 问题与现场网络回读

- 用户询问可否在需要密码时改用指纹。Apple 提供 Keychain Touch ID 支持，但须在项目创建时配置生物识别访问控制并用 LocalAuthentication 读取；当前 Host identity 使用普通登录 Keychain 项，没有 `kSecAttrAccessControl`/`kSecUseAuthenticationContext`，所以现有授权提示无法直接切换为 Touch ID。迁移需要保留既有 Host ID、证书 pin 和 grants，也不能保证修复已复现的 `active-identity` 数据解密挂起。详见 [A5 Touch ID 与网络回读](android-a5-android-client.md#2026-11-27-a5-用户确认网络一致后的现场回读)及 [Apple 文档](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id)。
- 本轮 Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 双向 ping 各 2/2；Android 到 Mac Host 端口 `47321` 返回 `Connection refused`，Mac 无 Host listener，ADB reverse 为空，手机仍在 Launcher。网络可达，不代表 Host/WSS/NSD/配对/RPC 已通过；未重复触发同一 Keychain 读取挂起，A5.4/A5.5 继续开放。

## 2026-11-27 A3.6 fellow99 runtime 与 CLI 发行刷新

- 复核 Node 官方安全公告与 fellow99 两个 Release 页：Node 官方 26.13.1 仍是比较基线；Android arm64 runtime `libnode.so` 与匹配 CLI 仍以 26.13.0 为 Latest，没有 26.13.1 成对发行。没有下载、构建或运行新工件。此前 4 KB 隔离 JNI/npm 样本仍有效，但候选的安全版本、provenance、NOTICE/许可证/SBOM、产品集成与 16 KB 实机门槛继续开放；详见[发行复核](android-a3-upstream-android-runtime-status-2026-11-20.md#2026-11-27-fellow99-android-runtime-and-cli-release-recheck)。

## 2026-11-27 Aggregate-built Node 26.13.1 JNI and npm feasibility update

- A3.6/A4 以官方 Node `26.13.1` 源码做了一次临时 arm64/API 24/NDK r30 `libnode.so` 构建；4 KB LGE AN10 真机上 JNI `node::Start` 成功运行 npm 12.2.2 的本地固定安装用例，精确允许的 lifecycle 脚本又启动同一构建产出的 Node `26.13.1` 子进程。隔离 APK 的 ELF `PT_LOAD` 静态 16 KB 对齐与 `zipalign -P 16` 通过；APK 展开约 100.1 MB。详见 [A3.6 Node 26.13.1 运行时记录](android-a3-runtime-research.md#2026-11-27-aggregate-built-node-26131-arm64-jni-and-npm-candidate)及 [A4 设备端 npm 验收](android-a4-progress.md#2026-11-27-node-26131-local-libnode-jni-and-npm-lifecycle-smoke)。
- 此记录更新此前“尚无 Node 26.13.1 本机构建/实跑工件”的当前状态；不推翻“没有上游成对发行”的调查结论。单次 macOS 构建需手工调整 host 工具链，源码签名/provenance、完整 NOTICE 与二进制 SBOM、陷阱处理器改动安全审查、维护与产品集成、正式签名以及 16 KB 真机运行仍未完成。A3.6 不关闭，A4.7 的产品能力边界不变；A5.4/A5.5 Host 与业务验收也不受本次探针结果替代。

## 2026-11-27 A8 当前 HEAD `7b0ea25` Release 与 4 KB 真机复验

- 当前提交在隔离 worktree 通过 exact-lock Pub、`flutter analyze`、WSS/配对/RPC 定向测试 49/49、arm64 Release APK/AAB 构建、16 KB ELF/ZIP 与 Bundletool 静态检查；产品包未签名且不含 Node/npm 运行时。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机的隔离 `.integration` Release 冷启动通过，验后卸载并恢复 Launcher。该证据不等于 16 KB 系统运行；16 KB 真机与正式签名门槛继续开放。
- 详见 [A8 当前 HEAD `7b0ea25` 复验记录](android-a8-acceptance.md#2026-11-27-当前-head-7b0ea25-a8-release-静态与-4-kb-真机复验)。

## 2026-11-27 A3.6 Node 26.13.1 源码归档签名核验

- 使用 Node 官方发布签名和固定提交的 `nodejs/release-keys` keyring，验证 `SHASUMS256.txt.asc` 的 EdDSA 签名；签名指纹与官方 release-key README 相符。Node `v26.13.1` 源码归档实际 SHA-256 与签名清单条目一致。
- 该结果只关闭该源码归档的签名/哈希核验缺口，不为本机构建的 Android `libnode.so` 提供构建证明。手工构建复现、二进制来源、许可/SBOM、正式签名和 16 KB 真机门槛仍未关闭，A3.6/A4 产品门槛不变。详见 [源码归档 PGP 核验](android-a3-runtime-research.md#2026-11-27-node-26131-source-archive-pgp-verification)。

## 2026-11-27 A3.6 隔离候选 NOTICE 包装复核

- 隔离 NodeProbe APK 的 151 个 npm `LICENSE`/`NOTICE`/`COPYING` 文件与输入树逐路径、逐字节匹配；原 APK 缺少 Node 26.13.1 聚合 `LICENSE` 和 NDK 30 聚合 `NOTICE`。已在临时 NodeProbe 工程中补入这两份原文并离线重打包，新 APK 为 36,681,081 字节，新增 NOTICE 的 SHA-256 与 Node 源码/NDK 30 源文件一致。4 个 arm64 DSO 的 `PT_LOAD` 对齐均为 16 KB，APK `zipalign -P 16` 通过。
- 这是隔离 Debug APK 的 NOTICE 资产包装检查；没有修改 Aggregate 产品代码，也没有在手机安装或运行新 APK。候选 `libc++_shared.so` 的精确来源与许可覆盖仍无法确认，完整二进制 SBOM、可复现构建、法律审查、正式签名与 16 KB 真机执行均开放，A3.6/A4 不关闭，产品端 npm/CLI 边界保持不变。详见 [NOTICE 与二进制许可证边界](android-a3-runtime-research.md#2026-11-27-isolated-node-26131-probe-notice-payload-follow-up)。

### 后续：NDK 30 stripped libc++ 来源核验

- 上一条中“`libc++_shared.so` 来源与许可覆盖仍无法确认”是基于它与 NDK 原始文件的哈希不同；本次找到并复现构建脚本里的 `llvm-strip --strip-unneeded` 后，NDK `30.0.16248370` arm64 sysroot 文件经过相同转换与候选 SHA-256 `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f` 完全相同。NDK 30 根 NOTICE 与含 libc++ 双许可证条款的 `NOTICE.toolchain` 已一起加入最新隔离候选包，来源哈希匹配。
- **supersedes：**仅替换前一条“libc++ 来源未知”的判断；证据为临时构建脚本、`BUILD-METADATA.txt` 和用 NDK 30 `llvm-strip` 独立复现的字节级哈希。A3.6 的全量二进制 SBOM/法律审查、Node 构建可复现性与 attestation、V8 trap-handler 修改安全复核、产品集成、正式签名和 16 KB 真机仍未完成，A3.6/A4 不关闭。完整证据及最新 APK SHA-256 见 [NDK 30 libc++ 与 toolchain NOTICE](android-a3-runtime-research.md#2026-11-27-ndk-30-stripped-libcxx-provenance-and-toolchain-notice)。

## 2026-11-27 A3.6 NOTICE APK 与 CycloneDX 刷新

- 最终隔离 APK SHA-256 为 `ebbc373ce6690e6aa646872c12dd56fb81804350d17c82d17f14b304855a77e1`。Node 26.13.1 LICENSE、NDK 30 NOTICE/NOTICE.toolchain 和 npm 151 个许可证/notice 文件全部包含；按生成器的命名规则重命名 NDK notice 后，CycloneDX BOM 含 154 个 notice 文件组件。
- BOM SHA-256 `236398befe82f07b392a1afb56fd81ad6622c547bc375798c983bb2d38af5fc2`，308 个组件、152 个依赖节点、362 条边，全部引用闭合；358 个 npm 必需依赖边解析，CycloneDX 1.6 Draft 7 schema 校验 0 errors。zipalign 与四个 arm64 DSO 的 16 KB 静态 `PT_LOAD` 检查通过。
- BOM 仍标记 `composition=incomplete`：四个 native DSO 没有许可证字段，Node `libnode` 静态链接清单、Gradle runtime graph、15 个 Android/platform 动态库版本均未闭合，也未完成法律审查。最新 APK 未在设备运行；正式签名与 16 KB 真机门槛仍开放，A3.6/A4 不关闭。详见 [最终 NOTICE APK 与 CycloneDX 证据](android-a3-runtime-research.md#2026-11-27-node-26131-notice-package-cyclonedx-refresh)。

## 2026-11-27 A3.6 libc++ 精确许可证候选映射

- 新增独立于完整静态链接清单的 `--binary-license-inventory` 输入，将隔离 APK 精确哈希、NDK 30 `libc++_shared.so` 的来源/strip 输出哈希及包内 `NOTICE-NDK-30-toolchain` 证据映射到 CycloneDX；候选表达式为 `NCSA OR MIT`，仍待法律复核。固定输入见 [Node 26.13.1 libc++ 候选清单](android-a3-libcxx-license-inventory-node-26.13.1.json)，BOM 和逐项验证见 [A3.6 运行时研究记录](android-a3-runtime-research.md#2026-11-27-exact-libc-license-candidate-mapping-in-cyclonedx)。
- 此更新只替换“4 个 native DSO 均无许可证字段”的旧 BOM 状态：libc++ 现有待审候选字段，另外 3 个 DSO 仍未映射。BOM 仍 incomplete；Node 静态依赖、平台库版本、法律审查、构建 attestation、产品集成、签名及 16 KB 真机门槛均未关闭，A3.6/A4.7 不关闭。

## 2026-11-27 A3.6 全部 packaged native DSO 状态清单

- 将隔离 arm64 Debug APK 的四个原生库全部绑定到 inventory：`libc++_shared.so` 为 NDK 30 来源可复现、许可证候选 `NCSA OR MIT`；JNI bridge、`libnode.so` 与 `libnode_cli.so` 均保留 `unresolved` 许可状态，并分别记录可验证的源文件/Node 源归档与未复现的构建边界。没有把任一未闭合行升级为许可证结论。
- 新清单见 [Node 26.13.1 native library inventory](android-a3-binary-license-inventory-node-26.13.1.json)。生成 BOM `8ec8adca246c27f57bfbd3dd1ce65b2fb1255ef4aa9d798063b87ee71a6e614d` 共 308 components、152 dependency nodes、362 edges；四个 DSO 行全覆盖、358 条 required npm edges 解析，CycloneDX schema 0 errors，composition 仍 incomplete；定向单测 16/16。
- 这项更新完成了四个 packaged DSO 的状态记录，不等于静态 Node/Gradle/platform closure、构建 attestation、V8 trap-handler 复核、法律审查、正式签名、产品集成或 16 KB 真机通过。A3.6/A4.7 仍开放；实现提交 `55b2f2a` 已推送 GitHub/Gitee。

## 2026-11-27 A5 同网段 Debug Host 与钥匙串复验

- Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 当前双向 ping 各 2/2；手机路由为经 `wlan0` 直连。临时 worktree 中的 exact-lock Debug 启动前置 `flutter pub get --enforce-lockfile` 失败（将改变 106 项依赖）；随后仅在该隔离目录普通解析依赖并成功启动 Debug UI，主工作区 lock 未更改。
- 用户提供的凭据经 SecurityAgent secure field 提交两次并尝试一次性“允许”后，提示仍未结束；退出 Debug app 后对残留请求做一次拒绝以清除，不曾选择“始终允许”。Host 按钮回到“启动 Host”，`47321/47322/47323` 无 listener，ADB reverse 为空，手机在 Launcher；没有 WSS、Bonjour/NSD、邀请、配对或 `host.hello`/只读 `connection.list` 新结果。此次无法判断密码是否被接受，也没有查出此前 `SecItemCopyMatching`/SecurityServer 等待的原因。
- 该尝试不是 exact-lock 或 Release 通过证据；A5.4/A5.5 继续开放。完整状态见 [A5 当前 Debug Host 复验](android-a5-android-client.md)。

## 2026-11-27 A3.6 Node 26.13.1 link-stage 复现

- 基于当前隔离候选的既有 object/archive 输出重放生成的链接命令，新增 map 输出后，未剥离 `libnode.so` 与原构建逐字节一致；NDK 30 `llvm-strip --strip-unneeded` 又复现了 APK 内的精确 `libnode.so`。Map 记录 37 个 `--whole-archive` 输入、两个隐式 NDK 静态归档和对应哈希，摘要在 [Node 26.13.1 link-map summary](android-a3-node26.13.1-link-map-summary.json)。
- BOM 随后刷新为 SHA-256 `d7e129ff9752faa8902494c04e110f2640090c2b81e7ac38fef07a649834d5ec`，308 components / 152 dependency nodes / 362 edges，schema 0 errors；Node license status 仍 unresolved，`composition=incomplete`。
- 这关闭了当前候选“链接阶段输出与静态归档输入尚无可核对 map”的缺口；没有重建 C/C++ 源码，也没有完成每个归档对象的来源、许可证和 NOTICE 闭包。A3.6/A4.7 继续开放；正式签名、产品集成、法律审查和 16 KB 真机仍未验收。

## 2026-11-27 A5 Touch ID 可用性与 Host 启动超时线索

- 当前 MacBook Pro `Mac17,9` 的 LocalAuthentication 生物识别策略可用；Touch ID 在设备上可采用，但现有 login Keychain 密码弹窗不能现场切换为指纹。需要迁移到受访问控制的 Data Protection Keychain，并保留 Host ID、证书 pin 与 grants；首次从旧条目迁移仍要完成旧钥匙串授权。参考 [A5 Touch ID 与 Debug Host 再验](android-a5-android-client.md)。
- 隔离 Debug Host 逐项授权后仍未监听。`HostWssTransport` 对身份/服务准备设置 30 秒 timeout，而本轮多个旧 Keychain 提示的授权耗时超过 30 秒；与 UI 的通用启动失败相符，但没有捕获到应用层异常，故仍是待验证线索。A5.4/A5.5 保持开放；当前没有新 WSS/NSD、配对或 RPC 验收证据。

## 2026-11-27 Touch ID 实施前置条件复核

- 用随机 Keychain 测试条目验证时，缺少 app identity entitlement 的已签名最小程序访问 Data Protection Keychain 得到 `errSecMissingEntitlement (-34018)`；手工注入身份 entitlement 的隔离探针未能被 Launch Services 启动。本机当前无 provisioning profile，Runner 配置为 ad-hoc 签名且没有 `DEVELOPMENT_TEAM`。因此还未证明产品可访问受 Touch ID 保护的 Data Protection Keychain 项。
- 暂不把 Touch ID 迁移写进产品身份存储：旧 `active-identity` 读取已在 `SecItemCopyMatching`/SecurityServer 解密阶段等待，不能保证迁移能取回原私钥；存储 entitlement 也未闭合。先补齐有效产品签名与隔离 DPK+Touch ID 往返，再实现并回归身份保持/回滚。没有更改用户 Keychain 或 Host identity。A5.4/A5.5 继续开放。

## 2026-11-27 A3.6 JNI bridge 构建来源子项复验

- 使用当前仓库的 `node_probe.cpp` 与同一 CMakeLists，在 NDK 30.0.16248370 / API 24 / arm64-v8a 下清理并重建临时 JNI bridge；unstripped SHA-256 `df728da0d14de2c72b8227784db66e595b69304701d6a54a168b91c25a6684e9`。`llvm-strip --strip-unneeded` 得到 SHA-256 `20c28530ee1952e96a16bf49e85d975a24cf1742ec30d9f64a9064d42fcc4f0e`，与精确 Node 26.13.1 候选 APK 中的 bridge 字节一致。
- 仅关闭该 APK 的 JNI bridge 源码/编译链接/strip 对应关系缺口；项目授权许可、NDK 静态运行库成员/许可、完整 Node/SBOM/法律闭包、V8 trap-handler 安全复核、正式签名、产品集成与 16 KB 真机仍开放，A3.6/A4.7 不关闭。详见 [JNI bridge 精确构建复现](android-a3-runtime-research.md#2026-11-27-node-26-jni-bridge-source-link-strip-byte-reproduction)。
- 从同一 APK 及两份候选清单重新生成 CycloneDX：376 个组件、192 个依赖节点、443 条边；358 个必需 npm 边均解析，3 个 native license 状态仍 unresolved、composition 仍 incomplete。CycloneDX 1.6 schema/FormatChecker 0 errors、依赖引用闭合，SBOM 19 项定向测试通过。

## 2026-11-27 A3.6 V8 WebAssembly bounds-check smoke

- 源码与一台 Android 15 / 4 KB 真机上的隔离运行确认候选关闭 trap-handler 后使用显式 Wasm 边界检查，越界访问抛出 WebAssembly.RuntimeError。后续静态复核发现 Node 默认 POSIX 启动仍可能安装独立 SIGSEGV wrapper：它未保留原信号处理器；对照 pinned AOSP Android 15 `libsigchain` 源码，存在覆盖保存 debuggerd action 的风险。该风险尚未在 LGE vendor 系统上复现，不把它描述为设备运行结果。
- **A3.6 信号链门槛保持未通过。**在 Android 启动路径跳过该 wrapper、重建并绑定新候选哈希后，还要在 Android arm64 上检查 `node::Start()` 前后的 SIGSEGV/SIGBUS action、验证显式 Wasm OOB，再在隔离可丢弃进程中检查原生故障及 debuggerd/tombstone。详见 [V8 trap-handler / Android signal-chain review](android-a3-node26.13.1-v8-trap-handler-review.md)。
- 上述仅关闭本次限定的显式 Wasm bounds-check 逻辑/4 KB smoke 子项；Android signal chain、Node 全量干净构建与 attestation、NDK implicit archive 和许可闭包、法律审查、正式签名、产品集成及 16 KB runtime 仍未完成；A3.6/A4.7 不关闭。原 smoke 证据见 [A3.6 V8 review and 4 KB smoke](android-a3-runtime-research.md#2026-11-27-node-26131-v8-webassembly-bounds-check-review-and-4-kb-smoke-0617-asiashanghai)。

## 2026-11-27 A3.6 Android signal-wrapper guard candidate

- 已新增 Node 26 Android guard patch，避免 V8 trap-handler 关闭时编入 Node 的 `TrapWebAssemblyOrContinue` SIGSEGV wrapper；在现有 NDK 30 arm64/API 24 构建树上定向重编译 `node.o` 并重链 `libnode.so`。新 `node.o` SHA-256 `07e9f98f31bfc718c57abd29f30b80b8e3a220b2ab8e0a93a30e618e508ca7c5`，unstripped DSO `bd565d18e9b9533d8350a0527e64277ba95ab398982c1e4679cb77fb12f3f65b`，APK 中 stripped DSO `53f042c7497b29b9fd15c5b413c30ace01a97dc3b26c1b6caebc7630dd4aff13`；新调试 APK SHA-256 `56e8eedeef4193fde0b6b754f8bda3d5c7676c484de67011a772548fdf401490`，16 KB `PT_LOAD` 与 APK ZIP 静态对齐、Debug v2 签名检查通过。
- 该 APK 尚未在真机运行：ADB 当前没有设备或 mDNS 项，已知手机地址 `192.168.8.7` 不可达，`adb connect` 报 `Host is down`。因此没有取得新候选的 `node::Start()` 前后 SIGSEGV/SIGBUS action、Wasm 越界或原生故障/tombstone 运行结果；补丁及二进制仍属静态验证，**A3.6 信号链门槛保持未通过**。需在 4 KB Android 真机恢复 ADB 后完成上述单次隔离验收；16 KB 实机仍是单独门槛。
- 完整补丁、增量构建限制及产物绑定见 [V8 trap-handler / Android signal-chain review](android-a3-node26.13.1-v8-trap-handler-review.md#android-guard-implementation-and-incremental-candidate-relink)。整库重新配置副本曾因 Apple `ld` 不支持 `--start-group/--end-group` 而失败，成功产物来自原构建树的定向对象重编译与重链，不代表 clean build 或 attestation。

## 2026-12-04 A3.6 Node26 4 KB signal-chain runner 复验

- 2026-12-04 在 LGE AN10/HNLGE、Android 15/API 35、arm64、`PAGE_SIZE=4096` 上，对隔离 Node 26.14.0 Debug APK 做了一次受控复验。修正后的 runner 自身返回 `PASS`：在 `node::Start()` 前后观察到相同 SIGSEGV/SIGBUS handler 地址与 flags，确认 `libsigchain` 已映射；并从 crash buffer 将同一 probe 进程的 `SIGSEGV`、`SEGV_ACCERR` 与 addon 预先记录的 fault 地址对应起来。随后 force-stop/uninstall 均成功，runner 和只读回读确认探针包已移除、Launcher 仍在前台；没有发送 HOME/触摸输入。
- 此结果更新并取代 2026-12-03“Node 26.14.0 修正后 runner 尚未在设备重跑”的限制；2026-11-27 的 Node 26.13.1 独立 APK 仍未在真机运行，不被这次结果覆盖。此处只关闭 Node 26.14.0 隔离候选的受控 4 KB fault-observation 子项；它不覆盖显式 Wasm OOB 的同轮运行、完整 Node/npm signal-handler 契约、16 KB 设备、正式签名/产品集成、构建来源证明或许可/NOTICE 法律闭包。A3.6/A4.7 整体验收仍开放。详见 [signal-chain probe 记录](android-a3-node26.14.0-sigchain-4kb-probe-preparation-2026-12-03.md) 和 [Node26 运行研究](android-a3-runtime-research.md)。

## 2026-11-27 A5 same-subnet Host retry remains blocked

- 复核 Mac 192.168.8.4/24 与手机 192.168.8.7/24 及 wlan0 直连路由后，构建并启动当前工作树的 Debug Host UI。安全字段凭据提交后，现有 TLS 登录钥匙串提示在尝试“允许”和“始终允许”后仍未消失。没有观察到 Host listener、WSS、NSD、配对或只读 RPC；提示随后关闭，持久 ACL 状态未知。
- 当前同网段路径已满足前置条件；现有 Host 身份钥匙串访问结果未能确认，生产 Host 未启动。A5.4/A5.5 保持开放。详情见 [A5 same-subnet Debug Host retry](android-a5-android-client.md#2026-11-27-a5-same-subnet-current-worktree-debug-host-retry-0617-asiashanghai)。

## 2026-11-27 A3.6 Node 26.13.1 compile-input closure follow-up

- 对现存候选的 3,654 个 Node target object 编译命令逐一运行依赖模式 -M，补足原始 -MMD 未包含的系统头文件。8,760 个唯一输入全部存在并有 SHA-256；覆盖 Node 源码、生成构建输入和 NDK 30 sysroot/toolchain。
- 这只关闭已链接对象的编译器 include-dependency inventory 缺口，不是干净源码构建或 attestation。完整 code-generator 输入和 NDK implicit archive member source map 仍未闭合；法务/许可、正式签名、产品集成和 16 KB 真机也仍开放。A3.6/A4.7 不关闭。详见 [Node 26.13.1 compile-input inventory](android-a3-runtime-research.md#2026-11-27-node-26131-target-object-compile-input-inventory-0646-asiashanghai) 与 [完整清单](android-a3-node26.13.1-compile-input-inventory.json)。

## 2026-11-27 A3.6 generated-source action-input map

- 当前 Node 26.13.1 候选的 517 个生成源码对象、518 个源码路径均已关联到 11 个配置中的 GYP 生成动作；829 条动作输入关系覆盖 820 个唯一声明输入，全部有哈希且没有未解析路径。详见 [生成源码 action/input map](android-a3-node26.13.1-generated-source-map.json) 与 [研究记录](android-a3-runtime-research.md#2026-11-27-node-26131-generated-source-action-and-input-map)。
- 这补齐生成规则和已声明输入的文件级映射；生成器可执行文件自身的源码/编译链接闭包、Python 运行时和动态导入仍未闭合，也没有干净全量构建或构建 attestation。A3.6/A4.7 及许可/法律、正式签名、产品集成与 16 KB 真机门槛继续开放。

## 2026-11-27 A3.6 host generator executable source/link closure

- 为 5 个 Node/V8/ICU host 生成器补齐了当前构建树的链接输入与编译头文件映射：13 个静态库的 2,154 个归档成员全部按序与对象字节匹配；连同 19 个直接对象，共覆盖 2,173 个对象。完整 `-M` 图包含 3,016,847 个依赖关系与 6,457 个唯一哈希输入。详见 [host generator source/link map](android-a3-node26.13.1-generator-tool-source-map.json) 和 [A3.6 研究记录](android-a3-runtime-research.md#2026-11-27-node-26131-host-generator-executable-source-and-link-map)。
- **supersedes：**前一生成源码 map 中“五个 native generator 可执行文件的 compile/link closure 未映射”这一未完成项。现在这些工具的现存二进制、GYP 链接输入、对象及编译器依赖均已哈希；没有 clean relink/rebuild，因而仍无二进制构建 attestation。Python 解释器动态导入、法务/许可、产品集成与签名以及 16 KB 真机门槛仍开放，A3.6/A4.7 不关闭。

## 2026-11-27 A8 当前 HEAD `85863f3` Release 与 4 KB 真机复验

- 当前提交在隔离 worktree 完成 arm64 Release APK/AAB 重建、Bundletool `PAGE_ALIGNMENT_16K`、APK zipalign 与全部 arm64 ELF `PT_LOAD` 16 KB 静态检查；`flutter analyze` 通过。排除无障碍后的测试套件为 386 通过、4 个 macOS UI 失败，不记为全绿。
- 同一源码的隔离 `.integration` Release 在 LGE AN10 / Android 15 / 4 KB 页真机冷启动通过；验后只卸载隔离包，普通 Aggregate 包保留，手机回到 Launcher。
- 这不代表 16 KB 系统实机运行或正式签名通过；A3.6/A4 运行时来源与产品接入、A5 production Host、A6 真实音乐闭环、正式签名及 16 KB 真机仍是开放门槛。无障碍/TalkBack 依用户决定排除。工件、哈希和验证边界见 [A8 当前 HEAD `85863f3` 验收记录](android-a8-acceptance.md)。

## 2026-11-27 A3.6 Python 生成器运行闭包补验

- 在 Node 26.13.1 当前候选的 GYP 动作树中重放 6 个 Python 生成动作，41 个输出都与现有构建树逐字节一致；Python 3.15.2 运行路径及 189 个已加载 Python 文件已哈希归档。
- 同时发现 49 个实际加载的 Node Python 源文件和 3 个直接调用的脚本不在 GYP 动作声明输入中。它们已进入单独的动态导入清单，但当前构建规则仍不会因这些文件变化而自动重建生成结果。
- 后续在隔离源码副本中成功重放 Android `configure`，哈希记录了 20 个 Node Python 源文件、155 个 Python framework 文件、22 个 Python 原生扩展及递归解析到的 27 个原生文件。详见 [configure Python import/native linkage 记录](android-a3-node26.13.1-configure-python-import-closure.json) 和 [A3.6 runtime 研究](android-a3-runtime-research.md)。
- 以上都是观察到的输入/依赖及配置输出清单，不是 Node 干净编译或构建 attestation。Node/NDK/Gradle/Android 平台许可与 SBOM/法律审查、V8 signal-chain 审查、正式签名、产品集成及 16 KB 真机仍开放；A3.6/A4.7 不关闭。

## 2026-11-27 A3.6 Node 26.13.1 clean source rebuild

- 从 PGP 核验过的 Node 26.13.1 官方归档重新构建成功；518 个生成源码路径全部匹配。全量静态链接清单 3,653 个对象里 3,378 个字节完全一致、275 个哈希不同（V8 Torque 152、c-ares 85、libuv 36、OpenSSL 2），每对差异对象都含各自绝对构建根。新旧 strip 后 `libnode.so` 大小相同但 SHA 不同，所以本次不记为可复现构建通过。
- 单对象 `-ffile-prefix-map` 诊断从 GYP 内层 make 直接调用时撞上 macOS `-arch x86_64` 与 Android clang 目标冲突；试验对象已逐字节恢复。这不是产品构建失败，也没有证实该映射可以修复差异。
- **A3.6/A4.7 继续开放。**准确工件哈希、工具/补丁指纹、差异范围及限制见[clean rebuild 比较报告](android-a3-node26.13.1-clean-rebuild-comparison.json)和[Node 26.13.1 运行时研究](android-a3-runtime-research.md#2026-11-27-node-26131-clean-source-rebuild-comparison)。下一步仍需解决 Node/NDK/SBOM 与法律闭包、构建 attestation、V8 signal-chain 复核、产品集成和正式签名；16 KB 真机缺失继续记为外部发布门槛。

## 2026-11-27 A4.7 Android Runtime capability boundary regression

- `app/test/android_runtime_port_test.dart` 7/7 passed：Android 本机只开放 HTTP MCP，拒绝本地 CLI 连接；配对 Host 的 CLI 能力保持 `ExecutionTarget.host` 并通过 Host 路由。本次只确认既有 ADR 0003 的代码回归，没有新增 Node/npm 产品适配器。
- 此项不关闭 A3.6 运行时来源/复现/许可门槛、A5 production Host 或 A6 真实音乐流程；测试范围是本机 Flutter fake/runtime-port，无设备、正式签名或 16 KB 真机证据。详见 [A4.7 回归记录](android-a4-progress.md#2026-11-27-a47-android-runtime-boundary-regression)与 [ADR 0003](decisions/0003-android-local-execution.md)。

## 2026-11-27 A5 existing Keychain identity read diagnosis

- Mac `en0=192.168.8.4` 与 Android LGE AN10 `wlan0=192.168.8.7/24` 当前同网段；手机到 Mac 路由走 wlan0。Host 端口 `47321/47322/47323` 无 listener，手机在 Launcher。
- 对当前 `active-identity` 使用带 `LAContext.interactionNotAllowed=true` 的只读 Swift 探针：属性查询 5 ms 成功；数据读取连续 3 次各超过 6 秒。独立临时 Keychain 条目数据读取 2 ms 成功且已删除（删除复核 `errSecItemNotFound`）。探针未输出 identity 内容，没有授权弹窗、身份改动或 Host 启动。
- 这将故障范围收窄到现有 identity 项的数据读取/解密路径，但不能判定 ACL、密文或 SecurityServer 的具体根因。没有安全的应用单测 seam 可以复现系统解密等待；删除/重建 identity 会破坏 Host 身份且当前无回滚方案，因此不执行。A5.4/A5.5 production Host、发现、配对与 RPC 仍开放；详见 [A5 active identity data-read probe](android-a5-android-client.md#2026-11-27-a5-active-identity-data-read-probe)。

## 2026-11-27 A3.6 NDK 30 implicit runtime license evidence

- 对 Node 26.13.1 / arm64-v8a / NDK 30 的两个隐式静态 archive，9 个 `libunwind.a` 成员中 5 个、287 个 compiler-rt 成员中 55 个出现在 `libnode.so` 的保留输出段；固定 Android LLVM revision 的来源映射分别归到 5 与 16 个唯一保留源文件，21/21 文件哈希匹配。
- NDK r30 toolchain NOTICE 对 compiler_rt 给出 NCSA/MIT 双许可说明；固定 revision 的 `libunwind/LICENSE.TXT` 也给出 NCSA/MIT 双许可说明。与此同时，21 个保留源文件头部均标记 `Apache-2.0 WITH LLVM-exception`；libunwind 专属 `LICENSE.TXT` 未进入候选 APK。保留这些并列证据，等待法务判断适用范围/发行表达式，不修改 `libnode.so` 的 unresolved 状态。A3.6 仍开放。详见 [NDK 30 隐式运行库许可来源复核](android-a3-node26.13.1-ndk-license-research.md)。

> 2026-11-27 A3.6 同路径重建验收：Node 26.13.1 的全新官方源码在原 66 字节构建路径完成 Android arm64-v8a / API 24 / NDK 30 Release 重建；3,653 个静态链接对象、517 个映射目标对象、518 个生成源输出、未剥离 `libnode.so` 及 `llvm-strip --strip-unneeded` 结果均与候选逐字节一致，3 个 `PT_LOAD` 均按 16 KB 对齐。这关闭本地 source-to-binary 可复现性，但不等于正式构建证明；Node/NDK/Gradle/Android 平台许可与 SBOM/法律审核、V8 signal-chain 安全审查、产品集成与签名及 16 KB 真机仍未闭合。A3.6/A4.7 保持开放，产品 npm/CLI 入口继续受限。详见 [A3.6 runtime 研究](android-a3-runtime-research.md)。

## 2026-11-27 A3.6 Node 26.13.1 guarded runtime 4 KB 真机补验

- USB 恢复后，在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页安装并运行隔离 NodeProbe 一次。Node v26.13.1、文件读写、loopback、显式 WebAssembly 越界异常及 `node::Start()` 前后可见 SIGSEGV/SIGBUS action 一致均有真机结果。APK SHA `56e8eedeef4193fde0b6b754f8bda3d5c7676c484de67011a772548fdf401490`；包内 guarded `libnode.so` SHA `53f042c7497b29b9fd15c5b413c30ace01a97dc3b26c1b6caebc7630dd4aff13`。
- 测试注入 `raise(SIGSEGV)` 后观察到两次 `SI_TKILL` native crash；Android 自动重启仍绑定的测试 Service，第二轮再次执行了无条件注入。系统日志确认一次 tombstone 写入 DropBox。该结果没有覆盖同步内存访问故障的 `SEGV_MAPERR/SEGV_ACCERR`，不据此断言 vendor `libsigchain` 符号解析或普通故障必然保留 debuggerd 链。
- 探针已 force-stop 并卸载；用户新闻 App 回到测试前的 `LiveRoomActivity`。测试没有使用 Aggregate 产品包，亦没有操作 Host、Keychain 或配对数据。临时 crash/system 日志路径与细节见 [V8 signal-chain review](android-a3-node26.13.1-v8-trap-handler-review.md#2026-11-27-usb-device-follow-up-patched-node-runtime-smoke) 和 [运行时研究](android-a3-runtime-research.md#2026-11-27-node-26131-guarded-candidate-usb-real-device-follow-up-1404-asiashanghai)。
- **A3.6 继续开放：**此候选已有 Android 15/4 KB 启动与同步内存 fault 证据。后续全新源码干净构建已完成，但产出的 DSO 哈希不同于此轮真机测试过的候选；新哈希尚未实机运行。supported-minimum API、动态 `libsigchain`/`sigaction` 绑定、针对新哈希的运行验收、正式 build attestation、许可证与 SBOM 法务审核、产品集成/正式签名及 16 KB 真机仍开放。没有 16 KB 真机，不标记该项通过。

## 2026-11-27 A5 live network reread during A3 device follow-up

- 14:04 Asia/Shanghai 实时读取 Mac Wi-Fi `192.168.8.4/24` 与 LGE AN10 `wlan0=192.168.31.136/24`；手机到 Mac 的路由选择 `192.168.31.1` 网关。因此当前地址不在同一个 IPv4 子网。此前 08:06 的隔离 LAN/WSS fixture 结果仍限于当时手机 `192.168.8.7` 的环境，不外推到此刻路由；本轮没有测试跨子网 TCP/WSS。
- Mac `47321/47322/47323` 无 listener，ADB reverse 列表为空；手机仍在用户新闻 App `LiveRoomActivity`。本轮没有启动生产 Host、触发 Keychain 或切换手机前台。A5 production Host/身份读取/发现/RPC 的既有门槛不变。

## 2026-11-27 A3.6 guarded Node synchronous memory-fault 4 KB 真机补验

- 在隔离 Node 26.13.1 guarded 候选的临时 JNI 桥中，于 `node::Start()` 返回后映射并保护一个 `PROT_NONE` 页面，再执行 volatile 写入。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 日志记录一次 `SIGSEGV code 2 (SEGV_ACCERR)`；系统将 `tombstone_31` 复制到 DropBox，tag 为 `SYSTEM_TOMBSTONE`。这补齐了本候选在该 vendor OS 上同步内存 fault 的 debuggerd/tombstone 观察。
- 为避免绑定 Service 自动重启后重复故障，临时 JNI 探针先持久化 app-private one-shot marker；日志确认 Android 重启 Service 一次，后续进程识别 marker 并跳过注入。窗口内一条 `SEGV_ACCERR`、一条 tombstone copy；包已卸载，用户 LiveRoomActivity 回到前台，用户 App 进程保持存活。临时源已恢复。
- 该结果不验证动态 `libsigchain` 符号绑定、supported-minimum API、其他厂商、16 KB 页或产品构建。后续的全新源码干净构建通过，但输出 DSO 与已测哈希不同；新哈希还需 4 KB 运行验收。正式 build attestation、许可/SBOM 法务审核、正式集成/签名与 16 KB 真机也仍开放；A3.6/A4.7 不关闭。证据与哈希见 [A3.6 synchronous fault review](android-a3-node26.13.1-v8-trap-handler-review.md#2026-11-27-usb-device-follow-up-patched-node-runtime-smoke) 和 [runtime research](android-a3-runtime-research.md#2026-11-27-guarded-node-26131-synchronous-android-memory-fault-follow-up-1415-asiashanghai)。

## 2026-11-27 A5 network recheck (14:22 Asia/Shanghai)

- Mac `en0=192.168.8.4`，macOS reports no AirPort association；LGE AN10 `wlan0=192.168.31.136/24`，手机默认路由经 `192.168.31.1`，Mac 到手机地址的路由经 `192.168.8.1`。手机到 Mac 的 ICMP 为 `0/1`。本轮状态仍不满足当前同网段/直连验收前置。
- Mac `47321–47323` 无 TCP listener。未启动生产 Host、触发 Keychain、配对/RPC 或切换手机前台；随后 ADB 设备连接消失。此前隔离 LAN fixture 结果仍只适用于其当时网络。A5.4/A5.5 保持开放。

## 2026-11-27 A8 current committed UI Release static rebuild

- At HEAD `22d23ff7531a2165e0a05613c6d569be5fdeb4fe`, shared Flutter `PageFrame`/Settings code passed `flutter analyze --no-pub lib`; arm64 product APK/AAB Release builds succeeded. APK SHA-256 `00baf783215d9ff1424fd92d8dbab7d564045264d496a4cef2b6888de69052d6`; AAB SHA-256 `79d5c07c3a93786436e1b66d7a01f044b5032cb1fd2fcb11023b0a135042b07b`.
- ZIP CRC, APK 16 KB zipalign, all 42 ELF LOAD segments across APK/AAB, official Bundletool 1.18.3 validation and `PAGE_ALIGNMENT_16K` passed. Both product artifacts remain unsigned and contain no Node/npm runtime. `--no-pub` left the modified root lockfile untouched. ADB was disconnected, so there was no new 4 KB device run; no 16 KB physical runtime or formal signing result. A8 static Release gate is current; signed distribution and 16 KB device runtime remain open. See [A8 current Flutter shared UI Release rebuild](android-a8-acceptance.md#2026-11-27-a8-current-flutter-shared-ui-release-rebuild-head-22d23ff).

## 2026-11-27 A8 current UI 4 KB isolated Release cold-start recheck

- The earlier ADB-disconnected status above was superseded after USB ADB reconnected. At the same source HEAD `22d23ff7531a2165e0a05613c6d569be5fdeb4fe`, an isolated `.integration` Release APK (SHA-256 `8b0261a3e1e61bc5e930d98361b9ae984b0042b62f007c81bf09a0b32c54c07d`) passed one `run_android_release_cold_start.py` check on LGE AN10 / Android 15 / API 35 / arm64 / 4 KB. `Status: ok`, `LaunchState: COLD`, PID `12838` remained alive and `MainActivity` resumed. Test signing used only the Android Debug certificate; the `.integration` package was uninstalled afterward, ADB reverse was empty, and the prior foreground activity resumed.
- The product APK was rebuilt after the device run and its hash matched the unsigned artifact recorded above. This does not close production signing or the 16 KB physical-device runtime gate; the cold-start run did not inspect visual screens or Node/npm/CLI, Host, account, or playback workflows.
- Live network preflight read Mac `en0=192.168.8.4/24` and phone `wlan0=192.168.31.136/24`; these are different IPv4 subnets. No Host was started. A5 direct-LAN readiness remains unverified for the current routing state.

## 2026-11-27 A3.6 guarded Node 26.13.1 fresh-source build follow-up

- A fresh official Node v26.13.1 source extraction, new Android configure output, and fresh GYP host/target makefiles completed a full arm64-v8a / API 24 / NDK `30.0.16248370` Release build. `make -j4` returned 0 with 3,769 Android target objects and 2,191 host objects; the build log contains no compiler error markers.
- The new unstripped `libnode.so` SHA-256 is `3256bd18b633d48f9d0417553141cae0dc56f2a05caa4b6d891149fafb433a49`; stripped output is `5772a4fbecea3810122cfcbdb1148932bc3f58738bb7ea23a1d4752e39d9bbfa`. Three `PT_LOAD` segments are aligned to `0x4000`, and Node's WebAssembly `SIGSEGV` wrapper symbol is absent. These DSO hashes differ from the earlier guarded candidate exercised on the 4 KB phone; no device test was run against this new output, so its runtime evidence remains open. The local clean-source build sub-check is complete; formal build attestation, legal/SBOM review, supported-minimum API, dynamic `libsigchain`, product integration/signing, and a physical 16 KB device remain open. A3.6/A4.7 stay open and product npm/CLI remains gated. Detailed provenance is in [A3.6 guarded Node clean-source build review](android-a3-node26.13.1-v8-trap-handler-review.md#2026-11-27-guarded-node-26131-fresh-source-build-follow-up).

## 2026-11-27 A5 live network recheck after user confirmation

- Initially macOS `en0` retained `192.168.10.239` while reporting no AirPort association; `ws-5g` was in the saved-network list and Wi-Fi power was on. Attempting to join the phone's SSID returned `-3900 tmpErr` without a Keychain prompt. A fresh read then showed `en0=192.168.8.4`, still not associated; the phone remained on SSID `ws-5g`, `wlan0=192.168.31.136/24`. Mac routing to the phone went through `192.168.8.1`.
- Final bidirectional ICMP recheck lost all packets (Mac-to-phone `0/2`; phone-to-Mac `0/2`). No Host was started, no Keychain prompt was triggered, and no pairing/RPC was attempted. A5 direct-LAN and production Host acceptance remain open until the current network path is reachable; the previously passed isolated WSS fixture remains limited to its recorded network and identity.

## 2026-11-27 A3.6 fresh guarded DSO API 24 symbol-set check

- Against the newly clean-built guarded `libnode.so` hash `3256bd18b633d48f9d0417553141cae0dc56f2a05caa4b6d891149fafb433a49`, NDK `30.0.16248370` API 24 arm64 stubs report no missing names or symbol-version mismatches among 571 strong undefined DSO imports. The matching NDK `libc++_shared.so` has 163 strong undefined imports, also with no missing names or version mismatches against API 24 `libc.so`, `libdl.so`, and `libm.so`; 8 weak undefined `libnode.so` names were excluded.
- This is a static NDK symbol-interface check, not an Android 24 device run or guarantee of runtime namespace behavior. The new DSO has not been run on the existing 4 KB phone because its hash differs from the previously tested binary. A3.6/A4.7 remain open; see [A3.6 fresh-source build and API 24 symbol review](android-a3-node26.13.1-v8-trap-handler-review.md#2026-11-27-fresh-guarded-node-26131-api-24-ndk-stub-symbol-audit).

## 2026-12-01 A5 当前网络回落复核

- 短暂读数中 Mac `192.168.31.217/24` 与 LGE AN10 `192.168.31.136/24` 双向 ping 各 2/2；随后 Mac 切回 `192.168.8.4/24`、手机变为 `192.168.31.137/24`，跨网段 TCP 探针超时、双向 ping 各 0/1。说明当前同网段路径不稳定，不满足 production Host/WSS 实机验收前置。
- 本轮没有 production Host listener、Keychain 新结果、邀请/配对或 RPC；临时 `.integration` 包已卸载，普通 Aggregate 与新闻 App 包保留。详情见 [A5 网络瞬时同网段后回落与清理](android-a5-android-client.md#2026-12-01-a5-网络瞬时同网段后回落与清理-1710-asiashanghai)。A5.4/A5.5 仍开放。
- 17:22 Asia/Shanghai 的地址/路由复核仍为 Mac `192.168.8.4/24`、手机 `192.168.31.137/24`，两端分别路由经 `.8.1` 与 `.31.1`；新闻详情页仍在前台。未触碰手机、启动 Host 或重试 TCP/WSS。

## 2026-12-01 A5 同网段 Host 现场复核与 A8 Release 静态重建

- **A5：**Mac `192.168.8.4/24` 与 LGE AN10 `192.168.8.7/24` 双向 ping 各 2/2，临时 TCP 探针成功；当前 Release Host 曾监听 `47321`，停止后端口已关闭。Android 旧 Debug 安装停留在启动页，当前工作树重新部署后可显示首页和 Mac Host 设置面板。未提交邀请/配对、Mac 批准或 RPC；未输入钥匙串密码，Host ACL 结果未知，A5.4/A5.5 保持开放。详见 [A5 同网段 production Host 启动与清理](android-a5-android-client.md#2026-12-01-a5-同网段-production-host-启动前台复核与清理)。
- **A8：**在干净 detached worktree 对 HEAD `56d0bbf` 重建 arm64 Release APK/AAB；锁 SHA 与 `ae407a8` 基线一致，analyze、APK `zipalign -P 16`、Bundletool `validate`/`PAGE_ALIGNMENT_16K`、两个归档 CRC 及 7 个 DSO 共 20 个 ELF `PT_LOAD` 的 16 KB 静态检查通过。产物未签名、未安装；无 16 KB 真机。正式签名和实机门槛继续开放，详见 [A8 当前 HEAD Release 静态复核](android-a8-acceptance.md#2026-12-01-head-56d0bbf-arm64-release-rebuild-and-16-kb-static-checks)。

## 2026-12-01 A5 no-Keychain 离线协议与 WSS 回归补充

- 当前 `app/` 工作树中 12 个 A5 定向文件合并回归 **99/99 passed**，涵盖协议、配对/撤销、setup/runtime dispatch、Host 生命周期、Android 配对客户端、mock discovery、loopback socket、fixture TLS/WSS 与 factory。
- 只使用 Dart fake/in-memory 数据、mock MethodChannel、本机 loopback 和 fixture 证书/身份；未调用 Keychain API，未启动 production Host，未访问 LAN/Bonjour，也未操作手机。有关用例中的“late Keychain result”是 fake `Completer`。
- 这补充离线逻辑和本机传输夹具证据，不关闭 A5.4/A5.5：真实 Keychain 身份、生产 Host/WSS/Bonjour、真机 Android NSD、真实配对与只读 RPC 仍未由本次回归验证。

## 2026-12-01 A3.6 Node 26.14.0 Python configure/generator 闭包补验

- 六个 Python 生成动作在独立输出目录重放成功，41/41 输出匹配现有构建树；189 个导入文件已哈希。重新解压源码并运行 configure 只生成配置，不编译对象：158 个 Python/Node 导入文件及 27 个 Python.framework native 文件闭包已记录。
- 新旧 configure 输出的 9 个 makefile 差异已分类：2 个在路径/中间标识规范化后相同，5 个只有后缀规则顺序不同，2 个 action 只有 `mkdir -p` 参数顺序不同；没有用这 5 个规则顺序变体执行干净目标构建，因此完整 configure parity 仍开放。Node 源码归档签名已用隔离 PGPy 验证并与两个官方发布密钥列表交叉核对；PGPy 本身没有检查吊销状态、自签名或禁用标记；同日后续 OpenPGP.js 6.3.3 检查了所提供证书的自签名及证书内吊销状态，外部/后续吊销和本机 GPG disabled 状态仍开放。
- 五个 Node/V8/ICU host generator 均有定向干净重建证据（四个本轮、node_js2c 另有此前 fresh-configure 证据）；完整 build attestation、NDK 隐式归档编译命令、完整 SPDX/NOTICE 与法务审查、正式产品集成/签名、当前 DSO 的 4 KB 执行及 16 KB 真机仍开放。A3.6/A4.7 不关闭，产品 npm/CLI 仍 gated。详见 [Node 26.14.0 Python 闭包与签名验收](android-a3-runtime-research.md#2026-12-01-node-26140-release-signature-and-configure-makefile-analysis)。

## 2026-12-01 Android 侧 no-Keychain 本地回归扩展

- `flutter analyze --no-pub lib` 无问题；额外 Android 侧配对/WSS、HTTP/MCP/runtime 与 widget 测试 **37 项通过**（36 项组合回归 + Android 主题变体 1 项）。WSS 流程只使用 loopback 与 fixture 身份/证书，mock discovery 和临时目录，没有真实设备或外部网络。
- 同一宽范围命令包含一条 macOS 主题测试变体，因 `same(ThemeSwitchCalibration.reference)` 身份断言失败（见 `android-a5-android-client.md`），所以不计入 Android 结果；Android 变体已独立通过。该离线证据不改变 A5.4/A5.5 未验收状态；A7 无障碍仍依用户决定排除。

## 2026-12-01 A3.6 NDK 隐式运行库配置来源补核

- 绑定 NDK r30 的两个隐式归档（compiler-rt builtins 287 成员、libunwind 9 成员）与固定的 Android LLVM/llvm_android 源码提交，恢复其 arm64 API 21 / aarch64-linux-android21 Release/PIC 构建配置及主要 CMake 选项。
- NDK 两个隐式归档原始 per-object compile_commands.json、动态构建路径、归档字节重建与目标对象比对仍缺失；Node 显式链接对象的命令已在下方单独导出。因此只关闭了“上游配置规则来源”子项，没有关闭 NDK 隐式归档编译命令闭包或 A3.6。详见 [NDK 归档构建配置分析](android-a3-runtime-research.md#2026-12-01-node-26140-ndk-implicit-archive-build-configuration)。

## 2026-12-01 A3.6 Node 26.14.0 编译命令与 host generator 补验

- 从既有候选 GYP depfile 侧车导出并逐项重核 3,654 个 Android 对象的实际编译命令：depfile hash、命令 hash、目标对象和编译器路径全部匹配原编译输入清单；详情见 [编译命令 JSONL](android-a3-node26.14.0-compile-commands.jsonl) 与[验证摘要](android-a3-node26.14.0-compile-commands.json)。导出器 [capture_node_compile_commands.py](../tool/android/capture_node_compile_commands.py) 的定向单测 3/3 通过。
- 从 fresh configure 树单线程构建 `node_js2c` 并重放生成 action；35,440,318 字节 `node_javascript.cc` 与候选及 generated-source map 完全一致。此 host 构建用了临时 Darwin archive/link 参数适配，不能替代未修改的 Linux/ELF host 构建证明；完整证据见 [node_js2c build evidence](android-a3-node26.14.0-node-js2c-build-evidence.json)。
- 剩余 NDK 隐式归档实际逐对象命令、剩余生成器动作输出闭包、正式 build attestation、法务/NOTICE 审查、产品签名以及此 DSO 的 4 KB/16 KB 真机执行均未完成；A3.6/A4.7 保持开放。本轮没有访问 Keychain、手机或 production Host。

## 2026-12-01 A3.6 Node 26.14.0 SPDX source-marker 盘点

- 对 compile-input inventory 的 8,760 个源码、生成文件、NDK 与外部头文件输入重新验证 SHA-256 后，扫描完整文件的字面 SPDX 标记：1,124 个文件出现标记，1,129 行；其中 NDK 输入 966 个、Node source/generated 输入 158 个。逐文件证据见 [SPDX header JSONL](android-a3-node26.14.0-spdx-header-observations.jsonl) 与[summary](android-a3-node26.14.0-spdx-header-observations.json)，生成工具 [generate_node_spdx_header_observations.py](../tool/android/generate_node_spdx_header_observations.py) 的定向测试 3/3 通过。
- 没有标记的 7,636 个文件保持未知；该结果只记录源文件文本，不推导二进制 SPDX、NOTICE 完整性或法务批准。A3.6/A4.7 仍开放；本轮没有访问 Keychain、手机或 production Host。


## 2026-12-02 A3.6 四项 host generator clean rebuild

- 从 SHA-256 固定的 Node 26.14.0 源码归档在独立临时树重新 configure，macOS arm64 host 以 `nice -n 19 -j1` 构建 `gen-regexp-special-case`、`genccode`、`mksnapshot`、`torque`。三项二进制与现有候选哈希一致；`mksnapshot` 二进制哈希不同，但重放 Android arm64 动作后 `snapshot.cc` 与 `embedded.S` 均逐字节匹配。
- 用记录中的 fresh macOS arm64 Torque executable 在新建且执行前不存在的输出目录重跑 action，进程退出码 0；generated-source map 声明路径与新目录文件集合精确相等，1,245/1,245 输出 SHA-256 与候选 baseline 相同，495/495 链接 V8 Torque generated-source 全部匹配。逐文件新运行清单见 [Torque fresh replay JSONL](android-a3-node26.14.0-torque-fresh-empty-replay-2026-12-02.jsonl)，执行/路径摘要见 [JSON](android-a3-node26.14.0-torque-fresh-empty-replay-2026-12-02.json)。这是 macOS host action replay；不是原始 Linux release 构建复现或正式 attestation。先前输出复放清单见 [Torque 对照 JSONL](android-a3-node26.14.0-torque-output-replay.jsonl)。初次 genccode 定向复放使用 hash-match 的候选中间输入；该轮缺少 icutrim/rename 前置链，后续补验见下方独立复放记录及全量构建证据。
- V8 host/target 源文件选择补丁的 3 项定向测试结果保留在 host-generator evidence。full-build evidence 现已逐项比较 11 个 GYP generator actions 的 1,291/1,291 声明输出及 517 个 generated-source compile inputs，均与候选哈希匹配；独立 fresh Torque、Inspector Protocol、postmortem actions 复放细节见 [V8 replay follow-up](android-a3-node26.14.0-v8-generated-output-replay-hash-followup-2026-12-02.md)。Inspector Protocol action 另产生 12 个未声明 Jinja cache side files，已单独记录。输出匹配覆盖不等于递归 generator executable/runtime 闭包、原始 Linux host 复现或正式 build attestation；A3.6/A4.7 仍开放，未决项包括 NDK 隐式归档原始命令、法律/NOTICE、产品签名及 16 KB 真机运行。本轮没有访问钥匙串、手机或 production Host。

## 2026-12-02 A3.6 ICU small-data generation chain 独立复放

- 从 fresh Node 26.14.0 源树读取完整 ICU 数据输入（33,107,952 字节，SHA-256 `f294f567…0499`），使用 `arm64`、`icu_small=true`、`en,root`、ICU 78 配置，在独立临时输出目录成功完成 `icutrim → rename/copy → genccode`。
- 精简 DAT 与配置名称 DAT 均为 3,906,288 字节、SHA-256 `bf06ea3e…8d42d`；`icusmdt78_dat.c` 为 11,855,094 字节、SHA-256 `139a2223…fd9da`。三个结果逐一与候选构建树匹配。工具摘要、命令参数、源输入与配置、输出 hash、manifest 和日志 hash 见 [host generator rebuild evidence](android-a3-node26.14.0-host-generator-rebuild-evidence.json) 的 `icuSmallDataChainReplay`；全量 fresh `make node` 对 fresh `icupkg`/`iculslocs`/`genccode` 的复核见 [full-build evidence](android-a3-node26.14.0-full-build-evidence.json)。早先单独尝试失败的日志保留为历史，不再代表当前链条状态。
- ICU small-data 结果与候选匹配；随后对 fresh 全量构建输出树按生成源映射逐项比对 11 个 configured generator actions 的全部 1,291 个声明输出，1,291/1,291 匹配；映射中的 517 个 generated-source 编译输入（70,357,822 字节）也全部匹配。逐文件清单见 [full-build generated output comparison JSONL](android-a3-node26.14.0-full-build-generated-output-comparison.jsonl)，汇总与日志锚点见 [full-build evidence](android-a3-node26.14.0-full-build-evidence.json)。这关闭候选配置生成 action 的声明输出字节对比；不关闭 generator executable/runtime 的递归输入闭包、NDK 隐式归档原命令来源、正式 build attestation、SPDX/license/NOTICE 法务结论、产品签名或 4 KB/16 KB 真机运行。整个阶段未访问钥匙串、手机、production Host、LAN WSS、Bonjour 或前台 UI。


## 2026-12-02 A3.6 full-build generated output comparison

- 使用 pinned candidate 的 [generated-source map](android-a3-node26.14.0-generated-source-map.json) 中 11 个 generator action 的 `outputPaths`，在 fresh Node 26.14.0 全量 arm64/API 24 构建树与候选树之间逐项比较原始文件 SHA-256。全部 1,291 个声明输出存在且匹配，按 action 的计数和逐文件 hash 见 [comparison JSONL](android-a3-node26.14.0-full-build-generated-output-comparison.jsonl)；517 个映射到编译对象的 generated-source 输入（70,357,822 字节）也逐个匹配映射 hash。
- 构建日志记录了十项 action 的执行位置；`run_mksnapshot` 的两个映射输出另有 fresh host tool 定向复放结果，见 [host-generator evidence](android-a3-node26.14.0-host-generator-rebuild-evidence.json)。所有 action 输出的 full-build-tree 文件也在逐文件清单中匹配候选。
- 这关闭的是当前映射范围内 configured generator actions 的声明输出字节对比，不构成递归 generator 输入闭包、unmodified Linux host 重建或 formal build attestation。设备运行、签名、法律审查和 NDK 隐式归档原命令来源仍未闭环；本次只做离线证据核验。


## 2026-12-02 A3.6 generator declared input comparison

- 对 generated-source map 列出的 1,343 个 declared inputs 逐项比对 source-map 哈希、候选树与 fresh 全量构建树：818 个 source-tree 输入全部匹配；525 个 generated-build 输入中 523 个匹配。仅 `mksnapshot` 与 `node_js2c` 两个 host 工具二进制与候选 hash 不同，精确值及全量逐项记录见 [generator input comparison JSONL](android-a3-node26.14.0-full-build-generator-input-comparison.jsonl) 与 [full-build evidence](android-a3-node26.14.0-full-build-evidence.json)。候选树的 1,343 项全部匹配 generated-source map。
- 尽管上述两个 host binary 不同，`mksnapshot` 映射输出与 `node_js2c` 生成的 `node_javascript.cc` 均与候选逐字节一致；对比证据不推断二进制差异的成因，也不视为二进制可复现性通过。递归 generator runtime/source closure 和 formal build attestation 仍未关闭。


## 2026-12-02 A3.6 host generator object and archive comparison

- fresh 全量构建树中的 2,172 个 mapped host object 均存在；1,984 个整文件与候选完全一致。其余 188 个整文件虽有 hash/size 差异，但所有对象的 Mach-O `__TEXT,__text` 和 text relocation 记录都逐字节一致；不同 section 只涉及 `__cstring` 构建根路径和/或 DWARF。152 个变化的 `__cstring` 在将 fresh/candidate 根路径归一后完全相同。逐文件数据见 [host object comparison JSONL](android-a3-node26.14.0-full-build-host-object-comparison.jsonl)。
- 13 个候选 host archives 的 2,153 个成员顺序均符合映射并与候选 object payload 对应。fresh 树为 2,154 个成员；唯一新增项是 host `libuv.a` 的 `random-getentropy.o`，其 payload 与 fresh Mach-O host object 一致。该成员与 `uv.gyp` 新增的 macOS host `uv_sources_apple` 选择相符（该列表含 `random-getentropy.c`）；日志只找到对应的 Android target compile 行，没有找到直接的 host compile 行，因此 host 原始编译命令仍未知。逐 archive hash、成员数和 payload 对比见 [host archive comparison JSONL](android-a3-node26.14.0-full-build-host-archive-comparison.jsonl)。
- 这证明本次对象代码节和重定位结果一致，并定位了一个 host-only libuv 成员差异；不证明 host archive 字节可复现，也不关闭 generator 的递归源/命令闭包或正式 build attestation。`mksnapshot`/`node_js2c` 二进制仍与候选不同，其他 A3.6/A4.7 法务、签名和设备验收保持开放。

## 2026-12-02 A3.6 NDK 隐式运行时归档独立重建对比

- 固定 LLVM 源码提交中的 503 个映射文件均通过 SHA-256 校验。`libclang_rt.builtins-aarch64-android.a` 的 287 个成员名/顺序一致，其中 126 个成员字节完全相同、159 个除 `.comment` 外 ELF sections 相同、2 个对象有剩余代码节差异；`libunwind.a` 的 9 个成员名/顺序一致，其中 2 个字节完全相同、7 个除 `.comment` 外各节相同。
- 这是基于本机 macOS NDK Clang 的独立构建比较，不代表原 NDK Linux 编译器、sysroot 或补丁的精确复现。原始逐对象命令和正式 attestation 仍未获得；A3.6/A4.7 不关闭。完整证据见 [NDK archive rebuild evidence](android-a3-node26.14.0-ndk-archive-rebuild-evidence.json)，未访问钥匙串或 Android 设备。

## 2026-12-02 A3.6 NDK 隐式归档独立重建命令清单

- 为本机独立重建记录了 296 个 compiler-rt/libunwind 归档成员编译命令：296/296 命令存在于对应 Ninja graph，296/296 输入哈希匹配固定源码映射，296/296 编译对象匹配独立重建归档 payload。与 NDK 候选归档成员逐字节相同的计数仍为 126/287 与 2/9；另 159 和 7 个成员除 `.comment` 外 sections 相同，2 个代码节差异已分析。完整逐成员清单见 [NDK archive rebuild command evidence](android-a3-node26.14.0-ndk-archive-rebuild-command-evidence.jsonl)。
- 命令记录来自本机 macOS-hosted rebuild 的配置 Ninja graph，不是原始 NDK Linux 构建执行日志；原始 build commands、sysroot/compiler feature 配置与 formal build attestation 仍缺。该项补齐的是独立重建命令可审阅性，不能关闭原始发行构建证明。A3.6/A4.7 继续开放；本次未运行测试、访问钥匙串/手机或启动 production Host。

## 2026-12-02 A3.6 Node 26.14.0 SPDX 表达式候选映射

- 已覆盖当前静态链接清单的全部 28 个源码组件及 package-only APK 的 `libc++_shared.so`：登记的 38 条许可文件证据哈希 38/38 与本机 Node/NDK 文件匹配；另有一条 V8 内嵌 SipHash 文件级 CC0-1.0 候选补充证据。表内 21 个源码组件有完整组件级“候选、待法务审核”表达式，6 个 unresolved；Node 仅对自有代码有候选、其混合归档来源仍部分 unresolved，因此共有 7 个来源组件未完整解决；`libc++_shared.so` 另未解决。详见 [许可证据候选报告](android-a3-node26.14.0-license-research.md)。
- 未修改 CycloneDX：仍为 70 个组件、0 个 `licenses` 字段，`composition=incomplete`。临时 package-only APK 未发现命名为 license/notice/copyright 的条目，但该枚举不覆盖任意文件内容。源/归档许可范围、完整 NOTICE 交付和法律复核均未完成；不据此开放产品 npm/CLI。未运行测试、访问钥匙串/手机或启动 production Host；A3.6/A4.7 继续开放。

## 2026-12-02 A3.6 libuv 许可源码范围补核

- 从 Node 26.14.0 当前静态对象映射核对 `libuv.a` 的 36 个对象和 36 个唯一源码路径；全部源码 SHA-256 与对象映射记录相符。Android 编译输入包含 `deps/uv/include/uv/tree.h`，其头文件由 `deps/uv/src/unix/loop.c` 引入；`libuv.a(inet.o)` 对应 `deps/uv/src/inet.c`，归档成员 payload 与对象字节一致。
- `deps/uv/LICENSE-extra` 将 libuv 核心外的 `tree.h` 归为 BSD-2-Clause、`inet.c` 归为 ISC；核心 `deps/uv/LICENSE` 为 MIT。因此把 `uv` 从 unresolved 更新为 `MIT AND BSD-2-Clause AND ISC` 的源码范围候选，仍待法务审核。`LICENSE-docs` 不在该 archive source map 或 compile-input 清单内。哈希、映射和边界见[独立补充记录](android-a3-node26.14.0-uv-license-scope-followup.json)。
- **历史候选计数（已被 2026-12-03 链接输入范围复核取代）：**当时按根 LICENSE/README 与许可文本登记了 22 个源码范围表达式候选和 5 个 unresolved；该统计未证明每个组件的全部链接来源与通知适用范围。当前结论见[候选范围审计](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md)：CycloneDX 仍为 70 个组件、0 个 `licenses` 字段且 `composition=incomplete`，A3.6/A4.7 继续开放。
- 只做本机文件、编译输入清单和对象映射哈希核验；未运行测试或构建，未访问 Keychain、密码、手机/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 ncrypto 许可范围补核

- Node v26.14.0 根 LICENSE 规定 Node 许可覆盖非外部维护代码，列举的外部维护库中没有 ncrypto；ncrypto README 将其描述为 Node.js crypto 的内部实现。静态对象映射将 `ncrypto.cc` 和 `engine.cc` 分别绑定到 `libncrypto.a`、`libncrypto_engine.a`；compile-input inventory 包含共同头文件 `ncrypto.h`，三项哈希均与候选源树一致。
- 据仓库级许可规则和内部实现说明，将 ncrypto 更新为限该源码范围的 MIT 表达式候选。这是对上游范围的推断而非法律批准；OpenSSL 是单独映射的组件，不扩展到整个 `libnode.so` 或 APK。完整文件映射及哈希见[ncrypto 许可补充记录](android-a3-node26.14.0-ncrypto-license-scope-followup.json)。
- **历史候选计数（已被 2026-12-03 链接输入范围复核取代）：**当时把 23 项记为完整表达式候选、4 项 unresolved；该统计不等于逐组件链接输入许可范围已闭合。当前复核将 11 项保留为列明源码范围候选、11 项留待补充/确认来源、1 项标明示可选分支但实际发行选择未知。Node 自有代码范围推断、`libc++_shared.so` 许可、通知闭包与法律审查仍未解决；CycloneDX 仍为 70 个组件、42 个依赖节点、0 个 `licenses` 字段且 `composition=incomplete`，A3.6/A4.7 及 npm/CLI gate 继续开放。
- 仅核对本机源码、对象与编译输入清单及 Node v26.14.0 上游 LICENSE/README/GYP 文件；未运行测试或构建，未访问 Keychain、密码、手机/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 NDK cpufeatures 许可冲突复核

- `libzlib.a(cpu-features.o)` 的静态映射绑定到 NDK r30 `sources/android/cpufeatures/cpu-features.c`；compile-input inventory 含其 `cpu-features.h`。源码和头文件各自的哈希均已与本机 NDK 30.0.16248370 核对。
- 文件头仅含源码与二进制再分发两项条件及免责声明，属于 BSD-2-Clause 风格；同目录 `NOTICE` 明示 Apache-2.0。现有证据不能确定 Apache NOTICE 是额外授权、总括声明还是打包级 notice，故 cpufeatures 仍 unresolved，不写 `OR`/`AND` 组合。详见[独立冲突证据](android-a3-node26.14.0-cpufeatures-license-conflict-followup.json)。
- NDK 自带 README 将库标为 legacy-only；[Android NDK CPU features 指南](https://developer.android.com/ndk/guides/cpu-features)当前标注 deprecated 并称未来 NDK 会移除。该信息提示后续维护时应评估迁移，但不说明当前 Node 26.14.0 候选构建失效；本次未改运行时或重新构建。
- **历史候选计数（已被 2026-12-03 链接输入范围复核取代）：**当时记录的“23 个完整源码组件候选、4 个 unresolved”按许可文本候选表计数，并未证明全部链接输入和通知范围。当前候选/未决口径见[范围审计](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md)：11 项为所列源码范围候选、11 项需补充/确认来源、1 项实际发行选择未知。CycloneDX 仍为 70 个组件、42 个依赖节点、0 个 `licenses` 字段且 `composition=incomplete`；未运行测试或构建，未访问 Keychain、密码、手机/ADB、Host、LAN 或 UI。

## 2026-12-02 A8 当前提交输入连续性核验

- 将当前 HEAD `4852ed9` 与 2026-12-01 已做 Release 静态和 4 KB 冷启动验收的 `56d0bbf` 比较，`app/`、根 `pubspec.yaml` 和 `pubspec.lock` 无差异；中间提交 `669f6fd` 与 `4852ed9` 均只改文档。既有 APK/AAB 静态 16 KB 检查和 4 KB 冷启动证据可沿用于当前**已提交产品输入**。
- 这只是提交输入身份核验，不是新构建或新实机运行。工作区未提交的测试、设计稿和 lockfile 改动被排除；未触碰手机、钥匙串或无障碍测试。正式签名与 16 KB 真机运行仍开放。详见 [A8 验收记录](android-a8-acceptance.md#2026-12-02-current-head-4852ed9-a8-committed-input-continuity-check)。

## 2026-12-02 A3.6 Node 26.14.0 候选配置回放

- 在隔离临时源树重新执行候选 `android-configure` wrapper（NDK r30、API 24、arm64）。候选与回放 `config.gypi` SHA-256 完全一致；九个 makefile 的路径归一化分类为 6 个相同、2 个仅规则顺序不同、1 个 Torque action 仅 `mkdir -p` 参数顺序不同。详见 [候选配置回放证据](android-a3-node26.14.0-configure-candidate-replay-evidence.json)。
- `libffi`、host/target `v8_zlib`、Inspector headers、Torque 和 `v8_snapshot` 定向构建均成功；Torque 的 1,245 项输出、`snapshot.cc`/`embedded.S` 及 `node_base` 中 `node_js2c` 规则生成的 `node_javascript.cc` 实际内容哈希与候选/full-build manifest 匹配。首次 host 链接遇到临时空 `libv8_zlib.a` 后，使用既有 host ar wrapper 重建该归档并成功重跑。
- 当时用户曾要求至 2026-12-03 10:00（Asia/Shanghai）只进行不访问钥匙串、不要求输入密码且不打断操作的工作；之后用户明确撤销该一次性时间约束。当前有效规则为每天 18:00 至次日 09:30（Asia/Shanghai）不申请访问钥匙串。本次只在隔离临时树做离线构建和哈希核验，没有访问手机、Host、LAN 或 UI。`libnode_base.a` 整体 target 未构建；原始 Linux 构建证明、完整法务/NOTICE、产品集成/签名及设备运行门槛仍开放。A3.6/A4.7 不关闭，产品 npm/CLI 继续受限。

## 2026-12-02 A3.6 V8 内嵌 SipHash 许可范围补核

- 从静态对象明细确认 V8 的 `libv8_base_without_compiler.a(halfsiphash.o)` 对应唯一源码 `deps/v8/third_party/siphash/halfsiphash.cc`；该源文件哈希为 `6bf060c9846f521a8f8098b3ae09b4bd6cb870387f1616510f18ab344d657e19`，同目录 `LICENSE` 哈希为 `36ffd9dc085d529a7e60e1276d73ae5a030b020313e6c5408593a6ae2af39673`，文本对应 SPDX `CC0-1.0`。
- 已将这条证据写入[独立 JSON 补充记录](android-a3-node26.14.0-v8-siphash-license-followup.json)，并更新[许可研究报告](android-a3-node26.14.0-license-research.md)。为保留已有编译输入、生成器图和 CycloneDX 所绑定的基础清单哈希，本次没有改动静态链接清单；候选只对应该 SipHash 源文件，V8 归档整体仍 unresolved，未给 BOM 增加表达式，也未宣称 NOTICE 闭包或法律审查完成。A3.6/A4.7 保持开放、Node/npm/CLI 生产入口仍受限。本次仅进行本机文件读取与哈希核验，未访问钥匙串、手机、Host、LAN 或 UI。

## 2026-12-02 A3.6 llhttp 与 OpenSSL 许可候选范围复核

- llhttp README 明确声明 MIT；`LICENSE` 与 `LICENSE-MIT` 的许可正文/免责声明 SHA-256 一致，静态对象表中三个 llhttp 源文件均与候选哈希匹配，因此从 unresolved 调整为待法务审查的 `MIT` 候选。
- OpenSSL README 明确声明 Apache-2.0；`libopenssl.a` 对应 1,107 个源文件路径均与对象映射哈希匹配，10 个 Node 树内生成配置源也各自带 Apache-2.0 头；归档映射未包含 OpenSSL 外部 Perl `Text-Template` 路径。OpenSSL 调整为待法务审查的 `Apache-2.0` 候选，build tool/license 范围仍单列。
- 28 个源码组件中 21 个现有完整组件级候选、6 个 unresolved；Node 组件只对 Node 自有部分有 MIT 候选，仍部分 unresolved；`libc++_shared.so` 仍 unresolved。没有修改 70 组件 CycloneDX（0 个 `licenses` 字段、`composition=incomplete`）、静态链接清单或其下游绑定；A3.6/A4.7 保持开放，Node/npm/CLI 继续 gated。详情见[许可研究报告](android-a3-node26.14.0-license-research.md)。
- 校验 llhttp 三个源 hash、两份 MIT 正文 hash、OpenSSL 1,107 条映射源 hash、10/10 生成头、0 条 Text-Template 归档源路径、报告计数及 BOM 基础清单绑定；`git diff --check` 通过。未运行测试或构建。08:02 Asia/Shanghai 进程快照中的 Aggregate.app CPU 为 72.5%，本轮未启动额外编译；未访问 Keychain、手机/ADB、Host、LAN 或 UI。完整许可/SPDX/NOTICE 法律审查仍未完成。

## 2026-12-02 A3.6 V8 六个 Android 静态归档源码范围补核

- 当前 Node 26.14.0 静态对象表覆盖六个 V8 归档的 1,481 个对象行和 1,481 个唯一源路径；候选树中 1,481/1,481 源文件哈希与对象表一致。范围含 965 个 V8 src 文件、9 个 Inspector Protocol 文件、1 个 SipHash 文件和 506 个生成输出；生成源映射的 506 个 V8 路径及哈希全部匹配。
- 已核对若干直接例外：ieee754.cc 映射到 fdlibm 许可文本，assembler.cc 映射到 Strongtalk BSD-3-Clause 范围，Inspector Protocol 的 9 个源路径有其目录许可文本。两项 mksnapshot snapshot 输出有 generator action 绑定，但生成输出的完整许可证祖先尚未闭合。
- 六个 V8 归档仍为 unresolved，不能把根 LICENSE 的条件性范围或个别源文件许可提升为整个组件表达式。**历史候选计数（已被 2026-12-03 链接输入范围复核取代）：**当时记录的 23 个完整候选、Node 部分候选和 4 个 unresolved 未验证完整链接来源范围。当前按所列源码范围/混合来源分类的结果见[候选范围审计](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md)；package-only `libc++_shared.so` 仍 unresolved，CycloneDX 仍无 licenses 字段且 composition=incomplete。未改静态基础清单、下游哈希绑定或 BOM；A3.6/A4.7 不关闭，产品 npm/CLI 不解锁。
- 详细映射见[独立 V8 许可范围证据](android-a3-node26.14.0-v8-license-scope-followup.json)。本轮只读本机候选源、对象映射和生成源映射并更新文档；未运行测试或构建，未访问钥匙串、密码、手机/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 NDK 隐式 runtime 保留对象许可范围补核

- Candidate libnode 的 link map 为 compiler-rt 记录 55 个带输出段的归档成员，映射到 16 个唯一源文件；libunwind 记录 5 个带输出段成员，映射到 5 个唯一源文件。21/21 源哈希与 pinned LLVM map 相符，21/21 源文件头观察到 Apache-2.0 WITH LLVM-exception。
- 两份 pinned LICENSE.TXT 同时包含 Apache/LLVM exception 总声明和对应 library 的 NCSA/MIT dual-license 段落。NDK r30 的 NOTICE.toolchain 逐字节匹配已安装包文件并明确写出 compiler_rt dual-license 段落；其全文没有 libunwind 字样。以上文本和文件头还不足以决定二进制归档适用表达式，两个 NDK runtime 组件仍 unresolved。
- 静态归档成员关联依据固定 CMake 规则及精确成员名；NDK 未提供原始逐成员编译命令/source-object manifest，独立重建也不是 formal attestation。未改变 70 项 incomplete CycloneDX；许可闭包、法律复核、正式构建证明和发布验收仍开放。
- 逐文件哈希和成员清单见[NDK runtime 许可范围补充](android-a3-node26.14.0-ndk-runtime-retained-license-scope-followup.json)。本轮仅做本机静态读取与文档更新，无测试、构建、钥匙串、密码、手机/ADB、Host、LAN 或 UI 操作。

## 2026-12-02 A3.6 V8 Torque 生成代码中的 Python TimSort 许可祖先补核

- 506 个 V8 生成源码哈希全部匹配，5 个生成 action 的 347 个声明输入哈希全部匹配。 343 个源文件输入最近的 LICENSE 分布为 V8 根许可 330 个、Inspector Protocol 12 个、Python builtins 1 个；postmortem 脚本自带 BSD 三条件文本。495 个 Torque 输出对应 245 个 `.tq` 输入，其中 244 个含 V8 BSD-style 头；另有 `third_party/v8/builtins/array-sort.tq` 明示 Python Software Foundation 版权，邻近 LICENSE 含 PSF License Version 2。登记 `Python-2.0` 为该源文件范围候选，待法务核对。
- 同名 Torque 输出分别映射至 `libv8_base_without_compiler.a(array-sort-tq.o)` 与 `libv8_initializers.a(array-sort-tq-csa.o)`，归档成员 payload 与对象一致。但源到输出证据是 generator action 级关联，不是逐源 provenance attestation；V8 六个归档的整体许可仍 unresolved，CycloneDX 不变且 incomplete。A3.6/A4.7 和 Node/npm/CLI gate 继续开放。
- 逐项证据见[V8 生成许可祖先补充](android-a3-node26.14.0-v8-generated-license-ancestry-followup.json)。本轮仅做静态读取/哈希核验和文档更新，无测试、构建、钥匙串、密码、手机/ADB、Host、LAN 或 UI 操作。


## 2026-12-02 A3.6 V8 直接链接源码头部范围盘点

- `deps/v8/src/` 965/965 个对象表源哈希匹配；957 个头部指向 BSD-style LICENSE，6 个直接含 BSD-3 三条件，另有 Strongtalk `assembler.cc` 与 fdlibm `ieee754.cc` 各 1 个。证据明细见[V8 直接源码头部盘点](android-a3-node26.14.0-v8-linked-src-header-audit.json)。
- 这只覆盖直接链接源码头部，根 LICENSE 的条件性范围、506 个生成输出、其余第三方许可/NOTICE 归属仍未闭合；V8 保持 unresolved，CycloneDX incomplete，不解锁 npm/CLI。
- 本轮只做静态文件/映射核验，无构建、测试、Keychain、密码、设备、Host、LAN 或 UI 操作。

## 2026-12-02 A3.6 libc++ strip 字节来源回放

- 以 NDK 30.0.16248370 arm64 sysroot `libc++_shared.so`（9,485,032 bytes，SHA-256 `7466ed097631…`）和该 NDK 的 `llvm-strip`（LLVM 21.0.0，工具 SHA-256 `c0aaf0350bf3…`）低优先级重放 `llvm-strip --strip-unneeded` 到自动清理的临时目录；输出 1,423,696 bytes，SHA-256 `b5d97c38a728…`，匹配 package-only CycloneDX 与既有 runtime inventory 登记值。逐项来源及 basis 哈希见[libc++ strip 回放证据](android-a3-node26.14.0-libcxx-strip-replay.json)。
- 此结果确认的是候选字节变换可复现，不证明原始发行包使用了该具体命令或具有正式构建 attestation；也不闭合 libc++_shared.so 的源码/许可覆盖。官方 LLVM Developer Policy 明确给 libc++ legacy 覆盖运行库代码提供 NCSA/MIT 用户选择路径，但未识别该精确 DSO 的完整来源混合或许可表达式；该组件仍 unresolved，不把旧 `NCSA OR MIT` 简单套到整个二进制。CycloneDX 的许可字段与 incomplete 状态未变；独立提交 `fd3d09b` 修正了三项 NDK source-root/来源标识，当前 BOM SHA-256 为 `27ca75da5ef8ccd78540c87be588055f571cf111a0d82aefbbbd4cfcad826df7`，仍为 70 components、42 dependency nodes、0 component licenses、`composition=incomplete`。A3.6/A4.7 和 npm/CLI gate 继续开放。未运行测试或完整构建，未访问 Keychain、密码、设备/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 NDK r30 Linux-host 归档发布溯源核验

- Android 官方 [NDK 下载页](https://developer.android.com/ndk/downloads) 将 r30 标为 `30.0.16248370`，Linux ZIP 为 738,633,529 bytes、SHA-1 `5107f898313790e449e87eee2183d9a20602dee9`。Google Gitiles 的 `ndk-r30/clang-r574158c` Linux-host LLVM prebuilt 中，compiler-rt 与 libunwind 归档的 Git blob ID 分别为 `e99c33e8785c9fef39391b8e413d64d364b84b44`、`4632b174e9b3c25c40ca099aa060c5c523446eb1`；本机 Darwin-host NDK 对应文件逐字节核验后 Git blob ID 和 SHA-256 都匹配。
- 该 prebuilt 的 `BUILD_INFO` 固定 LLVM 源 manifest、容器摘要及 dispatch 命令，但 `proof_build=false`；记录列出的 `multiple.intoto.jsonl` 和 `logs/build.log` 内容没有通过已检查的无凭据入口取回。现有材料证明的是候选归档与官方 Gitiles prebuilt 文件身份一致，不证明最终 `android-ndk-r30-linux.zip` 的组成/打包构建或这两个归档的签名 attestation。完整字段和逐文件值见[NDK r30 发布溯源报告](android-a3-node26.14.0-ndk-release-provenance-research.md)。
- A3.6/A4.7 及发布门槛继续开放；不以 ZIP 下载页 SHA-1、Git blob 身份或本机独立重建替代原始构建证明。未下载大型 NDK ZIP、未使用凭据、未运行测试/构建，未访问 Keychain、密码、设备/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 compiler-rt 保留源码与许可文本并置复核

- 当前候选 link map 的 55 个 compiler-rt retained archive member labels 映射到 16 个唯一的 pinned LLVM source files：15 个 basename 映射和 40 个 outline-atomic `lse.S` 变体；16/16 源哈希与 source map 一致，头部均标 `Apache-2.0 WITH LLVM-exception`。归档 hash、对象行和源路径交叉核对通过。
- 同一 pinned `compiler-rt/LICENSE.TXT` 既有 LLVM Apache-2.0 WITH LLVM-exception 总声明，也包含 compiler_rt 的 NCSA/MIT 双许可；NDK r30 `NOTICE.toolchain` 再次列出组件级 NCSA/MIT 可选声明。官方材料没有把这些许可文本的适用范围绑定到这组 archive/member hash，故不推导单一 SPDX 表达式、不写法律结论；`ndk_compiler_rt` 继续 unresolved。详见[compiler-rt 源码与许可范围补充](android-a3-node26.14.0-compiler-rt-license-source-followup.md)及[运行库保留范围证据](android-a3-node26.14.0-ndk-runtime-retained-license-scope-followup.json)。
- 这一步只补齐源映射和官方许可文字的审阅路径，不改变 NDK runtime/BOM 表达式或 A3.6/A4.7 结论；license/NOTICE 闭包和法律复核仍开放。未构建/测试、未访问 Keychain、密码、设备/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 cpufeatures NOTICE 范围与历史检索补核

- 固定 NDK r30 官方快照下 `NOTICE`、README、`cpu-features.c`、`cpu-features.h` 的 Git blob ID 与本机安装文件逐项匹配；该源路径仍绑定到 `libzlib.a(cpu-features.o)` 的唯一 retained object。C/H 各有 BSD-2-Clause 风格两项条件，目录 NOTICE 为 Apache-2.0 文本但未列出覆盖文件；README 只说明 legacy support。
- NDK 官方 CPU features 指南标记该库 deprecated，并说明未来 NDK 会移除，但没有解释 NOTICE 与源文件头部的适用关系。固定快照文件级 Git 历史入口返回 HTTP 401，未取得提交时间线；不得据此推定历史上不存在范围说明。该行继续 unresolved，不分配组合 SPDX、不更改 BOM 许可字段。独立来源归属修正在提交 `fd3d09b` 中完成，未改变其 70-component / 0-license / incomplete 许可状态。详见[NOTICE 范围与历史检索报告](android-a3-node26.14.0-cpufeatures-notice-scope-research.md)及[对象/编译输入映射](android-a3-node26.14.0-cpufeatures-license-conflict-followup.json)。
- 未运行测试/构建，未访问 Keychain、密码、设备/ADB、Host、LAN 或 UI；许可及 NOTICE 法律复核仍是 A3.6/A4.7 发布门槛。

## 2026-12-02 A3.6 libc++ DWARF 源路径与许可范围补核

- 原始 NDK r30 arm64 sysroot `libc++_shared.so`（SHA-256 `7466ed097631…`）含 DWARF `.debug_info`，175 个 CU-root `DW_AT_name` 去重后有 72 个固定源码路径：libcxx 54、libcxxabi 18；路径对应 pinned Android LLVM 9f872551… 组件归档，源码头部均标 Apache-2.0 WITH LLVM-exception。完整清单见[DWARF 源路径与许可证据](android-a3-node26.14.0-libcxx-dwarf-license-provenance.md)。
- libcxx 与 libcxxabi 各自的 LICENSE.TXT 以及 NDK NOTICE 含 legacy NCSA/MIT 双许可表述；2026-12-03 核对的 LLVM Developer Policy 明确说明 libc++ runtime 受 legacy 双许可覆盖的代码可由用户选择 MIT 或 UIUC/NCSA，缩小了此前关于 MIT 选项依据的疑问。DWARF 只标识路径，既未证明对象级源码字节覆盖，也未区分该 DSO 中 legacy 覆盖代码与重新许可为 Apache-2.0 WITH LLVM-exception 的部分；完整头文件/生成配置和原始构建 attestation 仍缺。因此 `libc++_shared.so` 继续 unresolved，不赋整体 SPDX 表达式或法律结论；A3.6/A4.7 许可 gate 继续开放。详见[上游政策补核](android-a3-node26.14.0-libcxx-dwarf-license-provenance.md#2026-12-03-upstream-llvm-license-policy-clarification)。

## 2026-12-02 A3.6 CycloneDX NDK 来源归属修正回补

- 独立提交 `fd3d09b630fb7d2a30cfc7d3440a7a28386278ac` 将 CycloneDX 中 `ndk_compiler_rt`、`ndk_cpufeatures`、`ndk_libunwind` 的 source-root/来源标识从 Node source archive 改为 NDK r30 的对应来源，并同步 strip-replay evidence 的 BOM basis。当前 package-only BOM SHA-256 为 `27ca75da5ef8ccd78540c87be588055f571cf111a0d82aefbbbd4cfcad826df7`；本对话核对为 70 组件、42 依赖节点、0 个 component `licenses`、`composition=incomplete`。
- 该修正只纠正 NDK 来源归属，不授予许可、不改变 unresolved 状态，也不解除 A3.6/A4.7、产品集成/签名或 4 KB/16 KB 真机发布门槛。

## 2026-12-02 A3.6 Node 26.14.0 `node_base` 目标重放

- 候选配置隔离重放已完整构建 `node_base`/`libnode_base.a`。200/200 个对象哈希与静态链接清单一致，成员相对路径及顺序一致；候选与重放归档分别进行 200 个成员提取核验，400/400 个 payload 均等于对应对象字节。thin archive 内绝对构建路径不同，因此两个归档容器 SHA-256 不同；不将其称为归档字节级复现。
- 完整 target 的构建和限制详见 [Node 26.14.0 candidate-profile configure replay](android-a3-runtime-research.md#2026-12-02-node-26140-candidate-profile-configure-replay)。正式来源证明、完整 SPDX/license/NOTICE 与法律复核、产品集成/签名，以及该 DSO 的 4 KB 运行和 16 KB 真机执行仍未完成；A3.6/A4.7 发布门槛保持开放。

## 2026-12-02 A3.6 libc++ DWARF line-table 源路径补充

- 对 NDK r30 arm64 原始 `libc++_shared.so` 的 175 个 DWARF line table、2,929 个文件条目归一化后得到 372 个路径根：74 个 libcxx 源、24 个 libcxxabi 源、220 个暂存 C++ 头路径、31 个 NDK sysroot 路径、5 个 Clang builtin 路径，以及 18 个其他路径（17 个 LLVM libc 源和 `<stdin>`）。17 个 libc 源路径都映射到 pinned Android LLVM commit 的精确归档成员，哈希与 Apache-2.0 WITH LLVM-exception 头部已核对；220 个暂存 C++ 头名称中 219 个按路径匹配 libcxx/include，另 1 个匹配 libcxxabi/include/cxxabi.h，哈希与头部标记细节见[DWARF 路径证据](android-a3-node26.14.0-libcxx-dwarf-license-provenance.md)。31 个 sysroot 与 5 个 Clang builtin 路径未在本补充中哈希。
- line-table 路径只记录调试信息引用，不能证明机器码来源、完整源码/NOTICE 闭包或原始构建证明。`libc++_shared.so` 继续 unresolved；不新增 CycloneDX 许可字段，70 个组件、42 个 dependency nodes、0 个 component licenses、`composition=incomplete` 状态不变；A3.6/A4.7 发布与 npm/CLI gate 保持开放。本轮只作静态文档和证据校核，未运行测试或构建，未访问 Keychain、密码、设备/ADB、Host、LAN 或 UI。

## 2026-12-02 A4.7 Android runtime 执行边界代码核对

- `createRuntimePort()` 在 Android 选择 `AndroidRuntimePort`；该端没有本地 `Process`/Node/npm 执行入口。终端调用只接受配对 Host 的 CLI 连接并发送 `terminal.open` RPC。Host dispatcher 统一先检查 `authorization.isAuthorized`，Host 授权策略对 `terminal.*` 要求 `HostGrantScope.terminal`；实际命令由 MacRuntime 以 `Process.start(runInShell: false)` 在 Host 运行。
- 产品 Android `:app` 仅在显式 `a3Probe=true` 时依赖 `:nodebridge` 的 `debugImplementation`；Gradle settings 也只在该 flag 下纳入独立 `:nodeprobe`/`:nodebridge` 探针模块。普通产品 Release 配置不集成 Node runtime。生产固定 JavaScript allowlist 仍为空；A3.6 通过前不开放本地 JS，A5/A6 Host 流程未完成前不把远程 npm/CLI 作为已交付能力。
- 本次代码/构建配置核对后运行定向 Dart 单测：`android_runtime_port_test.dart`、`host_pairing_authority_test.dart`、`host_runtime_rpc_dispatcher_test.dart`，28 项全部通过。未运行 Android Release 构建或真机流程，也未使用模拟器；不改变 ADR 0003，不关闭 A3.6/A4.7。

## 2026-12-02 A3.6 Node 26.14.0 JNI 与 C++ runtime 配对检查

- Node 26 package-only APK 已配入与 NDK r30 匹配且导出所需 C++ 符号的 `libc++_shared.so`。候选 `libnode.so` 可与现有 JNI shim 头文件在 NDK r28.2 和 r30 下成功编译、链接，shim 的 `PT_LOAD` 均为 16 KB；这不能证明 DSO 可在设备加载。候选 DSO 的动态符号表要求 NDK r30 runtime 导出的 `_ZNSt6__ndk113__hash_memoryEPKvm`，当前签入的 Gradle probe 仍携带 NDK r28.2 `libc++_shared.so`，不满足该符号要求；单独替换 `libnode.so` 不成立。集成时需配对兼容的 C++ runtime 并重查最终包；具体哈希与重放边界见 [Node 26.14.0 JNI 集成核对](android-a3-runtime-research.md)。
- Node 26 candidate 尚未集成进 Flutter/Gradle 产品 Release 或正式签名；但独立 Debug NodeProbe APK `5cd58831a0f5…` 已在 4 KB 真机完成一次固定 `probe.js`/`node::Start` 冒烟（详见下方 4 KB 记录）。这不覆盖 npm/CLI、完整 runtime/signal-chain、16 KB 真机或产品验收。A3.6/A4.7 及发布门槛继续开放。

## 2026-12-02 A3.6 libc++ DWARF sysroot/builtin 路径指纹补充

- 将 `.debug_line` 中 31 个 NDK sysroot 路径和 5 个 Clang builtin 路径按相对路径对照本机 NDK `30.0.16248370`：30/31 sysroot 文件、5/5 builtin 文件存在并已记录候选 SHA-256；缺失项是 `bits/stdlib_inlines.h`，它只在本机 NDK `28.2.13676358` 的同名路径下观察到，不能当作 r30 来源证明。NDK builtin 头文件前缀中的 5/5 SPDX 标记为 Apache-2.0 WITH LLVM-exception；30 个 sysroot 头文件的前 12 KiB 未见 SPDX 标记。完整路径、哈希及版权/文本标记见[DWARF include-path inventory](android-a3-node26.14.0-libcxx-dwarf-include-path-inventory.json)。
- DWARF 2,929 个 line-table file entries 的 `mod_time`/`length` 均为零，未含 MD5 字段；这些本机同路径 hash 只是候选文件指纹，不证明这些字节参与编译。对 NDK `sysroot/NOTICE`（472,407 bytes，SHA-256 `0ed879a95b81b7d73beb4bc8ca5d1899ce5e3d65cedecbb9b642fc34d00005e8`）的规范化文本检索，在 29/30 个现存 sysroot 头文件的首个授权/免责声明正文中找到对应文本（26 个 BSD 风格、2 个 Apache-2.0 文本、1 个 Sun 许可文字）；生成的 `asm-generic/posix_types.h` 没有识别到授权正文。此匹配只确认 NOTICE 有对应文本，不将 NOTICE 归属到具体头文件。`libc++_shared.so` 继续 unresolved，BOM 仍 70 组件、42 dependency nodes、0 component licenses、`composition=incomplete`；不新增 SPDX 或法律结论。NDK sysroot 的发布路径说明见[官方 NDK 构建系统指南](https://android.googlesource.com/platform/ndk/+/refs/heads/master/docs/BuildSystemMaintainers.md)。本轮只作静态路径/哈希核对，无测试、构建、Keychain/密码、设备/ADB、Host、LAN 或 UI 操作。

## 2026-12-02 A3.6 libc++ DWARF 解码源码行记录补充

- 将 `.debug_line` 的文件索引解析到具体源码行后，36 个 NDK sysroot/builtin 路径候选中只有 `ctype.h` 与 `bits/stdlib_inlines.h` 含行记录：分别为 203 和 2 条，分布于 4 个 line-table offset。205 个地址均位于 DSO `.text` 段；其余 34 个候选无行记录。
- NDK r30 当前 `ctype.h` 候选文本与 6 个非零行号对应；`bits/stdlib_inlines.h` 在 r30 缺失，只能与 NDK r28.2 同路径文件的两行文本比较。DWARF 不含源文件校验和，因此不能证明当前安装文件字节是构建输入，也不能单独证明源码语句对机器码的贡献或确定许可/NOTICE 归属。细节见[DWARF 源路径证据](android-a3-node26.14.0-libcxx-dwarf-license-provenance.md#decoded-source-location-rows-for-ndk-candidates)和[路径清单](android-a3-node26.14.0-libcxx-dwarf-include-path-inventory.json)。`libc++_shared.so` 及 A3.6/A4.7 许可 gate 继续 unresolved；CycloneDX 不新增许可表达式。
- 本轮仅重新解码本地 DWARF、核对同路径文本和更新文档；未运行测试或构建，未访问 Keychain/密码、手机/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 Node 26.14.0 Gradle JNI 隔离打包核对

- 隔离副本以 Node 26.14.0 头文件、候选 `libnode.so`、NDK r30 `libc++_shared.so` 和现有 JNI shim 完成离线 `:nodeprobe:assembleDebug`。APK SHA-256 为 `3826e00c0988750bddff3a184fcdfc9a9cea2e27d1a0e498453b068b23b26acf`；打包的 JNI shim、`libnode.so` 与 `libc++_shared.so` 的所有 ELF `PT_LOAD` 均为 16 KB 对齐，所需 `__hash_memory` 符号由包内 r30 libc++ 导出。此项只验证隔离 Gradle Debug JNI 打包，不是可运行的完整 Node/npm 探针或产品集成；APK 仅由 debug key v2 签名。
- `useLegacyPackaging=true` 将 APK 内 `.so` ZIP 条目压缩并在安装时提取；本结果不证明 ZIP 原位 16 KB 对齐。未做动态加载、Node/npm/CLI 启动、产品 Release/AAB/正式签名或 4 KB/16 KB 设备运行。许可证闭包、A3.6/A4.7 及产品 npm/CLI gate 继续开放。详细配置、哈希和限制见[Node26 Gradle 打包核验](android-node26-gradle-packaging-verification.md)。
- 本轮只把已有隔离构建报告纳入主计划，没有重跑构建；未访问 Keychain/密码、手机/ADB、Host、LAN 或 UI。

## 2026-12-02 A3.6 Node 26.14.0 4 KB 真机隔离运行冒烟

- LGE AN10 / Android 15 / API 35 / 4 KB 页真机运行隔离 NodeProbe APK（SHA-256 `5cd58831a0f531d9681082657cd16343085aef09c0ef7b17a4dff4129673cdd2`）。仅含固定 `probe.js` 与三个 arm64 DSO；JNI shim、Node 26.14.0 `libnode.so`、NDK r30 `libc++_shared.so` 的所有 `PT_LOAD` 均为 16 KB 对齐。
- `ProbeActivity` 的 `a3-fixed` 路径成功调用 `node::Start`；JS 返回 `version=v26.14.0`，完成 app-private 文件写/读及手机 `127.0.0.1` 临时 HTTP 请求，事件记录含 `network-ok` 与 `A3_NODE_PROBE_READY`。证明这个精确 Node26/r30 配对 APK 可在该 4 KB 真机加载并运行固定 smoke，不代表产品集成或通用 CLI/npm。
- 验收后 force-stop 并卸载隔离包；确认包已移除且原前台 `com.cbdn.news` 恢复。未访问 Keychain、Host identity、配对授权、LAN/Host 或账号；未安装 npm 包或执行 CLI。16 KB 真机、完整 runtime/signal-chain、正式签名和 A3.6/A4.7 发布 gate 仍开放。完整哈希、结果与限制见[Node26 Gradle 打包与 4 KB 运行报告](android-node26-gradle-packaging-verification.md#2026-12-02-4-kb-device-runtime-smoke-follow-up)。

## 2026-12-02 晚间 A5/A7 当前连接状态回读

- 晚间只读检查 LGE AN10 上的普通 Aggregate 包：工作台正常显示；“连接”页为空，提示“还没有连接。添加一个连接开始使用。”；“设置”页未见 Host 记录入口。检查后已返回工作台，没有新建连接/配对或改动应用和设备状态，也没有访问 Keychain、Host 或 LAN。截图见[普通包连接页空状态](screenshots/android-a7.6/10-evening-empty-connections.png)。
- 2026-12-02 后续只读核对普通包 io.github.guog962464.aggregate（0.3.7/code 8）：`Context.filesDir/hosts.json` 为 schemaVersion 1 且含 1 条结构符合当前模型校验的 Host 记录；`connections.json` 不存在。连接页空状态对应没有工作台连接项，不能据此说没有配对 Host。源码把 Android Host 面板附加在标准设置页数据与隐私区域之后；早先设置截图未滚到底部，不能据此判断面板缺失。后续已在普通包真机实际打开该区：离线卡片显示“这台手机 · 离线 · 1 个局域网地址”，未尝试连接；`hosts.json` 前后哈希不变。详见 [A5 真机面板记录](android-a5-android-client.md#2026-12-02-a5-普通包已保存-mac-host-卡片真机核对) 和 [A7 实机回读](android-mobile-experience.md#2026-12-02-a76-普通包已保存-host-离线卡片真机回读)。
- 离线 Flutter Widget 回归覆盖预置 Host 卡片/菜单、fake 重连失败文案及保留行为；新增真实 `AndroidRuntimeStore` 临时文件 → `AndroidHostManager.load()` → `AndroidHostSettingsPanel` 水合用例，1/1 通过，面板与配对客户端文件合跑 18/18。该 Widget 结果不等于 `AndroidRuntimePort` 真实 `filesDir` MethodChannel、已安装产品私有数据水合或 production Host 故障 UI 验收；A5 记录还保留了先前 30 秒挂起未复现的历史边界。详见 [A5 客户端记录](android-a5-android-client.md#2026-12-02-a5-真实-store-到-host-面板的离线-widget-回归)。
- A5.4/A5.5 与 A7.6 production Host 错误态仍开放；Keychain 访问继续遵守用户的每日 18:00–次日 09:30 Asia/Shanghai 静默时段。普通包当前真实 UI 已显示一条 `hosts.json` 离线 Host 记录，但无 `connections.json`；这不替代连接、配对、WSS、RPC 或真实错误恢复验收。
- A8 输入连续性另见 [A8 当前提交产品输入回读](android-a8-acceptance.md#2026-12-02-current-head-db5f4bf-a8-product-input-continuity-check)。
- 2026-12-02 19:06 定向 metadata reload 测试 1/1，随后完整 `android_host_pairing_client_test.dart` 文件 12/12 通过；fake identity/connector 在 `Directory.systemTemp` 覆盖 pairing、签名 RPC、身份轮换、offline metadata reload、自动重连及显式断开。该文件不读取普通产品包真实 app-private state，不能解释当前空连接列表。A5.4/A5.5/A7.6 生产 Host 门槛仍开放。
- 2026-12-02 后续将 Android pairing/authentication 调整为先建立并验证 pinned WSS，再读取 Android Keystore 身份；WSS 不可达或 pin 不匹配时不会访问 identity port。定向 pairing-client/connector 测试合跑 22/22；修改文件 `dart analyze` 通过；全量 `flutter analyze` 被原有未跟踪 `app/tool/ui6_idle_frame_probe.dart` 两处未定义标识符阻断。未点真机连接或访问 Keychain/Keystore；真实 Host/WSS 错误态、production pairing/RPC、正式签名和 16 KB 真机仍开放。细节见 [A5 离线连接前身份访问顺序](android-a5-android-client.md#2026-12-02-a5-离线-host-连接前的-android-身份访问顺序)。
- 随后在 LGE AN10 / Android 15 / 4 KB 上更新安装当前源码 Debug APK，真实选择已保存 Host 的“连接 Mac Host”，界面显示 Host 不可达错误并继续保留离线卡片；`hosts.json` 哈希前后不变，News task 47386 已恢复。截图已加入 A5 记录。该实机结果关闭一个全屏离线错误态子项，但不证明 production Host、Keystore 调用计数或其他 A7.6 矩阵；详见 [A5 普通包离线 Host 错误态](android-a5-android-client.md#2026-12-02-a5-普通包离线-host-错误态真机验收)。

## 2026-12-02 A3.6 cpufeatures 模块级 NOTICE 元数据补充

- 固定 NDK r30 的 `source.properties`、`Android.mk`、`NOTICE`、README、`cpu-features.c` 与 `cpu-features.h` 六项均与本机候选逐字节匹配。r30 `Android.mk` 没有许可/NOTICE 字段；另一个固定 NDK 构建源码版本把 `cpufeatures` 作为 `PackageModule`，默认将源目录 `NOTICE` 关联到该模块。
- 历史 r23 更新到 r25 的官方构建文件曾把 Apache-2.0/BSD license kinds 和同目录 `NOTICE` 记在模块上，之后删除；固定的 Soong NDK 包元数据也把多种许可与顶层 NOTICE 设为包级默认，并警告广泛套用到每个 target 可能不准确。这些证据支持目录/包层级 NOTICE 关联，但没有确定 Apache 文本是否适用于 retained `cpu-features.c/.h`，也没有给出两类文本的组合方式。
- 因文件级范围仍未厘清，`ndk_cpufeatures` 继续 unresolved，不赋 SPDX、不更改 CycloneDX；BOM 仍 70 个组件、42 个依赖节点、0 个 component licenses、`composition=incomplete`。详见 [cpufeatures NOTICE 范围核验](android-a3-node26.14.0-cpufeatures-notice-scope-research.md)。许可及法律复核、正式来源证明、产品集成/签名与 16 KB 真机门槛仍开放。本轮只做官方源码/文档静态核对，无构建、测试、Keychain、设备/ADB、Host、LAN 或 UI 操作。

## 2026-12-03 A3.6 cpufeatures NDK NOTICE 聚合语义

- 复核固定 `platform/ndk` 构建源码提交 `c4bdd155116a9b42767534b35e93f83a91e4a06f`：`CpuFeatures` 是 `PackageModule`，未覆盖 notice 属性；基类把 `src/NOTICE` 作为模块 notice、归入 `NoticeGroup.BASE`，构建器将该组聚合写入 `$NDK/NOTICE`。这确认了该构建源码快照的模块级 notice 收集路径。
- 它不把 Apache-2.0 文本逐文件分配到 `cpu-features.c/.h`；该构建源码提交也没有绑定为 NDK r30 发布包的精确构建版本。当前 Node 26.14.0 / NDK r30 的 C/H BSD-2-Clause 风格头部与同目录 Apache NOTICE 关系仍 unresolved，不赋 SPDX、不改 CycloneDX。细节见[cpufeatures NOTICE 范围核验](android-a3-node26.14.0-cpufeatures-notice-scope-research.md)。

## 2026-12-03 A3.6 cpufeatures NDK r30 来源标签对照

- 官方 `ndk-r30` Git tag peeled commit `c0a0a3e6712eeb645090766058cda091da0fdf70` 中，`CpuFeatures` 仍是 `PackageModule`，同目录 NOTICE 默认进入 `NoticeGroup.BASE` 并由构建器聚合至根 NOTICE。tag 内 `NOTICE`、`cpu-features.c`、`cpu-features.h` 与本机 NDK 30.0.16248370 三文件逐字节匹配；本机 `$NDK/NOTICE` 也包含同目录 NOTICE 的完整文本。
- tag 与安装版字节对应进一步确认包级 NOTICE 收集，但不能证明 SDK 发布二进制由该确切 tag 构建，也没有把 Apache-2.0 逐文件分配到 C/H。cpufeatures 文件级表达式仍 unresolved，不赋 SPDX、不改 CycloneDX；细节及哈希见[范围核验报告](android-a3-node26.14.0-cpufeatures-notice-scope-research.md)。

## 2026-12-02 A3.6 package-only BOM 许可表与依赖图覆盖核对

- 当前 CycloneDX 的 28 个源码组件 ID 均恰好对应许可候选表一行；39 个静态归档和 1 个直接对象节点均映射至已知源码组件，28/28 源码组件都出现在依赖图中，所有 BOM dependency refs/targets 均有效。Node runtime 有 41 个直接依赖，其中单独的 `libc++_shared.so` 没有源码边，仍维持 unresolved。
- 该脚本只核对现有 70-component/42-node BOM 与许可表的 ID/依赖结构，未验证新的上游二进制、源映射或许可适用性，不构成许可闭包/法律审核；0 个 component licenses、`composition=incomplete` 保持不变。详细范围见 [许可研究记录的结构复核](android-a3-node26.14.0-license-research.md#2026-12-02-package-only-bom-组件与许可研究表覆盖复核)。A3.6/A4.7、正式来源证明、产品集成/签名及 16 KB 真机门槛继续开放。

## 2026-12-02 A8 current HEAD `930be5e` 产品输入连续性核对

- 从 A8 静态 Release/4 KB 真机验收提交 `9d5a4434c452b05dc7752a93fc399a1989a27b19` 到当前提交 `930be5e29e64ac1995251e2ae27cae3012964dbc`，`app/lib`、`app/android`、应用 manifests 和已提交 lockfile 无差异；后续提交只改 Android 测试/文档。此前产物继续对应当前**已提交产品输入**。
- 当前工作区另有未提交 `pubspec.lock` 修改（SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`），而 A8 构建使用提交版 lock SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；脏 lockfile 不在既有 APK/AAB 与冷启动证据范围内。未重建或操作设备。详见 [A8 验收连续性记录](android-a8-acceptance.md#2026-12-02-current-head-930be5e-a8-committed-input-continuity)。正式签名和 16 KB 实机门槛仍开放。

## 2026-12-02 A3.6 V8 typed-array-sort Torque 单路径许可追溯

- 在固定 Node `v26.14.0` 候选中，`deps/v8/src/builtins/typed-array-sort.tq`（SHA-256 `b55beb385d91b212f9aca5bfac375612ed84d33afde54b22f8f20c641dfde66b`）带有 V8 BSD-style 许可头并指向 `deps/v8/LICENSE`（SHA-256 `6ab33af8774a0f396ee3aeeb761e3229057682d6f9fa7f572e390c2cb3a6e509`）。Torque action `0751d8039097e72e4238` 记录了同 stem 的生成 C++ 输出；该输出哈希 `de7eaa5ae9c40c11ed9f7dc07cc7e2861bffce9ca0da41d422950ed65e78376b` 对应静态链接清单中的 `libv8_initializers.a(typed-array-sort-tq-csa.o)`，对象哈希 `ed9bce5b8e894ad03c147c7e7bd200ee5595fdf2de8701d356d54ca0c6cba7d5`，归档成员字节一致并有 22 条 link-map 输出段行。
- 这条证据仅补充一个实际链接路径。Torque action 是多输入/多输出，尚无逐输入到逐输出的独立 provenance 证明，Torque 工具的递归构建/许可闭包也未完成；不据此为 V8 分配 SPDX 或声称 NOTICE/legal 闭包。既有 506 个 V8 生成源码范围和 A3.6 许可门槛继续开放，CycloneDX 不变。完整哈希、固定上游链接与限制见 [V8 generated-license 单路径补核](android-a3-node26.14.0-v8-generated-license-one-path-followup-2026-12-02.md)。本次 A3.6 核验未运行构建/测试或访问 Keychain、设备/ADB、Host、LAN、UI。
- 2026-12-03 在隔离临时目录对该 Torque 输出尝试最小输入重放：只传 `typed-array-sort.tq` 时执行器因找不到 `constexpr string` 以 `-6` 退出；加入 `base.tq` 后又因找不到 `HeapObject` 以 `-6` 退出，两次均未生成目标文件。该失败只说明这两个输入子集无法单独重放；未重试完整多输入 action，也不改变既有完整 action 证据或单路径许可边界。详见同一 [V8 生成许可路径记录](android-a3-node26.14.0-v8-generated-license-one-path-followup-2026-12-02.md#2026-12-03-最小输入重放尝试)。

## 2026-12-02 A8 current HEAD `fa831b5` 已提交产品输入连续性核对

- 从 A8 4 KB Release 冷启动基线 `9d5a4434c452b05dc7752a93fc399a1989a27b19` 到当前 HEAD `fa831b57c8fe31c3e6782c2a47b2e868d82a6ae4`，对 `app/lib`、`app/android`、应用清单和提交版 lockfile 的 `git diff --quiet` 检查退出码为 0；区间内新增提交路径仅为测试与 Android 文档。既有 Release 静态 16 KB 检查及隔离 `.integration` 4 KB 冷启动证据仍对应当前已提交产品输入。
- 工作区未提交根 `pubspec.lock` SHA-256 为 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`，而提交版 `HEAD:pubspec.lock` SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；脏 lockfile 不在本次比较或既有 APK/AAB 证据范围内。详见 [A8 current HEAD 连续性记录](android-a8-acceptance.md#2026-12-02-current-head-fa831b5-a8-committed-input-continuity)。
- 本次仅作已提交输入连续性核对，未重建、安装或运行产物，未访问 Keychain 或设备。正式产品签名及 16 KB 实体设备运行仍开放。

## 2026-12-02 A3.6 V8 Torque 245 输入的逐文件输出路径映射

- Node `v26.14.0` 固定 Torque action `0751d8039097e72e4238` 的 245 个 `.tq` 输入均重新哈希，与候选 source archive 对应的 manifest/解压树一致。按固定 `v8.gyp` 转换与 `ImplementationVisitor` writer 规则，每个输入对应两个主要 C++ 输出路径；490/490 路径均在声明输出中，generated-source map 与静态链接对象表均唯一匹配，且归档成员 payload 等于对象字节。
- 逐输入 C++ 路径覆盖 V8 的 506 个 generated-source paths 中 490 个；剩余 16 个已逐条连接到 action 声明输出和静态链接对象，16/16 的 archive member payload 与对象字节相同，但只具 action-scope 关联。它们由 5 个共享 Torque 输出、7 个 Inspector protocol 输出，以及 regexp/postmortem/mksnapshot 的输出组成；多输入 action 仍不能证明逐输入内容贡献。详见 [V8 剩余生成输出 action-scope 核验](android-a3-node26.14.0-v8-generated-action-scope-followup-2026-12-02.md)。
- CSA 可插入其他 SourceId 的生成头文件；生成输出哈希来自现存清单，未做 clean rebuild/attestation。V8、A3.6 SPDX/license/NOTICE/legal 门槛不关闭；CycloneDX 不变。逐 Torque 输入细节见 [逐输入/输出映射补核](android-a3-node26.14.0-v8-torque-input-output-map-followup-2026-12-02.md)。
- 本轮静态哈希和映射校验通过；未运行测试/构建，未访问 Keychain、设备/ADB、Host、LAN 或 UI。A3.6/A4.7 与 Node/npm/CLI gate 继续开放。

## 2026-12-02 A3.6 V8 generated-source 重放树输出字节复核

- 在既有隔离 `candidate-config/node_base` 重放树重新计算 V8 506 个生成源码输出，506/506 与固定 generated-source map 哈希一致；静态链接对象表也以 archive ordinal/object path 唯一匹配 506 条，且 506/506 archive member payload 等于对象字节。
- 五个 generator actions 的 347 个唯一输入中，343 个源码文件和 3 个 generated-build 输入匹配 manifest；重放树的 `mksnapshot` executable 哈希不同于 map 记录；该 2026-12-02 检查当时未定位原因，后续直接比对见 [2026-12-03 补记](android-a3-node26.14.0-license-research.md#2026-12-03-v8-mksnapshot-重放哈希差异补核)。两个 snapshot 生成源码输出字节仍匹配 map。此次只读已有输出，没有重新运行 build；未区分此前构建中每个 action 是新执行还是增量复用。
- 此结果只确认当前隔离重放树字节与来源清单一致，不能证明原始 Linux release build 的 host tools/输入/命令一致或正式供应链 attestation。V8 许可与 NOTICE 闭包、A3.6/A4.7 和 npm/CLI gate 仍开放。详情见 [V8 replay generated-output byte check](android-a3-node26.14.0-v8-generated-output-replay-hash-followup-2026-12-02.md)及[结构化记录](android-a3-node26.14.0-v8-generated-output-replay-hash-followup.json)。
- 本轮无构建、测试、Keychain、设备/ADB、Host、LAN 或 UI 操作；CycloneDX 不变，不分配 SPDX 或法律结论。

## 2026-12-03 A3.6 Torque fresh-tree action 输入与 Makefile 交叉核验

- Node `v26.14.0` Torque action `0751d8039097e72e4238` 的 246 个声明输入重新哈希后全部匹配 generated-source map inventory：245 个源 `.tq` 文件与 1 个 fresh `torque` 可执行文件。候选基准 `run_torque.target.mk` 文件 SHA-256 与 map 记录一致，且命令模板逐字节相同；fresh generator 树重新生成的 Makefile 文件 SHA-256 不同，但 action 命令只在 8 个独立 `mkdir -p` 路径参数的顺序上不同，排序后与候选模板完全相同。两份 Makefile 的 1,245 个声明输出路径集合均与 map 相同。
- 新 Makefile 没有被记为整体字节复现；此次只确认输入哈希、action 命令规范化比较及输出路径集合。结果不构成原始 Linux release build 或正式 upstream attestation，也不证明 V8 生成输出的独占来源或许可证适用性。逐项证据与 SHA-256 见 [V8 replay cross-check](android-a3-node26.14.0-v8-generated-output-replay-hash-followup-2026-12-02.md)、[structured JSON](android-a3-node26.14.0-v8-generated-output-replay-hash-followup.json) 和 [Torque replay summary](android-a3-node26.14.0-torque-fresh-empty-replay-2026-12-02.json)。A3.6/A4.7、许可/NOTICE 法律复核、产品签名与 16 KB 真机运行门槛继续开放。
- 本轮只读重哈希及解析 Makefile，未运行构建、测试或访问 Keychain、设备/ADB、Host、LAN、UI。

## 2026-12-03 A3.6 host generator sourcePath 归属更正

- Node 26.14.0 host generator source map v1 的 `sourcePath/sourceSha256` 取自排序后的第一个 `clang -M` 依赖；这通常是头文件，不能代表编译单元。v2 改为从保存的编译命令解析唯一 translation-unit source operand，并将旧字段改存为 `firstPreprocessorDependencyPath/firstPreprocessorDependencySha256`。
- 2,172 条记录均重新验证 object、depfile 和编译命令哈希；2,116 条源归属更新，56 条不变。2,172 条新 source path 均唯一且存在于已哈希依赖清单（1,668 条 `source/`、504 条 `build/`）。13 个 host archive 和 2,153 个成员映射未变；host-object comparison JSONL 仅更新每行的 `sourcePath/sourceSha256`，其他逐对象比较字段保持相同。
- [更正报告](android-a3-node26.14.0-generator-tool-source-path-correction-2026-12-03.md) 和 [结构化证据](android-a3-node26.14.0-generator-tool-source-path-correction-2026-12-03.json) 绑定 v2 map SHA-256 `762c147e36641f2e850b24ef61ed8dc4396701859c3c4b5dd1ccfa8dbad3a815`。此次没有重建 host objects/archives，也没有新增上游 build attestation；source attribution 修正不改变对象/归档字节结果。
- 这更正仅取代 v1 `sourcePath` 的字段语义，不关闭 Node generator clean rebuild、Python runtime/import、NDK 隐式归档命令、正式构建证明、许可证/NOTICE 法律审查、产品集成/签名或 16 KB 真机门槛。A3.6/A4.7 继续开放。本轮不涉及 Keychain、设备/ADB、Host、LAN 或 UI。

## 2026-12-03 A3.6 Python import closure 文件哈希复核

- 对六个 Python generator action 的 189 个 import-file 记录复哈希，候选 source tree/Python 3.15 framework 189/189 匹配，六个入口脚本 6/6 匹配；configure-time 158 个 import 文件 158/158 匹配，另有 Python native runtime 27/27 文件匹配。`python3.15` 仍为 3.15.2，executable SHA-256 与两份 closure 记录一致。详细记录见 [Node 26.14.0 runtime research](android-a3-runtime-research.md)。
- 这只重核现有闭包中捕获的文件哈希。49 个 Node Python 间接 imports 与 3 个直接脚本仍未列入 GYP action declared inputs；Python framework 所依赖的外部 macOS system libraries 也未逐一哈希，因此不能据此关闭 implicit-input 或原始构建 attestation 门槛。A3.6/A4.7 继续开放。本轮没有运行构建/测试或访问 Keychain、设备/ADB、Host、LAN、UI。

## 2026-12-03 A3.6 Python host system-library UUID 补充

- 对现有 configure Python 闭包中的 5 个 macOS 系统库，在当前 arm64 Mac（macOS 27.2.1 / build 26B131）运行 `dyld_info -uuid -arch arm64`；工具均返回 UUID，实际报告 slice 为 `arm64e`。五个路径在普通文件系统不可见，由 dyld cache 解析。UUID 不是文件内容哈希，也不证明构建当时系统版本/库字节相同。
- 结果及输入闭包哈希见 [Python system-library UUID snapshot](android-a3-node26.14.0-python-macos-system-library-uuid-snapshot-2026-12-03.json)。该快照仅缩小当前宿主观察范围；外部系统库内容、未声明 Python 输入、原始 Linux 构建 attestation、法律/NOTICE、产品集成签名及 16 KB 真机门槛继续开放。A3.6/A4.7 不变。本轮未运行构建/测试，未访问 Keychain、手机/ADB、Host、LAN 或 UI。

## 2026-12-03 A5/A7 当前 checkout 定向自动化复验

- 当前 checkout 的 15 个配对、WSS、授权、setup、RPC 与 AndroidRuntimePort 测试文件合计 125/125 通过；`android_host_settings_panel_test.dart` 的保存 Host 水合、离线显示、连接失败、邀请配对和身份轮换用例另 5/5 通过。A7 错误恢复 Widget 与连接诊断用例分别 1/1 通过，详细测试路径和范围见 [A5/A7 定向自动化验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md)。
- 对上述 18 个 A5/A7 测试文件及 13 个 Android/Host runtime、WSS、配对、RPC 和设置面板实现文件运行定向 `dart analyze`，均为 `No issues found!`。
- `android_host_pairing_client_test.dart` 的 `does not load device identity until WSS is established` 用例另行定向复跑 1/1 通过：对 `hostUnavailable` 与 `tlsPinMismatch` 两种 connector 失败，分别验证 `requestPairing` 和 `authenticate` 都保持 fake identity `loadCount == 0`。这是客户端调用顺序的 fake seam 验证；真实 TLS pin mismatch 由独立本机 TLS fixture 测试覆盖，不代表 production Host 或 Keychain 验收。
- 测试使用 fake/in-memory identity、临时 store、sandbox setup 和本机 loopback WSS fixture；不会调用 macOS Keychain 或 Android Keystore。错误 Token、Host 离线和 Node 不可用 Widget 用例向 fake Runtime 注入失败事件。它们验证 Dart/Widget 错误映射和本地协议实现，不是已安装 Android App 到 production WSS Host 的端到端结果。
- A5.4/A5.5 仍需真实 production Host 配对与完整业务 RPC 流程；A7.6 仍需 production Host 错误 Token、Host 离线与 Node 缺失情景的设备走查和截图。无障碍专项仍按用户决定排除；本轮未访问 Keychain、设备/ADB、Host、LAN 或 UI，也未运行模拟器。

## 2026-12-03 A3.6 Node 发布密钥公开状态补核

- Node `release-keys` 固定提交 `481637f813e912c4aa3622d7964ab426c97b8e8d` 仍在 active releaser 区段列出 fingerprint `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356`；Node v26.14.0 release 页面把 tag 标为 Verified，签名 Key ID 为 `20B1A390B168D356`。这是 Node 官方发布资料对授权状态的声明，不等于全球吊销检查。
- `keys.openpgp.org` 在 2026-12-03 01:23（Asia/Shanghai）的单次 fingerprint 查询返回一份公钥材料；对该响应仅做 packet 类型扫描，没有观察到撤销类 signature packet。响应与 Node 官方 key 文件字节不同，且 keyserver 查询及未见 packet 不能证明全球不存在撤销。当前 PATH 未找到 `gpg`、`gpg2` 或 `sq`，本机 GnuPG disabled 状态仍未知。
- 详细输入、响应哈希与限制见[发布密钥状态补充核验](android-a3-node26.14.0-release-key-current-status-2026-12-03.md)及[签名密钥研究](android-a3-node26.14.0-signing-key-status-research.md)。本项只补充公开状态证据，不改变 Node 26.14.0 源码签名验证结果；A3.6 的许可/NOTICE、正式构建证明、产品集成/签名和 16 KB 真机门槛继续开放。本轮未访问 Keychain、设备/ADB、Host 或 LAN。

## 2026-12-03 A7.6 MagicOS 底边分屏入口单次尝试

- LGE-AN10 全屏 Aggregate「设置」页只执行一次底边中心上滑 `656,2828 → 656,1450`；随后回到 HONOR Launcher，未出现半分屏或选择第二个应用。HONOR MagicOS 9 指南要求滑至分屏提示图标后抬手；本次没有确认提示图标坐标，所以该轨迹失败不能证明设备/应用不支持分屏。前后截图保留在本机 `/private/tmp/aggregate-a7-bottom-entry-before.png`、`...after.png`，未入库。
- News 首次使用协议未触碰，设置/数据未更改，手机留在 Launcher；未访问 Keychain。稳定分屏短窗真机滚动、production WSS 错误矩阵和 A7.6 总体验收继续开放。指南见[HONOR MagicOS 9 智慧多窗](https://www.honor.com/cn/support/content/zh-cn15872561/)。

## 2026-12-03 A3.6 Node 源码归档 GitHub attestation digest 查询

- 对 Node `v26.14.0` 官方 PGP 校验过的源码归档 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`，匿名查询 GitHub `nodejs/node` repository-attestation endpoint；请求按官方格式使用 `sha256:HEX_DIGEST`，返回 HTTP 404 / `Not Found`。GitHub 文档说明该 endpoint 可匿名查询公开资源，但没有说明此 404 的具体语义，因此只记录为该公开 repo/digest 入口当时未返回记录，不推断不存在其他 provenance。
- 后续尝试发送 `2026-03-10` API version header，GitHub 仍报告 selected version `2022-11-28`，同样 404；不把它计作新的 API 版本验证。输入和响应边界见[GitHub attestation 查询记录](android-a3-node26.14.0-github-attestation-lookup-2026-12-03.md)。未取得 attestation bundle/predicate，源码构建证明继续开放。PGP 校验和 tag 签名不替代构建证明；A3.6/A4.7、许可/NOTICE 法律复核、产品集成/签名及 16 KB 真机门槛保持开放。本轮没有使用认证凭据，也未访问 Keychain、设备/ADB、Host、LAN 或 UI，未运行构建/测试。

## 2026-12-03 A3.6 V8 zlib 版本与 LICENSE 头标复核

- Node v26.14.0 V8 zlib `README.chromium` 与 `zlib.h` 都确认版本 `1.3.1`，前者固定上游 revision `51b7f2abdade71cd9bb0e7a373ef2610ec6f9daf` 并声明 `Zlib`；`LICENSE` 首行仍标 `1.2.12`。与该上游 commit 的 LICENSE 按去除版本/版权标题、尾部作者联系行并折叠空白后，grant、disclaimer 与三项限制文本一致；原始字节 hash 不同。
- 这解释并缩小版本标注差异，不证明整个 vendored source tree 等于上游、不替代 archive source/build mapping，也不关闭 notice/legal review。后续复核已在 Node `deps/v8/DEPS` 找到 Chromium `third_party/zlib` 子仓库 pin；该 pin 不固定 Chromium 父仓库根 `LICENSE` 版本，whole-archive 仍 unresolved。候选 `Zlib` 不作为组件级最终表达式。完整输入 hash、对照方式及[固定源码/上游引用](android-a3-node26.14.0-v8-zlib-version-license-followup-2026-12-03.md)已记录。更新证据见下方 follow-up。本轮仅只读文件/哈希比较，未运行 build/test 或访问 Keychain、设备/ADB、Host、LAN、UI。

## 2026-12-03 A3.6 Node 26.14.0 4 KB signal-chain 探针单次验收

- 隔离 NodeProbe Debug APK SHA-256 为 `75d5440d2990bf8e7df715cda953acc4adcbdc73ec1d393711dd914c05daddbd`，APK v2 Debug 签名验证通过；四个 arm64 ELF 的 PT_LOAD 均为 `0x4000`。`.so` ZIP 条目为压缩提取，`zipalign -c -P 16 4` 退出 0 不能证明 APK 内原位 ZIP 对齐。候选与 `src/node.cc`/`node.o` 的来源映射、输入哈希和细节见[探针准备与结果记录](android-a3-node26.14.0-sigchain-4kb-probe-preparation-2026-12-03.md)。
- 一次 LGE AN10/HNLGE、Android 15/API 35、`PAGE_SIZE=4096` 的隔离运行观察到 Node 前后 SIGSEGV/SIGBUS handler 地址与 flags 相同、`libsigchainMapped=1`；PID 6042 的 `SIGSEGV`/`SEGV_ACCERR` 保护页 fault 地址 `0x765f23f000` 与随后只读 crash-buffer 证据相符。首轮 runner 自身仍记为 `ERROR`/`INCONCLUSIVE`（早期采样缺少 PID 上下文，且 package-absence 检查错误处理）；后续只读证据另行分类，没有再次安装或启动。
- runner 已要求包名、PID、信号、代码和确切地址匹配，采用 PASS/FAIL/INCONCLUSIVE 并独立清理 force-stop/uninstall、不发送 HOME 输入；最终定向单测 9/9 通过。无 opt-in 的 fake-ADB 检查确认不调用 ADB。该单次 fault 观察不代表通用 Node/npm 兼容；A3.6 仍开放，16 KB 真机、来源构建 attestation、许可/NOTICE、产品集成/签名和 A4.7 gate 均未关闭。

## 2026-12-04 A3.6 Node 26.14.0 4 KB Wasm OOB 与 native-fault 联合探针

- 以隔离 NodeProbe 做一次 4 KB 真机联合检查：一个单页 Wasm 模块在 byte offset 65536 读取，Node 捕获 `WebAssembly.RuntimeError: memory access out of bounds` 并先落盘事件；同一 Node 进程随后到达独立 native-addon `PROT_NONE` 写故障。LGE AN10/HNLGE、Android 15/API 35、arm64、`PAGE_SIZE=4096`，runner 的 native-fault 判定为 PASS，PID 22538；故障地址与 armed record 匹配，SIGSEGV/SIGBUS handler 快照一致且 `libsigchainMapped=1`。
- 本次 APK SHA-256 `7715925f303d8cda3499bcfda91b351cdb06d1579c8bb2210a3fdc4c4e0854c2`，只改变探针 JS 资源；四个 arm64 ELF 均逐字节沿用前版、PT_LOAD 为 `0x4000`。APK v2 Debug 签名通过；native ZIP 条目为压缩提取，不声称原位 ZIP 对齐。原始 4 KB 信号探针记录中的旧 APK 哈希存在转录错误，已据原始 runner summary 与文件重算更正。
- summary `/private/tmp/aggregate-node26.14.0-wasm-sigchain-2026-12-04/device-run/summary.json` SHA-256 `c3c16f86ff80220b393224aca5f7a5faf188a9fc9387b1e19a677366ba0fc9cb`。运行后 probe 已卸载、包不存在、HONOR Launcher 保持前台。此项只关闭 Node 26.14.0 在该 4 KB 设备上的一个显式 Wasm OOB 异常和独立受控原生故障子项；不关闭 16 KB 真机、完整 Node/npm 兼容、发行 provenance、许可/NOTICE 法律审查、产品集成/签名或 A3.6。

## 2026-12-03 A5.4 当前 checkout 身份轮换覆盖澄清

- 当前 `android_host_setup_e2e_test.dart` 已以真实 Android Keystore identity port 调用 `AndroidHostManager.rotateDeviceIdentity()`：在临时 Host/连接记录存在时断言清空及 device ID 改变，随后用新身份完成 fixture 重配。`run_android_host_setup_e2e.py` 将其运行在隔离 `.integration` 包；2026-12-02 当前 checkout 的 4 KB 实体机记录显示 Mac LAN WSS fixture 与 Android physical Keystore + WSS flow 均 PASS。
- 因此，单看 `android_host_identity_test.dart` 未直接调用 `rotate()`，不能推断当前 checkout 没有可重复的真实 Keystore rotation 集成路径。该证据限于 `.integration` 包和测试 Host/临时数据；生产 Host grant 撤销、普通包及正式签名 Release、Keychain 启动和 rotation 失败回滚仍未因此验收，A5.4/A5.5 继续开放。完整源码/runner 对照见[A5.4 轮换覆盖澄清](android-a5-android-client.md#2026-12-03-a54-当前-checkout-身份轮换覆盖澄清)。

## 2026-12-03 A5.5 fixture 与 production gate

- 当前 checkout 的 `.integration` runner 覆盖真实 Android Keystore/WSS 与大量隔离 CLI、TUI、HTTP/stdio MCP、授权和断连流程；其 Mac Host、命令、Node/npm 与音乐服务都是测试 fixture。Netease login 明确禁用，`music.state` 是 idle fixture，不是真实账号/播放。2026-12-02 实体机 PASS 保留为 fixture 验收，不上推为 production business PASS。
- 已有 production 证据仍限于旧 Mac Release 上普通包的只读配对/RPC 与 NSD 重连。下一生产门槛是当前源码 Host 在 Keychain 身份链路可用后，使用获批 scope 完成普通 Android 包的一项明确业务 WSS 操作；真实账号登录/播放若在 A5.5 范围内，需先具备明确测试账号与授权范围。当前源码 Host 的 Keychain 挂起与 A5.4/A5.5 release/business 验收仍开放。详细边界见[A5.5 fixture 覆盖记录](android-a5-android-client.md#2026-12-03-a55-fixture-覆盖与-production-gate-区分)。

## 2026-12-03 A8 current HEAD `d0d317e` committed-input continuity

- `git diff --name-status 9d5a4434c452b05dc7752a93fc399a1989a27b19..d0d317eb6dbcba2661818644ae990fdfa66c1baa -- app/lib app/android app/pubspec.yaml app/pubspec.lock pubspec.yaml pubspec.lock` 返回空；已提交的 app 源码、Android 构建配置、清单、workspace manifests 与锁文件与 2026-12-02 Release 静态构建和隔离 4 KB 冷启动输入一致。可沿用 [A8 Release 静态复验](android-a8-acceptance.md#2026-12-02-current-head-ff9bfa5-a8-arm64-release-rebuild-and-16-kb-static-recheck) 与 [4 KB 冷启动记录](android-a8-acceptance.md#2026-12-02-current-head-9d5a443-isolated-release-4-kb-cold-start-recheck) 的有限证据范围。
- 工作区根 `pubspec.lock` 仍有未提交改动，SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`；已提交锁文件 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。该脏文件不属于已构建输入，也不在连续性结论内。
- 本轮只做提交输入连续性核对，未重建、安装或运行产物。正式产品签名和 16 KB 实体设备运行仍开放；未访问 Keychain、Host、手机或 ADB。

## 2026-12-03 A8 current HEAD `d8cf18b` 已提交产品输入连续性核对

- 从 A8 Release/4 KB 冷启动基线 `9d5a4434c452b05dc7752a93fc399a1989a27b19` 到当前 HEAD `d8cf18b90e74367006de02edd54bdcf5864ca87e`，`app/lib`、`app/android`、应用与 workspace manifests、以及提交版依赖锁均无差异；已有 Release 静态 16 KB 和隔离 `.integration` 4 KB 冷启动证据仍对应当前已提交产品输入。
- 提交版 `pubspec.lock` SHA-256 仍为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。工作区另有未提交根 `pubspec.lock`，SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`；不纳入产品输入连续性和既有构建证据。
- 这是只读来源连续性核对，不是重建、安装或设备运行。正式产品签名与 16 KB 实体机运行继续开放。

## 2026-12-03 A5 当前源码 Mac Host ad-hoc Release 构建准备

- 在提交 `75cb814b6ce1a157198172c49afefa4966352c3b` 的 detached worktree 中，锁定依赖后完成 universal macOS Release build；app 采用 ad-hoc signature、无 Team ID，签名验证通过，详情和产物 SHA-256 见[A5 当前源码 Host 构建记录](android-a5-android-client.md#2026-12-03-a5-当前源码-mac-host-ad-hoc-release-构建准备)。这是当前源码 Host 验证候选，不是正式签名 Release。
- 静态调用链显示 app/Host 对象创建和钥匙串 MethodChannel 注册不读取身份；只有明确启动 Host 才进入 `loadOrCreate()`。此次未启动 app 或 Host、未访问 Keychain、设备/ADB、LAN 或 UI。
- `75cb814..5ce06f2` 的 `app/lib`、`app/macos`、manifest 与提交锁输入无差异；现有主 executable hash `9e9fc3eed98f4a72d909652e5ace3910ff696dcc8b44c5215c2c6008a6f4b601` 及 ad-hoc `codesign` 校验已重新读取。详情见[A5 Host 输入连续性](android-a5-android-client.md#2026-12-03-a5-当前-head-5ce06f2-host-输入连续性)。这仍不是启动、Keychain、production WSS 或签名发布验收。
- 当前源码 Host production WSS/RPC 和 Keychain 身份读取仍待验证；A5.4/A5.5 不因此关闭，正式签名及 16 KB 实机门槛继续开放。按 18:00–09:30 Asia/Shanghai 静默规则，Host 启动需在 09:30 后进行。

## 2026-12-03 A7.6 MagicOS 官方入口适用范围复核

- HONOR [MagicOS 9 智慧多窗指南](https://www.honor.com/cn/support/content/zh-cn15881484/)将全屏底边滑至分屏提示图标、侧边内滑停顿后拖入应用列为通用入口；另列顶部控制条为“屏幕展开”路径，且明确上下分屏是折叠屏内屏功能。现有 LGE-AN10 实机只记录到短程底边手势进入 Recents，提示图标坐标未确认；侧边尝试未显示应用栏。因此不将未命中手势解释为设备不支持，也不把折叠屏路径算作该设备的额外未验路线。
- 未执行新的设备动作。A7.6 继续开放，仍需稳定分屏下的短窗真实操作及 production WSS 错误矩阵验收；此前 4 KB 与 Widget 证据不替代这两项。

## 2026-12-03 A5 macOS App 启动凭证读取边界补充

- 静态调用链确认：macOS App 启动会加载并刷新已保存连接；带凭证 MCP 连接可能在 Host 未启动时先读取 Keychain bearer credential。此前“启动 Host 才读取身份”的结论只针对 Host TLS identity，不代表 App 启动整体不访问 Keychain。细节见[A5 当前源码 App 启动时的 MCP 凭证 Keychain 路径](android-a5-android-client.md#2026-12-03-a5-当前源码-app-启动时的-mcp-凭证-keychain-路径)。
- 本次只读源码，未启动 App/Host 或读取用户连接。当前源码 Host 下一次运行验收应在 09:30–18:00 时段、使用并核验无既有 `connections.json` 的隔离 HOME/数据目录；Host identity/pairings Keychain 访问仍属于显式启动 Host 的既定步骤。A5.4/A5.5 继续开放。

## 2026-12-03 A5 MacRuntime 启动凭证回归覆盖

- `mac_runtime_test.dart` 新增空配置“不读取凭证”和 saved MCP“读取 fake 凭证后访问 loopback fixture”两项回归；文件 18/18 通过，定向 analyze 无问题。测试不访问真实 Keychain，不能用来声称系统访问弹窗或真实 Host 已通过。详细范围见[A5 MacRuntime 启动凭证读取回归](android-a5-android-client.md#2026-12-03-a5-macruntime-启动凭证读取回归测试)。
- 测试提交 `1717785`。当前启动 Host 验收仍须在 09:30–18:00、隔离并核验无 `connections.json` 的 HOME 中进行；A5.4/A5.5 production Host 门槛保持开放。

## 2026-12-03 A5 Host 停止时的配对查询回归

- 设置面板 12 秒 fake-timer 用例确认 Host 停止时不会调用 `pendingRequests()` / `pairedDevices()`；`mac_host_settings_panel_test.dart` 6/6 通过，定向 analyze 无问题。此为 fake control 回归，不等于真实 Keychain 访问观测。详见[A5 Host 停止状态配对查询回归](android-a5-android-client.md#2026-12-03-a5-host-停止状态配对查询回归)。
- 提交 `98e8bda`。生产 Host/Keychain 与 Android WSS 只读业务验收仍开放。

## 2026-12-03 A7.6 最近任务界面与任务切换记录

- LGE-AN10 / Android 15 / API 35 的 Recents 画面未见清晰标注的“分屏”菜单项，本次未点卡片菜单或窗口图标。选择中央 Aggregate 卡后，既有 task `47414` 到前台；原 task `47418` 仍保留在后台。将 `47418` 放回自身栈顶的 shell 尝试没有改变前台；结束时 `47414` 为 fullscreen/visible，`47418` 为 fullscreen/hidden。无任务清除、应用重启、设置/数据变更或 News 协议操作。
- 截图 `/private/tmp/aggregate-a7-recents.png` 的 SHA-256 为 `d9c2a5a0ae363771f6dd10c899793bd15453f59b158fcf769d7483e6be4ecd57`；画面包含相邻应用预览，只保留在本机临时目录。该观察未发现可确认的分屏入口，也不证明设备或应用不支持分屏。A7.6 短窗实机操作与 production WSS 错误矩阵仍开放。

## 2026-12-03 当前提交非无障碍 Flutter 回归复验

- 在 detached worktree `6d97fa2ec73623f084d98cdffd651cd1574ccefe` 按提交锁完成依赖恢复后，排除 3 个无障碍/语义/对比度专用文件及 11 个明确的语义、对比度或触控目标测试用例，67 个 `app/test` 文件目标共 382/382 通过。提交版 `pubspec.lock` SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；未运行 `integration_test/`。
- 此结果更正此前 390/390 被统称为“全非无障碍”的范围：旧文件级过滤仍选中了其他文件内的无障碍测试用例，旧计数只保留为历史结果，不作本版无障碍排除套件验收。精确排除规则和结果见[A5/A7 定向验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md#2026-12-03-current-head-regression-with-accessibility-cases-excluded)。
- 本轮仅 Flutter 单元/Widget 回归；未运行屏幕阅读器或触控目标专项，也未访问设备/ADB、模拟器、Keychain、Host 或 LAN。A5.4/A5.5 生产 Host、A7.6 分屏实机与生产错误矩阵、A3.6 许可/来源/产品门槛及 16 KB 实体运行仍未关闭。

## 2026-12-03 当前 HEAD arm64 Release 重建

- 提交 `3bc9b74` 的隔离构建成功生成 arm64 产品 Release APK/AAB。APK `8a4fb95aed651833864ed204067df5957085ac8b54c497ee7bb662e0baad4391`、AAB `55cf31c43cc8090d8e7941fce296a3721984ab7dc0a74e7f583c6575d7542cf7`；APK zipalign 通过，Bundletool 报告 `PAGE_ALIGNMENT_16K`，两个归档中的 7 个 arm64 DSO 静态 PT_LOAD 均满足 16 KB 对齐。
- 产品包没有 Node/npm 探针。APK/AAB 均未签名，未安装或运行；正式签名与 16 KB 真机运行仍开放。详细哈希、命令和检查范围见[A8 验收记录](android-a8-acceptance.md#2026-12-03-current-head-3bc9b74-arm64-release-apkaab-rebuild)。

## 2026-12-03 A7.6 短窗真机滚动与回顶执行日志复核（子项通过）

- **`supersedes`：**本计划此前“真机短窗滚动待补验”的当前状态判断。2026-12-02 对该判断的更正所依据的 ADB 断连属于另一轮尝试；本线程 rollout 执行记录显示指定坐标实际执行成功。
- 原始命令记录显示：2026-12-02 17:59:49 CST，稳定分屏内 Aggregate 内容区 `adb shell input swipe 656 1120 656 500 650` 完成、exit 0；17:59:50 截图完成、exit 0。18:00:02 执行反向 `656 500 → 656 1120`，exit 0；18:00:03 回顶截图完成、exit 0。截图对应 `docs/screenshots/android-a7.6/11-short-pane-empty-state-visible.png` 与 `12-short-pane-restored-to-top.png`，其 SHA-256 和画面内容见[手机体验记录](android-mobile-experience.md#2026-12-03-a76-短窗真机滚动与回顶执行日志复核子项通过)。
- 因此，divider resize 和短窗真机滚动/回顶子项均通过；按钮没有被点击，分屏中的 HTTP MCP 配置流程仍未验证。A7.6 不能整体勾选：production WSS Host 下真实错误 Token、Host 离线、Node 不可用等端到端矩阵及截图仍缺。无障碍专项按用户决定排除。
- 覆盖范围细分见[A5/A7 fixture 验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md)：现有 loopback HTTP fixture 已验证连接添加/刷新及草稿预检中的 401/403、错误诊断和 token 脱敏；运行页的 `authenticationRequired`/离线/Node 缺失 Widget 用例直接由 fake runtime 注入。它们不覆盖已连接 Host 的 WSS `run.invoke` 错误映射，也不能代替 production Host 实机矩阵。

### 2026-12-03 A7.6 MagicOS Launcher/Recents 分屏入口复试

- LGE-AN10 / Android 15 / API 35 上，Recents 卡片窗口图标只打开 freeform，之后已恢复 Aggregate 全屏；卡片长按回到 Aggregate 全屏。桌面 Aggregate 图标长按只提供分享、应用信息和移除，没有明确的分屏项。新启动的 Aggregate task `47471` 最终为 fullscreen/hidden，设备已回 HONOR Launcher 并释放。
- 未选择 News、未触碰协议、未改设置/数据，未访问 Host/Keychain。截图留在本机 `/private/tmp/aggregate-a76-recents-longpress-result.png` 和 `/private/tmp/aggregate-a76-launcher-longpress-result.png`，未提交。该次未建立稳定分屏，不证明设备或应用不支持分屏。
- 短窗真机滚动/回顶子项保持通过；A7.6 仍因生产 WSS 错误 Token、Host 离线、Node 不可用端到端验收和截图未完成而开放。详见[手机体验记录](android-mobile-experience.md)。

## 2026-12-03 A8 当前 HEAD `02d0565` 产品输入连续性

- 只读比较确认，从 4 KB 冷启动基线 `9d5a443`、16 KB 静态 Release 构建基线 `3bc9b74` 到 `02d0565`，`app/lib`、`app/android`、app/workspace manifest 与提交版依赖锁均无差异；已有有限证据仍对应当前已提交产品输入。详细哈希和范围见[A8 产品输入连续性记录](android-a8-acceptance.md#2026-12-03-current-head-02d0565-a8-product-input-continuity)。
- 提交版根 `pubspec.lock` SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；工作区未提交锁 SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500` 被排除。该项未重建或运行设备，不能外推为正式签名或 16 KB 真机通过；A8 发布门槛保持开放。

## 2026-12-03 A5.4 隔离身份轮换真机子项

- 当前 A5.4 记录包含 LGE AN10 实机运行 `integration_test/android_host_setup_e2e_test.dart` 的证据：`.integration` 包轮换 Android Keystore 身份，观察到新 `deviceId`，再对 LAN WSS fixture 完成第二次配对/签名握手。复核从记录基线 `b6dda3e` 到 `57de36b`，集成测试、runner 和 Android Kotlin Keystore bridge 均无提交差异；其后 `2614a37` 仅改计划文档，因此该有限结果仍适用于当前源码。
- 这只关闭隔离包真实 Keystore 轮换和新身份 fixture 握手子项，不覆盖普通产品包身份、生产 Mac grant 撤销、轮换失败回滚、production Host 或正式签名 Release。A5.4/A5.5 整体仍开放。详情见 [A5.4 身份轮换覆盖记录](android-a5-android-client.md#2026-12-03-a54-当前-checkout-身份轮换覆盖澄清)。

## 2026-12-03 A3.6 zstd BSD 分支来源补充

- 固定 Node v26.14.0 源码归档的 zstd vendoring script 会校验上游 tarball 后只导入 `lib` 与 BSD `LICENSE`，归档不含 GPL `COPYING`；链接清单中 26 个 `libzstd.a` 对象对应的 26 个源文件哈希均匹配记录，包含明示可选 BSD/GPLv2 的 `debug.c`。这些材料支持把 `BSD-3-Clause` 记为 Node 维护源码树的 zstd 源码范围候选，但不是对最终二进制许可选择的明文声明；仍待法律复核，不把它写入 CycloneDX 为最终表达式。
- 这项补充不关闭 A3.6：其他混合来源行、Node/V8/NDK runtime 的许可与 NOTICE 交付、构建证明和完整 BOM 仍未解决。证据与哈希详见 [Node 26.14.0 SPDX 候选范围复核](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md#2026-12-03-zstd-bsd-source-candidate-evidence-follow-up) 与[许可研究摘要](android-a3-node26.14.0-license-research.md)。

## 2026-12-03 A3.6 c-ares 直接 archive-source 范围补充

- 固定 Node v26.14.0 inventory 中 `libcares.a` 的 91 个对象对应 91 个唯一源路径；本轮 91/91 文件哈希匹配。90 个直接源文件标 MIT，`ares_sortaddrinfo.c` 标 BSD-3-Clause；两份 ISC 风格授权正文文件同时显式标 MIT，`ares_math.c` 另提及 public-domain snippets。
- 后续对 91 个对象的 `.o.d` 侧车逐个核哈希与规则，得出 131 个 c-ares 本地编译输入路径；与 compile-input inventory、当前源码树和固定 Node tar 131/131 对应。40 个本地头文件全部有 MIT marker/授权文字，五个 Node→c-ares 跨根头也在其中。这个检查不含 `-MMD` 排除的 system headers，详细路径和哈希见 [c-ares 编译头范围补核](android-a3-node26.14.0-cares-linked-header-scope-followup-2026-12-03.md)。
- 这补齐了本地编译头标记观察，但仍有 BSD-3-Clause 直接源、`ares_math.c` 片段来源、完整 NOTICE 适用范围和法律判断未闭合；不把 `MIT AND BSD-3-Clause` 写成最终 SPDX，也不修改 CycloneDX。A3.6 许可/法律/NOTICE/构建来源与正式发布门槛继续开放。详见 [c-ares 范围审计](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md#2026-12-03-c-ares-direct-source-license-scope-follow-up)。

## 2026-12-03 A3.6 libunwind 许可政策范围交叉核对

- 固定 LLVM revision 的 libunwind `LICENSE.TXT` 在 legacy 段明确给出 NCSA/MIT 两种可选许可；当前官方 Developer Policy 的 legacy runtime 列表列出 compiler_rt、libc++ 和 libclc，但没有列 libunwind。该通用列表不能否定组件专属许可文本；反之，组件许可、五个链接源文件的 Apache-2.0 WITH LLVM-exception 头标和官方重许可日期也不足以推导整个归档的单一 SPDX。NDK NOTICE 文件无 `libunwind` 字样仅为文本观察，不证明其不适用。
- 独立重算的 5 个 retained source hash 与固定 source map 匹配，映射依据及输入摘要见[许可研究记录](android-a3-node26.14.0-license-research.md#2026-12-03-libunwind-upstream-license-policy-cross-check)。`ndk_libunwind`、完整 NOTICE/法律复核及 A3.6/A4.7 发布门槛仍开放；CycloneDX 未改，本轮未运行 build/test 或访问设备、Keychain、Host、LAN、UI。

## 2026-12-03 A3.6 V8 zlib pinned DEPS revision 更正

- **Supersedes：**此前“Node 固定源码没有记录 Chromium source revision”的结论，具体限于 V8 的 `third_party/zlib` 导入。固定 Node v26.14.0 source archive SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；其中 `deps/v8/DEPS` SHA-256 `51a6d11bf330221f4581dd8e3212d123d23dc728a7a15506e37a2c6a33d635a7`，第 534–535 行 pin Chromium zlib 子仓库 commit `980253c1cc835c893c57b5cfc10c5b942e10bc46`。五个选定 Node 文件与固定 tar 成员逐字节一致；其中 README、LICENSE、`cpu_features.c` 和 `google/compression_utils_portable.cc` 也与 Chromium Gitiles 该精确提交逐字节匹配。
- 静态对象侧车将 `cpu_features.c` 与 `compression_utils_portable.cc` 分别映射至 `libv8_zlib.a` 的两个成员，且 payload 等于对象字节；两份源头仍指向 Chromium 父仓库根 `LICENSE`。子仓库 pin 不固定父仓库根 LICENSE 的 revision，因此该信息更正了导入修订的来源记录，但未确定根许可文本哈希、17 个 archive members 的许可表达式或 NOTICE 范围。
- `v8_zlib` whole-archive、CycloneDX、法律/NOTICE 复核、Node build provenance、A3.6/A4.7 及签名和 16 KB 发布门槛继续开放；未改 BOM，未作法律结论。本轮只读核对固定源码 tar、DEPS、对象映射及上游 pinned files，没有运行构建/测试或访问 Keychain、设备/ADB、Host、LAN、UI。完整文件哈希和对象行见[SPDX 候选复核](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md#2026-12-03-v8-zlib-pinned-deps-revision-follow-up)与[许可研究](android-a3-node26.14.0-license-research.md#2026-12-03-v8-zlib-pinned-deps-revision-follow-up)。

## 2026-12-03 A3.6 Node zlib 导入 revision 与直接源码范围

- 固定 Node v26.14.0 源 tar SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。`deps/zlib/README.chromium` 中的 `09a1572aa624e5ddb6c075dc013880de70b1b9b9` 是上游 zlib revision；Node 生成的 `src/zlib_version.h` 记录 `1.3.2.1-motley-9f9f52c`，对应 Chromium 导入 commit `9f9f52c60a14e8e772fb561029ae0a121fef7609`。固定链接对象清单里的 19 个 Node zlib 直接源文件均与 Node tar 和该 Chromium commit 字节一致；同一组归档另有一个 NDK cpufeatures 对象，不计入 zlib 源文件数量。
- 两个实际链接的 SIMD 源 `adler32_simd.c`、`crc32_simd.c` 明示 Chromium Authors 与 Chromium 根 BSD-style LICENSE；`inffast_chunk.c` 保留 zlib 与 Chromium 作者/notice 线索。Chromium 父仓库 LICENSE 的适用 revision、所有头文件/补丁映射以及 NOTICE 交付范围未闭合，因此 `Zlib` 仅保留为 Node zlib 自有源码根文本候选，不作为整个链接组件的最终表达式。CycloneDX 未修改，A3.6 许可、NOTICE、法律与发布门槛仍开放。
- 逐源路径、哈希和边界见 [Node zlib 来源与许可范围复核](android-a3-node26.14.0-zlib-source-license-scope-followup-2026-12-03.md)。该项只读核对固定源归档、官方 Chromium commit、对象侧车和 updater；未运行 build/test，也未访问设备、ADB、Host、LAN、Keychain 或 UI。

## 2026-12-03 A3.6 ICU4C small-icu 直接源与归档范围补充

- 固定 Node v26.14.0 静态对象侧车 SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d` 中，ICU 组件的 457 条直接源码 SHA-256 全部匹配候选构建树；456 个 Node 源归档路径逐字节匹配，另 1 个 `icusmdt78_dat.c` 为归档外生成源。第二人用 NDK r30 `llvm-ar t/p` 重新检查四个 ICU archive 的 458 个成员，包含一条额外 Node patch `dtfmtsym.o`；458/458 成员顺序与对象记录一致，提取 payload 与对象路径和 SHA 匹配。此结果不证明干净构建或 DSO 最终保留范围。
- ICU `LICENSE` 的 Unicode-3.0 根文本不能自动覆盖所有直接源/生成数据：七个 double-conversion 文件有 BSD 三条款，`punycode.cpp` 有独立授权，decNumber 文件仍指向旧 ICU 条款；字典、时区数据与生成输入归属未闭合。详见[ICU4C small-icu 来源范围报告](android-a3-node26.14.0-icu-license-scope-followup-2026-12-03.md)与[许可研究](android-a3-node26.14.0-license-research.md#2026-12-03-icu4c-small-icu-direct-source-scope-follow-up)。
- ICU 完整 SPDX、NOTICE 适用/交付、上游 78.3 包字节验证、干净构建来源证明和法律复核仍开放；CycloneDX 未修改，A3.6 不因此关闭。本轮只整合只读审计记录，未运行 build/test，也未访问 Keychain、设备/ADB、Host、LAN 或 UI。

## 2026-12-03 A3.6 SQLite 对象清单当前 HEAD 连续性

- 在当前提交 `93c0282` 重算静态链接 inventory、对象侧车、compile-input inventory，哈希分别为 `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`、`26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`、`a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`；从 SQLite 范围报告基线 `a241d47` 到当前 HEAD，这些清单均无变化。对象侧车仍只将 `libsqlite.a(sqlite3.o)` 的一个对象映射到 `sqlite3.c`。
- 对固定候选构建树重算 `sqlite3.c`、`sqlite3.o` 和 `libsqlite.a` 哈希，分别为 `0c657666d819f261cc4007526ad57e1669de9949df7a8ea847aa284a2bf0ee52`、`ca16d71ad0f0fb269f0f282c5f0731e849b64446a6ef812d7656ef483d8cf767`、`98f03e8b258096052271aa2cc1ede9e570d695b62e5f6c413ef68cd013fc592d`，均与既有 SQLite 报告一致。此项仅确认审计输入连续，不重做上游 amalgamation/printf 历史，也不是干净重建或新增许可结论。
- SQLite blessing 整组件表达式、printf 变换、生成/头文件来源闭包、NOTICE 和法律复核仍开放，CycloneDX 未修改；本轮只读比对，没有 build/test 或设备、Host、Keychain 操作。完整许可范围仍见 [SQLite source-scope follow-up](android-a3-node26.14.0-sqlite-license-scope-followup-2026-12-03.md)。

## 2026-12-03 A3.6 simdutf 源码许可范围补充

- 固定 Node 26.14.0 tar 中 simdutf 的 LICENSE、README.chromium、simdutf.cpp、simdutf.h 字节均与现存构建树相同；静态对象清单中的唯一 simdutf.o 绑定到 simdutf.cpp，保存的 .o.d 同时列出 .h。固定源自有部分存在 MIT/Apache-2.0 选择线索，头文件含 PyTorch BSD-3-Clause 来源，合并 cpp 还有条件编译 Fuchsia Apache 来源与 Base64 参考线索；这些不是整组件最终表达式。详情见[simdutf 源码许可范围报告](android-a3-node26.14.0-simdutf-license-scope-followup-2026-12-03.md)。
- PyTorch/Fuchsia 精确来源修订、条件段编译和二进制保留、Base64 参考是否涉及复制、NOTICE 适用和分发范围及法律复核仍开放。CycloneDX 未修改；A3.6 不因此关闭。本轮整合已有隔离报告并核对其清单基线连续性，未构建/测试或访问设备、Host、LAN、Keychain、UI。

## 2026-12-03 A4.4 NodeProbe npm 成功晋升补验

- 独立 NodeProbe Debug 原型新增固定 `promotion-transaction` action；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机一次通过。loopback SHA-512 npm fixture 从 `.staging` 晋升至 `versions/1.0.0`，同目录 `renameSync` 将活动指针从 0.9.0 替换到 1.0.0；active 路径加载新包成功，旧版本及标记保留，Messenger `kind=3` 和 Node close `kind=5` 到达。
- APK SHA-256 `f20f820abe2b37d57bbc4f13154bf47e2f118e49a3d3c66642f6234028f472e8e`。测试包已卸载、ADB reverse 已清除，普通 Aggregate 保持安装且未被 force-stop；系统 logcat 未清空。完整实现、构建和真机范围见 [A4.4 promotion 原型记录](android-a4-npm-install-research.md#2026-12-03-nodeprobe-npm-成功晋升与-active-pointer-补验)。
- 这是 NodeProbe 固定 Debug 样本，不实现产品 npm 支持；未测并发读、崩溃/掉电持久性、16 KB、其他 ABI、正式签名或发行资格。A3.6/A4.7 与整体 Android Release 门槛继续开放。


## 2026-12-03 A8 当前 HEAD `74b165e` 产品输入连续性

- 从 Release 构建基线 `3bc9b74` 与上次连续性基线 `02d0565` 到当前提交 `74b165e`，`app/lib`、`app/android`、应用及 workspace manifests、`app/pubspec.lock` 与提交版根 `pubspec.lock` 均无差异；两次 `git diff --name-status` 检查均为空。
- 三个提交版本的 workspace 根锁文件 SHA-256 均为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。当前共享工作树的未提交锁文件 SHA-256 为 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`，不在本项验收范围；macOS UI 用户改动也未纳入。
- 这只确认已有 Release 静态 16 KB 检查和隔离 `.integration` 4 KB 冷启动证据仍对应当前已提交产品输入；未重建、安装或运行设备。正式产品签名、普通产品包运行及 16 KB 真机运行仍开放。详见 [A8 验收记录](android-a8-acceptance.md#2026-12-03-current-head-74b165e-a8-committed-input-continuity)。


## 2026-12-03 A5 当前 HEAD `090be9a` 身份读取失败早退回归连续性

- 从身份读取顺序回归基线 `3432d9140830a8b9cb9bb53daf01e825d786b18c` 到当前提交 `090be9a220bdd41ada94fb08e090ff4bc3903e54`，配对客户端实现、配对客户端测试、WSS connector 测试和 workspace manifest/lock 均无路径差异。关键输入哈希为：客户端 `2e908be88ff9466efa2a3da833965c0e398eb52e8578bd7f816a8469964adb92`，配对测试 `132fc009794697d967c2bea9029cce7145061cfbc7534870092e8f1ea7cc7fa8`，connector 测试 `46caf923a26402943e297e691c402737bb11bec82626c23d7670e8d694d24416`，根 `pubspec.lock` `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- 因此既有 13/13 配对客户端、合并 connector 后 22/22 及定向 analyze 结果仍适用于当前提交输入，无需重复运行。fake connector 测试覆盖 `hostUnavailable` / `tlsPinMismatch` × `requestPairing()` / `authenticate()` 四种路径，断言 `loadCount == 0` 且没有遗留 socket。
- 这是 fake 测试的源输入连续性，不观察 Android Keystore MethodChannel 调用，也不验收 production Host/WSS；A5.4/A5.5 生产门槛保持开放。本轮未运行测试/构建、未访问设备、ADB、Keychain/Keystore、Host 或 LAN。详见 [A5 身份读取顺序记录](android-a5-android-client.md#2026-12-02-a5-离线-host-连接前的-android-身份访问顺序)。


## 2026-12-03 A8 当前 HEAD `2b33fc6` Flutter 静态分析

- 在 detached worktree `/private/tmp/aggregate-a8-analyze-2b33fc6`、提交 `2b33fc637a22d3f9cee8d6ab828b7f9d99dd974c` 中，从 `app/` 离线执行 `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` 成功；随后 `flutter analyze --no-pub` 使用 Flutter 3.47.8 退出码 0，结果 `No issues found!`。
- workspace 根 `pubspec.lock` SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。隔离 worktree 的 tracked 状态干净并已移除；共享树的 macOS 用户文件、探针及未提交锁变更不在检查范围。
- 该结果仅覆盖提交版 Flutter 包的静态分析，不是测试套件、APK/AAB 构建或设备运行结果。本轮未访问 Keychain/Keystore、Host、LAN、设备/ADB，也未运行无障碍检查。正式产品签名与 16 KB 真机运行继续开放。


## 2026-12-03 A3.6 Node Python 生成输入与固定源码归档交叉核对

- 重算固定 Node v26.14.0 源码归档 SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`，与闭包清单记录一致。将 49 个 Python 导入的 Node 源文件和 3 个未列入 GYP declared inputs 的直接脚本，与归档内对应文件逐项比较；仅移除构建树路径额外带有的 `source/` 前缀。52 个唯一普通文件条目全部存在且 SHA-256 全部匹配。
- 三个直接脚本为 `tools/icu/icutrim.py`、`deps/v8/tools/run.py`、`deps/inspector_protocol/convert_protocol_to_json.py`；49 个其余条目是导入的 Node 源模块。逐项路径、action ID 与哈希见[结构化交叉核对证据](android-a3-node26.14.0-python-source-tar-crosscheck-2026-12-03.json)，文件 SHA-256 `414b92f286601138b6f862538b6deccdeb8ff1f1e6125bf4316f15a453278c3c`。
- 此结果将现有候选构建树中的这些源文件哈希连到固定官方源码归档的确切成员；它们仍不是 GYP 声明输入。该核对不能证明历史 Linux 构建执行时使用的完整树，也未闭合 Python/framework、macOS 外部系统库、hermetic configure/build 或签名构建证明。140 个 Python framework imports 不属于 Node 归档，本轮未交叉核对。A3.6/A4.7 来源与发布门槛仍开放。本轮只读归档散列，未 build/test、访问钥匙串、设备/ADB、Host、LAN 或 UI。详见[运行时来源研究](android-a3-runtime-research.md#2026-12-03-node-26140-python-source-archive-byte-cross-check)。


## 2026-12-03 A3.6 Python framework import-source cross-check

- Verified the official Python 3.15.2 XZ source tarball against the Python.org release-page SHA-256. Of 116 captured framework `.py` imports, 115 match exact `Lib/` members; all 116 current framework files match the captured closure. The remaining `_missing_stdlib_info.py` is generated by the CPython `check_extension_modules.py` source found in the archive, but its build configuration was not reconstructed. The 24 imported framework `.so` files are outside this source-member comparison.
- Per-file hashes and the generated output boundary are in [the structured Python framework cross-check](android-a3-node26.14.0-python-framework-source-tar-crosscheck-2026-12-03.json), SHA-256 `ee9fd9283a5065f935002ec393a998f0409b818c919adf5b4d18f128ab83719e`.
- This is source-file provenance evidence only; it does not establish the installed Python framework binary provenance, historical Node release build, full hermetic input closure, legal/NOTICE closure, or signed attestation. It does not change the open A3.6/A4.7 gates.


## 2026-12-03 A3.6 Python configure-time import-source cross-check

- Compared the configure-time Python framework closure (116 `.py`, 22 `.so`) to official Python 3.15.2 source. All 116 `.py` hashes still match the installed framework and manifest; 115 match exact source members, with `_missing_stdlib_info.py` remaining a generated output. Combined with six generator-action imports, there are 160 unique Python `.py` paths: 159 match official source members and one is generated.
- See [configure-time cross-check JSON](android-a3-node26.14.0-python-configure-source-tar-crosscheck-2026-12-03.json), SHA-256 `205efa9c38239ced73248bde465bc6af8f2021fc73cdf6ede4a1bf6712fabf1a`. This does not attest the installed Python binary/framework or the original Node build and leaves the legal, external-system-library and signed-provenance gates open.


## 2026-12-03 A3.6 Python host-runtime package identity

- The Python.org 3.15.2 macOS installer SHA-256 matches its release page. Across configure/generator imports and the recorded Python native-runtime closure, all 191 unique file paths match both the current Python.framework and the extracted installer payload; this includes the generated stdlib-info file and the Python executable/runtime libraries.
- Per-path evidence is in [the Python macOS installer cross-check](android-a3-node26.14.0-python-macos-installer-crosscheck-2026-12-03.json), SHA-256 `4b66185e77adb2529d8a8a29fd3bfa6d09c8489934b9f0ebd72a2dbd6f5bef3c`. This is content identity for captured host inputs, not proof of installation history, package signature validation, original Node Linux build provenance, external system-library closure, legal/NOTICE completion or signed build attestation. A3.6/A4.7 remain open.

## 2026-12-03 A7.6 expired Host session runtime mapping

- Added two cases to `app/test/android_runtime_port_test.dart`. With the Host manager fixture reporting RPC `-32013` / `authenticationInvalid`, expiration before `run.invoke` yields a failed run with an authentication diagnostic and no `run.subscribe`; expiration after `run.invoke` returned a run ID but during `run.subscribe` yields `outcomeUnknown`, preserving the no-blind-retry rule.
- The whole test file passed 9/9 with `flutter test --no-pub test/android_runtime_port_test.dart --reporter expanded`; targeted `flutter analyze --no-pub test/android_runtime_port_test.dart` reported no issues. The test uses an in-memory fake Host manager and exercises the Android runtime state machine; it does not exercise a production WSS token handshake, real Host, UI screenshots, or the complete A7.6 device matrix. A7.6 remains open.
- No build, device/ADB, Host, LAN, Keychain/Keystore, or UI operation was used.

## 2026-12-03 A3.6 Brotli 直接源码范围补充

- 固定 Node 26.14.0 源码 tar 中，`libbrotli.a` 对应的 35 个直接源路径 SHA 全部匹配 tar 和解压候选树；34 个文件头指向 `deps/brotli/LICENSE` 中的 MIT，`context.c` 没有独立许可头。归档清单仍记录 35 个成员、34 个不同名字，`static_init.o` 重名。
- Brotli 保持 MIT 源码范围候选；本次没有赋予整归档 SPDX，也没有关闭逐对象头文件/生成输入和 NOTICE/法律范围。CycloneDX 未改，A3.6 保持未完成。证据见 [Brotli source-scope follow-up](android-a3-node26.14.0-brotli-license-scope-followup-2026-12-03.md)。未 build/test 或访问 Keychain、设备/ADB、Host、LAN、UI。

## 2026-12-03 A3.6 HdrHistogram 单成员来源补充

- `libhistogram.a` 只有一个成员 `hdr_histogram.o`；对象清单、compile-input inventory 与固定 Node 源 tar 将其指向同一个 `hdr_histogram.c`，路径 SHA 匹配。源头说明 public domain/CC0，`LICENSE.txt` 另提供 BSD-2-Clause 选项。
- 只补齐一条源/对象映射；CC0/BSD 选项、完整头文件闭包、NOTICE/法律审查和 CycloneDX SPDX 仍未闭合，A3.6 保持未完成。证据见 [HdrHistogram source-scope follow-up](android-a3-node26.14.0-histogram-license-scope-followup-2026-12-03.md)。未 build/test 或访问 Keychain、设备/ADB、Host、LAN、UI。

## 2026-12-03 A3.6 merve 与 nbytes 编译输入范围补充

- 从固定 Node 26.14.0 thin archive 独立提取 merve.o、nbytes.o，与候选构建树对象字节逐一相同；源文件、许可文本及记录的对象 depfile 均与固定清单哈希一致。
- merve.o 的编译命令启用 MERVE_USE_SIMDUTF，并实际依赖 simdutf.h；该合并头含 BSD 三条件许可段。merve 的 MIT 保持为自有源码候选，不代表对象/归档完整表达式。nbytes 的已记录 Node 源依赖为 nbytes.cpp 与 nbytes.h，MIT 只保留为源码范围候选。
- 对许可候选表中 23 个组件的 1,960 条对象 depfile 按记录 SHA 回配后，确认跨根编译输入包括 ada/merve→simdutf、ncrypto→OpenSSL、OpenSSL→Brotli/zlib/zstd、uvwasi→libuv；这是路径筛查，不证明代码保留或许可表达式，也不闭合系统/生成头文件。
- 未改 BOM，也不作最终 SPDX/NOTICE 或法律结论。完整预处理/系统头闭包和最终二进制许可范围仍开放，A3.6 未完成。详见 [merve/simdutf 输入范围补核](android-a3-node26.14.0-merve-simdutf-include-scope-followup-2026-12-03.md)。未 build/test 或访问 Keychain、设备/ADB、Host、LAN、UI。

## 2026-12-03 A3.6 全部目标对象 depfile 跨组件范围扫描

- 将此前仅覆盖 23 个候选源码根中 1,960 个对象的 `.o.d` 扫描扩展到全部 3,654 个目标对象。3,654/3,654 depfile SHA 与预期目标规则匹配；识别 32 个来源组件→候选组件路径关系、3,770 个对象/组件配对、145,476 个重复 depfile 路径引用及 429 条跨根唯一路径；429/429 路径哈希与 compile-input inventory 和固定源码树一致。
- 扩展结果纳入 Node/V8 核心对象的第三方头文件输入，例如 V8→Abseil/ICU/simdutf、Node→OpenSSL/libuv。它只补充头文件路径审阅线索，不证明源码拷贝、机器码保留或许可表达式。报告见 [跨根扫描记录](android-a3-node26.14.0-full-target-depfile-cross-root-audit-2026-12-03.md) 与 [逐路径 JSON](android-a3-node26.14.0-full-target-depfile-cross-root-audit-2026-12-03.json)；JSON SHA-256 `3e21f320d7ea2fbb09cfd7ab5ff782b75c0730f3f062a28321cf4e9a7861884a`。
- `.o.d` 由 `-MMD` 生成且不含系统头；系统头见独立 8,760 输入清单。此扫描不闭合 generator 或 NDK 隐式归档，也不改变 CycloneDX；许可/NOTICE/法律、正式构建证明与发布门槛仍开放。未运行构建、测试、设备/ADB、Host、LAN、Keychain/Keystore 或 UI。

## 2026-12-03 A3.6 跨根编译头文件 SPDX 标记交集

- 在全目标 depfile 识别的 429 条跨根路径中，有 15 个文件命中既有 SPDX 头部观察：Node 核心对象引用 5 个带 MIT 标记的 c-ares 头；4 个 V8 对象引用 11 个 Highway 头，其中 10 个带 SPDX 标记，7 个 Apache-2.0 标记，3 个同时带 BSD-3-Clause 标记。15/15 文件哈希与跨根扫描、8,760 输入清单和固定源码树一致。
- 这只是头文件标记的来源提示；多条标记不能直接解释成 AND/OR，depfile 也不能证明内联代码被复制或最终 DSO 保留。Highway/c-ares 完整表达式与 NOTICE、法律复核仍未闭合，CycloneDX 未改。详见[交集记录](android-a3-node26.14.0-cross-root-spdx-header-intersection-2026-12-03.md)和[JSON](android-a3-node26.14.0-cross-root-spdx-header-intersection-2026-12-03.json)，SHA-256 `8d4f753a8bff1fc916cd8da0b5e0ca5218bfee036b0040921002bbdd3bb0323a`。

## 2026-12-03 A3.6 ncrypto → OpenSSL 编译头许可文本核对

- 两个 ncrypto 对象的 `.o.d` SHA 与 compile-command 记录匹配，共有 166 次 OpenSSL 根路径引用、90 个唯一头文件输入；90/90 哈希匹配跨根清单、8,760 项 compile-input inventory 和固定 Node 源树。71 个头文件具 OpenSSL Project Authors 版权行及字面 Apache License 2.0 声明，19 个未命中这两类文字；90 个均无 SPDX 标识。
- 这些是编译依赖路径，不证明头文件代码被复制或最终 DSO 保留；不推导 ncrypto/OpenSSL 完整 SPDX、NOTICE 或法律结论。CycloneDX 未改，A3.6 许可/NOTICE、法律、正式构建证明与签名发布门槛仍开放。详见 [OpenSSL 许可范围记录](android-a3-node26.14.0-openssl-3.5.9-source-scope-followup-2026-12-03.md)及[逐路径 JSON](android-a3-node26.14.0-ncrypto-openssl-header-input-audit-2026-12-03.json)，SHA-256 `c0287c66825885e5678fcaf86d69926c82ab7858d77e3a802491212d8426224a`。本轮未运行测试、构建或设备/Keychain/Host 操作。


## 2026-12-03 A3.6 全编译输入许可标记核对

- Node 26.14.0 固定树与 NDK r30 的 8,760 项 compile-input inventory 全部重哈希匹配。词面扫查补出 libuv idna/queue 的 ISC 风格来源，以及 OpenSSL ARIA/ChaCha、V8 rapidhash secret、Node hash 的来源提示；depfile/对象映射已记录。
- 本次不赋予新的 SPDX、不改 CycloneDX。内容只证明固定输入中的文字与依赖路径，不证明代码保留、完整许可表达式或 NOTICE 履行；A3.6 legal/NOTICE、正式构建来源、签名发布门槛仍开放。见[扫描报告](android-a3-node26.14.0-compile-input-license-marker-audit-2026-12-03.md)、[逐路径 JSON](android-a3-node26.14.0-compile-input-license-marker-audit-2026-12-03.json)（SHA-256 `a7337c522a094d12b76127ad91fcb86119b01da1f5fed5af30d2614fd7373534`）。未运行 build/test 或访问设备、ADB、Host、LAN、Keychain/Keystore、UI。

## 2026-12-03 A7.6 loopback WSS 过期会话错误映射

- 在本机 loopback TLS/WSS fixture 中将 Host 会话空闲时钟推进 31 秒，验证过期会话的 RPC 错误到达 Android `RuntimePort`，显示认证恢复提示且不调用 Host runtime。测试期间发现 Host 认证在解码 RPC payload 前拒绝过期会话，因响应缺少 request ID 而使 Android 客户端等到超时；现由有长度、JSON 深度、重复键及 ID 格式限制的辅助解析仅提取错误关联 ID。此 ID 不用于授权、请求执行或跳过后续验签。
- 同时保持 Android HostManager 在 socket 关闭后保留明确的 `authenticationInvalid`、`versionIncompatible` 或 `outcomeUnknown` 状态，并继续调度重连，避免用随后的 transport close 覆盖明确诊断。
- A7 相关四个测试文件合计 44/44 通过，三份实现与四份测试文件 `dart analyze` 无问题，相关文件格式与 diff 检查通过，根锁 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。详见 [A5/A7 定向自动化验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md#2026-12-03-a76-loopback-expired-session-response)。
- 这只验证合成会话过期的 loopback fixture，不是无效设备令牌、production Host、真实 Node、Keystore/Keychain、设备 UI 或截图验收；A5.4/A5.5 与 A7.6 production Host 矩阵仍开放。

## 2026-12-03 A7.6 无效 WSS 签名与并发关闭诊断

- 新增独立 `authenticationRequired` RPC 错误码 `-32016`，用于已配对 WSS 会话的请求签名/认证失败；Host 的连接 grant 拒绝仍返回 `unauthorized` `-32002`。Android 分别映射到 `authenticationInvalid`/`permissionDenied`，运行页认证错误改用 `RuntimeErrorCode.authenticationRequired` 恢复提示。
- Android HostManager 在显式认证/协议/结果未知状态后遇到 pending RPC 的 `transportClosed`、无活动 session 或 socket `onDone` 时保留已有诊断；已派发的副作用调用若没有明确响应仍走 `outcomeUnknown`。并发过期会话 fixture 覆盖一条 `expiredSession` 响应与另一条关闭结果；普通 abrupt TCP 断线自动重连仍由独立现有 fixture 覆盖。并发过期用例停用重试以稳定检查状态，不声称过期路径的自动重连已在本用例观察。
- 四个 A7 WSS/协议/RuntimePort 测试文件合计 45/45，通过 `dart analyze`、格式与 diff 检查，根锁 hash 不变。详见[定向 A5/A7 自动化验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md)。
- 失效签名由本地测试身份合成，不是 production token/Host；没有访问 Android Keystore、macOS Keychain、设备/ADB、Node CLI 或截图。生产 Host 错误 Token、离线、Node 不可用矩阵与 A5.4/A5.5 业务闭环仍开放，A7.6 不整体勾选。

## 2026-12-03 A7.6 过期会话自动重连定向复验

- 新增 loopback WSS 定向用例，观察 Host 会话过期错误到达 Android 后，认证失效状态出现、连接关闭并由 HostManager 自动重新认证；随后新的 `host.hello` RPC 成功。该复验直接覆盖过期会话错误路径的自动重连；既有并发过期用例仍停用重试，以便确定性验证关闭状态保留。
- A7 四个 WSS/协议/RuntimePort 测试文件合计 46/46 通过，目标测试文件 `dart analyze` 无问题，格式、`git diff --check` 通过；根锁 SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。细节见[定向 A5/A7 自动化验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md#2026-12-03-a76-expired-session-automatic-reconnect)。
- 本项是合成身份和本机 TLS/WSS fixture，不验证 production token/Host、Android Keystore/macOS Keychain、手机 UI 或截图；未证明真实业务副作用请求的重放保障。A5.4/A5.5 与 A7.6 production 错误矩阵仍开放。

## 2026-12-03 A8 当前 HEAD `ec06803` Release 与 4 KB 冷启动复验

- 从干净 detached worktree 重建普通 arm64 Release APK/AAB，并以独立 `.integration` Release 包在 LGE-AN10 / Android 15 / API 35 / 4 KB 页真机完成冷启动。APK zipalign、AAB Bundletool `PAGE_ALIGNMENT_16K`、7 个 DSO 的 20 个 PT_LOAD 对齐、包内 Node/npm 排除、临时包清理和完整 Flutter analyzer 均通过。
- 普通产品 APK/AAB 未签名；`.integration` 仅使用 Android Debug test signer。没有 16 KB 实体设备，因此静态对齐结果不能替代 16 KB 系统运行。详见 [A8 发布前检查记录](android-a8-acceptance.md#2026-12-03-current-head-ec06803-arm64-release-rebuild-and-4-kb-cold-start)。A3.6/A5.4/A5.5/A7.6 与 A8 正式签名、16 KB 真机发布门槛仍未关闭。

## 2026-12-03 A8 `581de4b` 产品输入连续性

- 只读比较 `ec06803..581de4b` 后，Android/Flutter 产品源码、Android 构建输入、清单、依赖路径及提交版锁文件没有差异；两端提交版根 `pubspec.lock` SHA-256 均为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。本区间只改 Android A8 验收和计划文档。
- 因此沿用 `ec06803` 的 Release 静态包检查、隔离 `.integration` 4 KB 冷启动及全量 Flutter analyzer 结果。此次仅做连续性核对，没有重新构建、测试或操作设备；正式签名与 16 KB 真机运行仍未验收。

## 2026-12-03 A3.6 Ada 旧 Unicode 表来源补核

- Ada 上游 PR #100 将其旧 Bidi/combining 表标为 Unicode 13、规范化表标为 UniLib Unicode 15，并报告以旧版本输入重生成时若干数组逐字节一致、逐码点查询结果一致；这属于上游作者的复现声明，不是本轮重跑。
- 固定 Node 表 blob 与 PR 前的上游 blob 有字节对应；固定历史 `normalization_tables.cpp` 中六个 decomposition/composition 数组均与解压 blob 的对应节逐值一致。`composition_block` 的 6,168 个显式值按 C++ 聚合规则补 11,051 个零后同样吻合。另按上游表算法独立重建：`combining_flat` 与 Bidi 三表逐项匹配 Unicode 13.0 UCD，`ccc_index` 与 Unicode 15.0 UCD 生成结果逐字节相同；固定 `ccc_block` 解码的全部码点值与 Unicode 15.0 一致，附加的 256 零值行未被索引引用。固定打包脚本说明历史生成器/输入没有随 blob 保存，因此这些是内容对应而非 Node 构建 provenance。初版报告数组名/补零计数已更正；历史 UniLib 文件头标 MPL-2.0，但对当前表和发行物的适用范围仍未确定。
- 固定 Node 构建实际使用的历史输入文件/版本哈希与生成步骤、UniLib 到 blob 的完整历史关系、Unicode/UniLib 通知义务及组件级 SPDX 仍未闭合；本轮内容重建不等于历史 build provenance 或法律结论，也不修改 CycloneDX。详见 [Ada 旧 Unicode 表来源补核](android-a3-node26.14.0-ada-legacy-table-source-followup-2026-12-03.md)。A3.6 继续开放。

## 2026-12-03 A3.6 Node `node_hash.h` tag-scoped 来源历史

- GitHub Node v26.14.0 tag 范围内 `src/node_hash.h` 的文件历史将该头文件关联到引入提交 `56b941af4ab3b500c1960b575da406e6bc5f8848`。该提交新增 `node_hash.h`、将其加入 `node.gyp` 并调整三个消费者；其提交注释称实现基于 rapidhash V3，使用 rapidhash 读取策略/secret 常数，并说明核心混合函数与 wyhash 相同。固定源码包、该提交和 v26.14.0 标签下的文件 SHA-256 均为 `4a65e0400ba78c8cbae0f0025263f930f58691e7e38973a744779d897c2a2dc8`。
- 这是额外的版本历史/来源归属证据；它不判定复制代码的受保护范围、历史构建输入、NOTICE 适用范围或 SPDX 表达式。Node hash 和 V8 vendored rapidhash 仍分别审查，CycloneDX 未改。详见 [rapidhash / Node hash 来源范围补核](android-a3-node26.14.0-rapidhash-node-hash-source-scope-followup-2026-12-03.md)。A3.6 保持开放；本轮未构建、测试或访问 Keychain、设备/ADB、Host、LAN 或 UI。

## 2026-12-03 A8 当前 HEAD `9edd3a8` 产品输入连续性

- 只读比较 Release/4 KB 冷启动基线 `ec06803` 到当前 HEAD `9edd3a8`：区间提交只涉及一个 WSS 测试文件和 Android 文档；`app/lib`、`app/android/app`、Android settings/build 配置、应用/工作区清单、`packages` 及提交版锁文件均无差异。
- 两端提交版工作区根 `pubspec.lock` SHA-256 都为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。共享工作区未提交锁文件与 macOS 设计稿/UI 探针不在此次比较和提交中。
- 因此只沿用 `ec06803` 已记录的无签名 Release APK/AAB 静态 16 KB 检查、全 Flutter 静态分析与隔离 `.integration` 4 KB 冷启动证据；本轮未重建、测试、安装或操作设备。它不能证明正式签名、普通产品包 4 KB 运行或 16 KB 系统真机运行；这些 A8 门槛仍开放。详见 [A8 当前提交验收记录](android-a8-acceptance.md#2026-12-03-current-head-9edd3a8-a8-product-input-continuity)。

## 2026-12-03 A8 当前 HEAD `e0954c5` 产品输入连续性

- 只读比较 A8 Release/4 KB 冷启动基线 `ec06803` 与当前提交 `e0954c5`：中间提交只改 Android 文档并增加 A3.6 许可范围报告；`app/lib`、`app/android`、应用/工作区清单、`packages` 和提交版锁文件的差异为空。
- 两端提交版 workspace 根 `pubspec.lock` SHA-256 均为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。工作区未提交锁文件 SHA `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500` 及 macOS 设计/探针改动均排除在比较之外。
- 因此沿用 `ec06803` 已记录的无签名 Release APK/AAB 静态 16 KB 检查、全 Flutter analyze 和隔离 `.integration` 4 KB 冷启动结果；本次没有重新构建、测试、安装或操作设备。正式签名、16 KB 真机运行及 production Host 行为仍未验收。详见 [A8 当前提交验收记录](android-a8-acceptance.md#2026-12-03-current-head-e0954c5-a8-product-input-continuity)。

## 2026-12-03 A3.6 uvwasi → libuv 直接头文件范围补核

- 在现有 Node 26.14.0 候选树中复核 `libuvwasi.a` 全部 9 个对象：对象 SHA、`.o.d` SHA 与预期目标规则均匹配清单；NDK r30 `llvm-ar` 返回的 9 个 thin archive 成员按序与对象字节一致。
- 九个 `-MMD` 规则包含 106 条本地依赖路径引用和 27 个唯一 uvwasi/libuv 输入。27/27 哈希同时匹配 compile-input inventory、候选树和固定 Node 源 tar。libuv 侧的 6 个实际头均带 Joyent MIT 通知；`LICENSE-extra` 列举的 BSD `tree.h` 与 ISC `src/inet.c` 不在这九个对象的 depfile 中。
- 这只细化 uvwasi 的源码/直接头文件范围：MIT 仍是该源码范围候选，不由此推出完整归档、DSO 或 APK 表达式，也不证明头代码被复制或保留。CycloneDX 未改；法律/NOTICE、干净构建来源和 A3.6 发布门槛仍开放。详见[逐对象与逐路径报告](android-a3-node26.14.0-uvwasi-libuv-header-scope-followup-2026-12-03.md)及[机器可读证据](android-a3-node26.14.0-uvwasi-libuv-header-scope-followup-2026-12-03.json)，SHA-256 `3019d80371a019fbda4af41be57db23b43a315a5c7edd6246c4bc9e8ec13a6d9`。未 build/test 或访问设备/ADB、Host、LAN、Keychain/Keystore、UI。

## 2026-12-03 A8 当前 HEAD `b5b69b7` 产品输入连续性

- 只读比较 A8 Release/4 KB 冷启动基线 `ec06803` 至当前提交 `b5b69b7`：`app/lib`、`app/android`、应用/工作区清单、`packages` 和提交版锁文件差异为空；两端根 `pubspec.lock` SHA-256 均为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- 因此沿用 `ec06803` 已记录的无签名 Release APK/AAB 静态 16 KB 检查、全 Flutter analyze 与隔离 `.integration` 4 KB 冷启动结果。本轮没有重建、测试或操作设备；正式签名、16 KB 真机与 production Host 仍未验收。共享工作区未提交锁及 macOS 设计/探针改动排除在连续性比较之外。

## 2026-12-03 A3.6 Abseil/cctz `tzfile.h` 对象依赖与链接映射补核

- 对固定 Node 26.14.0 arm64/API 24 候选的 `libabseil.a` 110 个对象复核 object/depfile SHA；2,726 条 Abseil 源树直接依赖引用、313 个唯一输入的哈希均匹配 compile-input inventory 和候选树。四个 cctz 对象直接依赖 `tzfile.h`；四个 thin-archive payload 与对象字节一致，原始链接 map 为四个唯一 member label 记录 127 个输出 section。
- 这些证据将头文件直接依赖关联到进入 map 的对象，但不证明头中具体代码被复制/保留于最终 DSO。`tzfile.h` 声明 public domain，不含 CC0/SPDX；没有据此推导完整 Abseil 许可表达式。见[范围补核](android-a3-node26.14.0-abseil-cctz-license-scope-followup-2026-12-03.md)和[逐对象机器证据](android-a3-node26.14.0-abseil-cctz-object-dependency-followup-2026-12-03.json)，JSON SHA-256 `937079545165ec9f3705ba49cdc99a69a38000cc68740f254ebf588be57ed4d2`。
- 未改 CycloneDX，也未构建或测试。精确 wrapper/patch 来源、完整头与生成输入、NOTICE/法律审查、正式签名和发布门槛仍开放，A3.6 不关闭。

## 2026-12-03 A3.6 nghttp2 直接源码与编译输入范围补核

- 固定 Node 26.14.0 候选的 `libnghttp2.a` 含 26 个直接 C 源对象：对象、depfile 哈希及 26 个 thin-archive payload 均匹配清单；272 条 `-MMD` 本地路径引用对应 55 个唯一输入，55/55 哈希匹配 compile-input inventory、候选树与 Node 源 tar。原始 linker map 的 26 个唯一 member label 合计 62 条 section 记录。
- 26 个直接 C 源都含与 `deps/nghttp2/COPYING` 正文同文的 MIT grant；55 个编译输入里 54 个源/头也有同文 grant，唯一例外是生成的 `config.h`。`sfparse.c/.h` 有额外 sfparse、nghttp3 与 nghttp2 版权行，需保留其归属。该证据只支持 MIT 源码范围候选，不构成整归档/DSO/APK SPDX 或最终通知法律结论。
- 逐对象和 55 路径证据见[来源范围报告](android-a3-node26.14.0-nghttp2-source-scope-followup-2026-12-03.md)及[机器清单](android-a3-node26.14.0-nghttp2-source-scope-followup-2026-12-03.json)，JSON SHA-256 `2d368c60f05b3bbc412130b736ff493d7cbd6f6887db0262247fddd81fb14b71`。CycloneDX 未改；系统/生成输入、NOTICE/法律、正式构建和发布门槛仍开放，A3.6 不关闭。未 build/test 或访问设备/ADB、Host/LAN、Keychain/Keystore/UI。

## 2026-12-03 A3.6 llhttp 直接源码范围补核

- 固定 Node 26.14.0 候选 `libllhttp.a` 的 3 个对象/depfile、thin-archive payload 与 map member 记录匹配；原始 map 共 10 个 section。3 条 depfile 有 6 次本地路径引用和 4 个唯一输入，4/4 哈希同时匹配 compile-input inventory、候选树与固定 Node 源 tar。
- README 明确 MIT；`LICENSE`、`LICENSE-MIT` 与 README grant 正文归一化后相同。4 个直接 C/H 输入均无 license 头或 SPDX 标识，因此保留 MIT 作为源码范围候选，不推导 whole-component SPDX。生成/上游来源与通知交付仍未闭合。详见[范围报告](android-a3-node26.14.0-llhttp-source-scope-followup-2026-12-03.md)和[逐对象 JSON](android-a3-node26.14.0-llhttp-source-scope-followup-2026-12-03.json)，SHA-256 `a347ef91da67646184a627ab1c3b8806221c6227b5a94c4682db9dcb010827ad`。
- CycloneDX 未改；A3.6 的 NOTICE/法律、正式构建来源、签名与 16 KB 发布门槛仍开放。本轮未 build/test 或访问设备/ADB、Host/LAN、Keychain/Keystore/UI。

## 2026-12-04 A3.6 Inspector Protocol 直接源码范围补核

- 固定 Node 26.14.0 arm64/API 24 候选 `libcrdtp.a` 有 9 个对象；对象、depfile 哈希及 NDK r30 `llvm-ar p` 取得的 9/9 payload 与候选树匹配。对象表 9 个唯一 map label 合计 83 条输出 section。9 个 `-MMD` depfile 共 49 条本地引用、22 个唯一源/头文件；22/22 匹配 compile-input inventory、固定 Node 树和源码 tar。
- 22 个直接输入均引用根 `deps/inspector_protocol/LICENSE` 的 BSD-style 声明，没有 SPDX 标识。随树 `README.node` 声明 BSD 与 upstream revision，但该 revision 的 Git 对象/源码导入关系本轮未独立验证。保留 BSD-3-Clause 直接源码范围候选，不推导 whole-component SPDX；V8 中另一份副本、系统/生成输入、NOTICE/法律范围仍开放。
- 逐项证据见[报告](android-a3-node26.14.0-inspector-protocol-source-scope-followup-2026-12-04.md)及[机器清单](android-a3-node26.14.0-inspector-protocol-source-scope-followup-2026-12-04.json)，JSON SHA-256 `ac60461fede4585f0c636100b9e2e715f7443a8628a5773a5a3241c3ecdd5435`。CycloneDX 未改；A3.6 未关闭。本轮未 build/test 或访问设备/ADB、Host/LAN、Keychain/Keystore/UI。

## 2026-12-04 A3.6 libffi 直接源码与生成头范围补核

- 固定 Node 26.14.0 arm64-v8a/API 24 的 `libffi.a` 含 9 个成员；对象、depfile 和 thin-archive payload 9/9 匹配。13 个直接源码/头输入匹配固定 Node tar，另有 3 个生成头；内存生成回放与候选输出精确一致。该项只加强 MIT 源码范围证据，不作 whole-component SPDX 或法律批准。
- `fficonfig.h` 和 `generate-headers.py` 没有明确 SPDX/许可头，系统头、最终 DSO 保留、NOTICE/法律和构建 provenance 仍未闭合。CycloneDX 未改；A3.6、正式签名和 16 KB 实体设备发布门槛仍开放。详见 [libffi 范围报告](android-a3-node26.14.0-libffi-source-scope-followup-2026-12-04.md) 与[机器清单](android-a3-node26.14.0-libffi-source-scope-followup-2026-12-04.json)，JSON SHA-256 `2a10430c6f5f23726f54a745041a14154b5c77b9d9ca5cf0cdc60cf13b4836d9`。未 build/test 或访问设备/ADB、Host/LAN、Keychain/Keystore/UI。

## 2026-12-04 A3.6 nbytes 直接源码范围补核

- 固定 Node v26.14.0 arm64-v8a/API 24 候选 `libnbytes.a` 单成员 `nbytes.o` 的对象哈希、depfile 哈希和 thin-archive payload 1/1 匹配；两份直接输入 `nbytes.cpp`/`nbytes.h` 及 `LICENSE`、README 与固定 Node tar/tree/inventory 一致。
- MIT 仅保留为两份直接 nbytes 源文件的范围候选，whole-component SPDX、历史来源、系统头、最终 DSO 保留、NOTICE/法律和干净构建 provenance 仍未关闭。详情见[范围报告](android-a3-node26.14.0-nbytes-source-scope-followup-2026-12-04.md)，SHA-256 `bc35b387c512ed45b0fc11fa6ec245ee2ef0cf7882c9f81e9572c4fd9ddc6b74`。CycloneDX 未改；A3.6 继续开放。本轮未构建/测试或操作设备、ADB、Host/LAN、Keychain/Keystore/UI。


## 2026-12-04 A3.6 Brotli 对象与直接输入范围补核

- 固定 Node v26.14.0 候选 `libbrotli.a` 35/35 成员顺序、对象、depfile 和归档 payload 匹配；106 个直接 C/头文件输入 106/106 匹配编译清单、候选树及固定源 tar。99 个输入含 MIT 标记，7 个未检出显式许可标记；`compress_fragment.c` 虽有 MIT 标头，但注明改编自 Snappy，具体来源修订/许可历史未闭合。
- MIT 仅保留为所列显式标记输入的范围候选；whole-component SPDX、NOTICE/法律、系统/生成输入、最终 DSO 保留和干净构建来源仍开放。报告见[逐对象与输入范围补核](android-a3-node26.14.0-brotli-object-input-scope-followup-2026-12-04.md)，SHA-256 `511a9bd2578dee145fadd2c5511cebb1556f09033b915f7d4a5934d324b3e786`。CycloneDX 未改，A3.6 继续开放。本轮未构建/测试或访问设备/ADB、Host/LAN、Keychain/Keystore/UI。

## 2026-12-04 A3.6 Node zlib 四归档直接输入补核

- 固定 Node 候选中四个 zlib 归档的 20 个对象、depfile 和 thin-archive payload 均 20/20 匹配。直接 `-MMD` 规则去重为 40 个输入，40/40 匹配 compile-input inventory 与候选树；38 个 Node zlib 输入匹配固定 tar，两个 Android cpufeatures 文件单独取自 NDK。
- 输入头标记和作者行显示 zlib、Chromium BSD-style 及混合来源并存，若干头未检出许可关键词；系统头、cpufeatures 冲突、NOTICE/legal、最终 DSO 保留与干净构建来源仍开放。详见[补核报告](android-a3-node26.14.0-zlib-object-input-scope-followup-2026-12-04.md)，SHA-256 `ceb373ba4399efdef01c4a442f573e7175d3c88a42f445c30b1a6d1d945eac83`。不赋 whole-component SPDX，不改 CycloneDX；A3.6 继续开放。本轮未构建/测试或访问设备/ADB、Host/LAN、Keychain/Keystore/UI。

## A3.6 Brotli / Snappy 来源边界（2026-12-04）

- 固定 Node 包中的 `compress_fragment.c` 与 Brotli v1.2.1 上游文件相同；Brotli 2016-01-11 首次公开的实现已有 MIT 标记和 Snappy 改编注释。其前最近可见的 Snappy 主线快照为 2016-01-08，源码含相似扫描结构及 BSD-style 三条件文本，但使用不同的匹配长度和输出编码。
- Snappy 引用指向移动 `master`，真实 donor revision 无法确定。本证据不裁定复制范围、完整组件 SPDX 或 NOTICE；Brotli 整体许可审查仍开放，CycloneDX 未改。详见[来源追溯报告](android-a3-node26.14.0-brotli-snappy-lineage-followup-2026-12-04.md)，仓库内报告 SHA-256 `fb3fa9f22c10658197dbbde86d5d2ef3c7e60638bd022759803ee69189662aa5`。

## 2026-12-04 A3.6 Brotli 七个未标记输入的上游历史边界

- 七个未检出许可标记的直接输入均与固定 Brotli v1.2.1 commit 字节一致；上游 README 指向 MIT，根 LICENSE 与 Node 包内文件一致。历史显示多个表由带 MIT 标记文件拆分，但 `context.c` 有较早 Apache-2.0 头与后来 MIT/公有领域可选声明的历史；`matching_tag_mask.h` 的“similar to Swiss Tables”提交说明不足以判定复制关系。
- 三组大型数组初始化器经与 `e7b0c08b` 父版本的带 MIT 标记源文件逐项比较，去除空白后完全一致；这确认了它们被直接搬移到未标记头文件，不追溯原始生成输入。`matching_tag_mask.h` 与 Abseil Swiss Tables 对照只确认 SIMD/位掩码原语相似，在受检固定快照中未发现可证明复制的独特代码片段；不是穷尽搜索，也不作许可结论。`context.c` 的旧许可头历史、表原始生成输入、完整贡献范围与最终分发义务仍未闭合。只将其作为来源和历史证据，不给 whole-component SPDX/NOTICE 或法律结论，CycloneDX 未改。详见[七个输入补核](android-a3-node26.14.0-brotli-unmarked-inputs-followup-2026-12-04.md)；A3.6 继续开放。

## 2026-12-04 A3.6 ICU 78.3 归档身份复核

- Node 固定 ICU 78.3 源归档 SHA-256 已重算匹配；456 个 vendored 直接源与该官方归档逐字节一致，另一个链接源为生成数据 C 文件。此归档核验未重跑生成链；此前独立小数据链回放和完整 Node 构建已将 `icutrim → rename/copy → genccode` 输出哈希匹配候选，故该数据生成链复现已完成，但不等同于历史发行构建证明或 ICU 数据许可闭合。完整 SPDX/NOTICE/法律范围、最终 DSO 保留、正式构建证明和发布门槛仍开放。详见[ICU 78.3 归档核验](android-a3-node26.14.0-icu78.3-source-archive-verification-2026-12-04.md)及[独立小数据链回放](android-a3-runtime-research.md#2026-12-02-independent-icu-small-data-chain-replay)；A3.6 继续开放。

## 2026-12-04 A3.6 Zstandard v1.5.7 来源范围复核

- 固定 Node 包中 26 个 Zstandard 直接源文件与官方 v1.5.7 tag 一致；根 BSD LICENSE 和 `debug.c` 均匹配上游。`debug.c` 明示 BSD/GPLv2 可选，Node updater 只导入 `lib` 与 `LICENSE`、不带 `COPYING`，支持 BSD-3-Clause 直接源码范围候选，但没有 Node 正式许可选择记录。
- 不据此给出 whole-component SPDX/NOTICE 或法律结论。完整许可选择、NOTICE、最终 DSO 保留、构建 provenance 与 A3.6 发布门槛继续开放。详见[Zstandard 来源范围报告](android-a3-node26.14.0-zstd-source-scope-followup-2026-12-04.md)，仓库内报告 SHA-256 `e817ca29863eebe33de98296e17020e55882684f93cad5e94dca310122a4ae40`。

## 2026-12-04 A3.6 Ada / IDNA 表来源补充

- Node 的 Ada updater 下载 Ada release `singleheader.zip` 并验证归档哈希，之后单独取得 `LICENSE-MIT`；这是依赖更新方式，不是固定 Node 发布构建的 provenance 证明。
- 上游固定 IDNA 快照保留旧 normalization、Bidi、combining 表 blob，没有对应 generator；后续维护者说明旧 normalization 表为 Unicode 15（来自 UniLib），旧 Bidi/combining 表为 Unicode 13，并新增 Unicode 17 生成器。已有表内容重建与该版本说明相符，但没有证明 Node 构建实际读取的数据文件、哈希和命令。
- UniLib 的精确来源、旧表生成过程、许可适用范围、组件级 SPDX/NOTICE 仍未闭合；CycloneDX 未改，A3.6 保持开放。详见[Ada / IDNA 表来源报告](android-a3-node26.14.0-ada-unicode-table-provenance-followup-2026-12-04.md)，SHA-256 `befb50f80a5eada0b8a85bd7cac1dec086d452d1225c92259027e8f7a8d107ac`。

## 2026-12-04 A3.6 Node v26.14.0 官方发布与构建证明边界

- Node 固定版本发布流程记载正式 release artifacts 经 Jenkins 构建、人工晋升，发布 tag 与 SHASUMS 由同一发布者签名。固定 tag 的 GitHub Actions tarball workflow 是 nightly `.tar.gz` CI 上传路径，post-release workflow 只触发链接/博客工作；这些材料没有给出此次 `.tar.xz` 的 Jenkins job 记录、builder/source-material 绑定或可验证的 build attestation。
- 官方 repository-attestation 规范只定义该 digest 查询的 HTTP 200，未定义 404 语义。此前 12/03 观察到的 404 仍是当时的响应；12/04 独立刷新受匿名 API rate limit 限制返回 403，不能提供该 digest 的新结论。不能据此断言不存在其他公开、私有或内部 provenance。
- 详细证据见[官方发布签名与构建 attestation 补核](android-a3-node26.14.0-build-attestation-official-source-followup-2026-12-04.md)，SHA-256 `53beb9d08159b1e9129aea8b2d726451808547d7bb1cd8da875aa6d4c3b5cf9c`。Node CI 匿名 Jenkins job-list 请求返回要求 `Hudson.Read` 的 403，不能据此推断构建记录不存在；原始 builder provenance 仍 unresolved。A3.6/A4.7、完整许可/NOTICE 法律复核、产品集成/签名及 16 KB 实机门槛保持开放。本轮未运行构建/测试或访问设备、ADB、Host、LAN、Keychain/Keystore/UI。

## 2026-12-04 A8 当前提交产品输入延续复核

- 从 Release/4 KB 冷启动基线 `ec0680374c000f66cc818aabaa099d22bb096e7a` 到当前提交 `3e08d892c4db09a8f5182a61f116c1b5adb6ceff`，对 `app/lib`、`app/android`、应用/工作区清单、`packages` 与已提交锁文件的 scoped diff 仍为空。区间中的 Android WSS 定向测试属于测试代码，不在产品输入范围内。
- 提交版根 `pubspec.lock` 两端 SHA-256 均为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；工作区未提交的根锁（`9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`）和 macOS 设计/探针改动排除在外。仅延续此前记录的未签名 Release 静态 16 KB 检查、Flutter 分析和隔离 `.integration` 4 KB 冷启动结果；没有重建、重测或操作设备。正式签名与 16 KB 真机仍未验收。

## 2026-12-04 A3.6 NDK 保留成员映射跨清单连续性核对

- 对 Node 26.14.0 静态链接 inventory、NDK runtime source map 和 retained-license-scope manifest 执行只读字段/哈希交叉检查，15/15 项通过。三个 JSON 的实际 SHA-256 分别为 `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`、`bf74143b72cc154349f4b6e1bdcf982352d508c06abdbbe5beb2dadca92ffd9b`、`7b8884f9cbb32e7b45de51bc5dc64ba7f19482bfd198d90dd8532a49f334d9b3`；跨文档哈希锚、候选身份、归档 hash/member count、link-map 保留标签和逐 member/source/hash 行一致。
- `libunwind.a` 的 5 个保留成员映射到 5 个源码路径；`libclang_rt.builtins-aarch64-android.a` 的 55 个保留成员映射到 16 个源码路径。比对时分别规范化 source map 的相对路径与 scope manifest 的组件根路径；许可字段仍明确保持 unresolved，未赋 SPDX、未改 CycloneDX。
- 后续在已安装 NDK r30 中重新读取两个归档：296/296 member name/order 匹配 source map，60/60 linker-retained payload 与记录的对象 SHA-256 匹配，归档整体 SHA 与 inventory 一致。15/15 JSON 内部检查本身不重读归档；本次归档复核也不重读源树、不重建对象、不证明原始编译命令/输入闭包或组件级许可证适用性。详见[NDK 保留成员映射连续性核对](android-a3-node26.14.0-ndk-retained-map-continuity-followup-2026-12-04.md)，SHA-256 `db9f6140c2c2d6fa59a4fc70955860127bf4e44b6984861e76eb6fe9af7346b8`。A3.6 法律/NOTICE、构建 provenance、签名和 16 KB 实机门槛仍开放；本轮未构建、测试或访问设备/ADB、Host/LAN、Keychain/Keystore/UI。

## 2026-12-04 A7 WSS 过期会话后的未确认副作用

- 当前提交 `ef8b9e552c4fc081000ceec7dd56633cc88d5463` 新增 loopback WSS fixture：先让只读 `host.status` 观察到过期会话和 `authenticationInvalid`，再让后续 `run.invoke` 在测试专用 2 秒 RPC 超时内没有收到响应。RuntimePort 将该已派发但未确认的运行报告为 `outcomeUnknown`，Host manager 状态也进入 `outcomeUnknown`，fixture Node Runtime 未执行。定向用例 1/1，WSS fixture 文件 12/12，定向 analyze 无问题；详情见[A5/A7 定向验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md#2026-12-04-a7-expired-session-invocation-uncertainty)。
- 这是本机 TLS/WSS、fixture 身份和 fake Node runtime 的离线验证；2 秒仅用于缩短测试。它不证明生产 Host/令牌、真实副作用状态、安装包 UI 或 A7.6 生产错误矩阵。A7.6 production Host 错误场景与截图、A5.4/A5.5 真实业务流程仍开放；未操作设备/ADB、Host/LAN、Keychain/Keystore 或 UI。

## 2026-12-04 A8 当前 HEAD `3e45926` 产品输入连续性

- 从 Release/4 KB 冷启动基线 `ec0680374c000f66cc818aabaa099d22bb096e7a` 到当前已提交 HEAD `3e45926a15186a2681fe2b04640856f48a28e586`，`app/lib`、`app/android`、应用/工作区清单与锁文件、`packages` 的 scoped diff 为空；区间中的 WSS 测试和 Android 文档变化不属于已交付产品输入。
- 提交版 workspace 根 `pubspec.lock` 两端 SHA-256 均为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。工作区未提交的根锁（`9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`）及 macOS 设计/探针更改排除在外。
- 仅沿用既有未签名 arm64 Release APK/AAB 静态 16 KB 检查、Flutter 分析和隔离测试签名 `.integration` 4 KB 冷启动证据；本次未重建、重测、安装或运行设备。正式签名和 16 KB 真机仍未验收，也不能据此推断 production Host 行为。A3.6、A5.4/A5.5 与 A7.6 保持开放。

## 2026-12-04 A3.6 compiler-rt 上游许可政策补核

- LLVM 官方 Developer Policy（页面标注 2026-12-03 更新）说明运行库 `compiler_rt` 同时存在 Apache-2.0 WITH LLVM-exception 新许可和旧 UIUC/NCSA、MIT 运行库许可选择，并描述 2024-06-01 的贡献许可切换边界。该政策补充了项目级许可背景，但页面可变且未将选项映射到候选 NDK 归档的保留对象/源码修订，不能据此定稿 SPDX 或 NOTICE。
- `ndk_compiler_rt` 继续保持 unresolved；CycloneDX 未改，A3.6 的法律/NOTICE、构建 provenance、正式签名和 16 KB 真机门槛仍开放。详见[compiler-rt 来源与许可范围报告](android-a3-node26.14.0-compiler-rt-license-source-followup.md)，SHA-256 `1dc9bfaf06c8d0f892085324c4d1bed2c5c3f9c208c48eda4cdfc39d377ff110`。本轮仅做官方政策资料核对，无 build/test/设备/ADB/Host/LAN/Keychain/Keystore/UI 操作。

## 2026-12-04 A4 AndroidRuntimePort 本地 npm 包管理 Debug 纵切

- `AndroidRuntimePort` 实现可选 `LocalNpmPackagePort`，在 Debug NodeProbe 可用时提供能力查询、已安装包列表、精确版本安装、按 opaque package ID 删除及有序操作事件/取消。NodeProbe 支持多个安装包与旧 `active.json` 状态迁移；CLI 请求必须显式绑定 package ID，避免执行最近安装包。
- Node fixture 5/5、Flutter NodeProbe client/panel/RuntimePort 定向测试 21/21、contracts 9/9、A4 host-side crash-gate runner 22/22；Dart analyze/format 检查通过，Gradle Kotlin/Java 编译通过。未组装 APK、未操作设备。锁文件恢复为提交版 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- 本纵切未接入普通产品 UI/Release、`ConnectionSpec.cli`/stdio MCP 调用、持久化 operation recovery 或长期 CLI session。此前 `.integration` semver 仅有一次事件线程隔离后的 4 KB 无新增崩溃观察，历史 SIGABRT 保留，不能据单轮结果宣称稳定。A4 本地 npm/CLI 总目标、A3.6 来源/许可/NOTICE、Node 26 + NDK r30、包/脚本信任、Play 原生 addon 政策、签名及 16 KB 真机门槛仍开放；A5/A6/A7.6 不受此项关闭。

## 2026-12-04 A4 Android 本机 npm CLI 设置与调用 Debug 纵切

- Android `setupForTarget(device)` 在 Debug NodeProbe 可用时提供本机 npm CLI 适配器；设置对话框可显示空包状态、输入精确 semver、安装后读取已安装包/bin、选择 bin、测试并保存连接。保存的 `ConnectionSpec.npmCli` 只含 opaque package ID 与 bin 标识，连接不持久化可执行文件路径、工作目录、URL 或凭证。
- `AndroidRuntimePort` 通过现有 `invoke`、`watchRun` 与取消路径执行一次性 bin action；连接恢复后会校验包/bin 是否仍可用，执行要求明确 permission confirmation。对话框允许取消安装，且未收到终态回执时将结果标为未知并重新读取包清单。npm lifecycle scripts 在安装时禁用；依赖 `postinstall` 的包可能无法工作。
- 验证：390×844 Android Flutter Widget fixture 覆盖空包、输入精确版本、安装后选择包及 bin、测试/保存；另一用例覆盖取消安装。RuntimePort MethodChannel fake 覆盖保存后重载、权限拒绝不派发、允许后按原 argv 派发及只保存包 ID/bin。两个文件合计 31/31 通过；四个相关 Dart 文件 analyze 无问题，format 无变化。workspace 根 `pubspec.lock` SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- 这些是 Flutter Widget 与 fake MethodChannel 验证；本轮没有组装 APK、运行实际 npm/Node 服务或操作设备。NodeBridge 仍仅由 `-Pa3Probe=true` Debug 构建接入，普通 Release 隐藏该适配器。包卸载 UI及引用保护与 RuntimePort 操作记录恢复由下方 2026-12-08 定向纵切覆盖；真实 Android 进程强杀恢复、Node Service 跨进程恢复、stdio MCP、交互式终端及任意 npm 生命周期脚本仍待验证。A4 本机 npm/CLI 总目标和 A3.6 来源/许可证/NOTICE、Play 原生 addon、正式签名、4 KB/16 KB 真机门槛继续开放；A5/A6/A7.6 不由此关闭。
- **2026-12-08 包移除与引用保护：**`LocalNpmPackagePort` 查询保存连接对 package ID 的引用；连接设置 UI 在引用存在或查询失败时禁用移除并显示原因，无引用时经二次确认跟踪移除终态并刷新清单。RuntimePort 在串行写入区内再次检查引用，并阻止移除期间或移除后保存旧 setup draft。两项 RuntimePort 与四项 Widget 定向测试通过（6/6）；相关 Dart/Flutter analyze、format 与 diff check 通过。测试使用 MethodChannel/内存 fixture；未组装 APK、未调用真实 npm/Node 或操作设备。任意包信任、正式签名、4 KB 产品包和 16 KB 真机以及 A3.6/A5/A6/A7.6 仍是独立开放门槛。
- **2026-12-08 npm 操作记录恢复：**安装和移除在发送前写入应用私有操作记录，最多保留 32 项；写入失败不派发操作并保留既有历史。重启可按 operation ID 读取已确认终态，缺失终态时报告结果未知并提示查看包清单；终态记录失败时，本会话保留终态并明确说明重启恢复边界。RuntimePort 和连接设置测试 39/39 通过。详见 [A4 操作记录恢复](android-a4-progress.md#2026-12-08-a4-npm-操作记录恢复)。真实设备进程强杀、Node Service 跨进程恢复、Release 和 16 KB 真机门槛仍开放。

## 2026-12-08 A4 本机 npm 与双 stdio 真机结果

LGE-AN10 的 Android 15 / 4 KB 环境已通过两项隔离 Debug 测试：安装和调用 semver@7.8.6（含退出码 1 与移除保护），以及两个独立进程中的本地 stdio MCP 同时调用、重开运行时后恢复和独立删除。两次测试的日志窗口内均未发现目标应用崩溃。历史 SIGABRT 根因、长期稳定性、正式分发及 16 KB 真机仍待验证。详见 [A4 真机结果与 APK 摘要](android-a4-progress.md#2026-12-08-两个本机-stdio-会话与-semver-真机复验)。

## 2026-12-09 A5.4/A5.5 无窗口跨设备真机复验

Mac 回环 Flutter tester 使用测试 TLS 证书和独立 CryptoKit 验签。LGE-AN10 的 4 KiB 隔离 Debug 包使用真实 Android Keystore，完成配对、授权与拒绝、WSS 业务调用、离线诊断和重连。命令、制品与运行日志见[定向验收记录](android-a5-a7-targeted-acceptance-2026-12-03.md#2026-12-09--无窗口-mac-夹具与-android-真机-wss)。

A5.4/A5.5 继续开放。仍需日常包与当前源码生产 Host 的配对和撤销、生产业务 RPC、真实音乐登录与播放。A7.6 的生产 WSS 错误矩阵及 A8 的正式签名和 16 KiB 实体设备验收继续独立记录。
