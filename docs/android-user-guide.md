# Android 内部测试指南

> 更新：2026-12-08。Android 仍是实验版，当前没有可供分发的 Release APK/AAB；本指南用于开发和验收人员。仓库当前产品发布目标仍为 macOS。不要把 Debug 包上传应用商店或作为正式安装包传播。

## 能力与执行位置

| 能力 | 运行位置 | 当前状态 |
| --- | --- | --- |
| Streamable HTTP MCP | Android 手机 | A2.6 曾在 LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机完成回环与外部 HTTPS 闭环；2026-11-20 又用公开只读 HTTPS MCP endpoint 验证当前 setup、发现及 `get_site_info` 调用。该 fixture 不代表用户生产服务，且本轮未切换 Wi-Fi。远程地址必须使用 HTTPS；不要把 Token 放进 URL。 |
| Mac CLI、TUI、stdio MCP | 已配对的 Mac Host | Android 不在手机上启动这些命令。Mac 必须在线、Host 服务必须启动，且本次配对授权必须覆盖目标连接和操作。 |
| 网易云 CLI 与音乐 | 配对 Mac Host | 账号配置、CLI 和播放由 Mac 持有；实际声音从 Mac 的音频输出设备播放。 |
| Android 本机 Node/npm/任意 CLI | 正式 Release 不支持 | 显式 `-Pa3Probe=true` 的 Debug 构建可在连接设置中安装精确版本 npm 包，并把已安装 JS bin 作为一次性 `cliAction` 接到 AndroidRuntimePort。这是内部验收能力，尚未进入可分发版本，不具备独立 UID 沙箱。安装禁用 lifecycle scripts，依赖 `postinstall` 的包可能无法工作；运行 bin 会执行同一 app UID 下的 JS 代码。只使用审核过的可信包。本机 stdio MCP 的真机验证范围见下行。通用 CLI、TUI、原生 addon 和正式 Release 仍未覆盖。 |
| Android 本机 stdio MCP | 含 NodeBridge 的内部验收包 | 在“此 Android 设备”选择“已安装 npm MCP（stdio）”，再选择可信包及其 MCP bin。需要启动参数时，在 JSON 数组中逐项填写，例如 `["--mode", "read only"]`。每个字符串作为一个参数传给 bin，没有 shell 展开。参数随连接明文保存在应用私有目录，请勿填写密码或 Token。测试会启动该 bin、握手并读取功能目录；保存后打开应用会重新连接。最多可同时运行两个本机 stdio 会话，测试连接期间也会占用一个名额。两个名额均被占用时，新增测试会收到提示，已有会话继续运行。已在 LGE-AN10（Android 15，4 KB 页）的隔离 Debug 包上验证两个会话同时调用、重新打开运行时后恢复连接，以及删除其中一个后另一个仍可调用。 |

手机界面按 Android 的连接、调用、活动和播放器场景组织；它和 macOS 共用 Flutter/Dart 产品代码、领域模型及运行契约。共享页面不代表两端具有相同的本机执行能力。

开发人员可按 [A4 隔离 Release 验证](android-a4-progress.md#2026-12-08-隔离-release-验证本机-nodenpm-和-cli)构建使用测试签名的 `.integration` 验收包。LGE-AN10 已验证该包的本机 npm 安装、CLI、终端输出与 stdio MCP。普通 Release 仍不含 NodeBridge。

## 在手机终端运行 npm CLI

包含本机 NodeBridge 的内部验收包会在已就绪的 npm CLI 命令运行页显示「终端」。填写参数并确认后即可打开交互会话。可以输入文本、使用「中断程序」向当前命令发送 SIGINT，或返回运行页关闭会话。普通 Release 仍通过 Mac Host 使用交互终端。

## 更新或重装本机 npm 包

在支持本机 npm 的 Debug 包中，连接绑定到一次具体的安装和命令入口。连接详情会显示已识别的包名、精确版本和 bin。需要换版本时，安装新版本，用它新建连接并验证调用，再按需删除旧连接和旧包。安装同名同版本的新副本也不会自动接管旧连接。

在设置页点“刷新包列表”可以重新读取设备上的包。若清单暂时不可读，留在当前对话框即可重试。刷新会使先前的连接测试失效；原安装或入口已消失时，要重新选择包或入口并完成测试才能保存。

如果安装或移除过程中应用退出，重新打开后请查看工作台提示。安装提示会给出包名和精确版本，移除提示会给出原安装 ID；旧版记录可能只显示操作类型。在包列表中选择对应版本，即可查看并复制安装 ID。若 ID 与待移除的原安装不同，请保留当前安装。相同版本重装后也会得到新 ID。

同名同版本仍在设备上时，重复安装会被拒绝。包列表只能帮助核实当前状态，不能证明某次中断操作已经完成。应用不会自动重做该操作。

如果移除后提示文件清理未完成，包已从列表中移除，文件可能仍占用设备空间。工作台会显示安装 ID 和“重试清理”，确认后才删除该安装的遗留文件。仍在包列表中的安装不会被清理。清理期间可以请求取消，应用会等待最终结果。结果未确认时保留记录，可以再次核对并重试。重新打开应用时，提示来自操作记录，不代表已经检查文件是否仍存在。

## 安装内部 Debug 包

在开发机仓库根目录执行：

```sh
cd app
flutter build apk --debug --no-pub
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

该 APK 使用 Android Debug 测试签名，仅供授权的内部设备验证。当前 arm64 主 App Debug APK 为 124,368,287 字节（2026-11-14 本地构建）；实际大小会随构建依赖和 Flutter 工具链变化。不要将这份包称为 Release 候选包。

Release APK/AAB 现已可构建，AAB 通过 Bundletool 1.18.3 校验；APK/AAB 保持未签名，仓库没有有效的发布签名身份，因此仍不能作为分发包。也没有 16 KB 页真机运行验收。

## 配对 Mac Host

1. 在 Mac 上启动 Aggregate Host，在 Host 设置中生成配对邀请。
2. 在 Android App 的“设备”/Host 页面扫描邀请二维码。
3. 在 Mac 上核对设备名和配对码，只批准当前需要的最小权限。连接向导、连接读取和逐连接执行权限分别控制；不需要的权限不要授予。
4. 等待 Android 显示 Host 在线，再回到功能页选择标有该 Mac 执行目标的能力。

正常使用要求手机和 Mac 能通过局域网访问彼此、Host 正在运行且配对证书仍有效。USB ADB reverse 只用于开发验收，不是常规连接方式。撤销配对后，Android 不会把原本指定 Mac 的连接悄悄切换到手机本地执行。

## 使用边界

- 手机上的 HTTP MCP 请求由 Android App 发出；在连接详情确认服务地址、HTTPS 和授权范围后再使用。
- 远程 Mac 工具只有在 Host 在线且权限足够时才可运行。运行前检查连接名、执行设备、权限和操作参数。
- 网易云搜索、账号和播放由 Mac CLI 执行；检查 Mac 上的账号/播放状态，并从 Mac 连接的耳机或扬声器听声音。手机只显示远程状态与控制结果。
- 运行显示“结果待确认”时，先到活动页查询服务端状态；不要直接重复可能产生副作用的命令。
- Android 15 / API 35 / arm64 / 4 KB 真机通过了已列明的 UI、HTTP MCP 和稳定性验收。未有 16 KB 页实体设备、生产音乐账号与直接 LAN/Bonjour production Host 的完整验收；这些都不是已通过能力。

## 常见故障

| 现象 | 处理 |
| --- | --- |
| 无法安装或系统提示安装来源 | 只在内部测试设备安装本地 Debug APK，并核对包来源。当前没有正式 Release 签名或 Play 发布包。 |
| 普通 Release 没有手机 CLI/npm 适配器 | NodeBridge 只出现在显式启用的内部 Debug 或隔离 Release 验收包。普通 CLI、TUI 或 stdio MCP 可配置在 Mac Host，再从手机选择 Mac 执行目标；Debug 本机 npm bin 的限制见下行和 [A4 实验记录](android-a4-progress.md)。 |
| HTTP MCP 握手失败 | 检查 URL、服务进程、网络、HTTPS 证书、Token 和 Streamable HTTP 支持；Token 单独填写，不放入 URL。远程服务不要使用明文 HTTP。 |
| Mac Host 离线或找不到 | 确认 Mac 和 Host 服务仍运行、两端网络可达、邀请未过期且配对未撤销；需要时从 Mac 重新生成邀请并批准。 |
| 功能显示无权限 | 检查 Mac 上本设备的授权范围及该连接的逐项权限。仅重新连接不会自动扩大授权。 |
| 网易云没有声音 | 播放输出在配对 Mac。检查 Mac CLI 登录状态、mpv、队列和 Mac 当前音频输出；Android 手机扬声器不是当前输出端。 |
| 离开运行页后想找回正在执行的本机 CLI | 打开“活动”，选中该条记录并点“查看运行”，可以继续等待或请求取消同一次命令。原始参数和输出正文不会写入活动文件。如果应用重启时只有运行中的记录，会显示“结果未知”。请先检查命令的实际影响。应用不会自动重跑。 |
| Debug 本机 CLI 点击取消后显示“等待停止结果…” | 运行页会继续接收这一次命令的回执。命令已经结束时仍会显示退出结果和输出。若取消请求未确认，可以再次请求取消。若最终显示“结果未知”，请先检查命令的实际影响，再决定是否重跑。 |
| Debug 本机 CLI 提示参数无效或运行时忙碌 | 参数填在 `argv` 数组里，例如 `["--version"]`。带空格的单个参数保留为一个字符串。允许空数组，最多 32 项，每项最多 2048 个 UTF-16 码元，总计最多 8192 个，不接受空字符。参数被拒或明确提示忙碌时，命令未启动，可以改正或稍后重试。若提示“结果未知”，请先核对命令可能造成的更改。 |
| Node 探针或 Debug 本机 npm bin 失败 | 这是受限 Debug 实验，不等于普通 Release 能力。安装只接受 npm registry 精确版本且禁用 lifecycle scripts；安装明确禁止 Git、本地目录、本地 tarball 和显式 tarball URL 依赖。npm 解析出的 registry tarball 走正常下载和完整性校验。依赖这些来源或安装脚本的包可能无法工作。只安装经过审核的可信包，按 [A4 实验记录](android-a4-progress.md)查看范围和未完成门槛。 |
| 运行结果待确认 | 到活动页检查目标服务状态。只有确认操作未执行后，才按该功能的恢复步骤再次操作。 |

更多故障处理见[跨平台故障排查中的 Android 内部测试部分](troubleshooting.md#android-内部测试)。A8 验收证据和尚未通过的发行条件见 [Android A8 验收记录](android-a8-acceptance.md)。
