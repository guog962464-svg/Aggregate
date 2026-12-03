# A5.4 Android 配对客户端与真机验收

记录日期：2026-11-13；2026-11-14 与 2026-11-19 补充直接 LAN 真机验收。USB ADB 反向转发与直连 LAN 的结果分别记录，覆盖范围不同；2026-11-19 结果仅覆盖普通 Android 包首次配对、`host.hello` 和只读 `connection.list`。

## 实现

- Flutter 设置页新增 Android 专属 Host 面板：按需打开后置相机扫描邀请二维码，也可粘贴邀请；显示 Mac Host、短期确认码和配对状态；保存多个 Mac、连接/断开或移除本地记录。摄像头只在用户点扫描时请求，手动粘贴可作为权限拒绝时的替代入口。Android UI 仍由 Flutter 构建。
- `AndroidHostPairingClient` 严格校验二维码 schema、有效期、Host/service 标识和地址；拒绝明文 WS、非私有/loopback IPv4、意外 path、用户信息、query/fragment、重复地址和超大 payload。WSS 只接受匹配邀请内 SHA-256 DER 指纹的证书，并检查证书有效期、主机名和端口。
- 配对申请、challenge 认证及每条 RPC 都使用 Android Keystore P-256 私钥签名。私钥不会返回 Dart；TLS pin、Mac Host ID 和 `host.hello` 身份会在连接后再次校验。协议错误、审批等待、撤销和 pin 错误映射为可见状态，连接关闭时清除 session。
- `AndroidHostManager` 将 Host 公钥身份元数据、证书 pin、私有端点和连接时间保存在 app-private `hosts.json`；不保存签名私钥或运行 session。损坏索引采用安全恢复策略。删除只清本地记录，Mac 端授权仍由 Mac 设置撤销。
- 生产 Host 使用固定 WSS 端口 `47321`，Bonjour DNS-SD TXT 带完整稳定 Host ID。Android Kotlin NSD bridge 根据该 ID resolve 服务并刷新私有 IPv4 地址；Dart 侧校验发现结果，发现不可用时保留二维码端点作为回退。
- NSD 地址 resolve 串行执行；4.5 秒总超时会确定返回已发现的地址，并通过 generation token 忽略停止发现后的迟到 callback，避免单个 NSD 回调永久挂起配对设置流程。

## 验收结果

| 项目 | 结果与范围 |
| --- | --- |
| Flutter 自动化 | `flutter test --no-pub --reporter expanded`：134 项通过。覆盖邀请输入、签名/auth/RPC 流程（fake transport 与 identity）、Host 持久化、发现结果校验及设置 UI。 |
| 静态分析 | `flutter analyze --no-pub`：无问题。`git diff --check`：通过。 |
| Debug 构建 | `flutter build apk --debug --no-pub --target-platform android-arm64` 与 `flutter build macos --debug --no-pub`：通过。 |
| APK 原生库 | Build Tools 36.0.0 `zipalign -c -P 16 4` 通过。包内 7 个 `.so` 均属于 `arm64-v8a`，逐个 `PT_LOAD p_align` 最小值不低于 `0x4000`。这是 Debug APK 静态检查，不是 16 KB 内核运行结果。 |
| Android 真机 | LGE AN10、Android 15/API 35、arm64、4 KB 页：安装更新后的 APK 并启动 `MainActivity` 成功；先前相机扫描 UI 打开验收已通过。本轮结束后已撤销 CAMERA 运行权限，恢复为未授权状态。未使用模拟器。 |
| Android ↔ Mac Host 真机配对 | 通过 USB ADB 反向转发完成。为适配手机与 Mac 的 LAN/VPN 隔离，测试邀请只把端点改为 `wss://127.0.0.1:47321/host`；Host ID、证书 SHA-256 pin、nonce 和有效期保持原值。Mac Host 收到 Android Keystore 签名请求，验证码与两端一致；Mac UI 以“批准只读”授权后，Android 完成 challenge 认证和 `host.hello`，保存 Host 并显示已连接。断开后通过保存记录重连成功。此路径真实使用 Android Keystore 与 Mac CryptoKit，但经 USB 隧道，不覆盖直接 LAN 或 DNS-SD。 |
| Android ↔ Mac Host 直接 LAN / Bonjour NSD（2026-11-14） | 同一可互通局域网，使用 Mac 原样生成的短时邀请，在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页实体机上先后验证已授权手机和隔离的新 Android App 身份。新身份通过独立 `.integration` 包名及 Android Keystore 创建：Android 原生 NSD 发现 1 个与邀请匹配的端点；直连 WSS 提交配对申请，Mac 用户只批准“读取连接”；challenge 认证及 `host.hello` 成功，随后只调用 `connection.list` 并返回 1 项“网易云音乐”。撤销该临时 grant 后再次认证被 Mac 以 unauthorized 拒绝，Android 映射为 `approvalRequired`。另在隔离包验证真实 Android Keystore 别名轮换；随后短暂关闭并恢复 Android Wi-Fi，NSD 重新发现 1 个 Host endpoint，WSS 重新认证和只读 `connection.list` 成功。没有调用其他 Host RPC；没有轮换日常 App 身份。 |
| Android Keystore 身份隔离复验（2026-11-14） | LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页。先用 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true` 构建，再以 `aapt dump badging` 确认 APK 包名为 `io.github.guog962464.aggregate.integration`；原普通包当时仍安装。执行 `flutter test --no-pub --no-uninstall --reporter expanded integration_test/android_host_identity_test.dart -d AEMN022427001360`，覆盖 Keystore 身份稳定读取、签名、删除后重新生成不同身份；测试通过。`--no-uninstall` 保留 runner 所用包，随后只手动卸载 `.integration`；卸载后普通 `io.github.guog962464.aggregate` 仍在设备上。此复验不启动 Host、不联网、不调用 Host RPC，也不覆盖普通 App 身份。 |
| 配对清理 | 从 Mac 撤销只读授权、从 Android 移除本机记录；确认待批准/已配对列表清空。停止本轮启动的 Mac Host，删除 ADB reverse 和临时 TCP 代理；CAMERA 权限恢复为 denied。 |
| 直接 LAN 验收清理 | 临时新设备 grant 已撤销，待批准列表为空；Mac Host 已停止，`47321` 不再监听；`.integration` 包已卸载，普通 `io.github.guog962464.aggregate` Debug APK 已重建、重装并启动，Wi-Fi 恢复开启，CAMERA app-op 为 ignore。Flutter integration runner 的清理也移除了普通包；重装后 app-private `app_flutter` 中没有 `hosts.json`，无法确认测试前是否有本地记录，Mac 原有“这台手机 · 读取连接”grant 保留但重装后的 App 可能需要重新配对。剪贴板已恢复，邀请/define/临时测试文件已删除。 |

## 尚未关闭的验收

- 2026-11-14 已在直连 LAN 上通过原始邀请、NSD 地址发现、新设备 Mac 人工只读审批、WSS pin/auth、`host.hello`、只读 `connection.list`、授权撤销及撤销后请求拒绝；拒绝响应的 JSON-RPC request ID 也已修复并有 WSS 回归测试。实际 Android Keystore 别名轮换仅在可卸载的隔离 `.integration` 包验证，未轮换日常 App 身份。Mac TLS 身份轮换已在唯一且默认的临时 macOS Keychain 中真实运行集成测试，通过身份/证书指纹变化与回读稳定性断言；退出后登录 Keychain 默认项和搜索列表恢复原值，临时 Keychain 删除，当前用户身份及 grant 未动。短暂关闭/恢复 Wi-Fi 后的 NSD/WSS 重连已通过隔离包验收。16 KB 实体设备运行及 Release/signed 权限仍待验收；integration runner 移除普通包后已重装，但重装后的本地 Host 列表为空，既有 Mac grant 保留，后续使用可能需要重新配对。
- 2026-11-14 隔离 Android KeyStore 测试随后以 `.integration` 包再次通过；先核验 APK applicationId，再使用 Flutter `--no-uninstall`，测试结束后只卸载该隔离包，普通 `io.github.guog962464.aggregate` 安装状态保留。此前直接 LAN/Wi-Fi 验收中 integration runner 曾移除普通包的观察仍成立；只有本次明确核验包名并使用 `--no-uninstall` 的本地身份测试证明未卸载普通包。此前重装后的普通包本地 Host 列表仍为空，原 Mac grant 保留。
- 没有可用的 16 KB 页实体设备。当前 APK native library 的 ELF 和 ZIP 对齐均通过静态检查，但 16 KB 设备的安装、加载、运行以及 JNI/相机/NSD smoke 仍是外部验收门槛。
- Android 全局设备身份轮换确认 UI 和 Keystore 别名切换已实现并由 fake/Widget 测试覆盖；实际 Keystore 别名轮换仅在隔离 `.integration` 包验证，没有触碰日常 App 身份。2026-11-14 已实现 Mac TLS 身份轮换 UX：Mac 用户确认后先撤销全部配对授权、停止 Host，再更换 Host ID/证书；Keychain 通过候选密钥和证书校验后切换活动身份记录。Widget 测试验证取消、授权撤销失败保护与成功时序；另在独立临时 Keychain 中执行真实轮换集成测试。当前用户 Keychain 未轮换，以免现有手机 pin 失效。Release/signed App 的 macOS 本地网络权限及 Android Release 包仍未完成；A5.5 的 Android RemoteRuntime 与生产 Host 普通 CLI/TUI/MCP/网易云业务工作流尚未端到端验收。

## 复验

Mac Keychain TLS 身份轮换已在隔离临时 Keychain 完成真实集成验证，当前用户身份保持不变；后续扩大验收集中在日常 Android 身份轮换、Release/signed App 本地网络权限与 16 KB 实体设备安装/运行，并采集 page-size、启动、native load、scanner/NSD 日志。direct LAN 首次审批、只读调用、撤销、撤销后拒绝及 Wi-Fi 中断恢复已由隔离身份验证；测试期间普通包被 integration runner 移除后已重装，当前本地 Host 列表为空，原 Mac grant 保留。

## 2026-11-17 当前网络环境下的只读 Host 复验

- 设备仍为 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页实体机。当前手机与 Mac Host 处于不可互通的 Wi-Fi 网段，直接连接 Host 端口超时；这与 2026-11-14 在另一可互通网络完成的 LAN/NSD 验收是不同环境，不互相替代。
- 为按已批准的只读范围继续验收，使用隔离 `.integration` App/Keystore 身份，把测试邀请 endpoint 临时改为 `wss://127.0.0.1:47322/host`，由 Mac loopback TCP 代理转发至生产 Host 的 `47321`，并用 `adb reverse` 接通；原 Host ID、证书 SHA-256 pin 和 WSS 协议保持不变。Mac UI 的验证码与 Android 请求匹配，人工只批准“读取连接”。
- 配对后及 App 重启重连后，`host.hello` 成功；随后只读 `connection.list` 返回 1 项。为避免 `ConnectionsPage` 初始化时额外调用 `capability.search`，此项使用临时 Android 诊断入口直接调用。诊断代码随后从源码撤回；没有调用 setup、能力搜索、CLI/TUI/MCP、账号、终端或任何写入型 RPC。
- 清理：隔离 `.integration` 包已卸载，ADB reverse 与本机临时代理已移除，Mac Host 已停止且 `47321` 无监听。Mac 设置 UI 同时显示两条相同“这台手机 · 读取连接”grant 且不显示可区分 ID；为避免撤销原有授权，本次没有盲目删除，测试创建的只读 grant 仍留在 Host 上。
- 限制：本轮未验证 direct LAN/Bonjour NSD；2026-11-14 的直连 LAN 结果仍保留其原有范围。没有 16 KB 页实体设备；本轮没有进行 16 KB 系统运行验收。

## 2026-11-17 隔离 Android→Host setup WSS 集成验收

- 新增 `app/test/android_host_setup_wss_e2e_test.dart`，使用真实 Dart `AndroidHostPairingClient`、证书 SHA-256 pin、`HostWssTransport`、配对授权和 setup RPC dispatcher，在 loopback 上完成邀请解析、配对申请、最小 `connectionSetup` grant、认证、`setup.adapters`、`setup.detectExecutable`、`setup.test` 与 `setup.save`。
- 验收夹具仅使用临时目录、临时 operation ledger、固定测试 TLS 证书、测试签名 verifier 和内存 `ConnectionSetupPort`；测试私钥身份由 fake 提供，setup 的 save 仅写内存。测试确认 Host 显示程序位置为 `Mac 主机 · ncm-cli`，不返回 Mac 绝对路径；测试响应不包含夹具 secret 或路径，而 Host runtime 收到独立 secret field。没有启动 production Host，也没有调用任何用户连接或账号。
- 验证：`flutter test --no-pub test/android_host_setup_wss_e2e_test.dart --reporter expanded` 2 项通过；全量 `flutter test --no-pub --reporter expanded` 291 项通过；当时 `flutter analyze --no-pub` 与 `git diff --check` 无问题。两条 loopback 集成加强了 Android 配对客户端、`AndroidRuntimePort` 与 Host WSS/setup 实现间的联调证据，但不覆盖 Android Keystore 原生实现、Android 真机、Mac 生产 runtime、网易云账号/CLI 登录或其他 CLI/TUI/MCP 调用。该段记录之后的实机补验见下节。

## 2026-11-17 Android 真机 → 隔离 MacRuntime setup WSS 验收

- 复跑入口：`python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360`。协调脚本拒绝模拟器与预先安装的隔离包；Mac integration test 仅绑定 IPv4 loopback，脚本校验邀请为 `wss://127.0.0.1:<动态端口>/host` 后才添加对应 ADB reverse。Android 使用独立 `.integration` 包和真实 Android Keystore 身份、签名及证书 SHA-256 pin；Mac 侧使用 `HostWssTransport`、实际 `MacHostDeviceSignatureVerifier`（CryptoKit）、`HostPairingAuthority`、`HostRuntimeRpcDispatcher`、`HostSetupRpcDispatcher`、`FileHostOperationLedger` 和 `HostSetupCoordinator`。夹具仅自动批准 `connectionSetup` 与 `readConnections`。
- Host 的 setup `ConnectionSetupPort` 使用真实 `MacRuntime`，数据目录及 `HOME` 都在脚本临时目录。PATH 前置测试用 Node/npm/mpv 和 `@music163/ncm-cli` 合成 npm 包；其 `login --check` 固定返回未登录，不访问真实账号或网络。Android→Host 完成适配器读取、检测 Mac 可执行文件、发送合成 PEM、Netease `setup.test` 与 `setup.save`；真实 `MacRuntime` 在临时 connector profile 保存配置，随后写入临时 `connections.json`。
- 同一隔离 WSS 随后由 Host `HostRuntimeRpcDispatcher` 响应 Android `AndroidRuntimePort.listConnections` 与 `searchCapabilities`；在 `readConnections` 授权下，手机重新读取刚保存的 Host 连接并发现对应能力。该项只覆盖列表/搜索读路径，不运行 CLI action。
- 验收断言：Android 收到 `ready` 连接，UI 来源映射为 `Mac Host`；Host 不回传绝对可执行路径，检查详情不含路径或 PEM；PEM 不进入 Mac `connections.json`、Android `hosts.json` 或 Host/Android 测试日志，且只出现在临时 Mac profile 的私钥文件中；测试私钥文件权限为 `0600`，profile 目录为 `0700`，中间 `.setup-private-key.pem` 已删除。脚本退出码 0；integration tests 的定向 `flutter analyze` 无问题，`git diff --check` 通过。
- 清理后 `getconf PAGE_SIZE` 为 `4096`；ADB reverse 列表为空，`.integration` 与 `.integration.test` 均已卸载，普通 `io.github.guog962464.aggregate` 包仍安装。未启动生产 Mac Host、未写用户连接或 Keychain，测试目录（含邀请、合成密钥和日志）由脚本删除，未使用模拟器。
- **阶段判定：**A5.3 的实机配对、加密 setup 传输、MacRuntime 测试与保存、私钥隔离/脱敏验收通过；AndroidRuntimePort 另经同一 WSS Host 验证连接列表和能力搜索。该流程是 loopback 测试证书与假 CLI 的可复现集成验收，不等于真实网易云账号登录或生产 Host 写入。A5.5 的 CLI action、TUI、stdio MCP/HTTP MCP 业务调用仍未完成；日常 App 身份轮换、Release 权限及 16 KB 实机也仍未验收。

## 2026-11-17 隔离 Android 真机业务链路验收（A5.5）

- 入口：`python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360`。在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页实体机上，`.integration` 包使用真实 Android Keystore 身份、签名与 WSS pin；Mac 使用实际 `MacRuntime`、Host RPC dispatchers、CryptoKit 设备签名校验和临时 operation ledger。Mac listener 仅绑定 `127.0.0.1`，经测试邀请和 ADB reverse 通信；Host 数据目录、HOME、证书及所有连接均为临时夹具。
- Android→Host 向导以合成 Node/npm/mpv/`ncm-cli` 测试包完成 Netease 可执行文件检测、setup.test、setup.save；同一草稿二次保存在客户端被拒绝且只生成一条连接；再次测试后的草稿通过 setup.discard 清理，丢弃后保存请求被拒绝。Host 私钥 profile 与 setup 脱敏沿用前一节的临时存储断言。
- 通过 RemoteRuntime 执行只读 `music.state`，读取假账号的 signed-out 状态并走完受控 login terminal；另用 Python `fixture-tui` 检查 stdin/stdout TTY、raw-mode 字符输入、ANSI 定位/清屏输出与 PTY resize（96×32）回读，关闭后也验证 Host 终止进程。该 TUI 是终端协议夹具，不代表真实 Netease TUI 或任意 TUI 兼容。
- 预置的普通 CLI 动作固定调用 `/usr/bin/printf`，参数以 argv 传入、不经过 shell。首个隔离配对无该连接的 `externalWrite` grant，即使客户端确认也由 Host 拒绝；第二个独立 Keystore 身份获逐连接 `read`/`externalWrite` grant 后，Android 显式确认并调用成功。HTTP MCP 与 stdio MCP 各提供只读 resource/prompt 和一个 echo tool；两类 resource/prompt 均可读取，工具在未确认时本地拒绝，确认后经 Host grant 成功。
- 首个隔离身份在 `fixture-terminal-held` PTY 仍运行时关闭 Android Host session；Mac fixture 读取 fake CLI 写入的 PID，并用 `kill -0` 轮询确认终端进程退出。第二身份完成调用后也显式 disconnect，远端连接呈 unavailable；用已保存 Host 记录重连后连接恢复 ready。这证明正常 WSS 会话关闭会清理 PTY，不代表 Wi-Fi/进程骤停等意外 socket 中断后的自动恢复或 LAN/NSD；生产 Host 本轮仍只允许此前批准的只读 RPC，未执行生产 setup、CLI、MCP、账号或终端动作。
- 验证：隔离 loopback 真机 runner 通过并清理 `.integration`/`.integration.test`、ADB reverse 和临时目录；普通 `io.github.guog962464.aggregate` 包仍安装，反向映射为空，设备 `PAGE_SIZE=4096`。全量 `flutter test --no-pub --reporter expanded` 294 项通过；`flutter analyze --no-pub`、Android arm64 Debug APK 和 macOS Debug app 构建通过；APK `zipalign -c -P 16 4` 与包内 7 个 arm64 `.so` 的 `PT_LOAD p_align >= 0x4000` 静态检查通过，仍不替代 16 KB 系统实机运行。
- **阶段判定：**A5.5 的普通 CLI 动作、raw-mode/ANSI/窗口尺寸 TUI 协议夹具、HTTP/stdio MCP、隔离 Netease setup/account，以及拒绝/授权/重复保存/丢弃/活跃 PTY 时显式断开并清理进程/显式重连已有真实 Android→MacRuntime WSS 证据。仍未验证真实 Netease 账号或播放、真实产品 TUI、意外网络掉线恢复、production Host 写入业务、Release/signed 权限、日常 App 身份轮换和 16 KB 真机；A5.5、A5.4 与 A8 不因此关闭。

## 2026-11-17 Android Host session stream 结束后的手动重连单元测试

- 在 `app/test/android_host_pairing_client_test.dart` 新增 AndroidHostManager 状态回归用例。模拟已认证 `AndroidHostAuthenticatedSession` 的 fake socket message stream 自行结束，而不是调用 `manager.disconnect()`；断言状态通知转为 offline、`isConnected` 为 false，再通过保存的 Host 元数据显式 `manager.connect()`，确认第二次认证发送 `host.hello` 且状态回到 online。
- `flutter test --no-pub --reporter expanded test/android_host_pairing_client_test.dart`：9 项通过；全量 `flutter test --no-pub --reporter compact`：295 项通过；定向与全量 `flutter analyze --no-pub` 均无问题；`dart format`：无改动。
- 范围：这是 fake connector 的本地 Flutter 单元测试，不包含 TCP/TLS/WSS 服务端、Android 系统、Wi-Fi/路由断开、实际 NSD 地址更新或自动重试；只补强“会话流结束后标离线并可手动重连”的状态机证据，不能表述为意外网络掉线的实机验收。A5.5 保持开放。

## 2026-11-17 loopback WSS Host stop/start 手动重连集成测试

- 在 `android_host_setup_wss_e2e_test.dart` 增加 AndroidHostManager→真实 Dart WSS transport 集成场景：通过临时测试证书、证书 SHA-256 pin 与配对流程建立 loopback TLS/WSS 会话；调用 Host transport stop 后确认 Android 会话流结束、Manager 状态变 offline；在相同 loopback 端口与证书重启 Host fixture，再用已保存 endpoint 显式 `manager.connect()`，重新认证 `host.hello` 并恢复 online。
- Host 配对 store、setup runtime 和操作账本均为隔离测试夹具；没有连接 production Host 或执行真实用户写操作。`flutter test --no-pub --reporter expanded test/android_host_setup_wss_e2e_test.dart`：3 项通过；其后全量 Flutter suite 296 项通过；全量 `flutter analyze --no-pub` 无问题；`dart format` 无改动。
- 范围：这是同进程的 loopback WSS transport 停止/重启，不是 TCP RST、Wi-Fi/路由切断、Android 系统/NSD 或 16 KB 实机；重连由测试显式调用，不证明自动重试。A5.5 意外网络掉线实机验收仍开放。

## 2026-11-17 loopback WSS 突然断流与手动重连集成测试

- 在 `android_host_setup_wss_e2e_test.dart` 新增只绑定 loopback 的 TCP 透传夹具：它转发客户端与隔离 Host 之间的 TLS/WSS 字节，不终止 TLS；配对后同时销毁代理两端 TCP socket，不发送 WebSocket close frame。断言 AndroidHostManager 将会话标为 offline、释放在线 session，再通过保存的代理 endpoint 显式连接、重新认证并恢复 online。
- `flutter test --no-pub --reporter expanded test/android_host_setup_wss_e2e_test.dart`：4 项通过；全量 `flutter test --no-pub --reporter compact`：297 项通过；全量 `flutter analyze --no-pub` 无问题；`dart format` 无改动。
- 范围：这验证 loopback 下没有 WebSocket close frame 的传输断流和手动重连；不保证底层关闭一定表现为 TCP RST，也不覆盖 Wi-Fi/路由切换、Android OS/NSD、自动重连、production Host 或 16 KB 设备。A5.5 的意外网络中断实机验收仍开放。

## 2026-11-18 A5.5 4 KB 实机证据新鲜度复核

- 对比 `aecbd0c..c2bb4b0`：`app/android` 与 `app/lib/platform/android` 没有变化；共享 Flutter App shell、主题、玻璃控件和页面框架有改动，Android Host WSS 测试及 `run_android_host_setup_e2e.py` runner 也有更新。
- 当前 `flutter test --no-pub --reporter compact` 316 项通过、`flutter analyze --no-pub` 无问题，arm64 Release APK/AAB 重建和静态对齐检查通过。此为本机自动化/构建证据，不是当前代码在手机上的业务验收。
- `adb devices -l` 为空，无法在本轮重跑 LGE AN10 4 KB 真机 setup/CLI/MCP/TUI/Host 断连场景。2026-11-17 真机结果继续按当时的代码版本保留；当前 UI 与 E2E runner 的 4 KB 覆盖待设备恢复后补验。此前通过的是隔离 MacRuntime 和合成账号/CLI/MCP/TUI，不是 production Host 或真实音乐账号；A5.5 保持开放。

## 2026-11-18 Android Release 权限静态核验

- 检查当前 arm64 Release APK `app/build/app/outputs/flutter-apk/app-release.apk`（SHA-256 `7ec10656e50f27869dcbd5f384015aa4296d16cd0cea9db7631a3e82b7193273`）和 AAB（SHA-256 `3b8769328aac58e3563c45fac2d852885f1219b4a098fddaa8952668cc712aae`）。Build Tools 36.0.0 `aapt dump permissions` 与 Release manifest-merger blame 一致：`INTERNET` 来自主清单；`CAMERA` 来自 `mobile_scanner 7.5.0`，摄像头硬件 feature 标记为 optional；`ACCESS_NETWORK_STATE` 来自 `transport-backend-cct 2.3.3`。包中另有 AndroidX 定义的 signature 级动态接收器权限，不是运行时危险权限。
- 主清单网络安全配置禁止通用明文流量，只对 `localhost` 和 `127.0.0.1` 配置例外。Release APK/AAB 均未签名：`apksigner verify` 报缺少签名，`jarsigner -verify` 确认为 unsigned；因此本项只核对生成工件的权限声明与依赖来源，不代表签名后包的安装、运行时权限提示或 Play 分发行为。
- `flutter test --no-pub test/android_host_pairing_client_test.dart test/android_host_settings_panel_test.dart`：11 项通过，包含身份轮换授权流程的 fake/Widget 覆盖；没有 Android 设备，未对日常 App 的 AndroidKeyStore 身份执行轮换。`adb devices -l` 为空。
- **范围结论：**Release 权限声明静态审阅已补齐。A5.4 仍开放日常 App 身份轮换实测、签名 Release 的设备权限行为以及 16 KB 设备加载/运行；不把隔离 `.integration` 包的 Keystore 轮换结果外推到日常包。

## 2026-11-18 production Mac Host 只读可达性复核

- 使用干净 detached worktree（提交 `519d99a20964307b79777ca2a09949f6f94ad3cd`）构建并启动 macOS Release Host，避免包含主工作区未提交的 UI 文件。`flutter build macos --no-pub` 成功；Host 设置页显示“运行中”，进程监听 `192.168.8.4:47321`。构建依赖解析只改动了临时 worktree 的 `pubspec.lock`，随后恢复；未更改主工作区文件。
- LGE AN10 / Android 15 / API 35 / arm64 真机恢复 USB ADB 后，实测 `PAGE_SIZE=4096`、`wlan0=192.168.31.135/24`，路由表只有本地 `/24` 路由，没有默认网关；Mac Host 位于 `192.168.8.4/24`。手机到 Host 的 ICMP 探测失败，两个网段之间无可用 LAN 路径。本次没有建立 ADB reverse 或代理。
- 日常包 `io.github.guog962464.aggregate` 已安装，但 app-private `files/` 中没有 `hosts.json`。Mac Host 页面列出两条不可区分的“这台手机 · 读取连接”既有授权，且没有待批准设备。为避免误用或撤销现存授权，没有轮换 Android 身份、修改/撤销授权或尝试用身份不明的 grant 认证；没有完成配对，也没有调用 `host.hello` / `connection.list`。新邀请按钮未产生可确认的二维码/复制控件。
- 清理：没有创建或删除配对授权；关闭本次验证启动的 Host 进程后，`47321` 不再监听。未触碰真实账号、连接、CLI、终端或播放。
- **阶段判定：**本轮确认当前主线版本的 macOS Host 可构建、可启动并绑定预期私有网卡；Android→Host 只读 RPC 因手机与 Mac 网段隔离、日常包缺少已保存 Host 元数据而未验收。A5.4 / A5.5 保持开放；此前隔离身份的 USB loopback 只读验收和 2026-11-14 direct LAN 结果仍按各自环境与代码版本记录，不作本轮替代。

## 2026-11-18 production Mac Host 经 USB ADB 反向转发完成只读 RPC 验收

- 在干净 detached worktree `519d99a20964307b79777ca2a09949f6f94ad3cd` 构建并启动 production macOS Release Host。验证走真实 `LocalRuntimePort`、`MacHostModule`、生产 WSS 和 Host runtime dispatcher；Host 监听 `192.168.8.4:47321`。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机仍处于 `192.168.31.0/24`，与 Mac 所在网段不通。本轮通过 USB `adb reverse` 将本机回环 WSS 桥接到 Host；仅把邀请 endpoint 改为 `wss://127.0.0.1:50433/host`，邀请中的 Host ID、证书 SHA-256 pin、nonce 和有效期保持不变。
- 使用临时 `.integration` Android 包及独立 Keystore 身份。配对审批由临时验收钩子自动执行，且只接受指定测试设备名、`android` 平台和精确的 `readConnections` scope；没有任何逐连接权限。独立回环控制通道核对 Android 回传确认码与 Host pending code 一致后才继续认证。Android `AndroidHostPairingClient.authenticate()` 完成 challenge 认证并验证 `host.hello`，随后只调用只读 `connection.list`，返回 1 项。未调用连接向导、能力搜索、CLI/TUI/MCP、账号、终端或写操作。
- 临时集成测试通过：`A5_LIVE_READONLY_RPC hostHello=passed connectionListCount=1`；Flutter analyze 无问题，integration test 全部通过。该测试 harness 和入口只存在于临时 worktree，验收后已清除。
- 清理确认：Mac grant 已撤销、Host 已停止、临时 `.integration` 包已卸载、ADB reverse 已移除，端口 `47321` 无监听；日常 Android 包、其 Keystore 身份和既有授权均未触碰。临时邀请、审批码、截图和包含邀请信息的构建产物已删除。
- **阶段判定：**这补足了 production Host 上真实 Keystore→CryptoKit 配对、`host.hello` 和只读连接列表 RPC。此前无法直连 LAN 的结论仍成立；USB 隧道不等于 NSD/LAN 直连。日常包身份轮换、签名 Release 权限、16 KB 实机以及 production Host 上的向导和真实业务仍未验收，A5.4 / A5.5 保持开放。

## 2026-11-18 隔离 test-signed Android Release 相机权限补验

- 从 detached worktree `897c2268d6325a4f9b615cc3bd60c80f7e70cc7f` 构建 arm64 Release APK，`versionCode=8`、`targetSdk=36`。因仓库只给 Debug 配置 `.integration` 后缀，验收期间仅在临时 worktree 的 Release variant 增加相同隔离后缀；使用一次性 RSA-2048 测试证书签名。`apksigner verify` 确认 APK v2/v3 签名有效，测试签名不代表正式签名或发布资格；APK SHA-256 为 `fa8579fc3b41df9fa4d33f12d8754e5035ae5817577da88cb7badd4b48b2feaa`。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机安装包名 `io.github.guog962464.aggregate.integration`。首次点“扫描二维码”触发 Android 系统相机权限弹窗；选“仅使用期间允许”后 `CAMERA` 变为 granted、app-op 为 foreground，扫码页面正常显示，最近 logcat 未见 `SecurityException`、`CameraAccessException` 或崩溃。
- 为验证拒绝路径，通过 ADB 撤销临时包权限并重启后再次打开扫码页；Android 系统重新显示权限弹窗，选择“禁止后不再提示”后，应用显示“无法打开相机。请允许相机访问，或返回后粘贴二维码内容。”及 `permissionDenied` 状态，没有崩溃。Package Manager 显示 `CAMERA granted=false` 且拒绝标志为 `USER_FIXED`。
- 清理：临时 `.integration` Release 包已卸载，一次性测试密钥和 APK 已删除；普通 `io.github.guog962464.aggregate` 包仍安装，ADB reverse 为空，Host 端口无监听。未请求真实连接、账号或网络数据。
- **范围判定：**这证明当前 Android 15 上 test-signed、targetSdk 36 隔离 Release 包的相机运行时允许/永久拒绝与恢复提示路径可用。正式签名 Release、日常包身份及权限、16 KB 系统加载/运行仍未验证；Release 只读 Host RPC 结果也不等于普通配对界面验收。A5.4 保持开放。

## 2026-11-18 A5.5 当前 checkout 隔离业务链路实机复验

- supersedes（仅当前证据新鲜度）：本文件“A5.5 4 KB 实机证据新鲜度复核”中“ADB 列表为空，当前 runner 无法复验”的当时状态；此前那次无设备观察仍然准确。
- 在当前工作区运行 `python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360`，runner 输出 Mac loopback Host fixture、Android physical Keystore + WSS setup flow 均 PASS，并确认清理完成。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`。
- 该 runner 用临时 loopback WSS Host、测试 TLS/Keystore、fake Node/npm/mpv/ncm-cli/MCP、临时 HOME 与 Host 数据；当前 `android_host_setup_e2e_test.dart` 对 setup 检测/测试/保存/丢弃、普通 CLI、TUI PTY 输入与 96×32 resize、HTTP/stdio MCP、权限边界及断连重连作断言。未连接 production Host 或真实网易云账号，不是产品 TUI/播放验收。Runner 不输出用例计数，且结束时删除日志；这里只记录其退出成功，不补写无法复核的数量。
- 版本范围：运行于 HEAD `ba7da5b10afcc3e14241873158a1adf6848168d0`，同时包含当前未提交的 Flutter UI/theme 修改和 `pubspec.lock` mirror 修改；Android host runner/test/bridge 文件没有未提交差异。该结果验证当前工作树整体通过这条隔离真机业务链路，不替代完整 Flutter 全量测试。
- 清理验证：`.integration` 与 `.integration.test` 均卸载，普通 `io.github.guog962464.aggregate` 仍安装；ADB reverse 列表为空，production 端口 `47321` 无监听。Runner 未针对普通包执行卸载或清数据。
- **阶段判定：**A5.5 更新后的隔离真机向导/CLI/TUI/MCP 路径有当前工作树证据。直接 LAN/NSD、production Host 业务、真实账号/播放和 16 KB 系统仍未验收，A5.5 保持开放。

## 2026-11-18 A5.5 current checkout runner recheck

- Command: `python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360`.
- Result: Mac loopback Host fixture and Android physical Keystore + WSS setup flow both reported PASS. Device: LGE AN10 / Android 15 / API 35 / arm64 / 4 KB page. Runner does not expose a case count, so no test count is inferred.
- Scope: temporary loopback WSS/TLS certificate, Android integration Keystore, isolated HOME/MacRuntime data, and fake Node/npm/mpv/CLI/MCP fixtures. Covers the current checkout's setup detect/test/save/discard and the existing CLI/TUI/MCP, permissions, and disconnect/reconnect path; it does not cover a real Netease account, production business RPCs, production TUI or unexpected network loss.
- Baseline: HEAD `90abf203e2770196fa50e00f59705451aded49b1`; the worktree also had unrelated uncommitted `glass_action_button.dart` and `pubspec.lock` changes. The Android host runner/test/bridge files were unchanged from the prior run.
- Cleanup readback: `.integration` and `.integration.test` are absent; ordinary `io.github.guog962464.aggregate` remains installed; ADB reverse is empty; production port 47321 has no listener. The runner used no production Host, account, or ordinary-app data.
- Stage status: this refreshes the isolated 4 KB runner evidence only. Direct LAN/NSD, production Host business, real account/playback, unexpected network recovery, signed Release permissions, and 16 KB hardware remain open; A5.5 is not closed.

## 2026-11-18 A5.5 physical abrupt TCP drop and reconnect

- Command: `python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360`.
- Result: the Mac loopback Host fixture and Android physical Keystore + WSS setup flow both reported PASS. Device: LGE AN10 / Android 15 / API 35 / arm64 / 4 KB page. The runner does not expose a case count.
- The fixture routes WSS through a loopback TCP tunnel and exposes a temporary loopback-only drop control on a separate port. The Android integration test pairs with a fresh isolated Keystore identity, establishes the WSS session, asks the fixture to destroy the active TCP sockets without a WebSocket close frame, observes `AndroidHostStatus.offline` and four Host connections as unavailable, then manually reconnects through the saved endpoint and observes the connections return to ready. No automatic retry is claimed.
- Scope: fake Node/npm/mpv/CLI/MCP, temporary TLS identity, isolated HOME/MacRuntime data and `.integration` package. No production Host, account, ordinary-app data or 16 KB device was used. This is a physical Android client over USB `adb reverse` to a loopback test Host; it does not simulate Wi-Fi/routing/Android OS loss or direct LAN/NSD.
- Cleanup readback: `.integration` was removed, ordinary `io.github.guog962464.aggregate` remains installed, ADB reverse is empty, device page size is 4096, and production port 47321 has no listener.
- Stage status: physical abrupt TCP loss and manual reconnect are now covered. Automatic retry, Wi-Fi/route/OS loss, direct LAN/NSD freshness, production business RPC, real Netease login/playback, production TUI, signed Release permissions and 16 KB hardware remain open; A5.5 remains open.

## 2026-11-18 A5.5 physical automatic reconnect

- supersedes the previous section's “No automatic retry is claimed” and “Automatic retry remains open” statements for this isolated abrupt-TCP-drop scenario; those statements correctly described the earlier manual-only implementation and evidence.
- `AndroidHostManager` now retries saved-endpoint session authentication with bounded delays of 1, 2, 4, 8 and 16 seconds. It retries only transient transport/availability failures, does not replay RPC calls, and cancels pending retries on explicit disconnect, removal, pairing replacement, identity rotation or disposal. A session stable for 30 seconds resets the retry count.
- Verification: the focused Flutter unit/WSS suite passed (14 tests), `flutter analyze --no-pub` found no issues, and `python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360` reported both the Mac loopback Host fixture and Android physical Keystore + WSS setup flow PASS. The physical integration test destroys both TCP tunnel sockets without a WebSocket close frame, observes offline/unavailable state, waits for automatic reauthentication, then verifies the Host connections return to ready. A later explicit disconnect/manual reconnect assertion remains in the same runner.
- Device/scope: LGE AN10 / Android 15 / API 35 / arm64 / 4 KB pages; actual Android physical Keystore; isolated loopback WSS test Host via USB `adb reverse`; fake CLI/Node/npm/MCP and temporary HOME/Host data. This does not cover Wi-Fi or route changes, Android process death/background suspension, direct LAN/NSD, production business RPC, real account/playback, signed Release, other ABIs or 16 KB hardware.
- Cleanup readback: runner reported isolated package/reverse cleanup; `adb reverse --list` was empty, ordinary `io.github.guog962464.aggregate` remained installed, and port 47321 had no listener. `pubspec.lock` remains an unrelated user modification and is excluded from the task commit.
- Stage status: automatic reconnect after abrupt WSS/TCP loss is now verified on the connected 4 KB device. A5.5 remains open for direct LAN/NSD and remaining production/real-account acceptance; A5.4/A8 signed Release and 16 KB gates also remain open.

## 2026-11-18 Android-to-Mac LAN reachability preflight

- Read-only interface check found the Android device on `192.168.31.0/24` and the Mac on `192.168.10.0/24`; the Android route to the Mac address went through its `192.168.31.1` gateway. One ICMP probe received no reply.
- A temporary listener bound only to the Mac's private `en0` address on an ephemeral port received no Android TCP connection; `toybox nc` timed out. The listener was closed immediately. Production Host port 47321 had no listener; no production Host was started and no pairing/RPC was attempted.
- This records a failed reachability preflight at the observed network state. It does not prove all routed TCP is blocked, and it is not a direct WSS/NSD test. Direct LAN/NSD acceptance remains open until the device can reach the Mac on a shared or routed network.

## 2026-11-18 Current-worktree A5.5 physical rerun after fixture correction

- The first current-worktree run failed in the Mac fixture with `A SemanticsHandle was active at the end of the test`; the Android Keystore/WSS client itself reported PASS. The fixture is a headless service host and does not pump or inspect widgets, so `macos_android_host_setup_fixture_test.dart` now sets `semanticsEnabled: false` to disable the unused default semantics lifecycle.
- `dart format --set-exit-if-changed integration_test/macos_android_host_setup_fixture_test.dart` made no changes, and `flutter analyze --no-pub integration_test/macos_android_host_setup_fixture_test.dart` found no issues. Rerunning `python3 tool/run_android_host_setup_e2e.py --device AEMN022427001360` then reported both `Mac loopback Host fixture: PASS` and `Android physical Keystore + WSS setup flow: PASS`. The runner does not report a case count.
- Device: LGE AN10 / Android 15 / API 35 / arm64 / 4 KB (`getconf PAGESIZE=4096`). The runner uses test TLS/Keystore, fake Node/npm/mpv/CLI/MCP, temporary HOME and MacRuntime data. It does not connect to production Host or a real Netease account; the Debug integration APK was not the Release APK built in the separate A8 check.
- Cleanup readback: ordinary `io.github.guog962464.aggregate` remains installed; `.integration` and `.integration.test` and NodeProbe packages are absent; ADB reverse is empty; port 47321 has no listener; no runner temporary directory remains.
- At test time the worktree also contained unrelated uncommitted shared glass UI/golden and lockfile changes; they were not staged in the Android task. The shared UI/golden files were later committed as `d029ef3`; the root `pubspec.lock` change remains unstaged. This result refreshes the isolated 4 KB runner only; direct LAN/NSD, production business, real account/playback, automatic network recovery, signed Release runtime and 16 KB hardware remain open.

## 2026-11-18 当前主线隔离 test-signed Release 冷启动检查

- 基线为 `f559d7b642b51c2d08135c2ed42144189060b45c`。在 detached worktree 临时为 Release variant 加 `.integration` applicationId 后缀并使用 Android Debug 测试签名；锁文件从当前工作树复制后以 `flutter pub get --offline --enforce-lockfile` 生成 workspace 配置。主工作树和产品 Gradle 配置未改动。
- `flutter build apk --release --no-pub --target-platform android-arm64` 通过。Build Tools 36.0.0 `aapt dump badging` 确认 `io.github.guog962464.aggregate.integration`、versionCode 8、targetSdk 36、arm64-v8a；`apksigner verify` 的 APK v2 验证通过，签名证书为 Android Debug（SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`）。`zipalign -c -P 16 4` 通过。APK SHA-256：`aa28c7974d093dd1db268fab14529f498306670dd6ab911b98a434f1f2f0ce04`。
- LGE AN10 / Android 15 / API 35 / arm64 真机报告 `PAGE_SIZE=4096`。隔离 APK 安装成功；显式启动 MainActivity 返回 `Status: ok`、`Complete`，后续核对进程存活且 MainActivity 为 resumed。最近 400 条 logcat 未见 `FATAL EXCEPTION`；另有一条 Android `queued-work-loo` 的 ART profile 路径 SELinux read-denied 警告，未单独诊断。
- 清理：`.integration` 已卸载；普通 `io.github.guog962464.aggregate` 仍安装；ADB reverse 为空；Host 端口 `47321` 无监听；临时 detached worktree 与测试构建目录已删除。未启动 Host、未触碰日常包数据/身份或连接。
- **范围判定：**这补充当前主线代码在 4 KB Android 15 上的 test-signed Release 安装与冷启动证据。测试证书和隔离包名不代表正式签名/日常身份，也不覆盖 CAMERA 权限路径之外的交互、16 KB 系统或 A3.6 Node/npm 产品门槛；A5.4 与 A8 分发验收仍开放。

## 2026-11-19 当前工作树 Android 构建与 4 KB 真机启动复核

- 基线为当前主线 `030aab57e61149d032f89064fe5ca2193bb33d23`。在 `app/` 运行 `flutter test --no-pub`，328 项全部通过；`flutter analyze --no-pub` 无问题；`flutter build apk --debug --no-pub --target-platform android-arm64` 成功。构建日志有 Android SDK XML v4 与本机工具最高支持 v3 的兼容性提示，但未影响构建。
- APK 包名 `io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、targetSdk 36，SHA-256 `869e9351a2cb2560d466cb844722a8a7af1a028435fcae2eec440c76ea538ca5`。Build Tools 36.0.0 `zipalign -c -P 16 4` 通过；7 个 arm64 native library 的 21 个 `PT_LOAD` 全部 `p_align >= 0x4000` 且 offset/virtual-address 余数相符。这是 APK 的静态 16 KB 对齐结果。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页实体机上，安装包更新前后 APK signer SHA-256 相同（Android Debug `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`）；`adb install -r` 成功。启动后 Aggregate PID 存活，`MainActivity` 为 top-resumed。没有卸载普通包或清除应用数据。
- 当前真机 `wlan0=192.168.31.135/24`，Mac `en0=192.168.10.144`；端口 `47321` 当前无监听，`app-private files/` 下没有 `hosts.json`。本轮未建立新的 Host 配对或执行 production RPC。历史 Host UI 曾显示两条无法区分的只读授权；Android Keystore 轮换实现会删除旧别名，所以没有在日常包身份上执行轮换，避免使未知对应的授权失效。
- 当前 `app/android/app/build.gradle.kts` 未为产品 Release 配置签名，注释明确 Release 包在提供正式密钥前保持 unsigned；只为隔离 `.integration` Release 指定本机 Debug signer。因此本轮不能验证正式签名权限行为。16 KB 真机仍缺。
- **范围判定：**当前主线 Flutter 回归、静态分析、arm64 Debug 构建、APK 对齐和 4 KB 普通包启动通过；A5.4 仍待安全条件下的日常身份轮换、正式签名 Release 权限及 16 KB 实机加载/运行。A5.5 仍待 direct LAN/NSD 与适用范围内的 production Host 端到端业务验收；本轮未访问真实账号或执行业务写入。


## 2026-11-19 当前同网段 production Mac Host 直连只读验收

- **替代范围：**本节更新 [2026-11-18 LAN 可达性预检](#2026-11-18-android-to-mac-lan-reachability-preflight) 中“当前网络状态下不能 direct LAN”的结论；该结论在当时的异网段环境成立。此前 USB `adb reverse` 只读验收仍是独立历史证据，不由本节替代。
- **环境：**当前提交基线 `1515583baec78be5ab8407279dfbd670abe2d65b`。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页真机 `wlan0=192.168.8.7/24`；Mac `en0=192.168.8.4/24`，两端同属 `192.168.8.0/24`。ICMP 和 Android `toybox nc` 到 `192.168.8.4:47321` 可达。Mac 运行当前主线 Aggregate Host；本次是普通包 `io.github.guog962464.aggregate` 与日常 Android Keystore 身份，没有使用 `.integration` 包、模拟器或 ADB reverse。
- **配对：**普通 Android 设置页提交新邀请后，Mac 展示的待批准设备名与 Android 相同，确认码匹配。用户已授权启动 Host 并只读配对；Mac 上选择“批准只读”。Android 配对页随后显示该 Host 在线，认证流程中的 `host.hello` 成功。
- **RPC：**临时集成验收入口以普通包现有 Host 记录连接同一个 `192.168.8.4:47321` endpoint；`AndroidRuntimePort` 只执行 `host.hello` 和 `connection.list`。返回 1 项，名称为“网易云音乐”。没有调用 `capability.search`、setup、CLI/TUI、HTTP/stdio MCP、账号、终端、播放或业务写入。测试命令：`flutter test --no-pub --no-uninstall --reporter expanded integration_test/a5_direct_lan_readonly_probe_test.dart -d AEMN022427001360`，结果通过。
- **结论边界：**证明当前同网段下普通 Android 包可与 Mac Host 直连 WSS、完成配对与最小只读 RPC；不单独宣称 NSD 发现链路通过，不代表 setup/CLI/TUI/MCP、真实账号或业务闭环通过。A5.5 继续开放；A5.4 仍待日常 Keystore 身份轮换、正式签名 Release 权限及 16 KB 实体设备验收。
- **清理：**已重新构建并安装普通 Debug APK（保留包与数据），从 Android 仅移除本轮新增的 Host 记录，并移除其空 `hosts.json`；`activity.json` 与 `preferences.json` 哈希保持不变。Mac 仅撤销本轮新建且唯一命名的只读 grant，原有两条“这台手机 · 读取连接”授权保留；Mac Host 停止、应用退出，端口 `47321` 无监听。临时测试文件、邀请二维码/载荷临时目录、预检脚本均清除，ADB reverse 为空。
- **前置条件与授权：**本机 Mac Keychain 在 Host 启动时请求访问现有 TLS 身份；按用户先前提供的授权处理，未把凭据写入记录。有效权限范围为启动 Host、批准本轮只读设备和调用以上两项只读方法；未扩大到其他 Host 操作。

## 2026-11-19 NSD 复验准备时网络状态变更

- 这是上一节 direct WSS 只读验收之后单独准备验证 NSD 的状态记录；没有把直连结果当作 NSD 证据。源码检查确认 `AndroidHostManager._connectHost()` 会先调用 `discovery.discover(hostId)`，仅在发现结果为空时才回退到已保存 endpoint；上一节配对与连接成功不足以证明实际发现到 NSD 服务。
- 重新打开当前主线 macOS Debug app 并启动 Host 后，listener 读回绑定 `192.168.10.144:47321`，与刚才 direct LAN 验收的 `192.168.8.4:47321` 不同。Android 最后一次可读地址是 `192.168.8.7/24`；随后 `adb devices -l` 为空，无法取得同一时刻的手机地址或运行 NSD 客户端探测。
- 未生成邀请、未配对、未调用任何 RPC。发现网络条件不匹配后立即从 Mac UI 停止 Host 并优雅退出 app；复核 `47321` 无 listener、无 Aggregate 进程。当前 Mac `en0=192.168.10.144`，Android IP 当前未知，NSD 发现待设备重新连接且两端网络条件一致时补验。

## 2026-11-19 NSD 用户反馈后实机复验

- **邀请：**Mac UI 曾生成一条短时邀请，未复制、未分享、未用于配对；界面显示于 2026-11-19 11:24:53 到期。没有产生待审批设备。
- **网络读回：**收到“IP 已一致”的反馈后重读网络，Mac `en0=192.168.8.4/24`，LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页手机 `wlan0=192.168.31.135/24`，手机连接 Wi-Fi `ws-5g`。两个地址仍不同子网；手机路由到 `192.168.8.4` 经 `192.168.31.1`，Android 临时 TCP 探针连接 Mac `192.168.8.4` 超时。测试期间 Mac 从 `192.168.10.144` 切换为 `192.168.8.4`，手机地址未同步变化。
- **Mac 广播：**启动当前主线 Debug Aggregate Host，监听 `192.168.8.4:47321`。macOS `dns-sd -B/-L` 找到并本机解析 `_aggregate-host._tcp.local` 服务，TXT 记录含格式有效的 Host ID，端口为 47321。
- **Android NSD：**以 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true` 构建隔离 `.integration` 包，在实际 LGE AN10 上运行临时集成测试，直接调用产品 `MethodChannelAndroidHostDiscovery.discover(hostId)`。4.5 秒发现窗口结束后返回 `[]`，预期的 `wss://192.168.8.4:47321/host` 未出现，测试失败。NSD 结果是空发现；结合不同子网和单播 TCP 超时，当前网络未通过 direct NSD/WSS 验收。
- **范围与清理：**本次只检查 Bonjour/NSD 与临时 TCP 可达性；未配对、未生成或审批新设备、未调用 `host.hello`、`connection.list` 或任何其他 RPC，未改动 Mac grants 和普通 Android 包数据。已通过 UI 停止 Host 并优雅退出 app；端口 `47321` 无监听；卸载隔离 `.integration` 包，普通 `io.github.guog962464.aggregate` 保留；临时测试文件已删除，ADB reverse 为空。A5.4/A5.5 的 NSD 与 direct LAN 门槛仍开放。

## 2026-11-19 用户反馈后网络地址再次读回

- 再次读取系统网络接口：Mac `en0=192.168.8.4/24`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页手机 `wlan0=192.168.31.135/24`，仍不是同一子网。手机连接 `ws-5g`，其到 Mac 的路由经 `192.168.31.1`；Mac 到手机按默认路由经 `192.168.8.1`。
- 一次 Mac 到手机的 ICMP 探测无响应。该轮没有启动 Mac Host 或运行 NSD/WSS；既有 Host listener 已停止，没有配对或 RPC。用户反馈后的这一读回仍不能证明两端地址已一致或 LAN 可达，NSD/direct WSS 验收保持开放。

## 2026-11-19 14:33 网络地址与 Host listener 复读

- **接口与路由：**Mac `en0=192.168.8.4/24`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页设备 `wlan0=192.168.31.135/24`。两端仍不在同一子网；Android 到 Mac 经 `192.168.31.1`，Mac 到 Android 经默认网关 `192.168.8.1`。Android 对 Mac 执行一次 ICMP 探测，1 包发送、0 包收到。
- **服务与清理：**Mac `47321` 无 TCP listener，未启动 Host；没有配对、NSD、WSS 或 RPC。本轮读取时 NodeProbe 未安装/运行，设备临时 Node 目录已清理。
- **结论：**这次用户反馈后的实际读回仍未证明 IP 同网段或 LAN 可达，A5.4/A5.5 当前 NSD/direct LAN 验收保持开放。既有同网段 direct WSS 只读验收仍作为原时刻的历史结果，不被这次网络状态追溯性否定。

## 2026-11-19 19:05 网络状态与后台 runner 清理复核

- **网络：**Mac `en0=192.168.8.4/24`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页手机 `wlan0=192.168.31.135/24`。当时未指定路由表的 `ip route` 输出只列出 `192.168.31.0/24` 直连路由，尚未检查 Wi-Fi 策略路由表；后续策略表复核及更正见下一节。Mac 到手机按默认路由经 `192.168.8.1`，一次 ICMP 无响应。production Host `47321` 无监听。本轮未启动 Host、未尝试 NSD、配对、WSS 或 RPC。
- **设备占用：**Node `pummel` 扩展诊断通过低优先级 `NodeTestService` 后台执行，没有打开 testnode Activity、没有清空共享 logcat。suite 后已 force-stop 并从当前 Android 用户卸载 `nodejsmobile.test.testnode`；`pm path` 与进程复核为空。前台 Activity 始终是 `hg.zp.mengnews/com.zjonline.xsb.loginregister.activity.LoginPasswordActivity`，普通 `io.github.guog962464.aggregate` 包仍安装。
- **结论：**当时的未指定策略表输出未包含默认路由；不能据此判断 Wi-Fi 网络没有默认网关，后续策略表更正见下一节。两端仍非同一子网，ICMP 无响应；此前同网段的 production `host.hello`/只读 `connection.list` 作为其原时刻验收记录保留。

## 2026-11-19 Android 默认路由策略表复核与更正

- **路由更正：**19:05 记录中的 `adb shell ip route` 是未指定策略表的输出，只列出 `192.168.31.0/24` 直连路由；不能据此认定 Android 没有默认路由。复核 `ip rule` 后发现 Wi-Fi 使用 table `1026`；`ip route show table 1026` 明确列出 `default via 192.168.31.1 dev wlan0`，`ip route get 192.168.8.4 mark 0x103c8` 也确认到 Mac 的包会经 `192.168.31.1` 发出。ConnectivityManager 的 Wi-Fi `LinkProperties` 同样包含该默认路由。更正先前“手机没有默认路由”的表述。
- **当前可达性：**LGE AN10 `wlan0=192.168.31.135/24`、Mac `en0=192.168.8.4/24` 仍属不同子网。当前 Mac 到手机及手机到 Mac 的 ICMP 各一次均无响应；Mac `47321` 没有 listener。本轮未启动 Host，未连接/切换网络，也未尝试 NSD、配对、WSS 或 RPC。此前 Android 到 `192.168.8.4:47321` 的 TCP 探针超时及 NSD 空发现仍是直接 LAN 的最近端到端结果。
- **范围：**本项只修正路由表解释；默认网关存在并不证明跨子网策略允许直连。A5.4/A5.5 的 NSD/direct LAN 仍未通过本次网络状态下的复验，已完成的历史同网段只读配对继续按其原环境记录。

## 2026-11-19 19:54 Mac Host 启动钥匙串授权复核

- **启动：**从当前工作树启动 Debug Aggregate，在“设置 → Mac Host”点击“启动 Host”后，macOS 弹出 `io.github.guog962464.aggregate.host.tls.v1` 登录钥匙串授权框。按用户先前提供的凭据输入后，授权框仍未关闭；随后取消该次请求，设置页恢复“启动 Host”，没有批准或改变现存 Host 身份。
- **网络与服务：**Mac `en0=192.168.8.4/24`，LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 手机 `wlan0=192.168.31.135/24`，仍属不同子网。Host `47321` 无 listener；本轮未配对、未运行 NSD/WSS、未调用任何 RPC。
- **清理：**已优雅退出本轮 Debug Aggregate，未安装或启动 testnode，手机原测试项目仍在前台；未改动 Android 配对记录、Mac TLS 身份或网络设置。该次启动未能完成钥匙串授权，不能作为 Host 启动或 LAN 验收通过。

## 2026-11-19 21:22 正式入口 Host 启动前台复核

- **入口确认：**用户允许使用前台后，检查发现当时桌面 Aggregate 窗口是 Profile `preview_main.dart`，Mac Host 页没有真实 Host 控件。以正式 `main.dart` 运行 `flutter run --no-pub -d macos` 后构建成功，并在“设置 → Mac Host”看到“启动 Host”。
- **钥匙串结果：**启动触发 macOS 登录钥匙串对 Host TLS 私钥的导出授权请求。按用户此前提供的密码输入并选择“始终允许”后，SecurityAgent 提示仍未关闭；在确认安全输入及前台交互后仍无进展，Flutter Debug 进程丢失连接并退出。请求遗留提示随后被清理；没有更改钥匙串项目或身份。不能据此判断密码错误，也不将该次尝试计作 Host 启动成功。
- **服务与网络：**Mac `en0=192.168.8.4/24`，LGE AN10 手机 `wlan0=192.168.31.135/24`，仍属不同子网。Mac `47321` 无 listener；没有配对、NSD、WSS 或 RPC。手机前台仍为原 LoginPasswordActivity，没有启动 testnode。
- **运行环境与清理：**发现另一个仍运行的 Profile 预览 Flutter 会话；切换时预览窗口曾自动恢复，之后没有再关闭该会话。Debug Host 请求结束后没有 Aggregate Host listener。当前共享工作区中的 UI 文件及 `pubspec.lock` 修改均未由本轮编辑或暂存。
- **结论：**A5.4/A5.5 仍开放。阻塞因素是 macOS Host TLS Keychain 授权未完成及当前异网段；本轮没有获得新的配对/RPC 证据。前台权限已用于本次入口检查，不需要再启动 testnode。

## 2026-11-19 22:15 签名 Debug Host 钥匙串复核

- **构建与签名：**`flutter build macos --no-pub --debug` 构建正式 `main.dart` 入口成功；默认 Debug app 为 ad-hoc 签名。Xcode 以 Apple Development/Manual 设置重建时，Runner 与 Flutter 插件目标要求本机没有的 `Mac Development` 证书。为避免修改工程签名配置，将 Debug app 复制到临时目录，以本机 Apple Development 身份直接签名；`codesign --verify --deep --strict` 通过，bundle identifier 与 `DebugProfile.entitlements` 均符合预期。该临时副本不属于 Release 产物。
- **钥匙串授权：**独立打开签名副本并启动 Host 后，SecurityAgent 再次请求 `io.github.guog962464.aggregate.host.tls.v1` 登录钥匙串访问。用用户已提供的凭据填写安全字段并尝试“始终允许”，提示仍未关闭；桌面物理点击被一个 `警告` 对话框遮挡而未投递。`securityd` 日志记录该服务项的 `ObjectAcl REJECTS access using ACL`。现有证据能确认 ACL 拒绝了该次访问，不能据此判断密码错误或证明授权已更新。
- **调用路径复核：**`HostTlsIdentityChannel` 将 `loadOrCreate`/`rotate` 放在专用 `identityQueue` 执行；本次失败不足以支持“Keychain 调用阻塞 Flutter 主线程”的判断。未观察到 Host 身份轮换或条目删除。
- **退出与范围：**Debug 进程退出后确认没有存活的 Debug Host 请求者，再取消遗留的 SecurityAgent 请求；Mac `47321` 无 listener，没有配对、NSD、WSS 或 RPC。原 Profile 预览进程保持运行并恢复到前台；手机仍在原项目，未启动 testnode。Mac `192.168.8.4/24` 与 Android `192.168.31.135/24` 仍不同子网。A5.4/A5.5 继续开放。

## 2026-11-20 10:02 同网段直连复核与邻居解析失败

- **网络与 Host：**LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机 `wlan0=192.168.10.195/24`，Mac `en0=192.168.10.144/24`，地址位于同一 `/24`。正式 `main.dart` Debug app 启动 Host 后，`lsof` 确认 `192.168.10.144:47321` 正在监听。Android 路由查询选择 `wlan0`，但邻居表对 Mac 地址为 `INCOMPLETE`；`toybox nc` 返回 `No route to host`。Mac 到手机两次 ICMP 均无响应，ARP 无条目。
- **配对结果：**普通 `io.github.guog962464.aggregate` 的邀请 payload 在设备字段中校验为完整匹配后发起一次配对；Android 显示“找不到 Mac Host”，Mac 未出现新待批准设备，现存只读 grant 未更改。没有建立配对、没有调用 `host.hello`/`connection.list` 或其他 Host RPC。结论只覆盖该 Wi-Fi 下的终端间路径不可达；同网段地址本身不代表二层可互访，也不推翻 2026-11-19 在另一网络中已通过的 direct WSS 记录。
- **备用通道与清理：**仅绑定 `127.0.0.1` 的临时 TCP 桥接和 `adb reverse tcp:47321 tcp:47322` 的 loopback TCP 探针通过；没有用 loopback 邀请发起配对或 RPC。过程中手机前台离开 Aggregate 后未再切换，普通 Aggregate 包仍安装；NodeProbe/testnode 未安装或启动。ADB reverse 已移除、桥接已停止、Mac Host 已停止、47321/47322 均无 listener、临时 Debug PID 已退出。A5.4/A5.5 仍开放。

## 2026-11-20 前台 Host 启动与 ADB reverse TCP 预检

- **Host 启动：**`flutter build macos --no-pub --debug` 成功，打开正式 `main.dart` Debug app 并从“设置 → Mac Host”启动服务。Keychain 安全授权窗口出现；在安全字段输入前窗口已关闭，输入动作返回失效目标（未送达）。随后 Mac UI 显示“停止 Host”，`lsof` 确认 `192.168.8.4:47321` 正在监听。可确认本次 Host listener 启动成功；授权窗口关闭原因未知，本轮未新输入凭据，也未轮换 Host 身份或修改现有 grant。
- **网络与反向通道：**Mac `en0=192.168.8.4/24`，LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机 `wlan0=192.168.31.135/24`，当前仍为不同子网。仅绑定 `127.0.0.1:47322` 的临时 TCP 桥转发至 Mac Host listener；配置 `adb reverse tcp:47321 tcp:47322` 后，Android `toybox nc -z -w 4 127.0.0.1 47321` 成功。此结果只覆盖 USB reverse 的 TCP 连通，不含 TLS/WSS、邀请校验、配对或 RPC。
- **手机界面与配对边界：**打开普通 `io.github.guog962464.aggregate`（versionCode 8）后开始进入设置；设备 UI 自动化随后读到用户项目 `hg.zp.mengnews` 的更新界面节点，目标应用前台状态不再确定，故停止触屏操作，没有生成邀请、提交配对或调用 `host.hello`、`connection.list`。Mac 页面原有两条只读 grant 未改动；没有访问网易云账号/播放，也未清理 Android 应用数据。
- **清理：**在 Mac UI 停止 Host 后确认 `47321/47322` 无 listener；ADB reverse 已移除，临时 TCP 桥和本轮 Debug PID 已停止，原 Profile 预览进程保留。Android 前台恢复为用户项目 `hg.zp.mengnews/com.zjonline.xsb_main.MainActivity`；普通 Aggregate 保留安装，NodeProbe/testnode 未安装或启动。
- **结论与范围：**本轮刷新了 Mac Debug Host 启动及 USB reverse TCP 预检证据，但没有通过 production WSS/配对/RPC 验收，不能替代直接 LAN 或 NSD。A5.4/A5.5 继续开放；16 KB 实体设备仍缺失。

## 2026-11-20 普通 Android 包 USB 邀请扫描复验

- **Host 与 USB 通道：**在 Debug Aggregate 正式入口启动 Host，PID 42745 监听 `192.168.8.4:47321`。Mac `en0=192.168.8.4/24` 与 LGE AN10 `wlan0=192.168.31.135/24` 仍属不同子网。建立仅绑定 Mac 回环地址 `127.0.0.1:47322` 的临时 TCP 桥，配置 `adb reverse tcp:47321 tcp:47322`；手机对 `127.0.0.1:47321` 的 TCP 探针通过。此探针只证明 TCP 转发，不证明 TLS/WSS。
- **邀请扫描与边界：**Mac 新建短时邀请后，只将 JSON 中 endpoint 主机改为 `127.0.0.1`，Host ID、证书指纹、nonce 与有效期保持不变；手机普通包 `io.github.guog962464.aggregate`（versionName 0.3.7）扫描后把内容填入 Mac Host 邀请框。没有确认表单解析、没有可读的待审批请求，也没有建立 WSS socket；Host 刷新后仍只有两条原有“读取连接”授权。未批准、撤销或轮换任何 grant，未调用 `host.hello`、`connection.list` 或其他 RPC。手机相机确实在扫描时连接并断开，但不能据此推断配对请求已发送。
- **清理与结论：**停止 Host 并确认 `47321/47322` 无 listener；移除 ADB reverse，停止临时桥，关闭本轮 Debug 窗口并保留 Profile 进程；恢复原为空的 Mac 剪贴板并删除临时邀请二维码、脚本、截图与日志。Android 普通包仍安装，未清数据；手机随后回到用户的 `hg.zp.mengnews` 项目，普通 Aggregate 进程已停止。NodeProbe/testnode 未安装或启动。本次只补充 scanner 到邀请输入框和 USB TCP 预检证据，A5.4/A5.5 的 direct LAN、NSD、生产 WSS 配对、`host.hello`/`connection.list` 仍未验收；16 KB 实体设备仍缺失。

## 2026-11-20 USB loopback 邀请解析回归测试

- 对 `AndroidHostInvitation.fromQrPayload` 增加 `wss://127.0.0.1:47321/host` 用例；配对设置页 Widget 流程改用 loopback 邀请，检查模拟扫码、提交、完成配对后保存的 Host endpoint 仍为 `127.0.0.1:47321`。
- `cd app && flutter test --no-pub test/android_host_pairing_client_test.dart test/android_host_settings_panel_test.dart`：13 项通过。设置页使用注入的 scanner 和 fake HostManager，验证邀请解析及 UI 状态流，不建立 socket，也不覆盖相机或 Mac Host 网络行为。
- **结论边界：**USB reverse endpoint 在产品解析器和设置页状态流程中有自动化覆盖；真实手机这次只确认扫描回填，尚无表单提交、TLS/WSS、Mac 审批或 RPC 证据。A5.4/A5.5 继续开放。


## 2026-11-20 最新异网段复核与前台保护

- **网络状态：**Mac `en0=192.168.10.144/24`；LGE AN10 `wlan0=192.168.31.135/24`，不同子网。Android 仅有 `192.168.31.0/24` 的 wlan0 直连路由。
- **Host/USB：**Mac `47321` 与 `47322` 当前均无 TCP listener；`adb reverse --list` 为空。未启动 Host、未建立邀请、未提交配对、未调用 WSS/RPC。
- **前台保护：**复核时手机有其他应用位于前台，本轮没有切换应用或改动网络设置；没有启动 NodeProbe/testnode。A5.4/A5.5 不新增验收证据，待同网段可达且 Mac Host 可用时再继续。

## 2026-11-20 Mac Host 跨网段直连预检

- **Host 启动：**从 `5f940a30c8edfb5605f49f189200962d70fc3dd7` 的隔离工作树运行正式 `lib/main.dart`。该工作树原锁文件无法通过 `flutter pub get --enforce-lockfile`；复制主工作区当前未提交的 `pubspec.lock` 后解析通过，再以 `flutter run --no-pub -d macos` 构建并启动成功，未包含主工作区未提交 Dart UI 修改。设置页显示 Host 运行中，`lsof` 确认监听 `192.168.8.4:47321`。Keychain 授权提示曾出现，随后消失且 Host 开始监听；自动化未能确认提示由何种操作关闭，因此不将本轮记为密码输入或 ACL 授权验收，也未轮换 Host 身份。
- **网络：**Mac `en0=192.168.8.4/24`、默认网关 `192.168.8.1`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机 `wlan0=192.168.10.195/24`，地址不在同一子网。Android `toybox nc -z -w 4 192.168.8.4 47321` 超时；Mac ping 手机 2 次均无响应且 ARP 无条目。
- **配对边界：**没有生成邀请或提交配对请求；没有新增/审批设备，也未调用 `host.hello`、`connection.list` 或其他 RPC。Host 设置快照仍显示原有两条只读授权。没有更改网络设置，没有启动 NodeProbe/testnode，也没有执行无障碍测试。
- **清理：**通过 Host 设置停止服务，复核 `47321/47322` 均无监听，ADB reverse 为空；本轮 Debug app 和 Flutter runner 均已退出，临时工作树与截图已清理。手机未被切换应用，当前 Activity 读回为 HONOR 应用市场。曾观察到独立 Profile 预览进程，后续检查时该 PID 已不存在；本轮没有向其发送关闭信号，原因未知。
- **结论：**本轮仅证明 Mac Host 可启动并监听，当前手机到 Mac 的直接 TCP 路径不可达；不构成 LAN/NSD/WSS 配对验收，也不推翻 2026-11-19 已通过的只读直连历史记录。A5.4/A5.5 继续开放。

## 2026-11-20 同网段 Mac Host 直连与只读配对复验

- **环境与构建：**Mac `en0=192.168.8.4/24`，LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页真机 `wlan0=192.168.8.7/24`。从 `716144d` detached worktree 构建正式 Mac Debug app，并在临时 worktree 中通过 `aggregateIsolatedIntegration=true` 构建 `.integration` Android Debug 包；两边只复用主工作区当时的 `pubspec.lock`，用户的 UI/lock 改动未暂存或修改。没有使用模拟器。
- **直接 LAN / Bonjour / WSS：**Android 到 `192.168.8.4:47321` 的 TCP 探测成功，无 ADB reverse。使用 Mac 原生生成的短时邀请和 Android Keystore 临时身份；Mac UI 核对确认码后只批准“读取连接”。Android NSD 发现 1 个 endpoint，`AndroidHostManager.connect()` 通过发现结果连接；WSS Host 身份与证书 pin 校验、`host.hello` 通过，之后只读 `connection.list` 返回 1 条。没有调用 `capability.search`、setup、CLI/TUI/MCP、账号、终端或写入型 RPC。
- **清理：**只读测试 grant 已按测试设备名撤销，待批准列表为空，Mac 原有两条“这台手机 · 读取连接”grant 保留；Mac Host UI 显示已关闭且 `47321/47322` 无 listener。`.integration` 包已移除，`adb reverse --list` 为空，手机前台恢复为 `hg.zp.mengnews/com.zjonline.xsb_main.MainActivity`；临时 Debug app、worktree、邀请内容、截图和诊断文件均已清理。
- **结论边界：**本轮补齐了同网段下隔离 Android Debug 身份的直接 LAN、Bonjour NSD、只读配对与 WSS/RPC 证据，不代表普通签名 Release 的本地网络权限、16 KB Android 运行、日常 Android 身份轮换或 A5.5 真实业务/账号流程通过。没有进行无障碍/TalkBack 测试，也没有启动 NodeProbe/testnode。

## 2026-11-23 A5 本机协议与向导核心测试复验

- 在当前工作区运行 6 个本机 Flutter 测试文件：`android_runtime_port_test.dart`、`connection_setup_runtime_test.dart`、`host_runtime_rpc_dispatcher_test.dart`、`host_pairing_authority_test.dart`、`host_setup_rpc_dispatcher_test.dart`、`android_host_pairing_client_test.dart`；共 47 项通过，0 项失败。runner 中的 HTTP 401 日志来自预期的拒绝分支，测试进程最终报告 `All tests passed!`。
- 命令：`flutter test --no-pub --reporter expanded test/android_runtime_port_test.dart test/connection_setup_runtime_test.dart test/host_runtime_rpc_dispatcher_test.dart test/host_pairing_authority_test.dart test/host_setup_rpc_dispatcher_test.dart test/android_host_pairing_client_test.dart`（工作目录 `app/`）。
- 按用户要求，未运行包含语义断言/无障碍特征注入的 `connection_setup_dialog_test.dart` 和 `connection_setup_target_test.dart`；未运行任何 TalkBack、读屏或无障碍专项测试。
- 该结果来自本机 Flutter 测试 runner 与隔离测试依赖，没有启动 Android App、Mac Host 或 production WSS；不替代 Android 真机业务链路、LAN/NSD、真实账号/播放或 16 KB 系统验证。A5.4/A5.5 保持开放。

## 2026-11-23 Android 实体 Keystore 与隔离 Host setup E2E

- **命令与环境：**在 `app/` 运行 `python3 tool/run_android_host_setup_e2e.py --device AEMN022427001360`。设备为 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页；Mac en0 为 `192.168.8.4/24`，手机 wlan0 为 `192.168.31.136/24`，仍处于不同子网。
- **结果：**`Mac loopback Host fixture: PASS`、`Android physical Keystore + WSS setup flow: PASS`。Android 使用实体设备 Keystore 和隔离 `.integration` 包，通过 USB ADB reverse 连接本机 loopback Host fixture；当前集成测试覆盖 setup 检测/测试/保存/丢弃、普通 CLI、TUI PTY 输入与 resize、HTTP/stdio MCP、权限拒绝与批准、断开及重连。fixture 使用隔离 HOME/MacRuntime 数据和假 Node/npm/mpv/ncm-cli/MCP 服务。
- **日常身份隔离轮换：**另运行 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter test --no-pub --reporter expanded integration_test/android_host_identity_test.dart -d AEMN022427001360`，1 项通过。该项在隔离包真实 Android Keystore 验证身份创建/稳定读取、签名、删除和生成不同的新身份；日常 `io.github.guog962464.aggregate` 包及其身份未触碰。
- **清理：**runner/test 删除隔离测试包、ADB reverse 与临时 fixture；普通 Aggregate 包未被目标操作。测试后手机回到 HONOR Launcher，`.integration` 包路径不存在，reverse 列表为空，Mac `47321/47322` 无 listener。没有访问 Mac 生产 Host、生产钥匙串、真实账号或音乐服务。
- **验收边界：**本轮补齐隔离身份真实 Keystore 轮换与隔离 Host 业务路径证据；不代表 direct LAN/Bonjour/NSD、production WSS、日常身份轮换、正式 Release 权限、真实 CLI/账号/播放或 16 KB 系统通过。未启动 NodeProbe/testnode；按用户要求未运行无障碍/TalkBack 专项测试。A5.4/A5.5 仍保持开放。

## 2026-11-23 LGE AN10 前台 Android UI smoke

- **构建与启动：**从 HEAD `07fc3d2559599707cadf25d0c5d1776971bb163d` 使用 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true flutter build apk --debug --no-pub --target-platform android-arm64` 构建，APK SHA-256 为 `356a3649338b505faa6ef6fdeff007c1fb3eb6dd9a548c429bfd0cce8b9a34c5`。`aapt` 读回 applicationId `io.github.guog962464.aggregate.integration`、versionCode 8、versionName 0.3.7；安装前确认普通 Aggregate 包不存在，因此测试隔离在 `.integration` 包。
- **设备与结果：**LGE-AN10 / Android 15 / API 35 / arm64 / 4096-byte page size，屏幕 1312×2848、density override 476。`am start -W` 返回 `Status: ok`、`LaunchState: COLD`；`MainActivity` 成为 top-resumed，进程存活。实际屏幕检查功能工作台、连接、活动、设置及 Mac Host 面板；空连接向导的执行设备选择、HTTP MCP 表单和系统 IME；聚焦名称字段后，“测试连接”操作仍位于键盘上方。空邀请提交显示“二维码内容无效或不受支持”的错误提示。启动后的最近 400 条 logcat 未匹配到 Flutter error 或 fatal crash。
- **操作边界：**没有填写表单、保存连接、扫描相机二维码、请求配对、发出 RPC 或触碰 production Host。该项是前台渲染与手工触控 smoke，不是无障碍/读屏测试，也不替代生产 Host 或业务验收。
- **清理与环境：**只卸载本轮构建的 `.integration` 包，手机恢复到 HONOR Launcher；包查询无 Aggregate/NodeProbe/testnode，ADB reverse 列表为空。Mac `en0=192.168.8.4/24` 与手机 `wlan0=192.168.31.136/24` 仍不同子网，Mac `47321/47322` 无 listener；本轮未启动 Host 或修改网络。A5.4/A5.5 的 production 网络/业务门槛继续开放。

## 2026-11-23 当前提交 production Host LAN 与 NSD 只读复验

- **基线与网络：**在 `ac657075b479bfbc41575e4ea444c6f607ce903c` 的 detached worktree 验收。Mac `en0=192.168.8.4/24`，LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页手机 `wlan0=192.168.8.7/24`；Android→Mac ping 成功。构建前把主工作区当时的 `pubspec.lock`（SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`）复制到临时 worktree，并以离线解析确保测试使用相同锁定版本。没有修改主工作区的未提交文件。
- **Host 与配对：**Mac 临时 Flutter integration runner 使用正式 `LocalRuntimePort.createLive()`、Host WSS transport 与 Keychain identity，监听 `192.168.8.4:47321` 并生成短时邀请。隔离 `.integration` 包的实体 Android Keystore 提交配对请求；Mac helper 核对两端 6 位确认码一致后，只以 `readConnections` scope 批准，没有逐连接权限。没有更改 Host ID/TLS 身份。
- **NSD 与 RPC：**配对认证后，Android 主动断开并通过产品 `AndroidHostManager.connect()` 重连；该路径调用真实 Android `MethodChannelAndroidHostDiscovery` 并使用 Mac Host 发布的 Bonjour endpoint `wss://192.168.8.4:47321/host`。随后只调用 `host.hello` 与只读 `connection.list`，Host ID/协议版本匹配，连接列表返回 1 项。未调用 capability search、setup、CLI/TUI、MCP、账号、终端、播放或写入 RPC。此前单独的合成 Bonjour 探针也通过 1 个 endpoint，但本节结论来自真实 Host 广播和 WSS 重连。
- **结果与 runner 限制：**Android integration test 1 项通过、退出码 0。Mac Host test body 完成确认码校验、只读授权、grant 撤销和 Host 停止；授权集合由原先 2 条恢复为同一组 2 条。Mac Flutter integration runner 随后因 `A SemanticsHandle was active at the end of the test` 在 teardown 返回退出码 1；这是本次验收 helper 的测试框架收尾错误，故不记录为 Mac runner 全绿。Host listener、grant 清理和 Android RPC 结果有独立读回。
- **钥匙串提示：**Host 启动时短暂出现登录钥匙串访问提示；安全字段引用在自动化输入前失效，写入结果为 `not_delivered`，随后提示消失且 Host listener 成功启动。本轮没有输入密码、选择“始终允许”或更改钥匙串 ACL；没有轮换身份。
- **清理与范围：**临时 Host 与 Bonjour 服务均已停止，Mac `47321/47322` 无 listener；隔离 `.integration` 包已卸载，手机回到 HONOR Launcher，Aggregate/NodeProbe/testnode 包均未安装，ADB reverse 为空。此结果补齐当前提交的 direct LAN、真实 Host Bonjour/NSD、配对和最小只读 RPC；不覆盖普通签名 Release 权限、日常 App 身份轮换、16 KB 设备，或 A5.5 的 CLI/TUI/MCP/向导/账号业务闭环。无障碍/TalkBack 测试按用户要求排除。

## 2026-11-23 普通 Android 包 Keystore 身份轮换验收（A5.4）

- **版本与设备：**在 `62a1ee542575ba51226b2478374bf25d796f7910` 的 detached worktree 中运行。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页；使用产品 applicationId `io.github.guog962464.aggregate` 的 Debug 包，不带 `.integration` 后缀。测试前设备没有 Aggregate 包；当前主工作区未提交的 UI/测试/lock 文件没有复制或修改。离线解析使用主工作区 `pubspec.lock` SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`。
- **测试与结果：**`flutter test --no-pub --no-uninstall --reporter expanded integration_test/android_host_identity_test.dart integration_test/android_host_identity_rotation_ui_probe_test.dart -d AEMN022427001360` 共 2 项通过。实际产品 Android Keystore 创建身份、稳定读取、签名、删除后生成不同身份均通过。设置页真实 manager/Keystore 集成用例验证：打开轮换确认框不会改变身份；取消后身份保持；二次确认后身份 ID 改变，重复读取保持新 ID，界面显示成功消息。测试开始及结束时 Host 列表均为空，因此未覆盖已有配对记录的清除；该清理行为仍由 fake/Widget 测试覆盖。
- **操作边界与清理：**未启动 Mac Host、未建立邀请、未配对、未调用 RPC 或连接网络。Flutter runner 结束后手动卸载普通 Debug 包；Package Manager 未检出 Aggregate、NodeProbe 或 testnode，手机回到 HONOR Launcher。没有执行无障碍/TalkBack 测试。
- **范围结论：**当前普通 Debug 包的日常 Keystore 身份轮换验收已通过。未覆盖正式签名 Release 权限行为、已有配对记录轮换清理、16 KB 系统运行，或 A5.5 production CLI/TUI/MCP/连接向导/账号业务；这些门槛仍开放。

## 2026-11-23 测试签名 Release 普通包 LAN 与 NSD 只读验收（A5.4）

- **构建与签名：**在 `ac489e50f40d60ff1be759cccc737b05d7fb46dc` detached worktree 里，从主工作区 `pubspec.lock`（SHA-256 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`）离线解析后构建 arm64 Release APK；自定义 Dart entrypoint 仅为验收调用生产 `AndroidRuntimePort`，APK 的普通 applicationId 为 `io.github.guog962464.aggregate`、versionCode 8。使用独立临时 RSA-2048 测试密钥签名；`apksigner verify` 的 v2/v3 通过，APK SHA-256 `8a825df1c4cc34bf2b0f6aa4c1eb335cb0a7d17b67910ab4cec32209258f80c7`。这不是正式发布签名，也没有启动产品主界面。
- **Release LAN / NSD 与 RPC：**LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页，手机 `192.168.8.7/24`、Mac `192.168.8.4/24`。Mac 当前 Host WSS/Bonjour 服务运行；双方确认码匹配后，只批准 `readConnections`，无逐连接权限。普通包名的测试签名 Release 使用产品 NSD 发现并连到 `wss://192.168.8.4:47321/host`；断开后再次经 NSD 重连，`host.hello` 成功，`connection.list` 返回 1 项。Android probe 报告成功，Mac Host runner 1 项通过且退出码 0。
- **授权与清理：**临时 grant 撤销后，Mac grant 集合由验收前 2 条恢复为原来的 2 条；Host 停止且 `47321/47322` 无 listener。测试过程中登录钥匙串提示短暂出现；密码字段的自动化引用在输入前失效（`not_delivered`），随后提示隐藏。本轮没有输入密码、点“始终允许”或改变 Keychain ACL；Host 后续仍成功启动。手机 Release 包已卸载，Package Manager 没有 Aggregate/NodeProbe/testnode，手机回到 HONOR Launcher，ADB reverse 为空。临时测试密钥、APK 和 worktree 均已删除。
- **范围结论：**这验证了 Android 15 4 KB 真机上测试签名、普通包名 Release probe 的 LAN/Bonjour/NSD 与只读 RPC 路径。它不替代正式签名、正式签名关联的安装/权限行为、产品 Release 主界面验收、16 KB 系统运行，或 A5.5 的 CLI/TUI/MCP/向导/账号/写入业务闭环；这些仍开放。没有执行无障碍/TalkBack 测试。

## 2026-11-23 普通包名测试签名 Release 主界面与 CAMERA 允许路径

- **构建与安装：**以当前 HEAD `226c5b28b8975303a453e3cd7fba0915ff22d100` 构建 arm64 Release APK，使用短期 RSA 测试证书签名后安装普通 `io.github.guog962464.aggregate` 包名；`apksigner verify` 与 `zipalign -c -P 16 4` 通过。产品未签名 APK SHA-256 为 `57085584c575dca996fe2d7b943f0203d367aa61e434a665b9222e7716c08781`。临时签名证书不是产品发布证书。
- **设备与冷启动：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`。`am start -W` 返回 `Status: ok`、`LaunchState: COLD`；`MainActivity` 成为 `topResumedActivity`，进程在观察窗口内存活，crash buffer 没有新增该包的崩溃条目。产品首页正常显示。
- **CAMERA 允许路径：**在“设置 → Mac Host → 扫描二维码”打开系统 CAMERA 授权后选择“仅使用期间允许”；Package Manager 显示 `CAMERA granted=true`，`appops` 为 `foreground/allow`，扫码预览正常。没有扫描二维码，没有填写邀请，没有请求配对，也没有连接 Host 或调用 RPC。
- **网络与范围：**本轮复核 Mac `en0=192.168.8.4/24`、手机 `wlan0=192.168.8.7/24`，手机到 `192.168.8.4` 的路由选择 `wlan0`。本轮没有重启 Mac Host；production LAN/NSD 的只读验收见 [当前提交 Host LAN 与 NSD 只读复验](#2026-11-23-当前提交-production-host-lan-与-nsd-只读复验)。
- **清理与限制：**测试后 force-stop 并卸载普通包，Package Manager 无 Aggregate/NodeProbe/testnode 包，前台恢复 HONOR Launcher；卸载清除了本次 CAMERA 授权，临时 APK/证书/截图均删除。普通包名的 CAMERA 拒绝回退分支本轮未复验；此前隔离 `.integration` Release 的 Android 15 允许/拒绝路径见[相机权限补验](#2026-11-18-隔离-test-signed-android-release-相机权限补验)。本项不代表正式签名、正式签名更新兼容或 16 KB 真机验收；没有运行无障碍/TalkBack 测试。

## 2026-11-23 普通包名 Release CAMERA 拒绝回退状态

- **设备与版本：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`；使用当前 HEAD `226c5b28b8975303a453e3cd7fba0915ff22d100` 的 arm64 Release APK，由临时 RSA 测试证书签名并安装为普通包名 `io.github.guog962464.aggregate`。
- **拒绝状态与界面：**测试前卸载状态为空；通过 Android Package Manager 对该包执行 CAMERA revoke，并设置 `user-set`、`user-fixed` 标志。`dumpsys package` 报 `CAMERA granted=false`，AppOps 为 `CAMERA: ignore`。打开“设置 → Mac Host → 扫描二维码”后，扫码预览显示 `permissionDenied`，并给出“请允许相机访问，或返回后粘贴二维码内容”的回退提示；没有权限提示弹窗，`MainActivity` 保持前台并显示回退文案。
- **边界：**这是在普通包名 Release 上对拒绝状态与 UI 回退的系统级构造验收，没有在 CAMERA 弹窗中点选“禁止”，也没有验证正式签名行为。此前隔离 `.integration` Release 的真实 CAMERA 允许/拒绝弹窗路径见[相机权限补验](#2026-11-18-隔离-test-signed-android-release-相机权限补验)。没有扫描邀请、配对、连接 Host 或调用 RPC；没有运行无障碍/TalkBack 测试。
- **清理：**force-stop 并卸载普通包，临时 APK、密钥和截图删除；Package Manager 无 Aggregate/NodeProbe/testnode 包，前台回到 HONOR Launcher。卸载清除本轮 permission flags。

## 2026-11-23 普通包名 Debug 真实 CAMERA 弹窗拒绝

- **构建与设备：**当前工作树运行 `flutter build apk --debug --no-pub --target-platform android-arm64`。APK SHA-256 `4bb52fe27782724eae0b7874dd37d666cb27897481b85bae810729cc163460f0`，大小 99,965,207 bytes；`io.github.guog962464.aggregate`、versionCode 8、versionName 0.3.7、targetSdk 36。安装到 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机普通用户配置。
- **真实拒绝路径：**首次打开“设置 → Mac Host → 扫描二维码”后，系统 CAMERA 弹窗显示 Aggregate，并由测试直接选择“禁止”。随后 Package Manager 为 `CAMERA granted=false`、flags 含 `USER_SET`；AppOps 显示 `CAMERA: ignore`。扫码页正常留在前台，显示 `permissionDenied` 及“请允许相机访问，或返回后粘贴二维码内容”的提示；`MainActivity` 仍为 top-resumed。未输入或扫描邀请。
- **验收范围：**这验证普通 applicationId Debug 包上的首次系统弹窗拒绝及 UI 回退。它不覆盖第二次拒绝形成的 `USER_FIXED` 状态或正式签名 Release 权限行为；普通包名 Release 的 `USER_FIXED` 回退状态构造验收见上一节，隔离 `.integration` Release 的真实拒绝弹窗见 2026-11-18 记录。
- **清理：**force-stop 后执行卸载时 ADB 返回 `DELETE_FAILED_INTERNAL_ERROR`；随后的 `dumpsys package` 返回 `Unable to find package`，user 0 与平行空间 user 128 均无该包，`pm path` 和 PID 为空，ADB reverse 列表为空，设备回到 Launcher。系统未保留本轮 CAMERA 权限记录。没有连接 Mac Host、请求配对或调用 RPC；没有启动 NodeProbe/testnode，也没有运行无障碍/TalkBack 测试。

## 2026-11-23 用户反馈网络一致后的最新实测

- **当前网络读回：**收到“现在网络一致了”后再次检查。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页设备 `wlan0=192.168.8.7/24`，直连路由为 `192.168.8.0/24`，网关 `192.168.8.1` 可达；Mac `en0=192.168.10.239/24`，默认路由经 `192.168.10.1`。二者不在同一子网。macOS `networksetup -getairportnetwork en0` 同时报告未关联 AirPort 网络；没有改动任一端的网络设置。
- **普通产品请求：**当时运行的 Mac Host listener 为旧地址 `192.168.8.4:47321`；Android 邻居表对该地址为 `FAILED`，`toybox nc` 返回 `No route to host`。普通 applicationId Debug 包（versionCode 8 / 0.3.7）在产品设置页提交完整短时邀请后，配对申请超时，Mac 待批准列表为空。未批准、拒绝或修改任何现存设备授权；没有完成配对认证，因此未执行 `host.hello`、`connection.list` 或业务 RPC。
- **刷新监听地址后的探测：**通过 Aggregate UI 停止并重新启动 Host 后，当前 listener 和新短时邀请端点变为 `192.168.10.239:47321`；macOS Application Firewall 显示 disabled。Android 到新地址的 TCP 探测仍为 `Timeout`。因此本轮不能判定 production WSS、NSD 或配对在当前网络上通过；旧的同网段只读成功记录仍只代表它记录的原时刻，不被本节追溯性否定。
- **清理与范围：**Mac Host 最终停止，Aggregate Debug 进程退出，端口 `47321` 无 listener。Android 普通 Debug 包保留安装但已 force-stop，手机回到 Launcher；ADB reverse 为空。本轮未启动 testnode、未做无障碍/TalkBack 测试、未创建新配对 grant，也没有删除或修改既有 grant。
- **后续条件：**需要在两端同一可互通局域网时重新读取接口地址与路由，再生成新邀请，依次复验 TCP、NSD/WSS、Mac 人工审批以及仅 `host.hello` 和只读 `connection.list`。当前不能仅凭用户反馈或历史同网段结果推定网络已经一致。

## 2026-11-23 当前 HEAD A5.5 隔离真机业务夹具复验

- **命令与结果：**在仓库 HEAD `bf1667008a8b04b5e2a87c7e10750761d50f879a` 执行 `python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360`，退出码 0。runner 报告 `Mac loopback Host fixture: PASS`、`Android physical Keystore + WSS setup flow: PASS`。设备为 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页。
- **隔离业务覆盖：**使用 Android 实体 Keystore 完成隔离 Host 配对；网易云向导检测、测试、保存、重复保存拒绝与草稿丢弃；Host 普通 CLI 与 HTTP/stdio MCP 的资源、提示和工具调用；未授权/未确认调用拒绝及隔离授权后的确认调用；假网易云播放状态与登录终端失败路径；TUI PTY 输入和 96×32 尺寸同步；Host 断开时连接转不可用、身份轮换清除本地 Host 记录、新身份配对，以及 abrupt TCP drop 后自动恢复和显式断开/重连。密钥未出现在 Host 元数据中。
- **传输和清理：**夹具通过 USB ADB reverse 连接 Mac loopback WSS，使用临时证书、HOME、MacRuntime 数据及假 Node/npm/mpv/ncm-cli/MCP 服务。当前真实网络仍为 Mac `192.168.10.239/24`、手机 `192.168.8.7/24`，不同子网；本项不代表 production LAN/NSD 或 production Host 验收。运行后 `.integration`/测试包已卸载，普通 `io.github.guog962464.aggregate` 保留，ADB reverse 为空，Mac `47321/47322` 无 listener，手机回到 HONOR Launcher；没有启动 NodeProbe/testnode、生产 Host 或真实账号。
- **结论边界：**刷新当前 HEAD 的隔离 CLI/TUI/MCP/向导和断线恢复真机证据；不证明真实 Host 业务、真实账号/播放、Wi‑Fi/路由掉线、正式签名或 16 KB 设备运行通过。A5.5 仍开放；无障碍/TalkBack 专项按用户要求排除。

## 2026-11-23 用户反馈网络一致后的实时预检

- **地址与路由：**复读时 Android LGE AN10 的 `wlan0` 是 `192.168.31.136/24`，SSID `ws-5g`，默认网关 `192.168.31.1`；Mac `en0` 仍显示 `192.168.8.4/24`，`networksetup` 报 Wi-Fi 未关联。Mac 到手机地址走 `192.168.8.1` 默认路由，手机到 Mac 地址走 `192.168.31.1` 默认路由，两端不在同一 `/24`。
- **可达性与 Host 状态：**Mac 对手机地址的 ICMP 探测无回复；手机到 `192.168.8.4:47321` 的 TCP 探测超时。Mac `47321`、`47322` 均无监听。本轮未启动 Host、未生成邀请、未配对或调用 RPC，也未修改任何授权。
- **结论：**尽管用户反馈网络已一致，这次实时地址和路由读数仍显示跨网段且直连不可达；因此不能把此前 LAN 通过结果当作当前网络状态，也不能记录本轮 production LAN 验收通过。待 Mac/手机当前地址实际进入可互通网络后再按已授权的只读范围复验。没有启动 testnode、NodeProbe 或无障碍测试。

## 2026-11-23 最新网络反馈后的实时复核（16:38 Asia/Shanghai）

- **地址与接口：**收到最新网络状态反馈后重新读取。LGE AN10 `wlan0=192.168.31.136/24`，SSID `ws-5g`，网关 `192.168.31.1`；Mac `en0=192.168.8.4/24`，`networksetup -getairportnetwork en0` 报告 Wi-Fi 未关联，Mac 到手机地址走 `192.168.8.1` 默认路由。两端当前不在同一 `/24`。
- **连通性与 Host：**Mac 到 `192.168.31.136` 的 3 次 ICMP 探测均无回复，`47321/TCP` 连接超时；Mac 本机没有 `47321` listener。没有改动网络设置，也没有启动 Host、生成邀请、发起配对或调用 RPC。
- **结论：**按当前系统接口和路由回读，网络尚未一致或可直连；本次不构成 production LAN/NSD/配对验收。待实际连通后，继续沿用已授权的最小只读范围复验；没有启动 testnode、NodeProbe 或无障碍测试。

## 2026-11-23 16:50 Asia/Shanghai 当前 LAN 复读

- **接口与地址：**Mac 全部硬件端口中仅 Wi-Fi `en0` 配置 IPv4 `192.168.8.4/24`，路由器 `192.168.8.1`；`networksetup -getairportnetwork en0` 报告未关联。LGE AN10 `wlan0=192.168.31.136/24`，SSID `ws-5g`，网关 `192.168.31.1`。两端仍不在同一 `/24`，Mac 路由到手机目标使用 `192.168.8.1` 默认路由。
- **连通性：**Mac 到手机的两次 ICMP 探测及 `47321/TCP` 探测均超时。本轮未改变任一端网络、启动 Host、生成邀请、配对或调用 RPC。
- **结论：**当前 production LAN 不可达，本次不增加 Host/NSD/RPC 验收证据。无 testnode、NodeProbe 或无障碍测试。

## 2026-11-23 17:04 Asia/Shanghai 网络地址变化后的复核

- **接口与地址：**Mac `en0=192.168.10.239/24`，路由器 `192.168.10.1`，接口显示 `status: active`；`networksetup -getairportnetwork en0` 仍报告未关联 AirPort 网络。LGE AN10 `wlan0=192.168.31.136/24`，手机路由表显示其本地 `/24` 路由。两端地址仍不同子网，Mac 到手机目标走 `192.168.10.1` 默认路由。
- **连通性与 Host：**Mac 到手机的两次 ICMP 探测和 `47321/TCP` 均超时；Mac `47321` 无 listener。本轮没有修改网络、启动 Host、生成邀请、配对或调用 RPC。
- **结论：**Mac 地址变化后 direct LAN 仍不可达；本轮不构成 NSD、配对或 RPC 通过证据。没有运行 testnode、NodeProbe 或无障碍测试。

## 2026-11-23 同网段 TCP 复验与配对中断

- **同网段直连：**17:25 左右重新读取到 Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`。Mac Host 绑定 `192.168.8.4:47321`；手机 ping 2/2 成功，Android `toybox nc -z -w 5 192.168.8.4 47321` 退出码 0。该观察证明当时 ICMP 与 TCP 直连可达，不单独证明 NSD、WSS 配对或 RPC。
- **邀请与界面：**通过普通包名 Aggregate 设置页输入过一条短时邀请，但没有点击“请求配对”，也没有生成待审批设备或更改授权。后续新邀请在输入框读回时不是有效 JSON，字段已清空；邀请内容未写入记录。
- **网络与连接中断：**约 18:03 Mac `en0` 已变为 `192.168.10.239/24`，Android ADB transport 随后消失。18:09 再读 Mac 仍为 `192.168.10.239/24`；`adb devices -l` 与 `adb mdns services` 均无设备，`system_profiler SPUSBDataType` 未发现 Android USB 设备，因此此时无法读取手机地址或确认用户所述网络是否已一致。
- **清理与范围：**Mac Host 已停止，`47321/47322` 均无 listener；本次没有提交配对、批准设备、修改 grant 或调用 `host.hello` / `connection.list`。手机前台及后续地址因 ADB 断开而未知；没有启动 testnode、NodeProbe 或无障碍测试。
- **结论：**同网段 TCP 可达已在 17:25 的地址组合上通过；之后网络地址变化且设备连接丢失，当前生产 NSD/WSS、配对与只读 RPC 尚未完成。旧的同网段成功证据仅适用于当时，不外推到当前状态。

## 2026-11-23 最新网络反馈后的 ADB 实时复核（18:33 Asia/Shanghai）

- **设备和地址：**USB ADB 已重新枚举 LGE AN10（Android 15 / API 35 / arm64 / 4 KB 页），设备 ID `AEMN022427001360`。手机 `wlan0=192.168.8.7/24`，SSID 为“我没网”，Wi-Fi policy table 1026 的默认路由为 `192.168.8.1`。Mac `en0=192.168.10.239/24`，默认路由为 `192.168.10.1`；`networksetup -getairportnetwork en0` 报告未关联 AirPort 网络。两端不在同一 `/24`。
- **可达性：**从手机到 Mac `192.168.10.239` 的 ICMP 2/2 无响应；`47321/TCP` 探针超时，且 Mac 当时没有 `47321` listener。故当前网络一致/直连可达尚未得到系统读数支持。此 TCP 探针因 Host 未监听，不单独作为 Host 服务失败证据。
- **前台和范围：**`topResumedActivity` 仍是用户项目 `com.cbdn.news/...MainActivity`；Aggregate 普通包 `io.github.guog962464.aggregate` / versionName `0.3.7` 仍安装。本轮没有切换手机前台、没有启动 Mac Host、生成邀请、提交配对、批准/撤销 grant 或调用 RPC；也没有更改网络设置、启动 testnode 或运行无障碍测试。
- **结论：**本轮仅完成地址、策略路由、连通性和前台状态读回；A5.4 production LAN/NSD/WSS 配对与只读 RPC、A5.5 production 业务验收继续开放。待地址/路由实际可达后再沿用已授权的只读 Host 验收范围。

## 2026-11-23 Release Host 启动与 Keychain 复核（19:02 Asia/Shanghai）

- **构建与入口：**在当前 checkout `c0860180029e2d9a8942a64de39cf4e476097083` 执行 `flutter build macos --release --no-pub`，构建成功（52.4 MB）。本地 `pubspec.lock` 当时有用户未提交改动，`objective_c` 为 9.6.4，而 HEAD 锁定 9.6.3；因此这次 Release 运行不作为干净锁文件基线的最终验收。`app/lib` 没有未提交源码改动。
- **Host 启动与钥匙串：**从该 Release 正式入口的“设置 → Mac Host”启动，触发登录钥匙串对 `io.github.guog962464.aggregate.host.tls.v1` 的访问提示。使用用户已提供的密码并尝试“始终允许”后，系统提示仍然保留；无法确认该次 Keychain ACL 是否改变，也不能据此判断密码错误。为结束卡住的启动请求，取消了当前钥匙串访问；App 随后显示“启动失败”。
- **网络与服务：**LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页 `wlan0=192.168.8.7/24`（SSID“我没网”），Mac `en0=192.168.10.239/24`、默认网关 `192.168.10.1`；`networksetup -getairportnetwork en0` 显示 Mac 未关联 AirPort 网络。两端不在同一 `/24`；Mac→手机和手机→Mac 的 ICMP 探测各丢失 2/2。Host 未启动，`47321/47322` 均无 listener，故本轮没有有效的 Host TCP、NSD 或 WSS 检查。
- **清理与范围：**Mac Release Aggregate 已退出；没有生成邀请、提交配对、修改 grant、调用 `host.hello`/`connection.list` 或其他 RPC。没有切换 Android 前台、启动 testnode/NodeProbe、改动网络设置或运行无障碍测试。A5.4/A5.5 继续开放；既有同网段成功记录仅适用于其记录的地址与时间。
- **结论：**用户反馈网络已一致，但本次系统地址仍显示跨子网；本地 Host 启动又受 Keychain 授权提示阻断。本轮没有新增 production LAN/配对/RPC 通过证据。

## 2026-11-23 A5.4 Mac Host TLS identity isolated integration rerun (19:17 Asia/Shanghai)

- **基线与命令：**在仓库 HEAD `4b62b282fa1f0ed6689337735f212d249f665050` 执行 `flutter test --no-pub integration_test/macos_host_tls_identity_test.dart -d macos --dart-define=aggregateMacKeychainIsolated=true`，退出码 0，1 项通过。Flutter 输出 `Failed to foreground app; open returned 1` 提示，但已构建 macOS app、实际运行该用例并返回全绿。
- **Keychain 隔离：**测试期间创建临时随机密码 Keychain，并临时将其设为唯一用户搜索项和默认 Keychain；退出后原搜索列表与默认 Keychain 均逐项读回一致，临时 Keychain 已删除。未将登录 Keychain 纳入搜索列表或默认项，也未触发登录 Keychain 提示。
- **覆盖与结果：**Mac 原生 Host TLS 身份创建、重复读取稳定、轮换后 Host ID/证书指纹变化及稳定回读；证书 SHA-256 pin 的本地 WSS 回环；有效/篡改配对签名校验；临时 Keychain pairing grant 写入、读回并恢复前态，均通过。
- **边界：**这是当前 HEAD 上的 macOS 原生 Keychain/WSS 集成用例，不是本轮 production Host 启停、Android LAN/NSD 配对或 RPC 验收；此前 Release Host 的登录 Keychain ACL 提示状态仍未知。命令使用 `--no-pub`，当前工作树根 `pubspec.lock` SHA-256 为 `9cb893d677146b21667d4137117378b0db159e67927bf87942656d49b3658500`；未执行依赖解析，也未改源码。

## 2026-11-23 用户再次反馈网络一致后的只读连通性复核（19:38 Asia/Shanghai）

- **实时网络：**Mac `en0=192.168.10.239/24`，默认路由经 `192.168.10.1`；`networksetup -getairportnetwork en0` 报告未关联 Wi-Fi。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页 `wlan0=192.168.8.7/24`，Android policy table 1026 将 Mac 地址路由到 `192.168.8.1`。两端仍属于不同 `/24`，不是同一二层网段。
- **可达性：**Mac→手机及手机→Mac 的 ICMP 各丢失 2/2。为区分 ICMP 过滤和 TCP 路径，Mac 临时在 `192.168.10.239:47321` 绑定一次性诊断 listener；手机 `toybox nc -w 3 -n 192.168.10.239 47321` 超时，listener 20 秒后 accept 超时退出。临时探针结束后 `47321/47322` 均无监听。该结果表明当前跨网段 TCP 路径不可达；不构成 Host/WSS 服务测试。
- **动作与范围：**本轮未启动 production Host（避免重复触发已记录的登录 Keychain ACL 提示），未切换 Android 前台，未生成邀请、提交配对、批准/撤销 grant 或调用 RPC；未改网络设置，也未启动 testnode/NodeProbe 或运行无障碍测试。
- **结论：**用户报告网络一致，但本次系统地址、路由及 TCP 探针仍不支持直连。此前同网段的 TCP、NSD、WSS 及只读 RPC 通过记录保留为当时有效的历史结果；当前 A5.4 production 直连链路仍未复验。

## 2026-11-23 A5 路由与过滤状态续核（19:57 Asia/Shanghai）

- **实时地址与路由：**Mac `en0=192.168.10.239/24`、默认网关 `192.168.10.1`；LGE AN10 `wlan0=192.168.8.7/24`、Android policy table 1026 默认经 `192.168.8.1`。Mac 到手机的系统路由也经 Mac 默认网关。双方有路由表项，但仍不同 `/24`。
- **过滤与可达性：**macOS Application Firewall 报告 disabled、block-all disabled、stealth mode off；`pfctl -s info` 返回 `/dev/pf: Permission denied`，PF 状态未知。Mac→手机和手机→Mac ICMP 各丢失 2/2。系统 Python 在 Mac `192.168.10.239:47321` 监听一次性 TCP 探针，Android `toybox nc -w 3 -n` 超时，listener 25 秒后 accept 超时退出。该读数确认当前端到端探针不可达，无法定位是否由 PF、路由设备或其他策略造成。
- **范围与结论：**临时 listener 清理后 `47321/47322` 均无监听；未启动 production Host、未切换手机前台、未生成邀请、配对、改 grant 或调用 RPC，未改网络配置。A5 当前直连链路仍开放，历史同网段 WSS/RPC 结果不外推到当前网络。

## 2026-11-23 同网段直连配对与只读 RPC 复验（21:24 Asia/Shanghai）

- **设备与网络：**LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`；Mac `en0=192.168.8.4/24`，手机 `wlan0=192.168.8.7/24`，均属 `192.168.8.0/24`。Android 到 Mac 的路由选择 `wlan0`。Host 运行期间邀请中的 endpoint 为 `wss://192.168.8.4:47321/host`；停止 Host 后 ping 2/2 成功，`47321/47322` 均无监听。
- **隔离配对与 RPC：**使用当前 Aggregate Host Debug app 和 Android `.integration` Debug 包。Mac UI 与 Android runner 确认码一致（`084241`）；Mac 只批准“读取连接”，grant scope 为 `readConnections`。Android 完成 WSS challenge 认证并通过 `host.hello`，随后只调用 `connection.list`，返回 1 条远程 CLI 连接，状态为 `unavailable`。本次没有调用 `capability.search`、setup、CLI/TUI/MCP、账号、终端、播放或写入 RPC；没有走 Bonjour/NSD discovery。
- **隔离 runner 修复：**首次临时 runner 命令未传 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true`，构建并更新了普通 applicationId Debug 包；由于该包没有验收 Host 记录，断言在请求配对或 RPC 前失败。随后从当前 checkout 重建普通 Debug APK 并用 `adb install -r` 恢复；未卸载或清除普通包数据，Package Manager `firstInstallTime` 保持不变。通过隔离 Gradle 属性及 `--no-uninstall` 重跑后，验收使用 `.integration` 包，临时 runner 和源码随后删除。
- **清理：**Mac 侧撤销本轮只读 grant、停止 Host、确认端口无 listener；用户原登录 Keychain 的默认项与搜索列表恢复为原值，临时 Keychain 已删除。手机卸载 `.integration` 包并回到 Launcher；普通 `io.github.guog962464.aggregate` 包仍安装，ADB reverse 列表为空。没有启动 NodeProbe/testnode，也没有运行无障碍/TalkBack 测试。
- **结论边界：**补足当前同网段直接 LAN/WSS 配对与最小只读 RPC 证据，不新增 Bonjour/NSD 证据，也不覆盖签名 Release 主界面、production 业务 RPC、真实账号/播放或 16 KB 系统运行。A5.5 业务闭环、A3.6 发行/许可门槛和 16 KB 真机仍开放。此前跨网段失败记录仍作为当时观察保留；本节更新当前网络状态。

## 2026-11-23 用户确认网络一致后的现场复读（22:05 Asia/Shanghai）

- **网络与设备：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`，均属 `192.168.8.0/24`。Mac `networksetup -getairportnetwork en0` 仍报告未关联 AirPort 网络，但两端地址均已配置；Mac→手机与手机→Mac 的 ICMP 各 2/2 成功。手机为 Android 15/API 35/arm64，`PAGE_SIZE=4096`。
- **服务状态：**`47321/47322` 均无监听；Aggregate Debug 与 PID 16829 的 macOS `SecurityAgent` 进程仍存在。本轮没有操作该系统授权界面，没有启动 Host、生成邀请、配对或调用 RPC。因此这次只确认网络恢复可达，不新增 production WSS/配对/RPC 验收；此前 21:24 的同网段隔离配对与只读 RPC 记录仍按其原有范围有效。

## 2026-11-23 同网段 Host 端口 TCP 探针（22:09 Asia/Shanghai）

- Mac 在 `192.168.8.4:47321` 开启一次性诊断 listener 后，LGE AN10 通过 `toybox nc` 从 `192.168.8.7` 建立 TCP 连接并发送 10 字节；listener 收到数据并返回 `ok` 后正常退出。
- 探针后 `47321/47322` 无 listener、ADB reverse 列表为空，手机仍在 Launcher。该结果确认当前同网段 TCP 路径可达，不覆盖 production Host、TLS/WSS、配对授权或 RPC；SecurityAgent 授权界面未操作。

## 2026-11-23 普通包名 Debug 身份轮换与应用恢复（22:18–22:22 Asia/Shanghai）

- **真机验收：**LGE AN10 / Android 15 / API 35 / arm64 / 4 KB，普通 applicationId `io.github.guog962464.aggregate`、Debug `versionCode=8` / `versionName=0.3.7`。卸载前只读检查显示 app `filesDir` 仅有 `profileInstalled`，没有 `hosts.json`/`connections.json`；身份 SharedPreferences 的活动别名是 `aggregate.host.device.p256.v1`。临时集成用例通过真实 `AndroidHostManager`、`AndroidRuntimeStore` 和 `AndroidHostDeviceIdentity` 执行 `rotateDeviceIdentity()`：原/新 device ID 与公钥不同，`localHostRecordsCleared=true`，新身份回读稳定，轮换前后 ECDSA 签名均成功，Host 列表为空。用例 1 项通过，测试源文件随后删除。
- **测试清理副作用与恢复：**Flutter 集成测试退出时卸载了普通包，Android 会随卸载清除应用私有数据和 Keystore。卸载前未发现保存的 Host/连接 JSON；此前 SharedPreferences 还包含插件配置和 Keystore 活动别名，但无法恢复已删除的私钥，也不能据此断言所有私有数据均无内容。随后用当前源码普通 Debug APK 重装（SHA-256 `52808bf745fbed7f29e75ae9bad5cb399475697ec39f6c6d27a087e7dd750db3`），安装成功；冷启动 `Status: ok`、`LaunchState: COLD`，无相关崩溃日志，ADB reverse 为空，手机已回到 Launcher。当前普通包为新安装状态，旧身份和任何未备份私有状态已重置。
- **范围：**这项证明普通包名下 Android Manager→Android Keystore 的真实身份轮换和新密钥签名；没有生产 Host、配对、NSD 或 RPC。A5.4 的正式签名 Release、签名升级、Keychain 生产 Host 启动与 16 KB 真机仍开放。未启动 NodeProbe/testnode，未做无障碍测试。

## 2026-11-23 同网段 production Host 重试（22:28 Asia/Shanghai）

- **网络：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`；手机到 Mac ICMP 2/2 成功，ADB reverse 为空。
- **Host 状态：**在 Aggregate 设置页点击“启动 Host”后，UI 保持“正在启动”；进程 `SecurityAgent` PID 19955 出现，端口 `47321/47322` 均未监听。未与系统授权窗口交互、未绕过它；本次没有生成邀请、配对、批准授权或调用 RPC。此前同网段 TCP 探针只证明网络层可达。
- **结论：**用户已授权启动 Host 并限于只读配对/RPC，但当前启动仍停在 Keychain 系统授权流程；本节不记为 Host/WSS 或 production RPC 验收。此前 21:24 的只读链路证据仍按原样本和时间保留。

## 2026-11-23 用户再次确认网络一致后的 Keychain 授权复核（22:44 Asia/Shanghai）

- **网络：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`，同属 `192.168.8.0/24`；手机到 Mac ICMP 2/2 成功，ADB reverse 为空。设备仍为 Android 15/API 35/arm64/4 KB 页。
- **授权尝试：**Aggregate Host 启动继续触发 macOS 登录钥匙串对 `io.github.guog962464.aggregate.host.tls.v1` 的访问提示。按用户先前授权，在安全输入框中使用其提供的密码并尝试“始终允许”，但提示仍未关闭，无法确认密码是否被系统接受或 Keychain ACL 是否发生变化。为结束悬挂请求，点击“拒绝”关闭提示；未尝试通过命令行、脚本或其他途径绕过系统授权。
- **Host 状态与范围：**提示关闭后 Aggregate UI 回到“启动 Host”待机态；`SecurityAgent` 进程仍存在，但 Host 端口 `47321/47322` 均无 listener。未生成邀请、提交配对、修改 grant 或调用 RPC；没有切换手机前台、启动 NodeProbe/testnode 或运行无障碍测试。
- **结论：**当前同网段网络和 ICMP 可达已复核，但登录钥匙串授权没有完成，生产 Host/WSS/配对/只读 RPC 未通过本轮验收。此前 21:24 隔离包 WSS 与 `host.hello`/`connection.list` 结果只适用于该次测试签名 Debug/4 KB 环境，仍按历史范围保留。

## 2026-11-23 A5 Host Keychain 源码与签名诊断（22:52 Asia/Shanghai）

- **实现与运行身份：**正在运行的 Debug bundle `app/build/macos/Build/Products/Debug/Aggregate.app` 显示为 ad-hoc 签名，没有 TeamIdentifier。当前 `HostTlsIdentityChannel` 将 `loadOrCreate`/`rotate` 放到专用 `identityQueue`，`SecItemCopyMatching` 读取私钥/通用密码项目；代码未显式配置 `kSecAttrAccess` 或 `kSecAttrAccessControl`，并把多类 Keychain 错误折叠成 `identity_failure`。当前观察不支持 Flutter 主线程被 Keychain 同步调用直接阻塞的判断。
- **日志与归因：**本次重试后的最近 10 分钟 `securityd` 查询没有返回可定位本次请求的 ACL 记录。2026-11-19 的一次签名 Debug 副本复核曾记录同一 service 的 `ObjectAcl REJECTS access using ACL`，但属于不同运行与构建身份。结合当前 ad-hoc Debug 签名，这支持“Keychain 项目 ACL 与当前应用签名身份不匹配”作为可能原因；不能证明本次 ACL 拒绝，也不能判断用户提供的密码错误。
- **处置：**没有更改 TLS identity、Keychain 项目/ACL、签名配置或源码。需要先得到一次已完成的系统钥匙串授权，才能继续验证启动；本轮不把 UI 弹窗或历史 ACL 日志当成 Host 成功证据。

## 2026-11-23 A5 网络与 Host 当前态复核（23:00 Asia/Shanghai）

- **网络：**Mac Wi‑Fi `192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`，手机到 Mac ping 2/2 成功；设备仍是 Android 15/API 35/arm64/4 KB 页，ADB reverse 为空。
- **Host 当前态：**Aggregate 设置页回到“启动 Host”；`47321/47322` 均无 listener，之前的 `SecurityAgent` PID 19955 已退出。此次只读回状态，没有再次启动 Host；当前没有钥匙串提示，也没有产生邀请、配对、grant 变更或 RPC。
- **结论：**网络连通性保持正常；钥匙串授权没有成功完成，生产 Host 尚未启动。此前 21:24 的隔离测试签名 WSS 与只读 RPC 仍是最近一次配对/RPC 证据，不扩展为本次 production 验收。

## 2026-11-23 A5 同网段后重试 Host 启动（23:06 Asia/Shanghai）

- **网络：**重新读取 Mac Wi‑Fi `192.168.8.4/24` 与 LGE AN10 `wlan0=192.168.8.7/24`；Android 15/API 35/arm64，`PAGE_SIZE=4096`。网络仍一致。
- **Host 尝试：**从 Aggregate 设置点击“启动 Host”。SecurityAgent 弹出导出 Host TLS 私钥的登录钥匙串请求；在安全输入框填入用户此前提供的钥匙串凭据，并依次尝试“始终允许”和“允许”，窗口仍未关闭。为解除挂起请求，最后选择“拒绝”；SecurityAgent 随后隐藏，Aggregate 回到“启动 Host”，`47321/47322` 均无 listener。
- **结论与边界：**本轮没有生产 WSS、配对、邀请、grant 变更或 RPC。不能据此判断凭据是否有效或 Keychain ACL 的根因；生产 Host 验收继续受钥匙串访问阻塞。手机保持在 Aggregate 前台，未启动 testnode，也未做无障碍测试。

## 2026-11-23 A5 Host 私钥导出路径与签名复核（23:13 Asia/Shanghai）

- **签名配置：**对 Debug、Profile、Release 的现有 `Aggregate.app` 执行 `codesign -dv --verbose=4`，三者均为 ad-hoc 签名、没有 TeamIdentifier；`app/macos/Runner.xcodeproj/project.pbxproj` 三个配置均显式设 `CODE_SIGN_IDENTITY = "-"`。
- **Keychain 调用路径：**`HostTlsIdentityChannel` 用 `SecItemCopyMatching` 取出 `SecKey`，随后经 `SecKeyCopyExternalRepresentation` 导出私钥，并构造成 PEM 返回给 Flutter channel。当前弹窗措辞是从钥匙串导出 Host 私钥，与该源码路径相符；这说明请求发生在哪个操作上，但不证明其失败根因。凭据接受情况、ACL 状态以及失败创建后的 Keychain 项是否已清理由本轮检查无法确认。未执行身份轮换、Keychain 检索/清理或签名变更。
- **再次尝试与状态：**在用户已授权的只读 Host 验收范围内再次启动；将此前提供的凭据填入安全输入框并选择“始终允许”，提示仍在，随后拒绝以结束挂起请求。SecurityAgent 隐藏，Host UI 回到“启动 Host”，`47321/47322` 无 listener。Mac `192.168.8.4/24` 与 Android `192.168.8.7/24` 双向 ping 均 2/2，手机是 Android 15/API 35/arm64/4 KB，仍停留在 Aggregate 前台。
- **结论与边界：**网络一致与双向连通已复核；生产 Host 仍未启动，无 WSS、配对、邀请、grant 变更或 RPC。三种 bundle 均 ad-hoc 是可复现事实，Keychain/签名之间的因果关系仍属未证实假设。没有启动 testnode 或进行无障碍测试。

## 2026-11-23 A5 临时 Apple Development 签名副本复验（23:27 Asia/Shanghai）

- **临时签名：**本机 `security find-identity -v -p codesigning` 可用身份中有 Apple Development 身份，未发现 Developer ID Application/Apple Distribution。将当前 Debug bundle 复制到 `/tmp`，仅为副本 root bundle 使用该身份签名并保留 Debug entitlements；`codesign --verify --deep --strict` 通过，bundle identifier 保持不变且签名包含 TeamIdentifier。源 bundle、Xcode 配置和仓库均未修改。
- **Host/Keychain：**从独立签名副本启动 Host 后，仍出现同一登录钥匙串“导出密钥”提示。输入用户此前提供的凭据并尝试“始终允许”与“允许”后提示仍然存在；为解除挂起，拒绝当前请求。签名副本的 UI 回到“启动 Host”，`47321/47322` 无 listener。随后关闭该窗口并删除仅本轮创建的临时 app 副本。
- **当前设备态与结论：**Mac Wi‑Fi `192.168.8.4/24`，Android `192.168.8.7/24`，双向 ping 2/2；手机仍在 Aggregate 前台，Android 15/API 35/arm64/4 KB。稳定 TeamIdentifier 的临时副本也出现 Keychain 提示，因此 ad-hoc 签名并非已证实的唯一原因；凭据是否被系统接受、ACL 是否变化以及失败创建后的候选 Keychain 项状态仍未知。没有 production WSS、配对、邀请、grant 变更或 RPC，也没有执行身份轮换、Keychain 检索/清理、testnode 或无障碍测试。

## 2026-11-23 A5 同网段 Host 重试与 Keychain 候选项只读检查（23:32–23:41 Asia/Shanghai）

- **网络与设备：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`；双向 ping 均 2/2。手机保持在普通 Aggregate `MainActivity` 前台，ADB reverse 为空。
- **Host/授权：**从 Aggregate Debug 设置再次点击“启动 Host”；SecurityAgent 显示登录钥匙串私钥导出提示。按用户先前授权将凭据填入安全字段并尝试“始终允许”及“允许”，提示仍留在前台，不能确认系统是否接受凭据或写入 ACL；随后点“拒绝”结束挂起。Aggregate 回到“启动 Host”，`47321/47322` 无 listener。无邀请、配对、grant 变更或 RPC。
- **只读 Keychain 元数据：**对登录钥匙串执行元数据计数，发现 3 条匹配 Host TLS tag 前缀的密钥记录，其中 2 条 tag 含 `.candidate.`。未读取密钥数据或导出私钥，也没有修改、删除或轮换 Keychain 项。当前源码每次创建使用随机 candidate UUID，并在失败时 best-effort 删除；这些现存 candidate 与该失败清理路径相符，但无法证明它们由哪次运行创建、哪条是活动密钥或它们是否造成当前提示。最近 10 分钟的 `securityd` 日志过滤未返回可定位条目。
- **当前结论：**同网段和双向 IP 可达已确认，生产 Host 仍卡在系统 Keychain 私钥导出授权，未达到 A5 production WSS/配对/只读 RPC 验收。Apple 文档说明 macOS Keychain ACL 按项目和操作授权应用，选择“始终允许”会把应用加入对应 ACL 的可信应用列表（[Access Control Lists](https://developer.apple.com/documentation/security/access-control-lists)）；当前授权状态与候选项目归属仍未知。未执行 Keychain 清理、身份轮换或绕过系统授权。
- **范围：**本次只确认同网段、双向 ping、Host 提示/退出状态和 Keychain 密钥记录元数据；不新增 NSD、WSS、配对或 RPC 通过证据。此前隔离包的 `host.hello` 与只读 `connection.list` 仍只适用于其原测试范围。无 NodeProbe/testnode 或无障碍测试。

## 2026-11-23 A5 同网段连通性现场复核（23:58 Asia/Shanghai）

- **网络：**Mac Wi-Fi 接口 `en0=192.168.8.4/24`，路由到手机地址 `192.168.8.7` 直接走 `en0` 且 ARP 邻居解析成功；Mac 到 LGE AN10 和手机到 Mac 的 ICMP 均为 2/2。手机 `wlan0=192.168.8.7/24`，Android 15/API 35/arm64/4 KB 页，普通 Aggregate `MainActivity` 处于 resumed 前台。`networksetup -getairportnetwork en0` 报告未关联 AirPort 网络，因此只能确认同网段和双向 IP 可达，不能确认 SSID/AP 关联。
- **Host 与范围：**Host 端口 `47321/47322` 均无 listener。本轮没有再次启动 Host，因为最近同网段尝试仍卡在 Keychain 私钥导出授权，期间没有 Keychain/签名状态变化。没有邀请、配对、grant 变更、WSS 或 RPC；未进入 NodeProbe/testnode，也未运行无障碍测试。
- **结论：**用户确认的网络一致性已由双向 ping 与直接路由复核；此项不代表 production Host、NSD、配对或 RPC 验收。A5 production 路径继续受 Keychain 授权阻塞。

## 2026-11-24 A5 同网段 production Host Keychain 诊断复核（00:07–00:12 Asia/Shanghai）

- **网络与设备：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`，Mac→手机和手机→Mac ICMP 各 2/2。Android 15/API 35/arm64，`PAGE_SIZE=4096`。`networksetup -getairportnetwork en0` 仍报告未关联 AirPort 网络；本项确认同网段地址及双向 IP 可达，不确认 SSID/AP 关联。
- **诊断改动：**`HostTlsIdentityChannel.swift` 增加只记录调用方法、Keychain 操作名及 OSStatus/NSError domain/code 的脱敏日志，不记录密码、密钥、PEM 或错误描述。`flutter build macos --debug --no-pub` 通过，`git diff --check` 通过；此次没有运行测试。
- **现场结果：**00:07:29 `securityd` 为 Debug Aggregate PID 25563 显示 `io.github.guog962464.aggregate.host.tls.v1` 登录钥匙串提示；该实例随后显示 Host 启动失败。00:11:59，普通运行实例 PID 10715 再次进入私钥读取/导出路径，`securityd` 为其记录新的 Keychain 提示；Aggregate UI 仍显示“正在启动”。本轮没有在该系统提示中输入密码或批准访问，也没有修改 Keychain 项、ACL 或签名身份。应用层没有观察到可用 OSStatus 日志，故失败状态码仍未知。
- **Host 验收边界：**现场检查时 `47321/47322` 均无 listener；没有 production WSS、邀请、配对、grant 变更或 RPC。网络恢复不改变 Keychain 授权未完成的状态，本项不记为 production Host 通过。未切换 Android 前台、启动 NodeProbe/testnode 或运行无障碍测试。

## 2026-11-24 用户确认网络一致后的现场回读（00:32 Asia/Shanghai）

- **网络：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`；Mac 到手机、手机到 Mac 的 ICMP 各 2/2。Mac 到 `192.168.8.7` 的路由直连 `en0`，ARP 已解析。Android 仍为 Android 15/API 35/arm64、4 KB 页，普通 Aggregate `MainActivity` 处于前台；未切换或重启手机应用。
- **Host：**只回读 TCP `47321/47322` 监听状态，均无 listener。本轮没有再次启动 Host，也没有操作 macOS SecurityAgent/Keychain 授权提示；上一轮 Keychain 授权结果和 OSStatus 仍未知。没有 production WSS、NSD、邀请、配对、grant 变更或 RPC。
- **范围：**此次仅确认同网段和双向 IP 可达，不确认 Wi‑Fi SSID/AP 关联，也不构成 production Host 验收。未启动 NodeProbe/testnode，未运行无障碍测试。


## 2026-11-24 同网段恢复后的现场复核（01:00–01:01 Asia/Shanghai）

- **网络：**Mac en0 为 192.168.8.4/24，LGE AN10 wlan0 为 192.168.8.7/24；Mac 到手机经 en0 直连，手机到 Mac 与 Mac 到手机 ICMP 各 2/2，无丢包。设备仍为 Android 15/API 35/arm64/4 KB 页。
- **Host：**TCP 47321/47322 均无 listener；ADB reverse 列表为空。Aggregate Debug 设置页仍显示 Host“正在启动”。本轮只读取界面状态和网络/端口，没有再次触发启动，也没有操作 Keychain/SecurityAgent。Keychain 授权结果与 OSStatus 仍未知，没有 production WSS、NSD、邀请、配对或 RPC 证据。
- **范围：**网络路径已经恢复为同网段可达，但不能据此推断 Host 服务已启动。未进入 NodeProbe/testnode，也未运行无障碍测试。

## 2026-11-24 A5 Host Keychain 启动挂起堆栈与服务准备超时（01:15–01:18 Asia/Shanghai）

- **当前网络回读：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`，Mac→手机及手机→Mac ICMP 各 2/2；Host TCP `47321/47322` 均无 listener。Android 仍为 Android 15/API 35/arm64/4 KB 页。确认网络可达，不代表 production Host/WSS 已启动。
- **挂起定位：**对两个旧 Aggregate Debug 进程采样；PID 10715 堆栈停在 `HostTlsIdentityChannel.init → MacHostTlsIdentity.loadOrCreate/material → SecKeyCopyExternalRepresentation` 私钥导出路径，PID 25563 停在 `loadOrCreate → readSecret/queryKeychain → SecItemCopyMatching` Keychain 查询路径。对应 UI 仍显示 Host“正在启动”。样本证明这两个进程当时等待在 Security.framework Keychain 操作中；不判定密码有效性、ACL 根因或系统最终授权结果。
- **实现：**`HostWssTransport` 在加载身份、配对等服务阶段增加默认 30 秒 `preparationTimeout`，超时发生在端口绑定之前。`MacHostModule` 将此类传输启动异常回滚并发布 `failed/startupFailed`。超时后迟到的 Dart 服务加载结果不会继续进入配对初始化、地址发现或 listener 创建链；该 Future 超时机制不会取消已在执行的原生 Security.framework 调用，系统提示/调用仍可能继续，Keychain/ACL 状态未变更。
- **验证：**`flutter test --no-pub test/host_wss_transport_test.dart test/mac_host_module_test.dart` 通过（8 tests）；定向 `dart analyze lib/platform/macos/host/host_wss_transport.dart test/host_wss_transport_test.dart` 无问题；`git diff --check` 通过。全量 `flutter analyze --no-pub` 仅报告未改动的 `lib/features/settings/glass_theme_switch.dart` 第 311、317、323 行三条 warning。未重建或重启当前 macOS Aggregate 进程，因此新超时行为尚无现场 UI 观测。
- **验收边界：**本轮没有操作 SecurityAgent、输入凭据、修改/清理 Keychain/ACL、改变签名、启动生产 Host、WSS、NSD、配对或 RPC。端口仍无 listener；生产 Host 验收仍开放。未进入 NodeProbe/testnode，也未运行无障碍测试。

## 2026-11-24 A5 服务准备超时修复的 macOS 隔离构建（01:26 Asia/Shanghai）

- 在独立 detached worktree（源码提交 `618e0d78f187a822dcaf8b626cdd8a6ada9412ef`）中执行 `flutter build macos --debug --no-pub`，构建成功；产物主程序为 arm64 Mach-O。构建没有覆盖或启动用户当前工作区的 Aggregate app。该验证使用现有 workspace `.dart_tool` 配置并跳过依赖解析；产品源代码/Keychain 运行行为没有被启动验证。
- 编译输出包含 `mobile_scanner` 对 macOS 10.15 起弃用摄像头 API 的 Swift warning，以及 Xcode Flutter Assemble Run Script 每次构建执行的 warning；均不阻止本次构建。
- 本次不改变 Keychain、签名或 listener 状态；没有 SecurityAgent 操作、生产 Host/WSS/NSD/配对/RPC 或手机前台切换。构建成功只关闭该补丁的 macOS 编译验证，不关闭生产 Host 授权或 A5/A3.6/A8 其余门槛。

## 2026-11-24 A5 超时后的 Keychain 重试保护（01:30–01:33 Asia/Shanghai）

- **实现：**服务准备超时后保留原 Future 的挂起标记；在这条原生 Keychain 请求完成或失败前，后续 Host start 快速返回安全的 `transportFailure`，不再提交并行 Keychain 查询。原 Future 结束后解除标记，允许用户重试。若 Security.framework 永不返回，当前 app 生命周期内的重试会一直被阻止；Future timeout 仍不能取消原生调用。
- **验证：**Host WSS 与 Mac Host module 定向测试 8 项通过；超时测试确认首次仅调用一次 loader、挂起期重试不增加调用数、迟到结果不打开 listener，原 Future 完成后可成功重试并正常停止。定向 `dart analyze` 无问题。对含该保护的源码补丁，在 detached worktree 用 `flutter pub get --offline`（当前工作区锁定版本，锁文件比较无差异）后执行 `flutter build macos --debug --no-pub`，构建成功并生成 arm64 Mach-O。编译有 mobile_scanner 弃用 API 与 Flutter Assemble Run Script 警告。
- **边界：**隔离 app 未启动，未操作 SecurityAgent 或 Keychain，也没有生产 Host/WSS/NSD/配对/RPC。此次验证关闭超时重试保护的测试、分析与编译缺口，不证明实际 Keychain 授权或 production Host 可用。

## 2026-11-24 A5 当前 Debug 包现场验证服务超时与重试闸门

- **网络与设备：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`；路由经 `en0` 直连，双向 ICMP 各 2/2。设备为 Android 15/API 35/arm64/4 KB 页。Host TCP `47321/47322` 无 listener，ADB reverse 为空。
- **隔离构建：**在 detached worktree `/private/tmp/aggregate-a5-live-timeout` 的提交 `60aaacef77c3e204537ccb5a47c700ef68b3fd9c` 执行 `flutter pub get --offline`（`pubspec.lock` 无差异）和 `flutter build macos --debug --no-pub`，成功生成 arm64 Debug app。输出有 `mobile_scanner` 弃用 API 与 Flutter Assemble Run Script 警告。未在用户工作区重建或覆盖产物。
- **现场超时：**关闭两个仍显示 Host“正在启动”的旧 Debug app 实例后，从隔离构建启动新 app。设置页初始状态为“已停止”；点击“启动 Host”后，约 32 秒读到“启动失败”，并显示“Host 启动失败。请检查 Keychain、网络接口和本地网络权限后重试。”这与默认 30 秒服务准备超时的 UI 结果一致。不能由此判定 Keychain、网络接口或本地网络权限中的具体根因，也不能证明原生 Keychain 操作已取消。
- **当前进程堆栈：**对隔离 app PID 36629 取 2 秒样本，线程停在 `HostTlsIdentityChannel.init → MacHostTlsIdentity.loadOrCreate → readSecret(account:) → queryKeychain → SecItemCopyMatching`；源码中该路径读取 generic-password 项。调用尚未返回，故没有可记录的当前 OSStatus；该样本不能确认项目 ACL、用户凭据或 SecurityAgent 对话框的最终结果。它说明本次等待发生在身份记录读取阶段，早于私钥导出和 listener 绑定。
- **重试观察：**随后在失败态再点击一次，UI 在约 0.5 秒内仍返回启动失败，没有再经过服务准备等待期。这与挂起 Future 重试闸门的行为一致；单凭 UI 时间不足以证明原生层没有再次发起请求，定向单元测试仍是该性质的直接证据。
- **安全与验收边界：**系统进程 `SecurityAgent`（PID 25593）仍在，但本轮没有读取到授权提示内容。CUA 拒绝控制 `com.apple.SecurityAgent`，因此没有输入用户凭据或选择允许/始终允许，也没有修改 Keychain、ACL 或签名。Host 端口仍无 listener；没有 production WSS、NSD、邀请、配对或 RPC。未切换 Android 前台、进入 NodeProbe/testnode 或运行无障碍测试。Keychain 授权结果和 OSStatus 仍未知，A5 production Host 验收开放。

## 2026-11-24 A5 用户确认同网后的网络回读（02:23 Asia/Shanghai）

- **网络：**用户确认 Mac 与 Android 现处于同一网络。本次重新读取 Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`；Mac→手机、手机→Mac ping 各 2/2。`adb reverse --list` 为空。
- **Host 状态：**Mac TCP `47321/47322` 均无 listener。该回读确认网络路径可达，不表示 Host 服务已启动；本次未触发新的 Keychain 操作，也没有生产 WSS、Bonjour/NSD、配对或 RPC 证据。最近一次隔离 Debug 现场样本仍停在 active identity 通用密码 `SecItemCopyMatching`；OSStatus/授权结果未观察到。CUA 对 `com.apple.SecurityAgent` 的控制限制仍是现有验收边界。
- **范围：**没有修改 Keychain、ACL、签名或网络设置；未进行无障碍测试、NodeProbe/testnode 操作或 Android 应用清理。本节只更新网络和 listener 的当前观察；A5 production Host 与只读 RPC 验收仍开放。

## 2026-11-24 A5 当前跨网段回读（10:05 Asia/Shanghai）

- **网络现场：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.31.136/24`。Mac 到手机的路由走默认网关 `192.168.8.1`；Android 到 Mac 的路由走 `192.168.31.1`。双向 ICMP 均为 0/2，当前不能确认两端可直连。Android 仍通过 USB ADB 在线，系统为 Android 15/API 35/arm64/4 KB 页。
- **网关对照（10:10）：**Mac 网关 `192.168.8.1` 与手机网关 `192.168.31.1` 各自 ping 2/2；设备间双向 ping 仍为 0/2。两端各自的默认网关可达，跨网段设备互访未通；TCP WSS 可达性尚未实测，因为 Host 没有 listener。`networksetup -getairportnetwork en0` 报告 Mac 未关联 AirPort 网络，但 `en0` 仍为 active 且保有 `192.168.8.4/24`，实际 AP 关联状态存在未解释差异。
- **服务状态：**Host TCP `47321/47322` 均无 listener，ADB reverse 为空。本轮没有启动 Host、操作 Keychain 或进行配对；没有新增 WSS、NSD、邀请或 RPC 证据。
- **当前结论：**这是一次新现场快照，取代 02:23 记录中“当前同网段可达”的状态判断；旧记录仍是当时有效的历史结果。没有更改任何网络设置。生产 Host 与只读 RPC 验收仍开放。

## 2026-11-24 A5 用户确认网络一致后的最新回读（10:19–10:21 Asia/Shanghai）

- **网络现场：**用户确认 Mac 与 Android 网络现已一致。本次读取 Mac Wi-Fi 接口 `en0=192.168.10.239/24`、默认网关 `192.168.10.1`；LGE AN10 `wlan0=192.168.31.136/24`，Android Wi-Fi 显示已连接。两端地址仍不在同一 IPv4 子网。Mac 到手机的路由经 `192.168.10.1`，Mac→手机 ping 0/2；手机→当前 Mac 地址 `192.168.10.239` ping 0/2。macOS `networksetup -getairportnetwork en0` 报告未关联 AirPort 网络，尽管 `en0` 显示 active 且有 IPv4 地址，实际 AP/二层关联状态仍存在不一致证据。
- **服务与设备：**Host TCP `47321/47322` 均无 listener，ADB reverse 为空；手机通过 USB ADB 在线，仍为 Android 15/API 35/arm64/4 KB 页。本轮未启动 Host、操作 Keychain、配对或调用 RPC；没有新增 WSS/NSD/只读 RPC 验收证据。
- **结论：**保留用户对网络已一致的确认，同时记录本机观测暂未证明两端 IP 可达；本次不更改网络设置。A5 production Host 与配对/RPC 验收继续开放。

## 2026-11-24 A5 当前 Wi-Fi 与路由复核（10:32 Asia/Shanghai）

- **无线关联：**Mac `en0=192.168.8.4/24`，Wi-Fi 服务为 DHCP、网关 `192.168.8.1`。`system_profiler SPAirPortDataType` 报 Wi-Fi `Status: Connected`、2.4 GHz channel 2，但网络名被系统输出为 `<redacted>`；`networksetup -getairportnetwork en0` 同时仍称未关联。Android `wlan0=192.168.31.136/24`，Wi-Fi 状态为 connected，默认路由经 `192.168.31.1`。两端同一 SSID 未能从当前只读输出确认，保留工具结果差异。
- **路径验证：**Mac 默认网关 `192.168.8.1` 与 Android 默认网关 `192.168.31.1` 各自 ping 2/2；Mac→手机与手机→Mac 当前地址的 endpoint ping 均为 0/2。两端分属不同 IPv4 子网，IP 层设备间可达仍未建立。Host TCP `47321/47322` 无 listener，ADB reverse 为空，因此本轮没有可验证的 WSS 目标。
- **范围：**本轮仅只读检查网络、路由、gateway/endpoint ICMP 与 listener；没有启动 Host、操作 Keychain、改 Wi-Fi、配对或 RPC。用户确认网络一致仍予保留，但 production Host 路径和 A5 验收未通过。

## 2026-11-24 A5 Host 逻辑回归与 macOS Debug 构建

- **源码/依赖：**在 detached worktree `/private/tmp/aggregate-a5-verify-982a513` 的提交 `982a513922d27e349b8d29a7fa3750508af09730` 上验证；`app/` tree `ca68074cdccb56bb1c0750233af43a5f725257d3`，根锁 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功。
- **Host 测试：**串行运行 9 个文件：`host_tls_identity_test.dart`、`mac_host_module_test.dart`、`mac_host_wss_transport_factory_test.dart`、`host_wss_transport_test.dart`、`host_rpc_protocol_test.dart`、`host_pairing_authority_test.dart`、`host_setup_coordinator_test.dart`、`host_setup_rpc_dispatcher_test.dart`、`host_runtime_rpc_dispatcher_test.dart`。75 项全部通过，覆盖身份抽象、启动/停止和超时、WSS factory、配对/RPC 授权、setup/revocation 与资源范围。
- **macOS 构建：**`flutter build macos --debug --no-pub` 成功生成 Debug `Aggregate.app`。出现 `mobile_scanner` 对 `AVCaptureDevice.devices(for:)` 的弃用警告和 Flutter Assemble Run Script 未声明 outputs 的警告，未阻断构建。
- **范围限制：**测试使用隔离单测/fake；此项只证明 Dart/Flutter Host 逻辑和当前 Swift/macOS Debug target 可编译，不证明真实登录 Keychain 授权、production Host listener、Bonjour/NSD、LAN WSS、Android 配对或 RPC。没有启动所构建 app、操作 Keychain、改变网络、进入 Android 前台或运行无障碍/TalkBack 测试。

## 2026-11-24 A5 用户再次确认网络一致后的双向 TCP 复核（11:22–11:23 Asia/Shanghai）

- **地址、路由与无线网络：**Mac `en0=192.168.8.4/24`，默认网关 `192.168.8.1`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页真机 `wlan0=192.168.31.136/24`，默认网关 `192.168.31.1`。两端不在同一 IPv4 子网，Android 到 Mac 的路由经 `.31.1`，Mac 到手机经 `.8.1`。`system_profiler` 与 Android `cmd wifi status` 均显示已连接；只比较 SSID 是否相同、不记录 SSID 值，结果为不同。macOS `networksetup -getairportnetwork en0` 仍报未关联，与 `system_profiler` 状态相冲突。
- **连通性：**两端默认网关各 ping 2/2；手机→Mac ICMP 为 0/2。两次新的临时 TCP 探测均超时：手机连接绑定 Mac `192.168.8.4` 的随机端口 `50794`；Mac 连接手机 `192.168.31.136:50872`。Mac Application Firewall 处于关闭状态。临时 listener 与连接均已结束，没有占用 Host 端口。
- **服务与范围：**Host `47321/47322` 无 listener，ADB reverse 为空。本轮没有启动 Host、操作 Keychain、配对或调用 RPC；没有新增 WSS/NSD/只读 RPC 证据。
- **结论：**保留用户关于网络已一致的反馈；当前接口地址和双向 TCP 实测仍未证明设备可直连。此结果只描述本轮现场，不覆盖此前同网段成功的历史验收。A5 production Host 与直连配对/RPC 继续开放。

## 2026-11-24 A5 用户再次确认网络一致后的手机至 Mac TCP 复测（11:55–11:57 Asia/Shanghai）

- **地址、路由与无线状态：**Mac Wi‑Fi 接口 `en0=192.168.8.4/24`、默认网关 `192.168.8.1`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页真机 `wlan0=192.168.31.136/24`、默认网关 `192.168.31.1`，两端不在同一 IPv4 子网。Android Wi‑Fi 报已连接；macOS `system_profiler` 报 Wi‑Fi Connected 但网络名为 `<redacted>`，`networksetup -getairportnetwork en0` 仍报未关联，故本轮无法确认两端 SSID 相同。两端 endpoint ICMP 均 0/3。
- **TCP 预检：**Mac 在 `192.168.8.4:53987` 临时监听 7 秒，Android 通过 USB ADB 的 `toybox nc` 尝试连接，3 秒后超时；listener 未接受连接并自行退出。临时端口与 Host 端口分离，没有遗留 listener。该结果验证手机向 Mac 的当前直连路径，不外推为 WSS 握手结果。
- **服务与范围：**Host TCP `47321/47322` 均无 listener，ADB reverse 为空。本轮没有启动 Host、触发 Keychain、改网络设置、配对或调用 RPC，也没有切换手机前台。
- **结论：**保留用户关于网络已一致的反馈；本机读到的子网与手机至 Mac TCP 仍不能证明当前直连可用。A5 production Host、Bonjour/NSD、直连 WSS、配对及 RPC 验收继续开放；既有历史成功记录保留为各自当时环境的证据。

## 2026-11-24 A5 当前 Debug Host 窗口交互检查

- **隔离构建：**从提交 `10c347878f29bd69bd209d3c858b4aa15c350f2b` 新建 detached worktree，按已提交锁执行 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 和 `flutter build macos --debug --no-pub`，均通过。只有 mobile_scanner macOS 弃用 API 与 Flutter Assemble Run Script outputs 警告。构建输出是 arm64 Debug `Aggregate.app`。
- **窗口检查：**启动本次隔离 Debug app 后，`agent-desktop` 能列出窗口，但窗口 `accessible=false`，没有可供 UI 自动化使用的元素树；定向 snapshot 返回 `ACTION_NOT_SUPPORTED / window_without_accessibility_element`。精确窗口截图调用遇到 `TIMEOUT / global_window_inventory_unstable`；原生窗口截图也无法按返回 ID 生成图像。CUA 首次 `getState()` 调用在 30 秒超时并重置内核。没有点击 Host 控件，未出现或操作 SecurityAgent/Keychain 提示，因此未输入凭据、启动 Host 或授权钥匙串。
- **清理与当前态：**只终止本次启动的 PID `18050` 并移除临时 worktree；未终止用户的 Profile app。Host `47321/47322` 无 listener，ADB reverse 为空；未配对、调用 RPC、修改 Keychain/签名/网络，也未切换手机前台。
- **结论：**当前桌面 UI 自动化接口不能读取此 Flutter 窗口，故本轮无法继续到 Host 按钮或 Keychain 标准授权步骤。此项不改变此前 Keychain/生产 Host 的未验收状态；没有使用命令行、脚本或其他方式绕过系统授权。

## 2026-11-24 A5 用户再次确认网络一致后的最新路径复核（13:33 Asia/Shanghai）

- **地址与路由：**Mac Wi‑Fi `en0=192.168.8.4/24`、默认路由经 `192.168.8.1`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机 `wlan0=192.168.31.136/24`，Android 到 Mac 的路由经 `192.168.31.1`。两端 IPv4 子网不同。Mac `system_profiler` 报 Wi‑Fi Connected（2.4 GHz channel 2），但 `networksetup -getairportnetwork en0` 报未关联；CoreWLAN 当前 SSID 返回 unavailable，故不能用 SSID 判断是否同一无线网络。
- **新路径探测：**Android→Mac endpoint ICMP 为 0/3。Mac 在本地地址绑定一次性随机端口 `60685`，Android `toybox nc` 返回退出码 1，Mac listener 5 秒内未接受连接后关闭。该结果只说明本轮当前手机→Mac TCP 直连失败，不等价于 WSS 握手测试。
- **测试残留清理补记：**本轮发现较早的 Android 临时 TCP listener 仍在运行：设备 shell PID `8264` 为 `toybox` `inet_csk_accept`，对应 Mac PID `8274` 的 `adb shell toybox nc -l -p 50872`。已结束该设备 listener 与 ADB shell，并复查远端 toybox listener 进程消失；Mac `47321/47322` 无 listener，ADB reverse 为空。此前 11:22 记录中“临时 listener 均已结束”的状态描述不准确，本条更正清理状态，不推翻该次 TCP timeout 的观测。
- **范围与结论：**保留用户关于网络已一致的反馈；当前路由与 TCP 证据尚未证明直连可用。本轮仅做只读路由/连通性检查和本次临时探针清理，未启动 Host、操作 Keychain、改网络、配对、调用 RPC、切换手机前台或运行无障碍/TalkBack 测试。A5 production Host、Bonjour/NSD、配对与 RPC 仍开放。

## 2026-11-24 A5 Debug 窗口截图与坐标输入复核（13:52 Asia/Shanghai）

- **窗口与截图：**在当前提交 `b544d313fa6f65625f91d5569665341145153cdc` 上启动主工作区已有 Debug `Aggregate.app`，PID `21948`；既有 Profile PID `19693` 未终止。`agent-desktop snapshot --window-id` 只能读到原生窗口外框的三个控件，Flutter 内容仍无 AX 元素；`screenshot --app Aggregate` 因 Debug/Profile 两进程同名而拒绝，改用已解析的窗口 ID 后成功捕获 Aggregate 主界面截图。
- **坐标操作结果：**根据截图尝试一次 `agent-desktop --headed mouse-click --xy 437,744` 点击“设置”入口。命令报告 `delivered_unverified`；随后窗口枚举显示两个 Aggregate 窗口都不可见、微信成为前台应用。无法证实点击实际落在 Aggregate 窗口，因此没有继续坐标操作；没有输入文本或提交任何内容。该输入可能只改变前台/选中状态，具体命中与界面效果未知。
- **服务与清理：**没有出现 SecurityAgent/Keychain 授权提示；Host `47321/47322` 无 listener，ADB reverse 为空。只终止本轮 PID `21948`，保留 Profile PID `19693`；本轮三张临时截图已删除。未启动 Host、操作 Keychain、配对、调用 RPC、改网络或操作 Android 前台。
- **结论：**已证明可通过窗口 ID 截取 Aggregate Debug 内容；现有物理坐标动作是全局输入，不能绑定该不可访问的 Flutter 内容窗口。A5 Host/Keychain 启动及生产连接验收仍未完成；后续需使用能将输入限定到目标窗口的交互方式，避免再用未确认坐标操作。

## 2026-11-26 A5 当前 Host 真机只读 RPC 的 USB reverse 验收

- **版本与入口：**当前 `main` 为 `c68d944`。隔离 Release Host 与 Android 集成测试由祖先提交 `e0fdc4a` 构建；对照确认 `app/lib/platform/android`、`app/lib/platform/macos/host`、`app/android`、依赖清单及锁文件在两提交间无差异。Mac 通过 `LocalRuntimePort.createLive()` 启动当前 production Host/WSS 实现；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机运行真实 `AndroidRuntimePort` 与 Android Keystore 的隔离 `.integration` 测试包。
- **路径：**Mac `en0=192.168.8.4/24`，手机 `wlan0=192.168.31.136/24`，路由仍分属不同子网。手机到 Host `192.168.8.4:47321` 的 TCP 探测超时。随后只为本轮测试建立 `adb reverse tcp:47322`、`tcp:47323`：WSS 经绑定 `127.0.0.1:47322` 的临时 TCP relay 转到 Mac `192.168.8.4:47321`；本机控制端只绑定 `127.0.0.1:47323`。邀请只替换 endpoint，Host ID、TLS 证书 pin、nonce 和有效期由当前 Host 生成。该路径不覆盖直连 LAN 或 Bonjour/NSD。
- **授权与 RPC：**控制端仅对唯一测试设备名、对应 deviceId、Android 平台和本次确认码自动批准 `readConnections`，且 `connectionPermissions` 为空。Android 完成真实签名配对与 Host 认证；`host.hello` 成功，`connection.list` 返回 1 条连接。没有执行写 RPC、向导、CLI/TUI、MCP、账号、终端或播放操作。
- **结果与清理：**定向 Flutter analyze 无问题；`ORG_GRADLE_PROJECT_aggregateIsolatedIntegration=true PUB_HOSTED_URL=https://pub.dev flutter test --no-pub --no-uninstall integration_test/a5_current_host_readonly_probe_test.dart -d AEMN022427001360 --timeout=240s --reporter expanded` 通过（1 项）。验收脚本确认 Host 原有 3 条 grant 与测试后完全一致，测试 grant 已撤销，Host 已停止。首次探针曾因显式第二次 `host.hello` 漏传必需 `protocolVersion` 而被正确拒绝；修正探针参数后通过，产品代码未修改。ADB reverse 已清空、测试包已卸载、Mac 测试端口均无监听，手机前台恢复为用户原来的新闻 App。
- **边界：**本轮证明当前 Host/Android 配对与只读 RPC 可经 USB reverse 完成；当前 Wi-Fi 直连、Bonjour/NSD、普通产品包 Release 配对 UI、CLI/TUI/MCP/向导/账号等业务闭环仍未在本轮验收。没有 16 KB 实体机，不能据此关闭 16 KB 运行门槛；A5 继续开放。

## 2026-11-26 A5 当前同网段现场与 Keychain 授权阻塞

- **网络与设备：**Mac `en0=192.168.8.4/24`，LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 真机 `wlan0=192.168.8.7/24`，同属 `192.168.8.0/24`。USB ADB 在线；手机验收前后均保持在用户原来的新闻 App 前台，没有启动 NodeProbe/testnode 或切换手机应用。
- **Host 启动：**通过本机已有的 Release `Aggregate.app`（本轮未重建）的设置页启动 Mac Host，界面持续显示“正在启动”。系统启动 `SecurityAgent` 并出现 Keychain 访问请求；日志只确认 Aggregate 调用了 `SecItemCopyMatching`。桌面控制工具拒绝访问 `com.apple.SecurityAgent`（安全限制），没有输入密码、选择“始终允许”或修改 Keychain ACL。
- **清理：**只终止本轮由 CUA 启动的 Release Aggregate 进程。复查 Mac `47321/47322/47323` 无监听、ADB reverse 为空；手机仍在原新闻 App。没有生成邀请、提交配对、改动任何 grant、执行 `host.hello`/`connection.list` 或其他 RPC。
- **结论：**本轮读数确认两端同网段，但 Host 没有启动监听，故没有当前 direct TCP/WSS/Bonjour/NSD 或配对/RPC 证据。旧的 USB reverse 只读 RPC 仍按其范围有效；当前 LAN 验收受系统 Keychain 授权界面阻塞。

## 2026-11-26 Keychain Touch ID 可行性核对

- **当前实现：**[`HostTlsIdentityChannel`](../app/macos/Runner/HostTlsIdentityChannel.swift) 以普通 generic-password 项读取 Host identity，并在缺项时通过 `SecItemAdd` 写入；P-256 私钥以 permanent/application-tag 属性创建。读取查询没有 `kSecUseAuthenticationContext`，创建项没有配置 `kSecAttrAccessControl`。配对 grant 存储也使用普通 Keychain 项。源码没有接入 `LocalAuthentication`。
- **本机能力：**只读调用 `LAContext.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error:)` 返回可用，`biometryType` 为 `.touchID`；这是能力探测，没有发起认证或访问钥匙串。Apple 将 `.touchID` 定义为设备支持 Touch ID，见 [`LABiometryType`](https://developer.apple.com/documentation/localauthentication/labiometrytype)。
- **macOS Keychain 类型：**当前 Host 查询没有设置 `kSecUseDataProtectionKeychain`，因此仍走传统 macOS 登录钥匙串路径。Apple 的 [TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains) 说明生物识别访问控制属于 Data Protection Keychain 路径；Apple 建议除非必须读取旧式 macOS Keychain 项，否则使用 `kSecUseDataProtectionKeychain=true`。这不是给旧查询补一个认证上下文就能改变的行为。
- **可行方式：**将敏感 Host identity 项迁移或重建到 Data Protection Keychain，并在创建时设置 `kSecAttrAccessControl`，读取时用 `LAContext`/`kSecUseAuthenticationContext` 提供本地认证上下文；`biometryCurrentSet` 会在已登记指纹集合变化时使项目失效。参见 [Accessing Keychain Items with Face ID or Touch ID](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id)、[`kSecUseAuthenticationContext`](https://developer.apple.com/documentation/security/ksecuseauthenticationcontext) 与 [`biometryCurrentSet`](https://developer.apple.com/documentation/security/secaccesscontrolcreateflags/biometrycurrentset)。
- **结论与边界：**当前弹出的“登录”钥匙串密码/ACL 对话框不能现场切换为 Touch ID。迁移必须保留现有 Host ID、证书 pin 与配对授权的语义，不能通过删除旧项目或自动轮换身份来规避授权；还要决定 Host 在无前台交互/无人值守启动时如何处理生物识别要求。当前 `SecItemCopyMatching` 挂起原因未知，迁移到 Touch ID 也不保证修复该挂起。本轮仅核对源码与官方文档，没有更改代码、Keychain、Host 身份或用户配对数据。

## 2026-12-03 Touch ID 迁移与签名边界补核

- Apple 当前文档再次确认：macOS `SecItem` 默认操作传统 file-based Keychain；生物识别访问控制要求 Data Protection Keychain（DPK），并需在添加、查询、删除时一致设置 `kSecUseDataProtectionKeychain=true`。DPK 仅适用于用户登录上下文，其可用 access groups 由主程序签名 entitlements 决定并需 provisioning profile 授权，见 [TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains) 与 [`kSecUseDataProtectionKeychain`](https://developer.apple.com/documentation/security/ksecusedataprotectionkeychain)。
- 当前 `HostTlsIdentityChannel` 的 `active-identity` generic-password 查询、兼容读取的 `host-id` / `certificate-der` 与 P-256 private-key 查询均未使用 DPK；Runner 的 Debug/Release entitlements 也没有 Keychain access-group 声明。仓库的 Release signing 配置没有显式 provisioning profile。[`HostWssTransport._start()`](../app/lib/platform/macos/host/host_wss_transport.dart) 在载入 TLS identity 后、绑定网络前调用 [`pairing.initialize()`](../app/lib/platform/macos/host/host_pairing_authority.dart)；该调用会从独立的 [`MacKeychainHostPairingStore`](../app/macos/Runner/HostPairingStoreChannel.swift) generic-password registry 读取 grants，而这一查询也未指定 DPK。因此只迁移 TLS identity 不足以证明 Host 启动时不会再遇到另一项授权提示。只在旧查询加入 `LAContext` 或 `kSecUseAuthenticationContext` 不会把既有登录钥匙串项目改成 Touch ID 项；需规划哪些身份/grant 项迁移、新签名配置与已签名应用验证，并保留旧身份到新项验证成功。
- Apple 的 `userPresence` 允许生物识别或系统密码回退；`biometryCurrentSet` 可限定当前 Touch ID 指纹集合，但增删指纹会使项目失效。若用户要求严格指纹认证，就必须设计生物识别不可用、指纹集合变化和身份恢复路径，见 [Touch ID Keychain 示例](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id)、[`userPresence`](https://developer.apple.com/documentation/security/secaccesscontrolcreateflags/userpresence) 与 [`biometryCurrentSet`](https://developer.apple.com/documentation/security/secaccesscontrolcreateflags/biometrycurrentset)。
- 当前 TLS 私钥经 `SecKeyCopyExternalRepresentation` 导出到 Host 进程以供 Dart TLS 使用。DPK 的 Touch ID 门控不会自动把该私钥变成 Secure Enclave 不可导出密钥；这项设计边界与身份存储迁移需分别评估。现阶段 Host 只在已登录的 macOS App 中由用户显式启动，与 DPK 的 user-context 前提相符；不能据此推断未来后台/daemon Host 仍可用 DPK。
- **诊断边界：**本轮仅比对当前源码/签名配置及 Apple 官方文档，没有访问 Keychain 或重现 `SecItemCopyMatching` 挂起；因此不能把旧登录钥匙串路径认定为挂起根因，也不能保证迁移后不会继续挂起。A5.4/A5.5 仍开放。

## 2026-11-26 A5 用户反馈网络一致后的当前路由与 TCP 复核（18:22–18:26 Asia/Shanghai）

- **地址与路由：**Mac `en0=192.168.10.239/24`、路由到手机 `192.168.8.7` 经 `192.168.10.1`；LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机 `wlan0=192.168.8.7/24`，路由到 Mac `192.168.10.239` 经 `192.168.8.1`。两端当前不在同一 IPv4 子网；本轮未读取 SSID，不能据此判断是否连接同一 Wi‑Fi。
- **TCP 预检：**Mac 临时在 `192.168.10.239:57355` 监听 15 秒；手机经 `toybox nc -w 4` 连接该端点超时，listener 未接受连接并自动退出。此为普通 TCP 预检，不是 Host/WSS 测试。
- **清理与范围：**确认测试端口及 Host `47321/47322/47323` 无 listener，ADB reverse 为空。本轮未启动 Host、触发 Keychain、修改权限/网络、配对或调用 RPC；未启动 NodeProbe/testnode、未切换手机前台。
- **结论：**本轮地址、路由与 TCP 结果尚未证明 Mac 与手机可直连；用户关于网络一致的反馈保留为用户报告，与本次实测分开记录。A5 direct LAN、Bonjour/NSD、配对及 RPC 验收继续开放。

## 2026-11-26 A5 网络再次一致后的双向 ping 与直连 TCP 预检（18:57 Asia/Shanghai）

- **设备与地址：**Mac `en0=192.168.8.4/24`、默认网关 `192.168.8.1`；LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 真机 `wlan0=192.168.8.7/24`。Android 路由表把 `192.168.8.4` 判为 wlan0 直连目标。USB ADB 在线；测试前后没有切换手机前台，也没有启动 NodeProbe/testnode。
- **连通性：**Mac 到手机和 Android 到 Mac 的 ICMP 各收到 2/2 回复。随后 Mac 在 `192.168.8.4` 的临时端口 `60968` 监听一次性 TCP 连接，Android 使用 `toybox nc -w 4` 收到 `aggregate-readonly-tcp-ok`；服务端记录 peer `192.168.8.7:37946` 后立即退出。该结果确认本轮直连 TCP 可达，不代表 Host/WSS/Bonjour/NSD。
- **Host 与清理：**本轮没有启动 Host、触发 Keychain、生成邀请、配对或调用 RPC。临时 listener 已随单次连接退出；Host 端口 `47321` 无 listener，ADB reverse 为空。未改网络或任何授权。
- **结论：**用户再次反馈后的当前地址、双向 ICMP 和一次 TCP 会话均支持两台设备当前可在局域网直连。A5 Host 仍需在安全 UI 可操作的条件下继续启动与只读配对；本轮没有新增 WSS 或业务验收结果。

## 2026-11-26 A5 Release Host 启动与系统钥匙串输入边界复核（19:06–19:08 Asia/Shanghai）

- **启动入口：**使用已有 Release `Aggregate.app`（未重建）打开设置页，并通过 `agent-desktop` 的语义界面操作点击“启动 Host”。设置页可访问；点击后系统 `SecurityAgent` 显示针对 `io.github.guog962464.aggregate.host.tls.v1` 的登录钥匙串授权请求。
- **授权边界：**`agent-desktop` 能读取授权弹窗与安全文本框，但对该 secure text field 的输入返回 `POLICY_DENIED`（`semantic action is unavailable and focus fallback is denied`），结果明确为 `delivery=not_delivered`。没有密码进入字段，没有点击“始终允许”“允许”或“拒绝”，也没有使用脚本/API 绕过系统授权。CUA 的 `getState()` 本轮再次超时并重置运行时。
- **清理与观察：**终止仅由本轮启动的 Release PID `17669` 后，SecurityAgent 弹窗消失；对其重新快照结果为 hidden/`ref_count=0`。保留另一既有 Profile Aggregate 进程。复查 Host `47321/47322/47323` 无监听，ADB reverse 为空；Android 前台仍为系统 Wi‑Fi 快捷页，未启动 NodeProbe/testnode，也未改网络、Keychain、身份或配对数据。
- **结论：**当前双向 ping 与普通 TCP 连通证据仍有效，但生产 Host 未能越过 macOS 钥匙串授权，因此本轮没有新增 WSS、Bonjour/NSD、邀请、配对或 RPC 结果。密码未发送，A5 direct-LAN 业务验收继续开放；恢复条件是有可用且允许向该安全文本框输入的系统界面通道后，再从设置页启动 Host，并严格只读验收 `host.hello`、`connection.list`。

## 2026-11-26 A5 Release Host secure-field 操作与清理复核（19:26–19:31 Asia/Shanghai）

- **安全界面状态：**继续使用本轮启动的现有 Release `Aggregate.app`（PID `18681`，未重建）尝试 A5 Host。`SecurityAgent` 快照确认是 `io.github.guog962464.aggregate.host.tls.v1` 登录钥匙串请求；secure text field 声明支持 `SetValue`。经该系统弹窗的标准 UI，字段设值和一次性“允许”各操作两次；工具报告 AX action 成功，但投递状态是 `delivered_unverified`。每次操作后完整快照仍是相同密码请求，没有可见错误；无法判定是后续钥匙串请求排队，还是 UI action 未完成授权。没有选择“始终允许”或“拒绝”，也未用命令行、AppleScript、Security API 或其他路径绕过弹窗。
- **Host 与设备结果：**Host `47321/47322/47323` 均无监听，ADB reverse 为空；本轮没有邀请、配对或 RPC，也没有启动 NodeProbe/testnode、改网络或切换手机前台。应用日志查询未返回本进程 `HostTLSIdentity` 记录，Host identity/Keychain 项是否有读写不作推断。
- **清理：**仅向本轮启动的 Release PID `18681` 发 `SIGTERM`。随后 `agent-desktop snapshot --app SecurityAgent` 返回 `APP_NOT_FOUND`，确认授权弹窗已关闭；没有终止既有 Profile 预览进程。
- **结论：**本轮没有得到 Host 启动或授权完成的证据，A5.4/A5.5 保持开放。早先双向 ping 和一次性直连 TCP 只证明局域网 TCP 可达，不外推为 WSS/Bonjour/NSD/配对/RPC 通过。没有记录任何凭据；一次性“允许”操作的底层 Keychain 访问结果未知。

## 2026-11-26 A5 exact-lock Release Host 前台重试（20:04 后）

- **构建输入：**在 detached worktree `/tmp/aggregate-a5-host-20d1b7e`、提交 `20d1b7e171e8c2f9deb427b1b75188613b376806` 上，按已提交的 `pubspec.lock` 执行 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 与 `flutter build macos --release --no-pub`，均成功。锁 SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。本次 app bundle ID 为 `io.github.guog962464.aggregate`，签名为 ad-hoc、无 Team ID；`codesign --verify --deep --strict` 通过。
- **网络与启动：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`；Mac→手机和手机→Mac ping 各 2/2。把本轮 Release app 窗口明确聚焦后，从“设置 → Mac Host”再次启动；约 25 秒后 UI 显示通用“Host 启动失败”。`SecurityAgent` 无可见窗口，Host TLS identity 日志查询无记录。现有通用错误无法区分 Keychain、接口或本地网络等失败来源，因此不把根因归到某一项。
- **服务与清理：**Host TCP `47321/47322/47323` 无 listener，ADB reverse 为空；无本轮 WSS、Bonjour/NSD、邀请、配对或 RPC。仅终止本轮 PID `24664`；另一个 Profile Aggregate 进程未触碰。手机保持启动器前台，未启动 NodeProbe/testnode。没有输入钥匙串密码、操作 Keychain/ACL 或改变 Host identity。
- **验收结论：**本次 exact-lock Release 构建和签名完整性检查通过，Host 运行验收失败；没有观察到安全提示或服务 listener。A5.4/A5.5 仍开放。临时 worktree 与其构建产物在结果归档后清理。

<a id="2026-11-26-a5-current-network-clean-release-host-retry"></a>
## 2026-11-26 A5 当前同网段下干净 Release Host 重试（20:35–20:38 Asia/Shanghai）

- **网络复核：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`，同属 `/24`；手机 `PAGE_SIZE=4096`。Mac→手机和手机→Mac ping 各 2/2。Mac 临时监听 `192.168.8.4:55043`，Android 单次 TCP 发来 `aggregate-readonly-tcp-ok`，对端为 `192.168.8.7:38540`；连接后 listener 立即退出。该探针仅验证直连 TCP。
- **构建：**在 detached worktree `/tmp/aggregate-a5-host-retry-debb10f`、提交 `debb10f2e94b810ddd0cc3987b23cbebb9f7ba4c` 上，以提交锁运行 `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 和 `flutter build macos --release --no-pub`，均成功。锁 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；bundle ID `io.github.guog962464.aggregate`，ad-hoc 签名、无 Team ID，`codesign --verify --deep --strict` 通过。构建输入与随后 docs-only 提交 `fdcd719` 的 Host/macOS 源码相同。
- **Host 结果：**从设置页只点击一次“启动 Host”。UI 先显示“正在启动…”，约 21 秒后进入“Host 启动失败。请检查 Keychain、网络接口和本地网络权限后重试。”本轮没有可见 `SecurityAgent` 窗口；对该进程最近 5 分钟的统一日志按 Host/TLS/Keychain/error 等关键词过滤，没有匹配记录。无法据此确定失败阶段或根因。Host `47321/47322/47323` 均无 listener；无本轮 WSS、Bonjour/NSD、邀请、配对或 RPC。
- **清理与结论：**未输入钥匙串密码或修改 Keychain/ACL/Host identity。仅关闭本轮启动的 PID `28990`；临时 worktree 随后移除。手机保持 Android launcher，ADB reverse 为空，未启动 NodeProbe/testnode。当前同网段双向 ping 与 TCP 直连均通过，但 Release Host 启动仍失败；A5.4/A5.5 保持开放。

## 2026-11-26 A5 Release Host 身份读取阻塞诊断（20:50 Asia/Shanghai）

- **隔离诊断构建：**在 detached worktree `/tmp/aggregate-a5-startup-diagnostics-6db945b`（基线 `6db945b697ed86785b12bf6105a398fe850caa52`）临时加入 Host 阶段及原生 Keychain 查询起止日志，没有记录 Host ID、证书、密钥或凭据。`flutter test --no-pub test/host_wss_transport_test.dart --reporter expanded` 为 2/2 通过，`flutter analyze --no-pub` 无问题；以当前锁文件构建 macOS Release 成功，`codesign --verify --deep --strict` 通过。诊断改动和构建未合入产品源码。
- **Release 现场：**设置页启动 Host 后，统一日志记录 `loadOrCreate` 请求开始，以及 generic-password `active-identity` 查询开始；约 30 秒内没有查询完成日志，随后 UI 显示通用 Host 启动失败。没有可见 SecurityAgent 窗口。只对本轮隔离 app 做了只读线程采样。
- **调用栈证据：**线程从 `MacHostTlsIdentity.readSecret(account:)` 进入 `SecItemCopyMatching`，随后停在 Security.framework 的解密路径（`CSSM_DecryptDataFinal`、SecurityServer `decrypt`、`mach_msg`）。这说明本次等待发生在 `active-identity` generic-password 读取中，早于配对初始化、网络接口发现、TLS listener 绑定与 Bonjour 发布；不能由此断定 SecurityServer 等待的具体原因。
- **钥匙串状态：**默认登录钥匙串 `security show-keychain-info` 显示 `no-timeout`；只读 `SecKeychainGetStatus` 返回 `status=0 unlocked=true readable=true writable=true`（该 API 已弃用）。这些状态不解释当前解密调用为何未返回，也不证明钥匙串数据或访问控制配置正常。
- **验收边界与清理：**没有输入密码、触发或完成 Touch ID 认证，也没有更改 Keychain、ACL、Host identity 或授权。Host `47321/47322/47323` 均无 listener；本次没有 WSS、Bonjour/NSD、邀请、配对或 RPC。手机 `topResumedActivity` 为系统 launcher，ADB reverse 为空。诊断 worktree 已移除；临时线程样本未包含凭据。当前只能确认 Host 在身份读取阶段等待并最终超时，A5.4/A5.5 仍开放。
- **Touch ID 关系：**本轮现有 generic-password 查询没有 `kSecAttrAccessControl`/`kSecUseAuthenticationContext`；没有系统认证弹窗可选择指纹。当前实现不能把该查询的登录钥匙串授权现场改为 Touch ID；已有可行性与迁移边界见[前述 Touch ID 核对](#2026-11-26-keychain-touch-id-可行性核对)。

<a id="a5-current-head-e619f5e-release-host"></a>
## 2026-11-26 A5 当前 HEAD `e619f5e` exact-lock Release Host 复验（21:32–21:37 Asia/Shanghai）

- **构建输入：**在 detached worktree `/tmp/aggregate-a5-host-current-e619f5e` 的 `e619f5e84529f10d19e95729d0a5813bddef64ea` 上，`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 通过；提交锁 SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。`flutter build macos --release --no-pub` 成功，产物 52.5 MB；Bundle ID `io.github.guog962464.aggregate`，ad-hoc 签名、无 Team ID，`codesign --verify --deep --strict` 通过。构建只在临时 worktree，不包含主工作区未提交的 UI/玻璃测试改动和锁文件改动。
- **Host 结果：**从该精确 Release 的设置页只点一次“启动 Host”；界面随后显示“Host 启动失败。请检查 Keychain、网络接口和本地网络权限后重试。”只读采样 PID `41386` 的线程栈停在 `HostTlsIdentityChannel.init → MacHostTlsIdentity.loadOrCreate → readSecret(account:) → SecItemCopyMatching → CSSM_DecryptDataFinal → SecurityServer decrypt → mach_msg`。因此此次仍阻塞在 `active-identity` generic-password 解密读取阶段，早于 Host listener、接口发现和 Bonjour；具体 SecurityServer 原因仍未知。
- **旧授权提示边界：**启动前 `SecurityAgent` 中已有 Host TLS Keychain 提示；统一日志将其关联到已退出 PID `24664` 和旧路径 `/tmp/aggregate-a5-host-20d1b7e/.../Aggregate.app`，不是本轮 PID `41386` 的当前请求。按用户先前授权，在安全字段中投递已提供的密码并点过一次性“允许”，但投递未验证、等待未返回，不能确认密码被接受或旧请求获准。未选择“始终允许”，没有更改 Keychain 条目或持久 ACL。后续尝试关闭残留提示后，SecurityAgent 仍在无可见窗口的快照中保留一个隐藏可操作请求和一个禁用请求；没有对该隐藏请求继续输入或重复授权。
- **服务、设备和清理：**本轮没有观察到新的 SecurityAgent 请求；Host `47321/47322/47323` 无 listener，无 WSS、Bonjour/NSD、邀请、配对或 RPC。手机前台仍是 Launcher，ADB reverse 为空；未启动 NodeProbe/testnode、未改网络。只通过 `agent-desktop close-app` 正常关闭本轮 PID `41386`；其余 Profile app 未触碰。临时 Release worktree 在记录后移除。
- **结论：**当前提交的 exact-lock Release 再次复现钥匙串身份读取挂起。旧 PID 的残留授权 UI 和本轮查询挂起同时存在，但现有证据不能证明两者因果。Touch ID 不在当前旧式登录钥匙串提示中可选；迁移到 Data Protection Keychain/生物识别保护也未实现，且不保证解决这次 SecurityServer 挂起。A5.4/A5.5、生产 LAN/WSS/配对/RPC 继续开放。

## 2026-11-26 A5 同网段现场回读与隐藏钥匙串请求

- **网络：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`。Mac 到手机、手机到 Mac 的 ping 各 2/2、无丢包，确认本轮仍处于同网段并可双向 ICMP 到达。
- **Host 与 Android 通道：**现场没有 Aggregate Host 进程；`47321/47322/47323` 无监听，ADB reverse 列表为空。没有创建邀请或执行 WSS、Bonjour/NSD、配对和 RPC；手机未启动 NodeProbe/testnode。
- **钥匙串请求：**SecurityAgent 的窗口清单为空，但完整 UI 自动化树仍包含一个隐藏且可操作的请求，提示 Aggregate 需要读取服务 `io.github.guog962464.aggregate.host.tls.v1` 的“登录”钥匙串机密；另有一个禁用副本。先前关联的请求者 PID `24664` 当前不存在，本轮也没有存活的 Aggregate 请求进程，因此不能确认该提示对应一个仍有效的 Host 请求。未输入密码、未选“允许”或“始终允许”，没有更改 Keychain 条目或 ACL。
- **清理尝试与结论：**对该隐藏请求执行一次语义“拒绝”后，工具返回 `delivered_unverified`；随后快照仍显示隐藏请求，故不认定其已关闭，也未重复操作。当前网络可达性已复核，但 Host 身份读取/授权、listener、生产 LAN WSS、配对与只读 RPC 均无新通过证据；A5.4/A5.5 保持开放。

## 2026-11-26 `active-identity` Keychain 非交互读取复现

- **探测方法：**只读查询登录 Keychain 中服务 `io.github.guog962464.aggregate.host.tls.v1`、账号 `active-identity`。属性查询仅请求 `kSecReturnAttributes`，在 3 ms 返回 `OSStatus=0`；没有读取或输出机密值。随后用 `kSecReturnData` 和 `LAContext.interactionNotAllowed=true` 执行同一服务/账号的非交互数据读取；进程分别在 25 秒和 2 秒超时被终止，没有弹出认证 UI，也没有输出或落盘条目内容。
- **诊断范围：**这将现象收窄到 Keychain 条目数据读取/解密路径；通用条目定位及属性查询可快速返回，而取值路径即使禁止交互 UI 仍不返回。结合既有 Release 栈停在 `SecItemCopyMatching → CSSM_DecryptDataFinal → SecurityServer decrypt → mach_msg`，支持“阻塞发生在数据读取/解密路径”，但尚不能区分条目 ACL/数据状态、SecurityServer 内部等待或调用方代码签名访问策略。临时 Swift 探针不是 Aggregate 签名进程，因此不能单独证明产品进程的访问结果。
- **状态与安全边界：**探针只读，没有修改 Keychain、ACL、Host identity 或配对数据；没有输入密码或触发 Touch ID。当前没有 Aggregate/Runner 进程、Host listener、ADB reverse、配对或 RPC 新证据；手机未操作。Touch ID 不能把本次数据读取挂起自动变成成功，不能据此认为迁移即可修复。A5.4/A5.5 仍开放。

## 2026-11-26 A5 同网段 TCP 直连预检复核

- **网络状态：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`，手机 `PAGE_SIZE=4096`。两端互 ping 均为 2/2、0% 丢包。
- **TCP 证据：**Mac 临时 listener 仅绑定 `192.168.8.4:56260`，Android 通过 ADB shell 的 `toybox nc` 连接，Mac 实际收到来源 `192.168.8.7` 的 `AGGREGATE_A5_TCP_PREFLIGHT_V1`，并返回 `AGGREGATE_A5_TCP_ACK_V1`；客户端退出码 0。一次性 listener 随后退出，端口不再监听；ADB reverse 为空，没有 Aggregate、NodeProbe 或 testnode 进程。
- **范围与结论：**这确认当前手机到 Mac 的局域网 TCP 路径可达，且不依赖 USB reverse。连接由 Android shell 发起，不是 Aggregate App；本轮没有启动生产 Host，因此不证明 WSS/TLS pin、Bonjour/NSD、配对或 RPC 通过，也没有读取/修改 Keychain。A5.4/A5.5 继续开放，当前生产 Host 身份读取仍需解决。

## 2026-11-27 A5 用户确认网络一致后的现场回读

- **设备与网络：**Mac `en0=192.168.8.4/24`；LGE AN10 / Android 15 / API 35 / arm64 真机 `wlan0=192.168.8.7/24`，`PAGE_SIZE=4096`。Mac 到手机和手机到 Mac 的 ping 各 2/2、无丢包，确认两端目前同网段且双向 ICMP 可达。
- **Host 状态：**Android ADB shell 访问 `192.168.8.4:47321` 返回 `Connection refused`；本机该端口无 listener、ADB reverse 为空。Aggregate 当前无运行进程/可见窗口，手机前台仍是系统 Launcher；本轮未启动应用或再次触发已复现的 `active-identity` Keychain 读取挂起。
- **Touch ID 问题：**Apple 文档确认可以为 Keychain 项配置 Touch ID，但须在创建项时使用生物识别 `SecAccessControl`，并通过 LocalAuthentication/认证上下文读取。当前普通登录钥匙串项及现有查询没有此配置，现有密码/ACL 提示不能现场切成指纹。该改造不能据此视为当前 `SecItemCopyMatching` 挂起的修复；迁移还须保留 Host ID、证书 pin 和现有配对 grant，并解决无前台认证时 Host 的行为。参见[2026-11-26 Touch ID 可行性核对](#2026-11-26-keychain-touch-id-可行性核对)及 [Apple Keychain Touch ID 文档](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id)。
- **结论：**网络前置条件本轮通过复核，但 Host 尚无 listener，未产生 WSS、Bonjour/NSD、邀请、配对或 RPC 新证据。A5.4/A5.5 仍开放；当前实际阻塞仍是 production Host 身份 Keychain 数据读取路径。

## 2026-11-27 A5 同网段 Debug Host 与钥匙串授权复验（04:14 Asia/Shanghai）

- **构建输入：**在 detached worktree `/private/tmp/aggregate-a5-current-2026-11-27`、提交 `55b2f2a0f2555cdee8a853e5456a345a35abc910` 上启动当前 `main.dart`。`flutter pub get --enforce-lockfile` 因 workspace 锁文件与 pubspec 约束不一致而失败，报告解析将改变 106 项依赖；随后只在此临时 worktree 用普通 `flutter pub get` 建立 Debug 诊断环境，未触碰主工作区的 `pubspec.lock`。macOS Debug 构建成功，Aggregate 设置页可见；此构建不是 exact-lock 验收或 Release 产物。
- **Keychain 现场：**设置页启动 Host 后，SecurityAgent 显示请求读取 `io.github.guog962464.aggregate.host.tls.v1` 登录钥匙串机密。依用户此前授权在 secure field 提交已提供的密码并选择一次性“允许”；共两次交付/允许尝试，系统提示仍保持显示，不能据此判断密码被接受/拒绝或认定为根因。未选择“始终允许”。退出本轮 Flutter Debug app 后，SecurityAgent 仍有隐藏请求；随后对已退出进程的残留请求执行一次语义“拒绝”以结束提示，后续快照显示该窗口隐藏。持久 ACL 状态未重新读取；没有轮换 Host identity 或改变配对 grant。
- **网络与服务：**Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`；Mac→手机与手机→Mac ping 各 2/2、0% 丢包，Android 路由为经 `wlan0` 直连。`47321/47322/47323` 无 listener，ADB reverse 为空；手机仍在 HONOR Launcher。没有 WSS、Bonjour/NSD、邀请、配对、`host.hello` 或 `connection.list` 新结果。
- **清理与结论：**已退出本轮 Debug Runner，确认无该临时 worktree 的 Aggregate 进程、Host listener 或可见 SecurityAgent 对话框。此诊断只覆盖使用临时依赖解析的 Debug app；Host 仍未启动，不能判定 Keychain 密码或 SecurityServer 挂起的具体原因。A5.4/A5.5 继续开放；Touch ID 仍不是当前旧式登录钥匙串项可直接选择的认证方式。
- **verified_scope：**提交 `55b2f2a` 的临时 macOS Debug app、普通 pub get 后的隔离 workspace、SecurityAgent secure field 与按钮状态、双向 ICMP、手机 foreground activity、Host 端口及 ADB reverse。未安装/启动 Android app、未配对或 RPC、未修改 Host identity/grants，也没有 exact-lock/Release、产品端到端或 16 KB 运行证据。

## 2026-11-27 A5 Touch ID 可用性与 Debug Host 再验（05:21–05:38 Asia/Shanghai）

- **设备与网络：**Mac `en0=192.168.8.4/24`；LGE AN10 / Android 15 / API 35 / arm64 真机 `wlan0=192.168.8.7/24`。双向 ping 各 2/2；手机经 `wlan0` 直连 Mac。手机没有切换到 testnode，本轮未启动或退出手机应用。
- **授权界面与结果：**再次启动隔离 Debug app 的 Host 后，SecurityAgent 为现有登录 Keychain 中的 Host 身份数据和私钥操作分别显示多个授权请求。按用户已给的凭据逐项提交并只选择一次性“允许”，没有选“始终允许”，也没有轮换身份或改配对授权。弹窗结束后 Host 仍未启动；设置页显示通用启动失败提示。第二次观测时该隔离 app 进程已退出，Mac `47321/47322/47323` 无 listener，ADB reverse 为空；没有 WSS、Bonjour/NSD、邀请、配对、`host.hello` 或 `connection.list` 新结果。
- **超时线索：**当前 `HostWssTransport` 的 service preparation timeout 为 30 秒；本轮需要逐项处理多个 Keychain 提示，整个授权过程超过该窗口。系统日志确认发生 `SecItemCopyMatching` 调用，但没有捕获到应用层精确异常。因此“service preparation 先超时、原生 Keychain 调用稍后完成”与观察相符，仍是待验证假设，不能写成已确认根因。
- **Touch ID 可行性：**本机为 MacBook Pro `Mac17,9`；`LAContext.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics)` 返回可用，当前设备支持 Touch ID。现有身份读取仍是普通登录 Keychain 项，没有 `kSecAttrAccessControl`、Data Protection Keychain 或 `kSecUseAuthenticationContext`；当前弹窗无法直接切换为指纹。可行方向是将完整身份记录迁移到受访问控制的 Data Protection Keychain 项，并用一个可复用的 `LAContext` 读取；首次迁移仍须授权读取旧条目，还需核对签名 entitlement、启动超时和无 Touch ID 设备的回退，同时保持 Host ID、证书 pin 和 grants 不变。参考 [Apple Keychain Touch ID 文档](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id) 与 [TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains)。本轮没有实现或运行迁移。
- **阶段判定：**网络前置条件通过，但 A5.4/A5.5 未通过。需要先实现并测试生物识别 Keychain 迁移和超时行为，再用隔离 Host 重做 WSS/NSD 与只读 RPC 验收；本轮没有触碰 Release Host 或日常 App 数据。

## 2026-11-27 Touch ID Data Protection Keychain 签名门槛复核

- **隔离探针：**仅使用随机 service/account 测试 generic-password，不查询 Aggregate 现有 Keychain。通过本机 Apple Development 证书签名、但不包含应用身份 entitlement 的最小 app，调用 `SecItemAdd` 访问 Data Protection Keychain 返回 `errSecMissingEntitlement (-34018)`；没有创建测试项，也没有弹出生物识别认证。
- **签名配置：**当前 Runner 的 Debug/Release 使用 ad-hoc `CODE_SIGN_IDENTITY = "-"`，未配置 `DEVELOPMENT_TEAM`；本机没有已安装 provisioning profile。向隔离探针手工注入应用标识/team entitlement 后，Launch Services 拒绝启动该探针，不能替代经过授权的产品签名配置。该失败只说明本机当前配置没有提供可验证的 Data Protection Keychain app identity，不代表 Touch ID API 本身不可用。
- **实施决定：**此时不能安全地把 Host 身份迁入 Data Protection Keychain，也不能声称已实现 Touch ID。迁移还受旧 `active-identity` 条目数据读取/解密挂起影响；必须先有合法且稳定的产品签名/Keychain access group，并在隔离身份上通过“创建受保护项—Touch ID 读取—重启后读取”的实验，再实现不改变 Host ID、证书 pin 和 grants 的双写/回滚迁移。现有旧身份和钥匙串项目均未读取、迁移、删除或轮换。
- **结论：**Touch ID 可以用于未来受保护的 Keychain 项，但当前登录钥匙串密码/ACL 对话框仍不能直接改成指纹。首次迁移到新存储仍须成功读取旧身份一次；在现有签名与数据读取门槛关闭前，继续使用当前钥匙串授权流程。Apple 说明见 [TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains)、[Touch ID Keychain item](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id) 与 [Keychain access groups](https://developer.apple.com/documentation/security/sharing-access-to-keychain-items-among-a-collection-of-apps/)。

## 2026-11-27 A5 same-subnet current-worktree Debug Host retry (06:17 Asia/Shanghai)

- **构建与入口：**在当前 checkout 执行 flutter run --no-pub -d macos，正式 lib/main.dart Debug app 构建并启动。使用已有 package configuration 和当前工作树；不是 exact-lock 或 Release 构建，也未执行 pub get。工作树中的无关用户修改没有被本任务改动。
- **网络：**Mac en0 为 192.168.8.4/24；LGE AN10 的 wlan0 为 192.168.8.7/24，Android 15 / API 35 / arm64，PAGE_SIZE=4096。手机到 192.168.8.4 的路由查询选择 wlan0 直连；本次没有再次 ping，较早的同日记录中有双向 ping 结果。
- **Host 与钥匙串：**点击“启动 Host”后，SecurityAgent 请求访问现有登录钥匙串项 io.github.guog962464.aggregate.host.tls.v1。已将用户提供的凭据通过安全字段提交两次，并分别尝试一次性“允许”和“始终允许”。该 TLS 服务的提示仍可见，因此不能推断认证成功或持久 ACL 已生效。随后对残留请求点“拒绝”以关闭提示；没有回读 ACL。应用发起的 Keychain 访问结果不可见，因此本次不能确定身份字节是否已返回。本任务未检查身份值，也未请求轮换或修改身份、证书 pin、配对 grant 或配对记录。
- **结果与清理：**Host 按钮回到“启动 Host”，Mac 47321-47323 均无 listener；没有 WSS、Bonjour、邀请、配对、host.hello 或 connection.list 新结果。SecurityAgent 提示已隐藏，当前 Debug Aggregate 进程已优雅退出，隔离 NodeProbe 包已卸载，ADB reverse 为空；手机仍在 HONOR Launcher，没有 testnode 或 NodeProbe 进程。
- **supersedes 与阶段状态：**本节只更新本次当前工作树的重试结果，替代此前“本次未选择始终允许”的表述：本次确实尝试了该选项，但 ACL 是否持久生效仍未知。当前同网段路由前置条件满足；既有 Host 身份钥匙串访问结果仍未确认，生产 Host 未启动。A5.4/A5.5 保持开放；未实现 Touch ID 或钥匙串迁移。

## 2026-11-27 A5 用户确认网络一致后的双向连通复核（06:52–07:03 Asia/Shanghai）

- **网络状态：**Mac `en0=192.168.8.4/24`，Android LGE AN10 `wlan0=192.168.8.7/24`；Mac 路由到手机选择 `en0`，手机路由到 Mac 选择 `wlan0` 直连。Mac→手机和手机→Mac ping 均 2/2、0% 丢包。设备仍为 Android 15/API 35/arm64，`PAGE_SIZE=4096`。
- **当前服务与设备状态：**Mac `47321/47322/47323` 无 listener，ADB reverse 为空；手机 `topResumedActivity` 为 HONOR Launcher，没有 Aggregate、NodeProbe 或 testnode 前台进程。本轮只读网络复核，没有启动 App/Host、触发 Keychain 请求或切换手机前台。
- **结论与边界：**当前双向网络前置条件通过。最近一次同签名配置的 Host 重试仍停在现有 Keychain `active-identity` 读取/授权路径，授权完成结果未知；本轮没有新的签名、Keychain 或 Host 代码变化，因此不重复触发同一弹窗。未产生 WSS、Bonjour/NSD、邀请、配对、`host.hello` 或 `connection.list` 新证据；A5.4/A5.5 继续开放。

## 2026-11-27 A5 Android 真机直连 LAN WSS 与隔离 Host setup 验收（08:06 Asia/Shanghai）

- **入口与网络：**执行 `python3 tool/run_android_host_setup_e2e.py --device AEMN022427001360 --host-address 192.168.8.4`。协调器先确认 `192.168.8.4` 是当前 Mac `en0` 私有 IPv4，再启动只绑定此地址的临时 WSS TCP 代理；Android 邀请端点直接指向该 LAN 地址。ADB reverse 只用于 loopback drop-control 控制端口，WSS 数据没有通过 USB reverse。真机为 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页。
- **通过范围：**`Mac LAN WSS fixture: PASS`、`Android physical Keystore + WSS setup flow: PASS`。Mac 侧运行 Flutter macOS 集成夹具，使用临时 TLS 测试证书和实际 CryptoKit 签名校验；隔离 `HOME` 与临时 `MacRuntime` 数据包含假 Node/npm/mpv/CLI。Android 使用独立 `.integration` 包、真实 Android Keystore、WSS 证书 pin、设备签名、配对审批及 setup 流程；随后覆盖 Host 连接/能力查询、受权限控制的 CLI/MCP 调用、stdio/HTTP MCP 与 TUI 终端交互、断链与自动重连。夹具 secret 不出现在两侧日志或连接索引中。
- **协议错误映射修复：**客户端此前把 Host `-32011 approval required` 与 `-32002 unauthorized` 都报告成“等待审批”，导致真实拒绝可能被当作审批等待重试。现在仅 `-32011` 映射为 `approvalRequired`，`-32002` 保持为 `pairingRejected`；新增定向回归，Android 配对客户端单测 12 项通过。
- **验证与清理：**`flutter analyze --no-pub` 对本次涉及的 Dart 源码无问题；真机 runner 成功退出。复核时 ADB reverse 列表为空，`.integration` 包路径无输出，手机回到 HONOR Launcher，`PAGE_SIZE=4096`；Mac 没有本夹具监听端口。没有切换到 testnode，也没有启动生产 Aggregate Host。
- **不覆盖与阶段状态：**这里的“LAN WSS”是手机通过真实 Wi‑Fi 到达临时代理，再转发到 loopback 上的隔离 Host fixture；没有验证生产 Host 的 `active-identity` Keychain 读取/启动、生产端口 `47321`、Bonjour/Android NSD、生产证书/grant、真实账号或任意用户数据。此验收也没有 16 KB 真机。A5 的隔离真机联调子项通过，A5.4/A5.5 生产 Host、发现、配对与业务验收仍开放。

## 2026-11-27 A5 active identity data-read probe

- **网络与服务现场：**Mac `en0=192.168.8.4`，LGE AN10 `wlan0=192.168.8.7/24`；手机到 Mac 的目标路由走 `wlan0` 直连。手机位于 HONOR Launcher；Mac `47321/47322/47323` 均无 listener，ADB reverse 为空。本轮没有启动 Host 或切换手机前台。
- **最小只读复现：**独立 Swift 探针按产品相同的 generic-password service/account 查询 `active-identity`，读取前设置 `LAContext.interactionNotAllowed=true`，只输出 OSStatus/耗时/数据长度，不输出数据。属性查询 `status=0`、`5 ms` 返回；读取数据的 3 次独立运行都超过 6 秒，由外层进程 watchdog 结束，没有遗留探针进程。
- **对照与清理：**探针临时创建了独立的 8 字节 generic-password 测试项；同样禁用认证 UI 后读取 `status=0`、`2 ms` 完成，并立即删除 `status=0`。随后清理复核返回 `errSecItemNotFound (-25300)`，未留下测试项。没有更新、删除、轮换或导出 Aggregate 的 identity、证书、私钥或 grants，也没有输入凭据或触发授权提示。
- **结论边界：**现象已收窄为默认 Keychain 搜索路径中这个现有条目的数据读取/解密路径；临时条目和属性查询正常，说明不是所有 generic-password 读取都卡住。此证据仍不能区分该条目的访问控制/密文状态与 SecurityServer 对该项的内部等待，也不能证明条目损坏。Flutter 单测没有模拟系统 Keychain 解密等待的正确 seam；对生产 identity 做删除/重建或迁移会改变 Host 身份，当前没有安全回滚路径，因此本轮不实施。
- **阶段状态：**本轮没有新的生产 Host listener、WSS、Bonjour/Android NSD、邀请、配对、`host.hello` 或只读 `connection.list` 证据。A5.4/A5.5 继续开放；后续需先在保持原身份的前提下获得可返回的只读 identity 读取结果，或准备好经过验证的签名身份与显式可回滚迁移方案，再继续 production Host 验收。

## 2026-11-27 A5 live network reread during A3 device follow-up (14:04 Asia/Shanghai)

- **当前地址：**Mac Wi-Fi `192.168.8.4/24`；LGE AN10 `wlan0=192.168.31.136/24`。手机到 `192.168.8.4` 的路由选择 `192.168.31.1` 网关，因此当前不是同一 IPv4 子网。此前 A5 隔离 LAN/WSS fixture 在手机地址 `192.168.8.7` 时通过；该历史结果不代表本轮的新路由可达。
- **Host 与设备：**Mac `47321/47322/47323` 无 listener，ADB reverse 为空；手机 top-resumed 仍为用户新闻 App `LiveRoomActivity`。本轮只读取状态，没有启动 Host、触发 Keychain、尝试配对/RPC 或改变手机前台。
- **结论：**用户此前确认网络一致，但此刻读取到的两端 IPv4 地址属于不同子网。尚未验证跨子网直连 TCP/WSS；A5 production Host/identity 启动问题仍按前述记录保持开放。

## 2026-11-27 A5 live network recheck (14:22 Asia/Shanghai)

- Mac `en0` 当前为 `192.168.8.4`；macOS 的 AirPort 状态为“not associated with an AirPort network”。LGE AN10 的 `wlan0` 为 `192.168.31.136/24`，手机默认路由经 `192.168.31.1`；Mac 到手机地址的路由经 `192.168.8.1`。从手机到 `192.168.8.4` 的 ICMP 探测为 `0/1`，本轮读取仍显示两端没有可达的同网段路径。
- Mac `47321–47323` 无 TCP listener。没有启动 Host、读取 Keychain identity、尝试配对/RPC 或切换手机前台。随后 ADB 设备连接消失，因此没有继续做手机侧操作。
- 这次状态回读不推翻 08:06 已通过的隔离 LAN fixture；它只说明该历史通过不能外推为当前网络连通。生产 Host 与 A5.4/A5.5 验收仍开放。

## 2026-12-01 A5 网络瞬时同网段后回落与清理（17:10 Asia/Shanghai）

- **瞬时同网段读数：**Mac `en0=192.168.31.217/24`、LGE AN10 `wlan0=192.168.31.136/24`；Mac→手机与手机→Mac ping 各 2/2。设备 `PAGE_SIZE=4096`，当时 `topResumedActivity` 为 HONOR Launcher。
- **TCP 与状态变化：**绑定刚读到的 Mac 地址失败，错误为 `EADDRNOTAVAIL`；刷新后 Mac 已变成 `192.168.8.4`。随后只在 Mac 临时监听随机端口 `57116`，Android 从 `192.168.31.136` 向 `192.168.8.4` 发送一次性 TCP 探针并超时，服务端没有收到数据，之后按 12 秒接收超时退出。最终重读为 Mac `192.168.8.4/24`、手机 `192.168.31.137/24`，Mac 路由经 `192.168.8.1`、手机路由经 `192.168.31.1`；双向 ping 各 0/1。临时 TCP listener 已退出。
- **Host 与清理：**生产 Host `47321` 无 listener，ADB reverse 为空；旧 Release 进程在清理复核前已退出。只卸载本轮安装的 `io.github.guog962464.aggregate.integration`；普通 `io.github.guog962464.aggregate` 与 `com.cbdn.news` 包仍存在。卸载后观察到新闻 App 的 `NewsDetailH5Activity` 位于前台；没有继续操作该 App。未启动生产 Host、读取/更改 Keychain、生成邀请、配对或调用 RPC。
- **结论：**同网段和双向 ping 只在一次短暂读数中成立，随即回到不同网段；直接 TCP 未通过。当前环境不满足 production WSS/Bonjour/NSD 验收前置，A5.4/A5.5 仍开放。08:06 的隔离 LAN fixture 通过范围保持不变，不能替代生产 Host 验收。
- **后续回读（17:22）：**Mac `en0=192.168.8.4`、LGE AN10 `wlan0=192.168.31.137/24`；Mac 到手机经 `192.168.8.1`，手机到 Mac 经 `192.168.31.1`。本次只读地址/路由、前台 Activity、Host listener 与 ADB reverse，没有追加 ping 或 TCP 探测；新闻 App 的 `NewsDetailH5Activity` 仍在前台，没有触碰该页面。此回读确认当时仍为跨网段，未产生新的 Host/WSS/配对/RPC 结果。

## 2026-12-01 A5 同网段 production Host 启动、前台复核与清理

- **网络前置：**Mac `en0=192.168.8.4/24`、LGE AN10 `wlan0=192.168.8.7/24`，设备 Android 15/API 35/arm64、`PAGE_SIZE=4096`。双向 ping 各 2/2；Mac 临时 TCP listener `192.168.8.4:59523` 收到手机发来的 `aggregate-readonly-tcp-ok` 后退出。此前跨网段记录不代表本次状态；本次只证明这一时段的 IP/TCP 可达。
- **production Host：**从当前 Release Aggregate 启动 Host，进程监听 `192.168.8.4:47321`；`47322/47323` 没有 listener。桌面曾短暂出现 SecurityAgent 活动，但没有可辨识、可确认结果的钥匙串对话框；没有输入密码，也没有证据证明访问控制列表已持久授权。停止 Host 后再次确认 `47321` 无 listener。
- **Android UI：**手机原安装的 Debug `0.3.7`/versionCode 8 首次启动停留在 Flutter 启动页。以当前工作树 `flutter run --no-pub` 重新构建并覆盖安装同一包、保留应用数据后，Flutter VM 服务启动、首页首帧出现，Settings/Mac Host 面板可见。原因未定位；这不是 Release 冷启动或 16 KB 实机证据。未启动 NodeProbe/testnode，也未做无障碍测试。
- **配对边界与清理：**生成的短时邀请于 17:57 到期，临时填入 Android 邀请输入框，但没有提交配对请求、Mac 批准、创建设备授权或执行 RPC；已有三台 Mac 配对记录未修改。用户要求暂停钥匙串相关工作后，未继续配对；Host 已停止，Aggregate 已强停，手机回到测试前的新闻页面，ADB reverse 为空。系统剪贴板未改动。A5.4/A5.5 仍开放，当前没有新的 production WSS、Bonjour/NSD、`host.hello` 或 `connection.list` 验收结果。

## 2026-12-01 A5 no-Keychain 离线 fake 回归

- **命令与范围：**在 `app/` 运行 `nice -n 19 flutter test --no-pub`，仅选择 `host_rpc_protocol_test.dart`、`host_pairing_authority_test.dart`、`host_setup_coordinator_test.dart`、`host_setup_rpc_dispatcher_test.dart`、`host_runtime_rpc_dispatcher_test.dart` 和 `mac_host_module_test.dart`。共 67 项，全部通过。
- **覆盖：**RPC v1 schema 与操作幂等；一次性配对邀请、审批、最小 grant、会话/撤销；setup 草稿、设备绑定 opaque executable ref 与幂等保存；runtime 权限分派；MacHostModule 启停串行化、失败回滚和停止后的本机 Runtime 可用性。均用 Dart fake/in-memory 数据。
- **边界：**没有调用 macOS Keychain API，没有启动 production Host/WSS、DNS-SD、手机或真实配对/RPC；没有验证系统钥匙串权限、真实私钥签名、网络发现、真实适配器业务或设备生命周期。该结果只扩展 A5 纯 Dart 逻辑回归证据，A5.4/A5.5 保持开放。

## 2026-12-01 A5 离线 WSS 与 Android mock 补充回归

- 在 `app/` 合并运行 12 个定向 test 文件，`flutter test --no-pub` 结果为 **99/99 passed**。除上节 6 个文件外，新增 `android_host_pairing_client_test.dart`、`android_host_discovery_test.dart`、`android_host_socket_connector_test.dart`、`host_tls_identity_test.dart`、`host_wss_transport_test.dart`、`mac_host_wss_transport_factory_test.dart`；本次完整命令覆盖配对客户端重连/拒绝、mock MethodChannel 发现、loopback socket、fixture TLS 身份、WSS 传输及惰性 factory。
- TLS/WSS 与 socket 测试只绑定本机 `loopbackIPv4` 并使用 fixture 证书/假身份；Android discovery 使用 mock channel。名为“ignores a late Keychain result”的用例只完成 fake `Completer`，未调用系统 Keychain API。测试没有连接 LAN、Bonjour 服务或 production Host，也没有操作手机。
- 这扩大的是本地协议/传输夹具的回归范围，不证明生产身份读取、系统钥匙串授权、真机 Android NSD、真实配对或 Host RPC。A5.4/A5.5 保持开放。

## 2026-12-01 A5/A7 Android 本地端到端与 widget 回归

- `nice -n 19 flutter analyze --no-pub lib` 通过，`No issues found`。另外 9 个本地 Android host/runtime/widget test 文件共 **36/36 passed**；Android 主题切换变体单独 **1/1 passed**。文件为 `android_host_settings_panel_test.dart`、`android_host_setup_wss_e2e_test.dart`、`android_http_runtime_test.dart`、`android_mcp_http_client_test.dart`、`android_mcp_session_limits_test.dart`、`android_runtime_port_test.dart`、`android_shell_test.dart`、`android_application_directory_test.dart`、`android_mobile_navigation_test.dart`、`android_theme_transition_test.dart`（仅 Android variant）。
- 本地 WSS E2E 使用 loopback listener、fixture TLS 证书/假身份、假发现服务和临时目录，覆盖 Android 配对、setup save、断线重连、RuntimePort 路由与 `host.hello`；HTTP/MCP 用例只访问 loopback 或 mock，非 loopback URL 用于校验拒绝策略。widget/channel 测试使用 fake manager 或 mock MethodChannel。
- 一次未过滤平台变体的组合试跑为 37 pass、1 fail；失败项是该文件 macOS 变体在 `test/android_theme_transition_test.dart:96` 的 `same(ThemeSwitchCalibration.reference)` 对象身份断言。Android 变体随后单独通过。该失败属于 macOS 测试路径，尚未进一步修改或归因。
- 所有本轮用例均未访问系统 Keychain；测试在 macOS Flutter host runner 中运行，没有真机或 Android 原生 KeyStore 操作，也没有生产 Host、网络外连、Bonjour 广播或手机前台操作。离线回归不关闭 A5.4/A5.5，也不代替设备验收；无障碍测试按用户决定排除。

## 2026-12-02 A5 网络与 Host 可见性回读（11:20 Asia/Shanghai）

- Mac `en0=192.168.8.4`，LGE AN10 `wlan0=192.168.8.7/24`，实时地址同属 `192.168.8.0/24`。本次只读取 IP，未做 ping 或 TCP 探测；Mac `47321/47322/47323` 均无 listener。
- Release Aggregate 进程仍在运行，但 `agent-desktop list-windows` 与 `list-surfaces` 均为空。尝试 `open -g` 后仍未显示窗口，当前前台应用仍为 ChatGPT。为不切换用户当前页面，本次没有激活 Aggregate，也没有触发 Host、Keychain、邀请、配对或 RPC。
- **阶段状态：**本次只确认同网段地址和当前无 Host listener，不代表直连 TCP/WSS 通过。A5.4/A5.5 继续开放；待 Aggregate 设置窗口可在不抢占前台的情况下被语义控制后，继续生产 Host 启动及限定只读 RPC 验收。

## 2026-12-02 A5 Release Host startup and Bonjour discovery (11:30–11:35 Asia/Shanghai)

- **Production Host:** the existing Release app process PID 11391 started Host from the Mac Host settings panel; the panel showed “运行中”. At 11:35, `lsof` showed `192.168.8.4:47321` listening and no listener on `47322/47323`. `dns-sd -B _aggregate-host._tcp local.` discovered `_aggregate-host._tcp.local.` instance `Aggregate-93cc2b18` on interface index 15.
- **Keychain and identity:** no Keychain authorization dialog was visible during this start. No identity value, ACL, certificate pin, or pairing grant was read or changed by this task; successful service startup does not establish persistent ACL configuration.
- **UI launch cleanup:** an initial `agent-desktop launch --activate` by bundle ID returned `APP_UNRESPONSIVE` and started a second Debug Aggregate process (PID 26552). The Debug instance was verified by its exact bundle path and gracefully terminated via `NSRunningApplication`; afterward only Release PID 11391 remained. The Release app was brought forward for the Host action; ChatGPT was frontmost at the later 11:35 readback.
- **Uncovered:** this step did not use the Android device, create an invitation/grant, pair, or call `host.hello` / `connection.list`. The 11:20 IP read had Mac `192.168.8.4` and phone `192.168.8.7/24`; no fresh phone address or TCP probe was performed during this Host start. A5.4/A5.5 remain open; Host was still running at 11:35 for the next authorized read-only pairing step.

## 2026-12-02 A5 ordinary Android package direct LAN/WSS read-only pairing (afternoon Asia/Shanghai)

- **Device and binary boundary:** LGE AN10, Android 15/API 35, arm64, 4 KB pages; the installed ordinary product package was `io.github.guog962464.aggregate` version `0.3.7` / versionCode `8`. The Mac Host ran in existing Release process PID `11391`; its executable was `app/build/macos/Build/Products/Release/Aggregate.app/Contents/MacOS/Aggregate`, SHA-256 `77256f65cf6036cc003627cd910c7ebedfcb03954a31e9100eabce23318e1b4e`, mtime `2026-11-23 18:52:25 CST`. This is an older Release artifact, not a build of current HEAD; later source edits therefore are not proven to be present in the binary used here.
- **Direct LAN and Host:** Mac `192.168.8.4` and phone `192.168.8.7` were on `192.168.8.0/24`; phone-to-Mac ping had succeeded 2/2 earlier in this session. Host listened on `192.168.8.4:47321`; ports `47322/47323` had no listener. Android paired using the short-lived invitation's direct WSS endpoint. This flow did not exercise Android NSD discovery, so the earlier Mac-side Bonjour browse is not Android NSD evidence.
- **Pairing and read-only calls:** The invitation confirmation code displayed on the Mac matched the Android pairing screen. The Host UI's “批准只读” action added one read-only grant: the grant count changed from 3 to 4, with no pending request afterward. Android showed “Mac Host 已配对并连接”. The pairing client's `completePairing()` authenticates with `host.hello`; opening the Android Connections page then loaded and displayed “网易云音乐” and “CLI 程序”. That page also automatically calls `capability.search` during initialization, so this was not an exact-one-RPC check: the `connection.list` and `capability.search` paths were read-only under the `readConnections` grant. No setup, action invocation, terminal, MCP, music login/playback, or other business RPC was manually invoked. Exact wire request count and response JSON were not captured.
- **Credentials, retained state, and cleanup:** No Keychain prompt appeared and no password was entered; no Keychain item or ACL was read or changed. The three pre-existing grants were preserved; the newly created read-only grant and Android saved Host record were retained. Host was stopped afterward; its panel showed “已停止” and `47321–47323` had no listeners. The phone foreground was restored to its pre-existing News app task (`com.cbdn.news/com.zjonline.xsb.loginregister.activity.FirstOpenAppWebActivity`, task `47386`); no testnode/NodeProbe app was launched. Temporary invitation and screenshot/UI dump files were removed, and the original clipboard image representations were restored.
- **Acceptance:** This is a production-package, direct LAN/WSS read-only pairing and UI evidence slice, including the pairing handshake and the Connections page's automatically triggered read-only capability query. It does not establish Android NSD discovery, current-HEAD Release behavior, formal signing/release readiness, wider A5.5 CLI/TUI/MCP/setup/account workflows, or 16 KB device behavior. Keep A5.4/A5.5 open.

## 2026-12-02 A5 Android NSD-selected endpoint and read-only reconnection (afternoon Asia/Shanghai)

- **Setup:** Mac `192.168.8.4` and LGE AN10 `192.168.8.7/24` were on the same `192.168.8.0/24` LAN. The existing Release Host PID `11391` listened on `192.168.8.4:47321`; `47322/47323` had no listener. The device was Android 15/API 35, arm64/4 KB and the ordinary Aggregate package was version `0.3.7` / versionCode `8`.
- **NSD discrimination:** The app-private `hosts.json` held exactly one paired Host and endpoint `wss://192.168.8.4:47321/host`. After force-stopping the app, the endpoint's port was changed to deliberately unavailable `47323`; the Host ID, certificate pin, display name and other record fields were preserved. The app was relaunched and “连接 Mac Host” was selected from that saved Host's menu. This calls `AndroidHostManager._connectHost()` and `HostDiscoveryChannel.discover()` before authentication. Despite the unusable cached fallback endpoint, the saved record returned to `wss://192.168.8.4:47321/host`, its `lastConnectedAt` updated to `2026-12-02T05:45:18.993268Z`, and the UI showed “在线 · 1 个局域网地址”. Since the configured fallback port had no listener, successful WSS authentication plus the persisted advertised endpoint proves Android NSD resolved and supplied the matching Host endpoint; it is stronger evidence than reconnecting with the original cached address.
- **Cleanup and limits:** Mac Host was stopped via its settings UI; `47321–47323` had no listeners. Android Aggregate was force-stopped and the foreground returned to the pre-existing News task `com.cbdn.news/com.zjonline.xsb.loginregister.activity.FirstOpenAppWebActivity` (task `47386`); ChatGPT window `w-78416` was restored. The saved Host record was compared with its pre-probe copy: after ignoring the expected `lastConnectedAt` update, the record matched and its correct endpoint remained; the temporary app-private endpoint copy, local JSON backup and screenshots were removed. No new grant was created, no Keychain prompt/password action occurred, and no NodeProbe/testnode was launched. The Mac Release binary was the older 2026-11-23 artifact identified in the preceding section, not current HEAD. This verifies direct-LAN Android NSD plus authenticated read-only reconnect on this 4 KB device; it does not close daily identity rotation, formal Release/signing, 16 KB hardware, or wider A5.5 business-flow acceptance. A5.4/A5.5 remain open.

## 2026-12-02 A5 当前源码 Release Host 启动挂起复核

- **构建边界：**在 HEAD `5aba23884de6504bd6709184fd451ae52fb8009c` 的 `app/` 执行 `flutter build macos --release --no-pub` 成功，产出约 52.5 MB 的 universal macOS app。可执行文件 SHA-256 为 `9e4e3d672982a52be7a7ce7c5d5120a7b4ceb9bd5d2a32cbaaa62131578e8777`，包含 `x86_64 arm64`；`codesign --verify --strict --deep` 通过，但签名为 ad-hoc、无 Team ID，并带有 `get-task-allow=true`，因此不是正式签名 Release 验收。构建期间没有运行 Flutter/Dart 测试；`app/lib` 与 `app/macos` 无未提交源码差异，预先存在的 `pubspec.lock` 修改未参与暂存或提交。
- **启动结果：**按产物绝对路径启动这份 Release app 后，从 Mac Host 设置点击“启动 Host”。约 3 分 39 秒后界面仍显示“正在启动…”，`47321–47323` 均无监听；没有出现钥匙串授权对话框，也没有输入密码。抽样进程 CPU 约 91.2%，这是单次观察而非受控性能基准。
- **线程证据与代码对应：**`sample` 中 `io.github.guog962464.aggregate.host-identity` 线程反复位于 `SecItemCopyMatching` / `SecItemCopyMatching_osx`、`SecKeychainItemCopyContent` 与 `ItemImpl::getContent` 调用栈。当前源码中该串行队列处理 `loadOrCreate`，而 `MacHostTlsIdentity.loadOrCreate()` 首先读取通用密码项 `active-identity`。这使本次启动停滞定位到 TLS 身份读取路径；但没有识别其具体原因，也没有证据可区分单项访问控制、项目数据状态或系统 Security 服务问题。
- **钥匙串与范围：**本机 Security API 回读 login Keychain 状态为 `0`、flags `7`，其中 `kSecUnlockStateStatus=1`，说明本次检查时 login Keychain 整体处于解锁状态；它不能证明该特定 item 的 ACL 或内容可访问。未读取、修改或删除任何 Keychain item/ACL，未尝试重建身份，也未把用户提供的密码输入到任何窗口。另一次 Host 未启动的干净 Release 窗口观察到 AppKit 负尺寸 view geometry 日志；目前没有证据将其与此次 Keychain 读取挂起关联。
- **清理与判定：**Release 进程已正常退出，钥匙串检查窗口已关闭，Host 端口无监听。此轮没有使用 Android 设备，也没有创建邀请、配对、授权或发起 RPC。当前源码 Release 构建成功，但 Host 启动未完成；这项当前 HEAD 证据不能由前一节基于旧版 Release 的 NSD 通过替代。A5.4/A5.5 保持开放，TLS 身份读取/Host 启动验收仍待解决。

#### 2026-12-02 同一 Release 的启动超时复跑与隔离 Keychain 查询

- **UI 超时回滚：**在不激活窗口、保持 ChatGPT 前台的情况下，从该 Release 设置页语义点击“启动 Host”。新进程 PID `33470` 的 UI 从“正在启动…”约 30 秒后转为“启动失败”，显示“Host 启动失败。请检查 Keychain、网络接口和本地网络权限后重试。”；之后按钮恢复为“启动 Host”。因此，前次约 3 分 39 秒仍显示启动中的观察没有在新进程复现，当前可确认的是 UI 的 30 秒失败回滚。回滚后 `47321–47323` 仍无监听，SecurityAgent 没有可见窗口。
- **原生线程仍挂起：**在 UI 已显示“启动失败”后采样同一进程，`io.github.guog962464.aggregate.host-identity` 仍阻塞于 `SecItemCopyMatching` → `SecItemCopyMatching_osx` → `SecKeychainItemCopyContent` → `ItemImpl::getContent`。故 Dart 层准备超时会恢复 UI 状态，但底层身份读取线程当时仍未返回；不能据此判定后续重试或线程恢复行为。
- **只读差分查询：**对同一 login Keychain service/account 的通用密码项，属性查询成功且约 0.019 秒，匹配全部记录得到 1 项且约 0.009 秒；请求秘密数据的查询在默认、`LAContext.interactionNotAllowed=true` 及 `kSecUseAuthenticationUIFail` 条件下均超时。将旧式 `SecKeychainSetUserInteractionAllowed(false)` 设为 false 后，同一数据查询在约 0.013 秒返回 `-25293` (`errSecAuthFailed`)。这提示数据读取路径涉及授权/交互，但没有确定具体原因。
- **对照与 ACL 边界：**全新临时 Keychain 中的合成通用密码项通过相同数据查询在约 0.001 秒成功；只读 ACL 检查显示当前 Release 可执行文件列在该 login 项的 Decrypt ACL 所信任的 7 个应用中。因此，现有证据不支持“当前应用简单地不在该 ACL 中”这一解释，也不能证明该项内容本身可读。诊断探针没有输出秘密值，也没有更改或删除 Keychain 项/ACL。
- **更新后的判定：**已复现当前源码 Release 的 UI 超时提示及无监听状态，并将挂起范围缩小到 login Keychain 的特定项目数据读取路径；确切授权状态、项目内容状态或系统 Security 服务根因仍未确定，也没有修复。之前较旧 Release 的 Android NSD/WSS 结果与此当前源码构建互不替代；A5.4/A5.5 及当前 Release Host 启动验收继续开放。

#### 2026-12-02 前台 Keychain 提示与一次性许可复核

- **授权提示：**从精确 Release 产物前台进入 Mac Host 设置并启动 Host 后，SecurityAgent 显示 Aggregate 请求访问 login Keychain 中 service `io.github.guog962464.aggregate.host.tls.v1` 的机密信息，并要求登录钥匙串密码。提交了一次密码尝试（工具输入未包含原消息末尾的句点，是否属于密码字符无法确认），并选择一次性“允许”，没有选择“始终允许”。
- **结果边界：**随后 SecurityAgent 同时显示一个已结束的临时诊断进程 `aggregate-active-identity-probe` 请求，以及另一个 Aggregate 请求。为避免把授权授予诊断程序，拒绝了临时请求；Aggregate 请求随后隐藏，UI 最终仍转为“启动失败”，`47321–47323` 无监听。无法确认第一次密码/一次性许可是否已被生产查询消费，也不把它判为密码错误或 ACL 变更。没有选择“始终允许”，没有修改/删除身份数据或 ACL。
- **停止与恢复：**后续新 Release UI 复试在进入设置页转场后窗口短暂消失/无障碍不可读，未提交完整形式的密码，也没有出现新的 SecurityAgent 提示或再次触发 Host。按 PID 优雅关闭 Release 进程，确认 Aggregate 与 SecurityAgent 均退出、Host 端口无监听，并确认 ChatGPT 恢复前台。没有操作 Android 设备、ADB 或局域网。
- **阶段判定：**这次确认启动受登录钥匙串交互影响，但一次性许可未带来可验证的 Host 运行状态；身份读取具体授权结果和挂起根因仍未解决。A5.4/A5.5 与当前源码 Release Host 启动验收继续开放。

#### 2026-12-02 当前源码 Release Host 启动成功（单次钥匙串许可）

- **钥匙串交互：**以构建源码 HEAD `5aba23884de6504bd6709184fd451ae52fb8009c` 的 Release 产物启动 PID `35151`。Mac Host 设置页启动时，SecurityAgent 先请求读取 login Keychain 中 `io.github.guog962464.aggregate.host.pairings.v1` 的机密信息，再请求访问同名钥匙串密钥；两次均输入用户提供的登录密码并选择一次性“允许”，没有选择“始终允许”。随后设置 UI 显示“运行中”。没有更改或删除 Keychain item/ACL，也没有写入新的配对授权。
- **监听与发现：**`lsof` 确认当前 Release 仅监听 `192.168.8.4:47321`，`47322–47323` 无 listener。`dns-sd -B _aggregate-host._tcp local.` 收到 `Aggregate-93cc2b18` 的 Add 事件（interface 15）。设置面板显示暂无待批准设备，已有四条只读配对记录。Host 当前保持运行，等待已配对 Android 只读重连。
- **Android 范围：**唯一已连接 ADB 设备为 `AEMN022427001360` / LGE AN10，地址 `192.168.8.7/24`，与 Mac 同属 `192.168.8.0/24`。开始只读重连前发现该设备正处于 Android Settings；为避免与并行 A7.6 真机工作重叠，未进行连接、配对或 RPC。仅启动并随后 force-stop 了普通 `io.github.guog962464.aggregate` 包，删除临时 `/sdcard/aggregate-window.xml`；没有操作系统设置、撤销授权或启动 testnode/NodeProbe。
- **有效结论：**这次通过用户输入登录密码和两次一次性许可，当前源码对应 Release 的 Host 已成功启动并通过监听/Bonjour 检查，修正了此前“当前源码 Host 启动仍未完成”的状态。该结果不等于 Android 读 RPC、正式签名/发布权限、TLS 身份轮换、16 KB 实机或 A5.5 业务验收；A5.4/A5.5 仍开放。当前 Host 保持运行。

#### 2026-12-02 当前源码 Release 与已保存 Android Host 只读重连

- **设备与二进制边界：**Mac 使用前节构建于源码 HEAD `5aba23884de6504bd6709184fd451ae52fb8009c` 的 ad-hoc universal Release；当前 app 源码树相对该构建输入没有后续代码修改。手机为 LGE AN10 / Android 15/API 35 / arm64 / 4 KB，安装普通产品包 `io.github.guog962464.aggregate` 0.3.7/versionCode 8。Mac `192.168.8.4`、手机 `192.168.8.7/24` 位于同一 `192.168.8.0/24`。
- **已保存 Host 重连：**Host 启动后，Android 设置中的既有“这台手机”记录显示离线且有 1 个局域网地址；从“Host 操作”选择“连接 Mac Host”。UI 由“连接中”变为“在线 · 1 个局域网地址”，Mac 侧 Host listener `192.168.8.4:47321` 接受连接。该路径使用原有 Host ID、证书 pin、设备密钥和只读授权；没有生成邀请、提交配对申请或新增/修改 grant。成功状态证明本次已保存身份能与当前 Release Host 完成 WSS 握手及 TLS pin 校验，客户端握手包含 `host.hello`。
- **只读业务数据：**随后打开连接页，界面列出 Mac 提供的“网易云音乐”和“CLI 程序”，状态为“就绪”；页面播放器状态标注“声音由配对 Mac 输出”。该页初始化会读取 `connection.list` 并自动查询 `capability.search`，因此验证了当前 Host 的这两条只读 RPC 路径；精确请求次数、原始 JSON 响应未采集。没有执行 CLI action、terminal、MCP tool、setup、登录、播放或其他写操作。
- **清理与结果：**普通 Android 包已 force-stop，原新闻 App task `47386` 恢复为前台，临时 `/sdcard/aggregate-window.xml` 已删除；Mac Release Host 已优雅关闭，`47321–47323` 无 listener，ChatGPT 恢复前台。未启动 testnode/NodeProbe。当前 Host-start 与 saved-Host read-only reconnect 通过，但手机仍是旧 0.3.7 包，Mac Release 仍为 ad-hoc；正式签名/本地网络权限、日常身份轮换、16 KB 真机、A5.5 生产业务链路仍未验收，故 A5.4/A5.5 不整体关闭。

## 2026-12-02 A5 隔离 Apple Development 签名 Host 构建（15:35–15:47 Asia/Shanghai）

- **隔离构建：**在 `/private/tmp/aggregate-macos-development-signing-1b10b12` 的 detached worktree 上，以源码 HEAD `1b10b128846131cb661d87888fba46d714808fbc` 构建 macOS Release。`flutter build macos --release --no-pub` 与使用本机 Apple Development 签名身份、Team ID `ZXH446KY8R` 的 `xcodebuild` 均成功；worktree 中 `pubspec.lock` 未修改。应用 bundle ID 是 `io.github.guog962464.aggregate`，主可执行文件为 universal `x86_64 arm64`，SHA-256 `02691afc3bb16e29d5bb6c051f27bad278afaa8cf607cf1eea03bb4cf7f1ef1b`。
- **签名边界：**`codesign --verify --deep --strict` 通过，应用满足其 designated requirement。签名链为 Apple Development；签名 entitlements 包含 `com.apple.security.network.server=true` 和 `com.apple.security.get-task-allow=true`。这证明了具备 Team ID 的开发签名构建可产出并通过本机代码签名校验，不是 Developer ID Application 分发签名，也没有证明公证、Gatekeeper 分发路径或 macOS Local Network 授权结果。
- **Host 运行尝试：**从该 Release 的 Host 设置触发启动后，窗口短暂显示“正在启动…”。随后的 `agent-desktop wait` 因 `NSWorkspace app inventory timed out` 返回超时，不能把它当成启动失败或成功证据。后续只读核对时该 app 没有可见/可访问窗口，没有可见 SecurityAgent 窗口；`47321–47323` 均无 listener。对 PID `39558` 的 3 秒样本中，主线程处于 AppKit 事件循环，样本未包含 `host-identity` 或 `SecItemCopyMatching` 栈。没有捕获到 Bonjour 广播、Android 配对或 RPC，因此这次开发签名构建的 Host 启动与本地网络授权仍未验收。
- **清理与判定：**已向本次启动的 PID `39558` 发送 TERM 并确认进程退出；`47321–47323` 无 listener。未修改 Keychain 项、ACL、源码或用户数据；该 Host 试验没有连接 Android 设备。本次是隔离的签名构建边界实验，不替代此前基于不同 ad-hoc Release 的 Host/WSS 成功记录；A5.4/A5.5 的生产签名 Host、授权持久性、日常身份轮换和业务流程仍保持开放。

## 2026-12-02 A5.5 当前 checkout 直连 LAN fixture 真机复验

- **运行命令：**`python3 app/tool/run_android_host_setup_e2e.py --device AEMN022427001360 --host-address 192.168.8.4`，源码 HEAD `b6dda3eac8e2667705742a9defdccffe8806ce44`。Mac `en0=192.168.8.4/24`，LGE AN10 `wlan0=192.168.8.7/24`，设备 Android 15/API 35/arm64，`PAGE_SIZE=4096`。
- **实机结果：**runner 终态输出 `Mac LAN WSS fixture: PASS` 与 `Android physical Keystore + WSS setup flow: PASS`。这是手机 Android Keystore 经真实私有 LAN 到 Mac 临时 WSS fixture 的验收；WSS 走 LAN endpoint，ADB reverse 只供 fixture 的断流控制端口。测试调用普通当前 checkout 客户端代码。
- **fixture 范围：**使用临时测试证书、隔离 HOME/MacRuntime data、fake Node/npm/mpv/ncm-cli 和 MCP 服务；Android 测试断言覆盖配对/setup、CLI 权限、TUI PTY、HTTP/stdio MCP 与断开/重连流程。Netease/CLI/MCP 均为 fixture；不含真实网易云登录/播放，也不是 production Host。runner 清理日志和 fixture 目录，因此本次仅记录终态 PASS，不保留可复核的单项计数。没有调用 macOS Keychain。
- **清理与设备状态：**runner 已移除 `io.github.guog962464.aggregate.integration` 及其 test package、删除 ADB reverse、结束 Mac fixture；普通 `io.github.guog962464.aggregate` 包仍安装。随后重新启动普通 Aggregate；它当前全屏显示，原双应用分屏未自动恢复，News task 保留但隐藏。`47321–47323` 无 listener。没有操作生产 grant、真实账号、NodeProbe/testnode、系统设置或权限。
- **验收边界：**本次刷新了当前 checkout 的隔离 direct-LAN、实体 Keystore、WSS 与合成业务链路证据；不能替代 production Host/Keychain、真实账号/CLI 配置、生产签名或 16 KB 设备运行。A5.4/A5.5 仍开放。

## 2026-12-02 晚间普通包连接页当前状态回读

- 在 LGE AN10 / Android 15 / API 35 上，只读检查仍安装的普通 Aggregate 产品包。从工作台打开“连接”页后，显示空状态“还没有连接。添加一个连接开始使用。”；“设置”页只显示外观和快捷操作，本次未见 Host 记录入口。连接页截图见 [晚间空状态](screenshots/android-a7.6/10-evening-empty-connections.png)。
- 未点击添加连接、未读取或复制邀请、未启动配对/连接、未修改应用数据或设备设置，也未调用 macOS Keychain、生产 Host、LAN 或 NodeProbe。检查后已返回“工作台”。
- 该现场 UI 状态与本文前述已保存 Host WSS 重连记录中的“手机记录保留”不同。此次观察不能说明差异原因，也不推翻先前基于其当时包、Host 和配对记录完成的历史成功；需在允许访问 Keychain 的时段后，按只读步骤复查普通包当前连接持久化，并在建立已知 Host 记录后继续生产 Host 离线/错误态验收。A5.4/A5.5 仍开放。

## 2026-12-02 A5 Android Host 元数据离线持久化定向测试

- 在 `app/` 对 `test/android_host_pairing_client_test.dart` 运行完整文件 `nice -n 19 flutter test --no-pub --reporter expanded test/android_host_pairing_client_test.dart`，12/12 通过；其中 public pairing metadata reload 用例单独筛选也为 1/1。文件覆盖邀请解析、配对与 RPC 签名、审批/鉴权错误、身份轮换、持久化/离线恢复、自动重连、显式断开取消重连、轮换清理保存 Host 与失败分类。所有身份/connector 都是 fake，存储使用 `Directory.systemTemp`。
- 该结果验证的是当前代码在临时目录下的 pairing-client 行为，没有读取普通产品包的真实私有目录，也没有连接 production Host，因此不能解释晚间普通包的空连接列表或关闭 A5.4/A5.5/A7.6。没有访问 Keychain、手机/ADB、Host、LAN，也没有运行无障碍测试。

## 2026-12-02 A5 已保存离线 Host 卡片 Widget 核对

- 在 `android_host_settings_panel_test.dart` 新增离线已保存 Host 渲染用例：面板显示 Host 名称、离线状态及局域网地址数；“Host 操作”菜单显示“连接 Mac Host”和移除入口。断言 manager 始终未连接，未触发连接动作。
- 在 `app/` 合跑 `flutter test --no-pub --reporter expanded test/android_host_settings_panel_test.dart test/android_host_pairing_client_test.dart`，15/15 通过（面板 3 项、配对客户端 12 项）。Widget 使用预置的 fake manager；配对客户端使用 fake 身份/connector 与临时目录。无 Keychain、Android Keystore、手机、Host 或 LAN 操作。
- 此结果证明当前 Flutter Widget 在已有 Host 元数据时能呈现离线卡片，不证明 Android Runtime 启动后已从该普通包的真实 `files/hosts.json` 加载 Host，也不证明产品 UI/Host 离线错误流程。A5.4/A5.5 与 A7.6 production Host 验收继续开放。

## 2026-12-02 普通包 app-private Host 注册表只读核查

- 在 LGE AN10 上只读查询普通包 io.github.guog962464.aggregate（versionName 0.3.7、versionCode 8、DEBUGGABLE）。Android 原生目录 channel 将 applicationSupportDirectory 映射到 Context.filesDir；AndroidRuntimeStore 在此目录以 hosts.json 保存 Host 元数据、以 connections.json 保存工作台连接。
- 使用 adb exec-out run-as io.github.guog962464.aggregate ls files 得到 activity.json、hosts.json、profileInstalled；没有 connections.json。只把 hosts.json 读入本机校验程序，不输出记录值：330 bytes，SHA-256 e720acb5d1c8d32f3756e8aea5c7f21e9e17ac91fba942e80c93d98c582d0045；JSON schemaVersion 为 1，含 1 条 Host 记录、1 个 endpoint。19 项结构、类型、Host ID/证书哈希格式、时间字段和 WSS 私有 IPv4 endpoint 检查通过，字段符合当前 AndroidPairedHost.fromJson 与 AndroidHostTarget.validate 的约束。没有实际启动 Dart manager 读取这份文件，故不把结构核对表述为运行时恢复通过。
- 这解释了为什么当前连接页可以为空：该页读取的 connections.json 不存在；它不表示 Host 注册表为空。之前设置页未见 Host 入口与本次文件中的一条 Host 元数据并存，具体 UI 是否会加载/显示该记录，以及历史状态为何变化，仍未知。
- 本次只读检查时 Android 前台仍是另一项目的 NewsDetailH5Activity；没有切换前台、启动 Aggregate、连接 Host、读取 Android Keystore 私钥或访问 macOS Keychain/LAN。普通包的 Host 元数据目前可供后续离线 Host 场景检查，但 A5.4/A5.5 生产流程与 A7.6 真机错误态仍未验收。
- 对 filesDir 做 names-only 的 find 扫描仅列出 profileInstalled、activity.json、hosts.json；maxdepth 3 内未发现 app_flutter 子目录中的旧 connections.json 或其他连接文件。未读取 activity.json 或其他文件内容。
- 源码核对发现 main.dart 将 AndroidRuntimePort.hostManager 传给 AndroidHostSettingsPanel；SettingsPage 的 Android/standard 布局把 platformSections 放在“数据与隐私”之后、“关于 Aggregate”之前，Host 卡片需要滚动到设置页下段。已安装 APK（3eb1b49e…）与当前源码新构建的独立 APK（SHA-256 d26c6a1bb87d373f136626f77e9d71ad4004b029f64db8a21caf02e4014dea53，543 个 ZIP 条目）都含 AndroidHostSettingsPanel 和“已保存的 Mac”等标记。新包只生成在 /private/tmp/aggregate-host-panel-current-source-debug-2026-12-02.apk，未安装；本机 app/build/app/outputs/flutter-apk/app-debug.apk 已恢复到此前 SHA-256 2d19b53c227c5e4a4d0a771fc481db47260e3cc556051d30148fff1c85b323b0。先前 18:20 的本机 APK 不含这些面板标记，说明那个本地产物不是本次当前源码的有效 UI 参照。
- 这让先前“设置页未见 Host 入口”与当前源码/已安装 APK 含该面板相容：旧截图只观察到外观和快捷操作，面板位于更下方；但没有在当前前台新闻页期间切换回 Aggregate 滚动确认，故不能说 Host 卡片已在 UI 恢复或离线状态已验收。

## 2026-12-02 A5 已保存 Host 重连失败态离线 Widget 回归

- 在 `android_host_settings_panel_test.dart` 增加 fake HostManager 的重连失败用例：预置一条离线 Host，用户选择“连接 Mac Host”后 fake 返回 `StateError`；面板显示“连接 Mac Host 失败，请检查局域网和 Host 状态。”，保留 Host 名称与离线状态，且只调用一次连接、不建立会话。
- 定向命令 `flutter test --no-pub --reporter expanded test/android_host_settings_panel_test.dart test/android_host_pairing_client_test.dart` 通过 16/16（面板 4 项、配对客户端 12 项）。
- 这是 Flutter Widget + fake HostManager 错误映射/UI 保留验证，不覆盖 AndroidRuntimePort 从真实 `files/hosts.json` 水合，也不覆盖 production Host/WSS 的真实不可达错误。当前普通包只读快照有 1 条 Host registry 元数据但无 `connections.json`，不能据此宣称真实面板已加载/显示该记录。无 Keychain、Keystore、手机、Host 或 LAN 操作；A5.4/A5.5 与 A7.6 production Host/UI 验收仍开放。
- 随后尝试以 `AndroidRuntimeStore` 临时文件和真实 `AndroidHostManager.load()` 组合 Widget；目录创建、写入、加载均改放 `tester.runAsync`，但定向用例 30 秒内仍无进展，手动中止，root cause 未定位。该失败仅表示 Flutter test harness 未完成，不作为产品错误或通过证据。已恢复到本提交中的 fake-manager 版本，并重跑同一 16 项定向测试，16/16 通过。

## 2026-12-02 A5 普通包已保存 Mac Host 卡片真机核对

- 在 LGE AN10 / Android 15 / API 35 上，将已安装普通 Aggregate 包带到前台并滚动至“设置 → Mac Host”。产品 UI 实际显示“已保存的 Mac”卡片，名称为“这台手机”，状态为“离线 · 1 个局域网地址”；打开卡片菜单可见“连接 Mac Host”动作，未选中。截图：[普通包已保存 Host 离线卡片](screenshots/android-a5/host-card-offline-2026-12-02.png)。
- 前后只读 app-private 回读中，`files/hosts.json` SHA-256 均为 `e720acb5d1c8d32f3756e8aea5c7f21e9e17ac91fba942e80c93d98c582d0045`；目录仍只有 `activity.json`、`hosts.json`、`profileInstalled`，没有 `connections.json`。这直接确认普通包的真实 AndroidRuntime 启动路径从已保存 Host registry 水合并渲染离线卡片，同时说明工作台连接列表为空与 Host 元数据存在可以并存。
- 没有请求配对、扫描/粘贴邀请、选择“连接 Mac Host”、旋转设备身份或发起 RPC；没有改数据/权限/系统设置。验收后已恢复原用户前台 `com.cbdn.news/com.zjonline.xsb.loginregister.activity.FirstOpenAppWebActivity`（task 47386）。本轮未触发 macOS Keychain；无障碍/TalkBack 未测试。
- **验收边界：**普通包真实 UI 的 Host registry hydration 与离线卡片展示通过；不覆盖 production Host/WSS 不可达后的运行时错误、实际重连、A5.4 身份轮换/生产签名权限、A5.5 业务流程或 A7.6 完整错误矩阵。Android 16 KB 实机门槛仍开放。

## 2026-12-02 A5 离线 Host 连接前的 Android 身份访问顺序

- **触发与约束：**普通包的真实 Host 卡片显示离线；此前源码顺序会在 `AndroidHostPairingClient.authenticate()` 先调用 `_loadDeviceIdentity()`（Android Keystore MethodChannel），再尝试 WSS。用户明确规定每日 18:00 至次日 09:30（Asia/Shanghai）不申请钥匙串访问。改代码与 fake-test 阶段没有点真实连接或访问 Android Keystore/macOS Keychain；随后进行的离线错误态实机操作见下一节。
- **实现：**`requestPairing()` 与 `authenticate()` 现在先连接并验证 pinned WSS/subprotocol，再在发送 `host.pair.request` 或 `host.auth.begin` 之前读取设备身份。若 WSS 连接失败，不读取身份；若身份加载失败，既有 `finally` 会关闭已建立的握手 socket。
- **离线验证：**`android_host_pairing_client_test.dart` 的 fake connector 在 WSS 阶段分别注入 `hostUnavailable` 与 `tlsPinMismatch`，对 pairing 和 authenticate 两条路径断言 identity `loadCount` 均为 0，且未留下 socket。配对客户端文件 13/13 通过；与 `android_host_socket_connector_test.dart` 合跑 22/22（客户端 13、connector 9）通过。对修改的两个 Dart 文件执行 `dart analyze` 无问题。完整 `flutter analyze --no-pub` 仍被工作区已有且本轮未修改的 `app/tool/ui6_idle_frame_probe.dart:42,46` 两处 `defaultTargetPlatform` 未定义阻断。
- **验收边界：**本节代码改动与 fake-based 回归本身不验证 Android Keystore/MethodChannel、真实离线 Host、production WSS 或连接失败 UI；下节另有单一 4 KB Debug 包离线错误态实机证据，但没有对 Android identity MethodChannel 做调用计数。WSS 成功后仍会读取 Android Keystore 并继续配对/认证。A5.4/A5.5 与 A7.6 production 错误态仍开放；日常身份轮换、正式签名和 16 KB 真机也未因此验收。
- **retrieval_feedback：**重读本日真实 Host 卡片离线快照、`AndroidHostManager._connectHost()` 和 `AndroidHostPairingClient` 当前调用顺序，并与 `AndroidHostDeviceIdentity` MethodChannel 实现核对；采用“连接动作会先访问 Android Keystore”的已验证发现，针对离线失败早退顺序修正，未把 fake test 扩大为平台密钥或 production Host 结论。

## 2026-12-02 A5 普通包离线 Host 错误态真机验收

- **设备与包：**LGE AN10 / Android 15 / API 35 / arm64 / 4 KB；更新安装了当前源码 Debug APK（`io.github.guog962464.aggregate` 0.3.7/code 8，APK SHA-256 `41d2c565ba622c4ff61af329cc9e17bcad7e1789a5bad04d4cfa7fdad0e1032e`），`adb install -r` 保留了原应用数据。已保存 Host 卡片实际显示“这台手机 · 离线 · 1 个局域网地址”。Mac `47321` 在操作前没有 listener。
- **错误态：**从真实 Host 操作菜单选择“连接 Mac Host”后，产品界面显示“找不到 Mac Host，请确认两台设备在同一局域网并且 Host 正在运行。”；卡片仍为离线，Aggregate 继续处于前台，没有观察到崩溃。证据截图：[普通包离线 Host 错误态](screenshots/android-a5/host-offline-error-2026-12-02.png)，1312×2848，SHA-256 `327ca981b3e9eb51341546300a4a3ec968f6e907da3e58cfae36ce55b893a266`。
- **触发与提示位置：**操作前 UI hierarchy 显示已保存卡片的“Host 操作”菜单项“连接 Mac Host”，选中后出现对应错误。源码中该菜单的 `connect` 分支调用 `_connect(host)`；错误文字写入面板共享 `_error`，实际位于邀请表单后、已保存列表前。截图证明的是错误提示与离线卡片同时显示的最终面板状态；点击来源由操作记录和源码路径确认。
- **数据与安全边界：**操作前后 `files/hosts.json` SHA-256 都是 `e720acb5d1c8d32f3756e8aea5c7f21e9e17ac91fba942e80c93d98c582d0045`，连接失败后记录仍显示；没有配对、业务 RPC、数据或设置修改。Mac 端没有 Host listener，也没有请求 macOS Keychain。代码中当前 `hostUnavailable` 在 `_connect()` 阶段返回，早于 identity port；对应 fake identity 测试覆盖 pairing/authenticate 的 `hostUnavailable` 与 `tlsPinMismatch`，四种组合 `loadCount=0`。真机本身没有对 Android Keystore MethodChannel 做调用计数，因此这一点的直接调用次数仍未观测。
- **恢复与判定：**删除了临时 UI hierarchy 文件，按已确认 task ID 将 `com.cbdn.news/...FirstOpenAppWebActivity` / task `47386` 恢复至前台，并以 `topResumedActivity` 回读确认；LockTask 最终状态为 `NONE`。这关闭单一 4 KB Debug 普通包、全屏、Mac listener 不存在时的真实离线错误 UI 子项，不是 production Release Host 或 Keychain 验收。A5.4/A5.5 与 A7.6 其他矩阵仍开放；16 KB 真机继续缺失。

## 2026-12-02 A5 真实 Store 到 Host 面板的离线 Widget 回归

- **触发：**此前一次真实 `AndroidRuntimeStore`/`AndroidHostManager.load()` Widget 实验在 30 秒内无进展并被手动中止，原始临时用例已移除，原因未知。本次用较小的反馈环重建同一条 Dart 数据路径：在测试临时目录写入一条合法 `hosts.json`，由真实 `AndroidHostManager.load()` 读取，再把 manager 交给真实 `AndroidHostSettingsPanel`。
- **结果：**新增 `android_host_settings_panel_test.dart` 用例检查 manager 加载 1 条 Host，并确认面板渲染“家庭 Mac”和“离线 · 1 个局域网地址”。创建目录、写文件和 `load()` 分别有 3 秒超时，临时目录在 teardown 删除。目标用例 1/1 通过；面板与 pairing-client 两个测试文件合跑 18/18；该测试文件 `dart analyze` 无问题，`dart format --output=none --set-exit-if-changed` 报告 0 项格式变化。
- **结论边界：**这闭合 Dart `AndroidRuntimeStore(temp directory) → AndroidHostManager.load() → AndroidHostSettingsPanel` 的 Widget 测试覆盖缺口；历史 30 秒挂起没有在最小用例中复现，根因仍未知，不声称已修复历史测试挂起。它不调用 `AndroidRuntimePort` 的真实 `filesDir` MethodChannel，也不覆盖已安装产品从 app-private `files/hosts.json` 水合、Keystore、production Host/WSS 或 A5.4/A5.5 端到端流程。
- **环境与安全：**在 checkout HEAD `ae34a32058f130517a33f024bf651bf74a3e63d9` 上验证，命令使用 `flutter test --no-pub`，未执行依赖解析；工作区已有的 `pubspec.lock` 改动未修改、未提交。测试只读写系统临时目录并访问本地 Widget；未访问 Keychain/Keystore、设备/ADB、Host、LAN 或 UI，也未运行无障碍专项。A5.4/A5.5 继续开放。

## 2026-12-03 A5.4 当前 checkout 身份轮换覆盖澄清

- **现有集成覆盖：**`integration_test/android_host_setup_e2e_test.dart` 构造真实 `AndroidHostManager` 与 `AndroidHostPairingClient(identity: const AndroidHostDeviceIdentity())`；后者通过 MethodChannel 调用 Android Keystore。首次 Host/连接 fixture 建立后，测试调用 `manager.rotateDeviceIdentity()`，断言 Host 记录已清空且新 `deviceId` 不同，然后以新身份对同一 fixture 发起并完成第二次配对。Host 使用真实 CryptoKit 设备签名校验，因此重配通过意味着新活动密钥完成了签名握手。
- **可复现性证据：**`app/tool/run_android_host_setup_e2e.py` 设置 `aggregateIsolatedIntegration=true`，运行上述 integration test；Android 应用 ID 为 `io.github.guog962464.aggregate.integration`。2026-12-02 在源码 HEAD `b6dda3eac8e2667705742a9defdccffe8806ce44` 的实体 LGE AN10 runner 记录 `Mac LAN WSS fixture: PASS` 和 `Android physical Keystore + WSS setup flow: PASS`。轮换调用在该测试源码中自 `aecbd0cf` 已存在；从记录 HEAD 到当前 HEAD，测试、runner、Android Keystore bridge 均无差异。
- **更正及边界：**`android_host_identity_test.dart` 单独只覆盖 `delete()` 后 `loadOrCreate()`；但据此判断当前 checkout 没有显式 `rotate()` 集成覆盖是不完整的，较大的 `android_host_setup_e2e_test.dart` 已通过真实 MethodChannel 调用该方法。该运行使用 `.integration` UID、测试 HOME/Host 和临时 Store 目录，不触碰普通产品包身份或生产 Mac grant；它不验生产 Host/Keychain、正式签名 Release、既有生产授权撤销或 rotation 失败回滚。A5.4/A5.5 仍开放。
- 本次只核对已提交源码、runner 和历史验收记录，没有重跑设备测试、访问 Keychain/Android Keystore、启动 Host/LAN 或更改产品身份。

## 2026-12-03 A5.5 fixture 覆盖与 production gate 区分

- **当前 checkout fixture 覆盖：**`app/tool/run_android_host_setup_e2e.py` 创建隔离 Mac Host/MacRuntime、测试 TLS 身份、临时 HOME 与临时数据目录，并以 `aggregateIsolatedIntegration=true` 在实体机运行 `integration_test/android_host_setup_e2e_test.dart`。Android 侧真实使用 Keystore、配对签名、TLS pin 和 WSS。用例包含 setup 检测/测试/保存、重复保存拒绝、草稿丢弃、轮换后重配、按逐连接 grant 拒绝/允许 CLI 与 MCP tool、HTTP/stdio MCP resources/prompts/tools、TUI PTY 输入与 resize、断连时 PTY 子进程退出、测试 TCP 隧道中断后的自动与手动重连。
- **fixture 不代表真实业务：**runner 提供 fake Node/npm/mpv/ncm-cli/MCP。Netease 的 `login` fixture 明确输出“fixture login is disabled”，`music.state` 只返回 idle fixture 状态；没有真实网易云账号登录或播放。`--host-address` 把客户端连接到 LAN 上的临时 WSS fixture，并不会把 Mac Host 或其 CLI/账号变成生产服务。2026-12-02 实体机 PASS 是可靠的 Android Keystore/WSS 与合成业务链路证据，但不是当前源码 production Host 的成功业务 RPC。
- **Production evidence 与下一门槛：**此前普通 Android 包在 2026-12-02 与 2026-11-23 的旧 Mac Release 上完成的是只读配对/connection list、自动 capability search 和 NSD 选址重连，不能证明当前 HEAD Host binary 或生产 CLI/TUI/stdio MCP setup/call。下一项应在当前源码 Host 能安全启动并绑定获批 scope 后，使用普通 Android 包完成一个界定清楚的 production WSS 业务操作；production Host 的 `active-identity` Keychain 挂起仍未解决。真实网易云登录/播放如需纳入 A5.5，需有明确可用的测试账号与授权范围。A5.4/A5.5 总验收继续开放。
- 本次为只读源码/记录核对，没有重跑测试、启动 Host、访问 Keychain、Android Keystore、设备/ADB 或 LAN。

## 2026-12-03 A5 当前源码 Mac Host ad-hoc Release 构建准备

- **构建输入：**在 detached worktree `/private/tmp/aggregate-a5-current-host-nosign-2026-12-03`，基线为提交 `75cb814b6ce1a157198172c49afefa4966352c3b`；`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功，worktree `pubspec.lock` SHA-256 为 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。`flutter build macos --release --no-pub --config-only` 成功，随后直接以 `CODE_SIGNING_ALLOWED=YES CODE_SIGNING_REQUIRED=YES CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=-` 执行 Xcode Release build，退出码 0 / `BUILD SUCCEEDED`。
- **产物：**`/private/tmp/aggregate-a5-current-host-nosign-2026-12-03/DerivedData/Build/Products/Release/Aggregate.app`，bundle ID `io.github.guog962464.aggregate`，universal `x86_64 arm64`；主可执行文件 SHA-256 `9e9fc3eed98f4a72d909652e5ace3910ff696dcc8b44c5215c2c6008a6f4b601`。`codesign --verify --deep --strict` 通过，签名为 ad-hoc、Team ID 未设置，entitlements 含 `get-task-allow=true` 和 `network.server=true`。这是本地 Host 验证候选，不是正式签名 Release。
- **钥匙串调用边界：**静态核对 `MainFlutterWindow` 只注册 `aggregate/host_identity` MethodChannel；`LocalRuntimePort.live` 构造 Host 与延迟 `loadServices` 闭包；`HostWssTransport.start()` 才执行 `loadServices()` 并调用 `HostTlsIdentityStore.loadOrCreate()`。设置面板的 `initState` 在 Host 非运行时不刷新配对信息，显式“启动 Host”按钮才调用 `hostControl.start()`；身份轮换还需通过二次确认。因此构建阶段和 Host 停止状态下的普通 app 启动没有触发该身份查询的代码路径。
- **本轮边界与后续：**此次只构建、核验签名元数据及读源码；没有启动 app/Host、访问 Keychain、Android Keystore、手机/ADB、LAN 或 UI。按用户设定的 Asia/Shanghai 18:00–09:30 静默时段，后续 Host 启动留待 09:30 后再执行。当前源码 Host 的身份读取挂起、production WSS 业务 RPC、正式签名及 A5.4/A5.5 验收仍开放。

## 2026-12-03 A5 当前 HEAD `5ce06f2` Host 输入连续性

- 只读 `git diff --name-status 75cb814..5ce06f2` 核对 `app/lib`、`app/macos`、app/workspace manifests 和提交版锁文件，结果为空；已构建的 ad-hoc Host 候选与当前已提交产品输入一致。当前工作区根 `pubspec.lock` 仍有未提交变化，不在该 detached worktree build 输入内。
- 重新读取候选主可执行文件 SHA-256 `9e9fc3eed98f4a72d909652e5ace3910ff696dcc8b44c5215c2c6008a6f4b601`，`codesign --verify --deep --strict` 通过；元数据仍是 bundle ID `io.github.guog962464.aggregate`、ad-hoc signature、无 Team ID。此次只核验现有产物，没有重建、启动 app/Host 或访问 Keychain。
- 这仅证明当前提交输入与本地 Host 验证候选连续，不证明正式签名、Host 身份读取、WSS/RPC 成功或 Android 业务闭环。后续需在 09:30–18:00 使用隔离 HOME/data directory 明确启动并验证；A5.4/A5.5 仍开放。

## 2026-12-03 A5 当前源码 App 启动时的 MCP 凭证 Keychain 路径

- **源码调用链：**`main()` 调用 `createRuntimePort()`；macOS 分支进入 `LocalRuntimePort.createLive()`，以 `KeychainCredentialStore` 打开 `MacRuntime`。`MacRuntime._load()` 读取用户数据目录的已保存连接，并逐条调用 `_refreshConnection(..., verifyLogin: false)`。对 `hasCredential == true` 且配置没有内嵌 `authToken` 的 MCP 连接，`_refreshMcp()` 会在建立 MCP transport 前调用 `_credentials.read(entry.id)`；生产 store 将该读取委托给 `flutter_secure_storage` 的 macOS Keychain。故“没有显式启动 Host”只能说明不会触发 Host TLS identity 的 `loadOrCreate()`，不能概括为 App 启动不访问 Keychain。
- **其他启动副作用：**`_refreshMcp()` 随后会连接已保存的 HTTP/stdio MCP 并查询工具等能力；对已保存的网易云 CLI，`verifyLogin: false` 会跳过在线 `login --check`，但仍可能运行 `node/mpv/ncm-cli --version/--help` 检查。以上均是静态调用链结论，本轮没有启动 App、读取连接配置或请求 Keychain。
- **后续启动边界：**待用户定义的每日 09:30–18:00 时段，执行当前源码 Host 实机验收前应使用没有既有 `connections.json` 的隔离 HOME/数据目录，并核对进程实际使用的数据目录，避免触碰用户已保存的 MCP 凭证与服务；显式启动 Host 仍会按既有流程读取 Host identity/pairings Keychain 项。A5.4/A5.5 生产 Host 验收仍开放。

## 2026-12-03 A5 MacRuntime 启动凭证读取回归测试

- 在 `app/test/mac_runtime_test.dart` 增加两项：空数据目录启动时 fake `CredentialStore.read` 次数为 0；已保存且 `hasCredential=true` 的 MCP 连接在 `MacRuntime.open()` 水合时读取对应 fake 凭证，并仅向本机 HTTP fixture 发送 `Bearer fixture-token`。fixture 返回 401，测试确认连接以 unavailable 收尾。
- `nice -n 19 flutter test --no-pub --reporter expanded test/mac_runtime_test.dart` 18/18 通过；`dart analyze test/mac_runtime_test.dart` 无问题；`git diff --check` 通过。提交 `1717785`（`补充启动凭证读取回归测试`）。
- 此测试使用内存 fake store 和 loopback HTTP server，不调用真实 macOS Keychain，也不启动 App、Host、LAN 或设备。它验证 MacRuntime 的条件性读取与 transport 顺序，但不实测 `flutter_secure_storage` 的系统弹窗、访问控制或用户数据。A5.4/A5.5 仍开放。

## 2026-12-03 A5 Host 停止状态配对查询回归

- `mac_host_settings_panel_test.dart` 新增“Host 停止时不查询配对数据”用例：挂载真实设置面板并让 4 秒周期刷新经过 12 秒，断言 Host 仍停止，`pendingRequests()` 和 `pairedDevices()` 均未被调用。该保护可避免 Host 停止期间 UI 自动触发其 Keychain-backed pairing store。
- `nice -n 19 flutter test --no-pub --reporter expanded test/mac_host_settings_panel_test.dart` 6/6 通过；`dart analyze test/mac_host_settings_panel_test.dart` 无问题；`git diff --check` 通过。提交 `98e8bda`（`验证 Host 停止时不查询配对数据`）。
- 用例使用 fake Host/pairing control，不调用真实 Keychain、App、Host 或网络。结合上一节的 MacRuntime 测试，验证范围是启动水合的 fake credential-store 条件和 Host 停止面板不访问 pairing-control；真实 Keychain prompt/ACL 与 production WSS 仍未验收。


## 2026-12-03 A5 当前源码 Host 非激活启动预检

- **候选与启动：**在每日 09:30 Asia/Shanghai 钥匙串静默时段结束后，对现有当前源码 ad-hoc Release 候选执行 `open -g /private/tmp/aggregate-a5-current-host-nosign-2026-12-03/DerivedData/Build/Products/Release/Aggregate.app`。主可执行 SHA-256 为 `9e9fc3eed98f4a72d909652e5ace3910ff696dcc8b44c5215c2c6008a6f4b601`，与既有构建记录一致；`codesign --verify --deep --strict` 通过。进程 PID 66912 启动成功，未使用 `--activate`。
- **实际结果：**启动初期 `list-windows` 短暂读到一个未聚焦的 Aggregate 窗口；之后窗口变为不可见/不可访问，`agent-desktop snapshot --app Aggregate` 返回 `WINDOW_NOT_FOUND`。桌面焦点仍在用户使用的其它应用，因此没有强制激活窗口。没有找到 Host 控件、没有点击“启动 Host”，`47321–47323` 均无 listener，也没有配对/RPC。
- **清理与边界：**本次未出现钥匙串提示、未访问 Keychain/Android Keystore；用 `agent-desktop close-app Aggregate` 优雅关闭本轮启动的 PID 66912，验证该进程已退出、Host 端口无 listener，原桌面焦点未切换。此记录说明非激活启动无法完成 Host UI 操作，不代表 Host 身份读取或服务启动失败；A5.4/A5.5 生产验收未增加通过项。
- 后续仍需在不打断用户当前桌面操作的前提下获得可访问的 Host 窗口，然后按既有只读授权尝试启动/配对；Keychain 若出现请求，使用用户已提供的密码。

## 2026-12-03 A5 当前源码 Host 后台启动动作未能确认

- **隔离运行环境：**在允许访问钥匙串的 09:30–18:00 Asia/Shanghai 时段，使用当前源码 ad-hoc Release 候选和单独空 HOME `/private/tmp/aggregate-a5-host-empty-home-20329e0`。`connections.json` 不存在；启动前 Host 端口 `47321–47323` 均无 listener。进程 PID 56013 的主可执行 SHA-256 为 `9e9fc3eed98f4a72d909652e5ace3910ff696dcc8b44c5215c2c6008a6f4b601`。
- **动作与可观察结果：**未激活前台地读取设置页后，对“启动 Host”控件执行一次 agent-desktop headless AXPress；工具返回 `succeeded / delivered_unverified`，重试策略为 `unsafe`，因此未再次点击。随后候选窗口不再出现在可见窗口列表，`snapshot --app Aggregate` 报 `WINDOW_NOT_FOUND`；重新 `open -g` 未恢复窗口。没有观察到可见系统认证提示；Host 端口始终未监听，隔离 HOME 中没有新增文件。因窗口状态丢失且 click 未验证，不判断 `HostControl.start()` 是否完成，也不判断 Keychain 身份读取是否发生。
- **清理与桌面边界：**确认 PID 56013 仍对应隔离候选后发送 SIGTERM；随后进程退出，Host 端口仍空闲。未使用 `--activate`/headed 自动化，未执行读写 RPC、配对、生成邀请或业务命令，也未改用户连接数据。当前桌面前台未被本操作激活切换。
- **验收结论：**本轮没有可计为通过的 Host 启动、生产 WSS、配对或 RPC 证据；A5.4/A5.5 保持开放。后续需在不打断用户桌面的条件下取得可持续访问的候选窗口，再进行有明确状态回读的只读启动与 pairing/RPC 验收。


## 2026-12-03 current HEAD `090be9a` A5 fail-fast input continuity

- Compared the identity-before-WSS regression baseline `3432d9140830a8b9cb9bb53daf01e825d786b18c` to current committed HEAD `090be9a220bdd41ada94fb08e090ff4bc3903e54`. `app/lib/platform/android/android_host_pairing_client.dart`, `app/test/android_host_pairing_client_test.dart`, `app/test/android_host_socket_connector_test.dart`, `pubspec.yaml`, and `pubspec.lock` have no path differences. The current hashes for the client, pairing test, connector test, and root lock are respectively `2e908be88ff9466efa2a3da833965c0e398eb52e8578bd7f816a8469964adb92`, `132fc009794697d967c2bea9029cce7145061cfbc7534870092e8f1ea7cc7fa8`, `46caf923a26402943e297e691c402737bb11bec82626c23d7670e8d694d24416`, and `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`.
- The existing recorded results (pairing-client test 13/13; paired client plus connector 22/22; targeted Dart analyze clean) therefore still apply to these committed inputs without a rerun. The test iterates `hostUnavailable` and `tlsPinMismatch` across both `requestPairing()` and `authenticate()`, asserting identity `loadCount == 0` and no remaining socket.
- This is fake-connector source/test evidence. It does not observe Android Keystore MethodChannel calls or validate production Host/WSS behavior. A5.4/A5.5 production gates remain open; no test/build, device/ADB, Keychain/Keystore, Host, or LAN operation occurred in this continuity check.
