# A4 npm 包与 CLI 兼容性实验

> 2026-11-11 启动。仅在 Debug 独立探针上验证真实 npm 包；A3.6 尚未完成，本记录不构成发布资格或设备端 npm/通用 CLI 支持。

## 首个样本：JSON5 2.2.3

- `npm view json5@2.2.3` 报包入口 `lib/index.js`、bin `lib/cli.js`、无运行依赖，tarball integrity 为 `sha512-XmOWe7eyHYH14cLdVPoyg+GOH3rYX++KpzrylJwSW98t3Nk+U8XOl8FWfxasyg==`；本地 tarball SHA-256 为 `08afb33db600d11fc89b98fac4054f19d5d3e0fe527063116150e1ecc2d2377b`。`nodeprobe/prepare_a4.sh` 校验该摘要、名称/版本/入口后，把源码、分发文件、包元数据与 MIT LICENSE 暂存于忽略目录。包源不入 Git。
- 独立 Debug App 通过 `--es probe a4-json5` 选择实验入口；Service 把包复制至应用私有 `files/node_modules/json5`，在隔离的 `:node` 进程运行固定脚本。Flutter 产品界面和 `ConnectionSetupPort` 未开放该入口，现有能力查询仍只声明 `a3-fixed`。
- LGE AN10、Android 15/API 35、arm64、4 KB 页：原始包 `require`、运行时拼接路径的动态 `require`、包自带 `dist/index.js`、`dist/index.mjs` 的动态 `import` 均成功解析同一 JSON5 输入；`package.json` 资源读取正确，配置写在应用私有目录并可读回。整 App `force-stop` 后第二次运行成功且 Service generation 不同。`verify_a4.py` 用固定结果断言复现；没有独立外部实现对照。
- 首次样本验收只覆盖源码与 JSON5 自带分发文件；esbuild 对照、固定 bin 的版本/帮助调用和实际包版本升级随后在下方补充验收。bin 取消/并发以及设备端 `npm install` 和任意 CLI 仍未验证。

## A4.1 / A4.2 补充验收（2026-11-12）

- 固定 JSON5 2.2.3 tarball SHA-256 校验通过；esbuild 0.25.12 生成 bundle 45,044 字节，JSON5 包文件树为 235,198 字节。bundle 与包自带 dist、源码 `require`、动态 `require`、ESM 的固定 JSON5 输入结果一致；真机结果事件断言 bundle 一致，且 bundle 小于源包文件树。
- LGE AN10、Android 15/API 35、arm64、4 KB 页真机上，源码/动态加载/包内 CJS/ESM/esbuild bundle、`package.json` 读取和私有配置写读通过；整 App force-stop 后再次成功，Service generation 改变。首次运行后注入的旧包目录标记在重启重复制包后消失。
- 同一真机完成两个不同包版本的 APK 原位升级：JSON5 2.2.2 / versionCode 1 首次运行通过；升级前在应用私有配置写入 `userValue=keep-me`，并在旧包目录放入陈旧文件；安装 JSON5 2.2.3 / versionCode 2 后，新 Service generation 加载 2.2.3，配置用户字段保留、配置版本更新为 2.2.3、陈旧包文件移除，`files/` 根目录文件集合不变。脚本为 `nodeprobe/verify_a4_upgrade.py`。
- `json5` bin `lib/cli.js` 由 Node 入口函数调用，`--version` 与 `--help` 两组参数均正确；`--version` 输出 `2.2.3\n`，`--help` 包含 Usage，stderr 为空，退出码 0。限制参数来自固定 allowlist。
- 错误路径也在真机验收：给 JSON5 bin 一个固定的非法 JSON5 文件，stdout 为空，stderr 为 `JSON5: invalid character '}' at 1:12\n`，`process.exit(1)` 请求和 Node 返回码均为 1。探针暂时拦截 `process.exit` 以收集输出，再将捕获到的返回码写入结果。
- 并发与取消：首个 `--version` 运行期间立即提交第二个 bin 请求，Service 返回 `Node instance already started`（busy），首个请求随后成功完成，未并行启动第二个 Node 实例。取消样本通过 `--validate` 解析应用私有目录里的 4 MiB JSON5 文件；Activity 收到 Node `ready` 事件后发取消，日志观察到 `cancelRequested` 与 Service 断开，未返回终态结果；重新启动后新 generation 的 `--version` 成功。当前取消实现是杀掉隔离的 Node Service 进程，不是 bin 内部的协作式取消。
- 曾用 32 MiB 输入尝试压测；观察到 Service 断开且没有终态结果，原因未确认，因此不计入通过项。最终并发项使用两个同时提交的 `--version` 请求，取消项使用上述 4 MiB 输入。
- A3 固定探针的进程崩溃、整 App 重启、重装和后台 `am kill` 后恢复回归通过。普通 Flutter Debug APK 构建并安装成功，包内无 `libnode.so`、JNI 探针或 A4 包资源。
- **状态**：A4.1 与 A4.2 的 JSON5 样本在上述 4 KB Debug 真机范围内通过，包含实际 APK 包版本升级、文件树清理、配置保留、bundle 对照、成功/非零退出、输出采集、并发拒绝及进程级取消/恢复。该结果不代表设备端 `npm install`、任意 CLI、其他包或产品适配器已经通过。

## A4.2 Node 24.22.3 test-signed Release JSON5 CLI 补验（2026-11-17）

- 使用 NodeProbe arm64 Release 测试签名 APK（SHA-256 `497a13780722206cce30e88c327457dffd6cddb12d193a834b943ff5c070a632`），在 LGE AN10 / Android 15 / API 35 / 4 KB 页真机运行固定 JSON5 2.2.3 `lib/cli.js` 入口。
- `--version` 与 `--help` 均收到 Messenger `kind=3` 终态：前者 stdout 为 `2.2.3\n`，后者包含 `Usage: json5`；stderr 为空，退出码为 0。实际参数通过 NodeProbe 既有 `a4-json5-cli` intent allowlist 传入。
- 非 debuggable Release 的结果从 ProbeActivity logcat 读取；执行后卸载隔离 NodeProbe。该补验只覆盖固定 JSON5 入口和两个只读参数，不验证任意包的 CLI、TTY/子进程/原生工具或 Aggregate 产品入口；不改变 Android 通用 CLI 转交 Mac Host 的产品边界。

## `@music163/ncm-cli` 0.1.7 静态包审查

- npm registry 当前 latest 仍为 0.1.7，要求 Node >=18，bin 为 `dist/index.js`；直接包 1,299,976 字节、解包 3,164,804 字节，仅 4 个文件，未捆绑依赖。运行依赖包括 `@clack/prompts`、`commander`、`fluent-ffmpeg`、`ffprobe-static`、`qrcode-terminal` 等。
- npm README 将本地播放的 mpv 列为系统要求；`fluent-ffmpeg` 2.1.3 的 `lib/processor.js` 调用 `child_process.spawn`。`ffprobe-static` 3.1.0 的 tarball 为 121,756,431 字节、解包 351,499,535 字节；其 `index.js` 只接受 darwin/linux/win32 并按平台/架构拼接二进制路径，tarball 仅含 macOS arm64/x64、Linux ia32/x64、Windows ia32/x64 二进制，没有 Android 或 Linux arm64 目录。由包清单推断，当前依赖链不能直接构成手机本地播放器；Android 上 `os.platform()` 的实际值和安装/调用失败阶段仍须在真机确认。
- 上述内容最初是包清单/README/依赖源码静态审查；随后已增加下方独立 Debug 真机样本。静态结果本身不代表登录、搜索、播放或出声通过。
- 2026-11-13 重新核对 npm registry 并下载 `@music163/ncm-cli@0.1.7` 发布 tarball：SHA-512 与 registry integrity `sha512-2J1FKl8BxdNDjC9aAJ8WiTypWsfhyKUcS7UErYbNDNOhqD7eXCyGSOfUeMZYWhHy+CcxNllNFDhdFLqq5zS3tw==` 一致；解包仍为 4 个文件，tarball 约 1.3 MB、解包约 3.2 MB，入口 `dist/index.js` 约 1.99 MB、TUI bundle 约 1.17 MB，两个 JS 文件 `node --check` 通过。package 声明 Node >=18、14 个直接运行依赖、没有 `preinstall`/`install`/`postinstall` 生命周期脚本；依赖版本使用范围而非 lockfile，设备样本需固定解析后的 lockfile 并禁用安装脚本。
- 同日 registry 元数据确认 `ffprobe-static@3.1.0` 为 11 个文件、解包 351,499,535 字节，integrity 为 `sha512-Dvpa9uhVMOYivhHKWLGDoa512J751qN1WZAIO+Xw4L/mrUSPxS4DApzSUDbCFE/LUq2+xYnznEahTd63AqBSpA==`。测试安装会涉及约 122 MB 压缩包及约 351 MB 解包内容；连接真机后先检查应用私有存储余量，再运行固定 npm 安装样本。
- 来源：[npm 上的 `@music163/ncm-cli@0.1.7`](https://www.npmjs.com/package/@music163/ncm-cli/v/0.1.7)、[npm 上的 `ffprobe-static@3.1.0`](https://www.npmjs.com/package/ffprobe-static/v/3.1.0)。

## A4.6 `ncm-cli` Debug 真机样本（2026-11-13）

- 设备：LGE AN10 / Android 15 / API 35 / arm64-v8a / 4096-byte pages；Debug 独立 `nodeprobe`，内嵌 Node v24.22.1（`process.versions.mobile=24.22.1-0`），npm 12.2.2。未启动模拟器。
- 真实发布包 `@music163/ncm-cli@0.1.7` 的 registry SHA-512 与元数据相同。测试使用 lockfile v3（75 个包记录，SHA-256 `64b01d9e8f90ea92086d4e8950e891a630b85922528b50224d5c2522e2296f7a`）、`npm ci --ignore-scripts` 和应用私有缓存；首次安装在真机完成，74 个依赖包写入私有目录，node_modules 约 385 MB，npm cache 约 128 MB。固定包完整性、已安装版本和 CLI 文件存在均由设备内摘要/清单确认。后续重复 `npm ci` 的一轮虽写完包文件，但 npm 日志停在 `silly ADD`、Node 未发终态事件；因此重复安装/Node 退出的稳定性不算通过。该样本不执行 npm 生命周期脚本，也不验证 Play 分发资格。
- 固定 CLI 动作均通过 Binder/Messenger 返回终态；结果如下：

| 操作 | 真机观察 | 结论 |
| --- | --- | --- |
| `ncm-cli --version` | stdout 为 `0.1.7`，退出码 0；平台为 `android` | 入口能运行和返回结果 |
| `ncm-cli --help` | 帮助文本有输出，但同时报告 API key 未设置和 `Unsupported platform`，退出码 1 | 初始化阶段已有配置/平台阻断 |
| `ncm-cli configure` | 提示配置向导需要交互式 TTY；本桥接 `stdin/stdout` 均非 TTY；另报告 `Unsupported platform` | 不能在当前 Node Service 直接走交互式配置 |
| `ncm-cli login --help` | 帮助文本有输出，因 API key/平台检查退出码 1 | 只验证帮助，不执行登录；未输入或记录用户凭证 |
| README 示例 `search song --keyword 林俊杰` | `unknown command 'search'`，退出码 1 | README 命令和发布包实际注册命令不一致，未发生搜索请求 |
| `ncm-cli tui` | 报告 mpv 未安装，退出码 1 | TUI/本机播放器无法启动 |

- 依赖定位：Android 下 CLI 输出 `Unsupported platform`；结合 `ffprobe-static@3.1.0` 的平台白名单（不含 Android/arm64）判断，它是当前音频依赖链的确定性兼容阻断。`fluent-ffmpeg` 仍需调用 `child_process.spawn`，而前述 A4.5 已发现 Node Service 不能可靠启动应用私有 Node 子进程；此项是依赖边界证据，不是本轮单独调用 ffmpeg 的结果。TUI 明确因缺少 mpv 退出。由于平台检查、API key 和播放器三项前置条件未满足，本轮不执行实际登录、播放控制、音频请求或出声测试，也不保存任何账号/App 密钥。
- **阶段结论：A4.6 部分真机验收完成，整体未通过。** 单台 4 KB arm64 真机证明 npm 安装后可以启动并调用此包的版本/帮助入口；当前包无法在 Android 上完成可用的配置、搜索和本地播放链路。真实登录、搜索、播放控制、声音仍未验收；不应把此 npm 包列为 Android 本地能力。A4.7 当时的范围决定记录于 ADR 0003，后续已由 ADR 0004 取代“Mac Host 可替代本地目标”的产品结论；该 npm 包的具体失败仍约束此包的适用性。A3.6 的稳定维护库与真实 16 KB 设备门槛仍未完成。
- 复现入口：`app/android/nodeprobe/prepare_a4_ncm.sh`、`app/android/nodeprobe/verify_a4_ncm.py`。从 `app/android/` 运行 `./gradlew :nodeprobe:assembleDebug --offline -Pa3Probe=true`，再运行 `nodeprobe/prepare_a4_ncm.sh` 和 `python3 nodeprobe/verify_a4_ncm.py`。验证器只对固定 action 开放运行；成功后卸载独立 Debug 探针。应用不使用或归档用户登录凭证。

## A4.4 分发与安全规则（2026-11-12 查阅）

- Android 安全文档建议尽量避免从 APK 外加载代码；动态加载代码会以宿主 App 权限运行。应用私有目录和完整性校验可以降低篡改风险，但不会缩小 Node 脚本可获得的宿主权限。
- Google Play Device and Network Abuse 规则限制从 Play 以外下载 dex/JAR/`.so`，同时对解释型语言运行时脚本列出条件性例外：这些脚本不能使应用违反 Play 政策。该文字不等于远程 JS 一概禁止，也不意味着任何内嵌 Node/npm 安装器自动符合政策；Node 能调用文件、网络、子进程和原生扩展，具体包能力与产品用途需按发行渠道审查。
- 当前建议：A4 先验证随 APK 打包、版本固定、摘要可复现的纯 JS 包；运行时 npm install 保持未决，直至确定发行渠道、包来源/签名/摘要、安装脚本策略、缓存清理/回滚、权限隔离及 Play 审查结论。未进行 Play 预审或法律判断。
- 来源：[Android 动态代码加载安全指南](https://developer.android.com/privacy-and-security/risks/dynamic-code-loading)、[Google Play Device and Network Abuse 政策](https://support.google.com/googleplay/android-developer/answer/16559646)。

## A4.4 Debug 真机实验（2026-11-12）

- 复现入口为 `nodeprobe/prepare_a4_npm.sh`、`nodeprobe/verify_a4_npm.py`；固定 npm 12.2.2 tarball SHA-512，并在 LGE AN10 Android 15/API 35、arm64、4 KB 页运行 Node v24.22.1。Debug APK 约 102 MB；不代表 16 KB 页、其他 ABI 或发布包。
- `npm --version`、Registry 安装 `supports-color@7.2.0`（含 `has-flag@4.0.0`）、lockfile SHA-512/registry URL、包加载、离线缓存重装、错误 integrity 拒绝、`json5` 2.2.2→2.2.3 升级/卸载和 `npm cache verify` 均有真机通过结果。
- `--ignore-scripts` 安装完成但不产生 fixture marker；默认 npm 12.2.2 也把脚本列为未授权并阻止执行。对固定本地 tarball 按精确 `file:` 来源授权后，npm 确实尝试 `sh -c node install.js`，返回 127，marker 未生成。该失败与 nodejs-mobile 不支持 `child_process` 的文档限制一致；实际 127 的底层子进程路径仍未隔离确认。
- 2026-11-18 为隔离 NodeProbe 固化 PATH 别名：NDK launcher 经 APK `nativeLibraryDir/libnode_cli.so` symlink 到 app-private `files/node-bin/node`，同目录加入 `libnode.so`/`libc++_shared.so`，npm probe 前置该目录到 PATH。授权本地 fixture 调用 `spawnSync('node', ['--version'])`；LGE AN10 4 KB 真机上 npm exit 0、marker 存在，child status 0 / `v24.22.1`。脚本完成后 Node `:node` service 仍在 Messenger `kind=3` 前因 Android pointer-tag fatal 断开（两次复验），因此 child 路径可执行但 service 稳定性未通过，A4.4 不升级为通用 npm/CLI 支持。复现入口 `nodeprobe/prepare_node_launcher.sh`、`nodeprobe/verify_node_alias.py`；细节见 [A4.4 自动 alias 补验](android-a4-npm-install-research.md#2026-11-18-nodeprobe-自动别名补验)。
- 整轮 11 个 npm 操作均能写出 app-private JSON 结果。首轮验证器把 `npmResult` 到达后立即读取 Logcat，`0/11` 终态统计有时序竞争，不计为有效结果；修正为等待最多 3 秒后，下一轮日志确认普通 registry 安装和离线安装都收到 Messenger `kind=3`。清除 app-private npm CLI 目录后再次运行 `npm --version`，资源重拷贝与终态 Messenger 结果也通过。另一轮在本地 tarball 的 `script-ignored` 阶段 Service 断开，单独运行精确授权的 `script-allowed` 也写出 npm 127 结果后触发 Android tagged-pointer fatal；根因未确认。当前证据指向本地生命周期脚本样本附近的不稳定，不能泛化为全部 npm 操作都没有 Messenger 终态。
- **验收结论：**A4.4 的 Debug 可行性样本完成，证明受限纯 JS 安装路径在单台 4 KB arm64 设备可工作，也明确暴露脚本执行和本地 tarball 样本附近的 Service 稳定性缺口。手机端 npm 与任意 CLI 不进入产品能力；后续产品白名单/Host/不支持决策留在 A4.7。未覆盖 Play 预审、16 KB 真机、其他 ABI、缓存配额/清理策略或长期稳定性。

### 2026-11-24 当前 Node 24.22.3 Release 单动作复验

当前 JNI argv 修正版与 Node 24.22.3 候选构建的一次本地 `script-ignored` 安装返回 npm 0、marker 不存在，且收到 Messenger `kind=3` 与 `kind=5`；本轮没有复现历史 pointer-tag fatal。原 2026-11-17 Release APK 已不可用，故不能对旧故障根因定论；该单动作结果也不代表完整 npm suite 或长期稳定性。详见 [当前 JNI 代码下的 Release 复验](android-a4-npm-install-research.md#2026-11-24-当前-jni-代码下的-node-24223-release-script-ignored-复验)。

<a id="2026-11-26-termux-npm-cli-follow-up"></a>
### 2026-11-26 Termux Node/npm app-process npm install 与 CLI 补验

- **APK 资源过滤诊断：** 首次隔离 `npm install cowsay@1.6.0` 在发起网络请求前失败：`@sigstore/protobuf-specs/dist/index.js` 找不到 `./__generated__/envelope`。源 npm 资产中存在该目录，但 APK 漏掉其下 16 个 JS 文件。临时 Gradle probe 保留 Android Gradle 默认 asset ignore 列表中的其余模式，仅去掉 `<dir>_*`，重建后确认 16 个文件进入 APK；三个非运行时 dotfile 仍被过滤。AGP 文档列出默认过滤模式，AAPT 实现确认 `!` 只抑制忽略警告，不会把文件加入白名单：[AGP `ignoreAssetsPatterns`](https://developer.android.com/reference/tools/gradle-api/9.3/com/android/build/api/dsl/AndroidResources#ignoreAssetsPatterns)、[AAPT `DataSet.java`](https://android.googlesource.com/platform/tools/base/+/90d7f32/sdk-common/src/main/java/com/android/ide/common/res2/DataSet.java)。这是临时 probe 配置，不是产品构建规则。
- **TLS 信任：** 修复资源后首次联网安装遇到 `UNABLE_TO_GET_ISSUER_CERT_LOCALLY`。从 Termux stable APT 下载 `ca-certificates` `1:2026.11.05-1`（Architecture `all`，110,148 bytes），`.deb` SHA-256 `12fc350fc5ad638338b06b04835bce897615f8c93f96d30ac396cdb39b850c6b` 与当次 HTTPS 获取的 APT `Packages` 索引记录一致；未验证 APT 仓库签名。包内 `etc/tls/cert.pem` SHA-256 为 `427c064216761a1e72a8b30f0d954d08cb6e4435a82091fb865afd20c8497285`。probe 将 PEM 放入 app-private 文件并设 `NODE_EXTRA_CA_CERTS`，保持 TLS 校验开启；该环境变量行为见 [Node.js v26.13.1 CLI 文档](https://nodejs.org/api/cli.html#node_extra_ca_certsfile)。
- **4 KB 真机结果：** 临时 arm64 debug APK `io.github.aggregate.nodeaptprobe`（min SDK 24、target SDK 36，43,361,941 bytes）通过 `zipalign -c -P 16 4`。APK 内 11 个 runtime ELF 的 16 KB `PT_LOAD` 对齐静态结果沿用前次检查，均为 `p_align=0x4000` 且文件偏移/虚拟地址模 16 KB 相同；这不是 16 KB 页设备运行证据。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上单次前台冷启动运行 Node `v26.13.1 / android / arm64`、npm `12.2.3`，两者退出码均为 0。`npm install --ignore-scripts --no-audit --no-fund --no-progress cowsay@1.6.0` 向 app-private 项目目录安装 41 个包，耗时 13 秒；随后通过 Node 执行包的 `cli.js`，得到预期 cowsay 文本并退出 0。
- **范围与清理：** 没有运行 lifecycle script、原生 addon、`ncm-cli`、TUI 或 Aggregate 产品 adapter。该 APK 使用 Termux standalone Node 子进程、动态库别名及重写后的 `DT_NEEDED`/`DT_SONAME`，不是 `libnode.so`/JNI 产品集成或可发行的打包方案。APT 包仓库签名、完整 license/SBOM 与发行审查、其他 ABI、重复安装稳定性及 16 KB 真机仍未完成。probe 已 force-stop 并卸载，确认没有 probe PID、安装包或 ADB reverse，手机回到 launcher。A3.6/A4 产品 npm/CLI gate 保持开放，不改变任意 npm/CLI 不向产品用户开放的决策。

### 2026-11-26 Termux npm lifecycle and prebuilt N-API addon follow-up

- **Artifact and preparation:** A throwaway arm64 Debug APK, application io.github.aggregate.nodeaptprobe / min SDK 24 / target SDK 36, was rebuilt offline. The final APK SHA-256 is d2925892c2c63dd991316d1fe8591084047f044b9c36c7cb679a873ec68d981e and size is 43,368,770 bytes. It included the already staged Node 26.13.1, npm 12.2.3, Termux native dependencies, CA bundle and a local fixture tarball. This checks offline install after preparation; first-use package download while offline was not tested.
- **Fixture and static checks:** The local package was self-authored and declared install: node install.js. Its 6,240-byte native_smoke.node was built with NDK 28.2.13676358 (r28c) against Node headers from the Termux package. The N-API function exports answer() = 42; its AArch64 ELF PT_LOAD segments have p_align=0x4000. The APK passed zipalign -c -P 16 4. No node-gyp or compiler was included in the app.
- **4 KB device result:** On LGE AN10 / Android 15 / API 35 / arm64 / PAGE_SIZE=4096, Node v26.13.1 and npm 12.2.3 exited 0. npm install ran with --offline against the APK-bundled tarball. Without an allowScripts rule, npm exited 0, printed the blocked-script warning and left the marker absent. A first policy key using only the package name did not match this file tarball. After setting the root package.json rule to file:../fixture.tgz, matching the package-lock resolved identity, npm exited 0 and ran the install lifecycle. Its marker records lifecycle=install, platform=android, arch=arm64, app-private package cwd, the app's nativeLibraryDir/libnode.so execPath and addonAnswer=42. Direct require of the installed addon also exited 0 and returned 42.
- **Boundary and cleanup:** This one-time fixture proves a prebuilt Node-API addon can load in the standalone Termux Node child process and a fixed local lifecycle script can run when explicitly allowlisted. It does not establish arbitrary npm package safety, third-party binary compatibility, V8/C++ addon support, on-device native compilation, real CLI/TUI behavior or product integration. The test APK and package were temporary; it was uninstalled, no NodeAptProbe/testnode process or package remained, ADB reverse was empty, and the launcher was restored. No 16 KB device execution occurred. A3.6 and A4.7 remain open.

## A4.5 nodejs-mobile API 文档与真机边界（2026-11-12）

- LGE AN10、Android 15/API 35、arm64、4 KB 页上的 8 个固定 Debug 样本全部完成，Node v24.22.1 / `process.versions.mobile=24.22.1-0`；每项均写出结果并收到 Messenger `kind=3` 终态。探针结束后卸载。该结果不覆盖其他设备、ABI、Node 构建或 16 KB 页。
- `node:child_process` 与 `child_process` 均可导入，`spawn`/`fork` 均为函数；`spawn('/system/bin/sh', ['-c', 'exit 0'])` 正常退出 0。`spawn(process.execPath, [应用私有目录中的 JS])` 和 `fork(私有 JS)` 都创建了子进程，但子进程以 `SIGABRT` 结束；Android crash buffer 记录 `app_process64` 的 abort message 为 `Error changing dalvik-cache ownership : Permission denied`。这不是“所有 spawn 都不可用”，也不证明任意系统命令或工具链可运行。
- 当前 nodejs-mobile API 差异文档仍将 `child_process`/`cluster` 标为不支持，并指出 Android 的 stdin 需要宿主原生管道。与本机样本存在差异，需保留文档声明和当前构建实测，不能推广到其他构建。实测 `process.stdin` 对象存在且 readable，但 350 ms 观察窗口收到 0 字节，桥接没有把 MCP initialize 写入 fd 0；stdin/stdout 均非 TTY，`setRawMode` 不存在，交互式 TUI 条件不满足。`cwd` 为 `/`，`PATH` 仅为系统目录。
- `ffmpeg`、`ffprobe`、`mpv` 在 `PATH` 及固定系统目录均未找到，因此本轮未启动这些程序。此前静态审查指出 `ncm-cli` 需要 `mpv`，`fluent-ffmpeg` 使用 `child_process.spawn`；A4.6 仍须单独验证 CLI 安装/启动和依赖在哪一步失败，不能用本轮缺少系统二进制代替 CLI 运行结果。
- 用 NDK r28c、arm64/API 24、Node-API 8 头文件编译的自有最小 `.node` 样本，显式链接 `libnode.so` 后在应用私有目录成功加载，导出函数返回 N-API 10。此前不带 `libnode.so` 动态依赖时加载报 `ERR_DLOPEN_FAILED` / `cannot locate symbol napi_create_function`。这只证明该 ABI/Node 构建/最小 N-API 样本的加载路径成立；不代表第三方扩展、V8/C++ addon 或通用 npm 原生依赖可用。
- 复现入口：`app/android/nodeprobe/prepare_a4_boundary_addon.sh`、`app/android/nodeprobe/verify_a4_boundary.py`；在 `app/android/` 运行 `./gradlew :nodeprobe:assembleDebug --offline -Pa3Probe=true` 后执行 `python3 nodeprobe/verify_a4_boundary.py`。生成的 `.node` 是忽略的临时 APK 资源。
- 来源：[nodejs-mobile 移动端 API 差异](https://nodejs-mobile.github.io/docs/api/differences/)、[nodejs-mobile FAQ](https://github.com/nodejs-mobile/nodejs-mobile/blob/main/doc_mobile/FAQ.md)、[fogtape Node 24 移动版 README](https://github.com/fogtape/nodejs-mobile/blob/recipe/README.md)、[Android 10 执行权限行为变化](https://developer.android.com/about/versions/10/behavior-changes-10)。

复现：在 `app/android/` 运行 `nodeprobe/prepare.sh`、`nodeprobe/prepare_a4.sh [/path/to/json5-2.2.3.tgz]`、`./gradlew :nodeprobe:assembleDebug --offline -Pa3Probe=true` 和 `python3 nodeprobe/verify_a4.py`；两个版本 APK 升级验收可运行 `python3 nodeprobe/verify_a4_upgrade.py`。A4.3 profile 生命周期可运行 `python3 nodeprobe/verify_a4_profiles.py`。脚本使用当前连接真机，不启动模拟器，实验结束卸载独立探针 App。

CLI runner 的手动入口为 `adb shell am start -n io.github.guog962464.aggregate.nodeprobe/.ProbeActivity --es probe a4-json5-cli --es cliArgsJson '["--version"]'`；将 `--version` 换成 `--help` 可选另一个固定样本。

## 下一步

1. A4.3 的 profile 契约和隔离 Debug 生命周期验收已通过；结果与限制记录在 [A4.3 内置包入口契约](android-a4-bundled-package-contract.md)。产品连接器仍不开放此探针。
2. A4.4 受限 Debug npm 实验、A4.5 固定 API 边界样本已完成；A4.6 已在 LGE AN10 Android 15/API 35、arm64、4 KB 页运行固定包和 CLI 样本，但配置 TTY、Android 平台依赖、README 搜索命令差异和 mpv 阻断了业务链路，真实账号/搜索/播放/声音未验证。A4.7 当时的本地/Host/不支持范围决策见 [ADR 0003](decisions/0003-android-local-execution.md)，用户确认的本地 npm/CLI 产品目标及当前门槛见 [ADR 0004](decisions/0004-android-local-npm-cli-target.md)。这些具体包的失败、设备范围和文档差异仍有效，但不取消本地目标。后续产品门槛为 A3.6 运行时闭合、正式集成与签名、真实 16 KB 页设备，以及 A5/A6 Host/业务验收。

## 2026-11-18 NodeProbe npm 后续复验

连续 argv 缓冲区修正后，`verify_node_alias.py` 在 LGE AN10 4 KB 真机通过，固定生命周期 child `node --version` 返回 status 0 / `v24.22.1`，Messenger `kind=3` 和 Node 关闭 `kind=5` 均收到。增加逐项等待 Node `kind=5` 之前一轮完整 suite 在 `script-allowed` 前未收到事件并超时；加入关闭等待后，lifecycle 转换专项与一轮完整 11 项 suite 通过，终态 11/11。

错误 integrity 检查的 5 次全新安装均由 npm 拒绝并返回终态，但 2 次在 Node worker 关闭后仍留下部分 `json5/lib` 文件，3 次没有残留。该结果说明错误包内容不会被 npm 接受，但清理不稳定；A4.4 不据此宣称失败安装具有无半成品保证。NodeProbe 与产品 NodeBridge/ADR 0003 边界不变。命令、APK hash 和范围见 [A4.4 npm 研究记录](android-a4-npm-install-research.md#2026-11-18-nodeprobe-argv-修正与-npm-复验结论)。

2026-11-18 后续最小复现各 8 轮，逐轮清除 workspace/cache：两组分别出现 1/8 和 2/8 次相同的 `json5/lib` 部分文件。残留在 Probe finalize 时已存在，3 秒后仍在，同 UID 可以删除；固定 npm 12.2.2 `pacote` 解包失败路径没有回滚目标目录。验证器继续把残留判失败，未修改 npm 资产或产品入口；完整记录见 [integrity 部分解包诊断](android-a4-npm-install-research.md#2026-11-18-npm-integrity-部分解包诊断)。


## 2026-11-24 Towartz Node 26 standalone candidate: archive, ELF and 4 KB shell smoke

- **Release artifact:** GitHub release API identifies Towartz/nodejs-arm tag node-android-v26.13.1-run180 as a pre-release published 2026-11-14. Downloaded only the arm64 ZIP to /private/tmp for inspection. Its published SHA-256 and the locally computed SHA-256 both equal 0df79286264827257e69b07d07c3b3f08f925c9470294cbd5e9d9a017307fe18; ZIP CRC validation passes. The archive contains 300 entries and 73,089,861 uncompressed bytes, including a 68,300,216-byte node executable, libc++_shared.so, and headers. It contains no npm distribution or node_modules tree.
- **ELF review:** The node file is AArch64 Android PIE and has four PT_LOAD segments; each segment has 16 KB alignment and matching file-offset/virtual-address congruence. Its direct DT_NEEDED entries are libc.so, libm.so, libdl.so and liblog.so. The bundled libc++_shared.so also has 16 KB PT_LOAD alignment; node itself uses static libc++ and does not list libc++_shared.so as a direct dependency. This is static artifact evidence, not execution on a 16 KB kernel.
- **4 KB device smoke:** On LGE AN10 / Android 15 / API 35 / arm64 / PAGE_SIZE=4096, copied only the node executable to /data/local/tmp, set its mode executable, and ran --version plus a short -p expression. It returned v26.13.1, process.arch=arm64 and process.platform=android. The temporary executable was removed immediately afterward. This ran as the ADB shell user, outside Aggregate, not from app-private storage or an Android service.
- **Decision and limits:** This makes the Towartz archive a concrete A4 standalone-runtime candidate, but it remains a pre-release and is not a libnode.so SDK. npm is absent, so this does not supersede the A4.4 npm integrity and lifecycle results or establish npm/CLI/TUI, app-private executable launch, background-service, JNI/FFI, or product packaging behavior. The release workflow disables npm; published source describes GPLv3 with additional attribution/integrity restrictions. Provenance and redistribution review remain open. Keep this separate from the A3 libnode route and do not promote it to the product runtime without those gates.
- **Sources:** [Towartz release](https://github.com/Towartz/nodejs-arm/releases/tag/node-android-v26.13.1-run180), [release asset list](https://github.com/Towartz/nodejs-arm/releases/expanded_assets/node-android-v26.13.1-run180), [repository license](https://github.com/Towartz/nodejs-arm/blob/18bdd63b165df2cd27ce1b5e0c9341c51d23633c/LICENSE).

## 2026-11-27 fellow99 Node 26.13.0 JNI + npm/CLI isolated integration

- **Candidate and test baseline:** In a detached worktree at Aggregate commit `b7d2a26c54cd80f52adf168d072174762a8a4070`, built a throwaway arm64 Debug probe with Gradle 9.3.1, AGP 9.1.0, NDK 28.2.13676358, compile/target SDK 36 and min SDK 24. It consumed the fellow99 `node-runtime:26.13.0` AAR and the matching `aosp-node-cli` v26.13.0 Release AAR. No Aggregate product source or dependency was changed.
- **Build and static package checks:** `:nodeprobe:assembleDebug --offline -Pa3Probe=true` succeeded. The temporary build enabled legacy native-library packaging and `pickFirsts` for the candidate libraries. AGP initially filtered npm's `__generated__` asset directory, causing `Cannot find module './__generated__/envelope'`; the probe's temporary `ignoreAssetsPattern` retained the other default filters while removing `<dir>_*`, then the rebuilt APK included the generated JS assets. Final APK `io.github.guog962464.aggregate.nodeprobe` was 79,830,343 bytes, SHA-256 `ab0a6883f786e3a16387f78eb1e639026e4728e6b1d57f2be3dff4eee5253438`. `zipalign -c -P 16 4` passed. Four ELF files in `lib/arm64-v8a` each had every `PT_LOAD` at 16 KB alignment with matching file-offset/virtual-address congruence. The same directory also contained three shell launchers with `.so` names; their presence is a packaging caveat, not three additional ELF libraries. Static alignment does not establish runtime behavior on a 16 KB page-size device.
- **JNI runtime on the 4 KB phone:** On LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096`, JNI called `node::Start` from the isolated `:node` service. Node reported `v26.13.0`; file write/read and loopback networking returned `network-ok`, and the service reported exit 0. This proves the exact probe's in-process `libnode.so` path, not Aggregate's production Flutter lifecycle or the main UI process.
- **CLI and npm on the same APK:** The standalone `libnode_cli.so --version` returned `v26.13.0`; the bundled npm shim returned `11.20.0`. npm's HOME, cache, and user configuration were placed in app-private paths. With a self-authored local fixture already bundled in the APK, `npm install --offline --no-audit --no-fund --no-progress --allow-scripts=file:<exact-local-fixture>` exited 0. Its explicitly allowlisted lifecycle script ran `spawnSync('node', ['--version'])`, checked the matching Node version, and wrote a success marker. No registry/network install was performed; this verifies only this pre-staged local package and exact allowlist path.
- **Size and distribution observations:** The runtime AAR was 29,219,362 bytes and the CLI AAR 38,530,994 bytes. `libnode.so` plus `libnode_cli.so` occupy 187,794,456 uncompressed bytes and are separate runtimes; the CLI ELF does not dynamically link to `libnode.so`. The final probe APK was about 79.8 MB. This is a substantial package-size cost and the probe's simultaneous JNI and standalone-CLI layout is not yet a product packaging decision.
- **Disposition and cleanup:** The test closes one feasibility question: this exact pair can coexist in an isolated APK and exercise JNI Node, the supplied Node CLI, npm, and one local allowlisted lifecycle script on one 4 KB arm64 phone. It does not establish arbitrary npm registry installs, arbitrary lifecycle scripts/packages, general CLI/TUI support, native-addon compatibility, Aggregate product integration, licensing/SBOM/provenance approval, formal signing, or 16 KB device execution. Node 26.13.0 remains behind the official Node 26.13.1 security release; the candidate and its A3.6/A4 release gates remain open. The probe was force-stopped and uninstalled; no NodeProbe/testnode package or process remained and the phone returned to its launcher. No accessibility tests were run, per the user's scope.
- **Sources:** [Node.js 26.13.1 security release](https://nodejs.org/en/blog/release/v26.13.1), [fellow99 runtime Releases](https://github.com/fellow99/aosp-node-runtime/releases), [fellow99 CLI Releases](https://github.com/fellow99/aosp-node-cli/releases), [CLI README and distribution notes](https://github.com/fellow99/aosp-node-cli).

## 2026-11-27 Node 26.13.1 local libnode JNI and npm lifecycle smoke

- **Probe build:** isolated temporary arm64 APK `io.github.guog962464.aggregate.nodeprobe26131`, built with AGP 9.1.0 / Gradle 9.3.1, min SDK 24, target SDK 36 and NDK `30.0.16248370`. It uses locally built Node `26.13.1` `libnode.so`, the same-build Node executable packaged as an extracted native-library launcher, and the existing pinned npm `12.2.2` A4 assets. No Aggregate product dependency or source was changed. APK SHA-256 `dc60d8f0bd4ce10d5c64204d80e69b5363232f34cce2744fac3951b2a6112b9f`; 36,583,088 bytes zipped / 100,148,224 bytes expanded. Four native ELF files have 16 KB `PT_LOAD` alignment; `zipalign -c -P 16 4` passed.
- **4 KB physical result:** LGE AN10 / Android 15 / API 35 / arm64 / page size 4096. JNI `node::Start` ran the bundled npm JavaScript CLI action `script-allowed`; npm installed the preloaded local tarball with exit code 0. The exact-file-allowlisted install lifecycle script spawned `node --version` from the app's native-library directory and returned `v26.13.1`, status 0, signal null. The lifecycle marker was read back from app-private storage; Messenger terminal and service-closing events arrived.
- **Network and limits:** the test used a tarball already packaged in the APK; it did not attempt registry installation, and no network capture was made. This is one local package and one exact allowlisted script. It does not show general npm registry installs, arbitrary lifecycle scripts, arbitrary CLI/TUI/TTY, native addons, product adapter exposure, release licensing/SBOM, or 16 KB runtime behavior. It does not change A4.7's product policy: Node/npm remain Debug-only experiments and arbitrary CLI work stays on the Mac Host route.
- **Cleanup:** the isolated APK was installed only for user 0, then force-stopped and uninstalled. The device returned to HONOR Launcher; user 0 has no `nodeprobe26131`/`testnode` package or matching process, and ADB reverse is empty. Full runtime build inputs and A3.6 caveats are recorded in [the Node 26.13.1 runtime review](android-a3-runtime-research.md#2026-11-27-aggregate-built-node-26131-arm64-jni-and-npm-candidate).

## 2026-11-27 Node 26.13.1 npm registry install smoke

- **Action and result:** on the same isolated arm64 APK and LGE AN10 / Android 15 / API 35 / 4 KB phone, ran the fixed `install` action with registry.npmjs.org and `--ignore-scripts`. Node `v26.13.1` entered npm `12.2.2` through JNI. The result JSON reports exit 0 and `added 2 packages in 3s`: `supports-color@7.2.0` and `has-flag@4.0.0`; the workspace lock records both resolved registry tarball URLs and SHA-512 integrity values, and `require()` loads the installed package from the app-private workspace. The APK's npm CLI bundle includes a different `supports-color@10.2.2`, but no `has-flag` or preloaded npm-cache asset; the action installed to a new, empty package-private workspace. The fixture passed `--ignore-scripts`.
- **Boundary:** one fresh no-scripts registry install is demonstrated for this locally built candidate; no packet capture, arbitrary package/script compatibility, production Aggregate adapter, or 16 KB device run was performed. This does not change A4.7's closed product npm/CLI boundary or A3.6's open source, reproducibility, provenance and license gates. The isolated package was force-stopped and uninstalled; no probe package/process or ADB reverse remains and the phone returned to HONOR Launcher. Full runtime provenance and build caveats are in [A3.6 runtime review](android-a3-runtime-research.md#2026-11-27-aggregate-built-node-26131-arm64-jni-and-npm-candidate); exact npm result details are in [A4.4 registry-install research](android-a4-npm-install-research.md#2026-11-27-node-26131-jni-npm-registry-install).

## 2026-11-27 A4.7 Android Runtime boundary regression

- `cd app && flutter test test/android_runtime_port_test.dart` passed 7/7. The tests verify that Android's local connection adapter set contains only `mcp-http`, local `ConnectionSpec.cli` is rejected, and paired Host CLI capabilities retain Host execution identity through listing, invocation and failure paths.
- This is a Flutter fake/runtime-port regression check; it does not test a phone, production Host, product Node/npm package, or 16 KB runtime. It confirms the existing A4.7 boundary in code and does not close A3.6 build/provenance/license gates or A5/A6 delivery gates.

## 2026-12-03 Node 26.14.0 npm and JSON5 CLI 4 KB smoke

- 在隔离 Debug NodeProbe APK（SHA-256 `eff811bbd5162eca0271a1c91eb8ddedfe2297604620dde12af658730f73a53c`）中，Node v26.14.0 启动 npm 12.2.2；`version` 返回 12.2.2。固定 registry install 安装 `supports-color@7.2.0` 与传递依赖 `has-flag@4.0.0`，npm 退出码 0，lock entries 有 registry URL 与 SHA-512 integrity，且可从 app-private workspace 加载；此动作使用 `--ignore-scripts`。另一个离线 `script-allowed` action 安装 APK 预置的 `aggregate-a4-install-script-fixture@1.0.0`，精确 allowlist 的生命周期脚本通过 `spawnSync('node', ['--version'])` 得到 `v26.14.0`、status 0、signal null。JSON5 2.2.3 固定 bin `--version` 退出码 0，输出 `2.2.3\n`。
- LGE AN10 / Android 15 / API 35 / 4 KB 页。APK 的 JNI shim、Node、r30 libc++ 与单独 CLI launcher 的 `PT_LOAD` 均为 `0x4000`；四个 `.so` 条目按 legacy packaging 压缩。测试包已卸载，Aggregate 主界面恢复。
- 这是一个固定 npm 包、一个精确 allowlist 本地生命周期 fixture 和一条 JSON5 CLI 命令的隔离真机样本，不代表通用 npm、任意生命周期脚本、任意 CLI/TUI、产品 Flutter 集成、Release 签名或 16 KB 真机支持；A4.7 的产品边界以及 A3.6/A4 发布门槛均未改变。最初少带 `libnode_cli.so` 的 APK 被服务预检拒绝，未执行 npm，不计入运行结果。完整构建/DSO/设备证据见 [Node 26.14.0 Gradle NodeProbe 报告](android-node26-gradle-packaging-verification.md#2026-12-03-node-26-npm-and-json5-cli-on-4-kb-device)。

### 2026-12-03 成功 npm 晋升与活动指针真机补验

- 隔离 NodeProbe Debug 新增 `promotion-transaction`：用本机 loopback SHA-512 fixture 执行 `npm ci` 到 `.staging`，再把 1.0.0 目录晋升并通过同目录 `renameSync` 更新 `active.json`。LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 真机一次通过；新包由活动指针加载成功，旧 0.9.0 目录及标记保留，staging/临时指针清理，Messenger `kind=3` 与 Node close `kind=5` 均到达。
- APK SHA-256 `f20f820abe2b37d57bbc4f13154bf47e2f118e49a3d3c66642f6234028f472e8e`。仅运行 `python3 nodeprobe/verify_a4_npm.py --promotion-only`；测试包已卸载、ADB reverse 为空，普通 Aggregate 未被 force-stop，未清空系统 logcat。
- 该结果只关闭固定 Debug promotion 子样本；没有做并发读、rename 边界强杀、掉电/fsync、16 KB、正式签名或产品集成验收。Android 产品 npm/CLI 仍未实现，不能将 Debug 子样本计作产品支持；A3.6 与 A4.7 发布门槛不变。详见 [A4.4 npm 成功晋升研究](android-a4-npm-install-research.md#2026-12-03-nodeprobe-npm-成功晋升与-active-pointer-补验)。

## 2026-12-04 Flutter Android Debug NodeProbe 桥接原型

- 增加 Debug 且显式 `A4_LOCAL_NODE_LAB` 开关下的固定 Node/npm/JSON5 CLI 版本检查 UI 与 allowlist MethodChannel。Dart/Android 只接受三个固定动作和固定参数；未加入 Android 产品 RuntimePort。原始本地 npm/CLI 产品目标当时尚未完成；2026-12-04 后续已由用户确认继续作为目标，并记录在 ADR 0004。
- 定向 Dart 单测 6/6、`flutter analyze --no-pub` 无问题；arm64 Debug APK 构建及静态签名、zipalign、16 KB ELF PT_LOAD 检查通过。Debug APK SHA-256 `bf13185f41fffc51a056544d42663be82586dbca63d4087c936298af852230d9`；普通 arm64 Release APK SHA-256 `18190e806348d0cbd5d569ddf4376f530f178af5f63b75ea026704658fdfc936`，回归构建哈希一致，静态检查确认 Release 不含 NodeBridge。Release 按项目配置未签名。
- 4 KB LGE AN10 / Android 15 / API 35 真机使用 `.integration` 隔离包定向运行 1/1：Node `v24.22.1`、npm `12.2.2`、JSON5 CLI `2.2.3` 返回正确，未知 action 被拒绝；测试结束后隔离包已卸载且 Launcher 恢复。首次失败定位到该 APK 的 `extractNativeLibs=false` 和 worktree 缺失 `.gitignore` npm assets；只为 `aggregateIsolatedIntegration=true` 启用 legacy native packaging，并从主 checkout 复制 `.gitignore` 的 DSO、Node headers 和 npm/JSON5/fixture assets 后通过。未设置隔离属性重建的普通 Release 哈希一致；隔离属性为构建级配置，普通产品构建不设置。本次构建不具干净 checkout/hermetic 性。一般/用户指定 npm 安装、任意 CLI/TUI、产品 Release、A3.6 法律/SBOM、正式签名和 16 KB 真机验收仍开放。详见[本阶段记录](android-a4-flutter-debug-probe-2026-12-04.md)。

### 2026-12-04 Flutter Debug bridge 固定离线 npm 样例安装

- 在 Debug 且显式 `A4_LOCAL_NODE_LAB=true` 的实验面板增加固定 `npmInstallFixture`。原生 action 映射为 NodeProbe `script-allowed-offline`；npm 使用 `--offline`、APK 内随包 tarball 和精确 `file:` lifecycle allowlist。`aggregate-a4-install-script-fixture@1.0.0` 的脚本只运行 `node --version`，核对子进程和主运行时版本一致后写入 marker；没有用户可选 package spec/脚本/CLI 参数。
- Flutter 定向测试 `nice -n 19 flutter test --no-pub --reporter expanded test/android_node_probe_client_test.dart test/android_node_runtime_lab_panel_test.dart` 为 6/6；`flutter analyze --no-pub` 无问题。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，真实 Flutter integration test 为 1/1；同一用例连续运行两次离线 fixture 安装，均 exit 0、marker 存在、child status 0 / signal null、Node 版本相同；Node `v24.22.1`、npm `12.2.2`、JSON5 CLI `2.2.3` 正确，任意 action 被拒绝。
- `.integration` APK SHA-256 `0dc8feae454cd74d8e3365c2534c1078c8d7462bb725372c8c1fb5b4c01f2c1c`（123,163,221 bytes），v2 Debug 签名、`extractNativeLibs=true`、`zipalign -P 16` 和 11 个 arm64 DSO `PT_LOAD` 静态 16 KB 对齐检查通过。fixture tar SHA-256 `0d219bd565ad021ca12b7cb34e18c8b565dfe16946edbe8b27f59b94c1b0759f`；普通 Release 另行重建为 SHA-256 `d094614f599d28da197c4b45a8b715a1f5bbd77101d7ecd4b2932d32314cade2`，无 NodeProbe DSO/`assets/a4-*`，7 个 arm64 DSO 静态对齐、`zipalign -P 16` 通过，但 `apksigner` 确认该 APK 未签名。
- 测试包已从设备卸载、Launcher 在前台，`PAGE_SIZE=4096`；没有向普通 Aggregate 包发安装/卸载命令。厂商 package-list 查询对其它用户返回 `SecurityException`，故不新增普通包安装状态断言。未访问 Keychain、Host、配对或模拟器。构建仍依赖从主 checkout 复制的 ignored Node/NodeBridge/npm/JSON5 资产，未验证干净 checkout 准备流程，不是 hermetic build。
- 只验证固定 APK fixture 的离线 install/lifecycle 子项；不关闭任意/用户指定 npm 安装、一般 CLI/TUI、Android 产品 RuntimePort、A4.7、许可/NOTICE/SBOM、正式签名或 16 KB 真机门槛。

### 2026-12-04 clean checkout NodeProbe 准备与复验

- 从缺少 ignored 资产的独立 worktree 执行 Node 24.22.1-0/NDK r28.2、JSON5 2.2.3、npm 12.2.2 的准备流程；修复 `prepare_a4.sh` 对尚不存在 assets 目录的处理，并将本地离线 fixture tar 输出稳定为 SHA-256 `054e8f3418dc170cb83c68a1c6dc4ec849f23d5984463354f0368ba28d26ed18`（同一环境重复两次一致）。能力断言同步包含四个固定 action。
- workspace 根锁 `pubspec.lock` 经 `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` 校验，SHA-256 保持 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`；随后 NodeProbe Dart 定向测试 6/6 通过，相关 Flutter analyze 无问题，准备脚本语法与 `git diff --check` 通过。LGE AN10 / Android 15 / API 35 / `PAGE_SIZE=4096` 的 `.integration` Flutter integration test 1/1 通过；运行命令加 `--no-uninstall`，避免 Flutter 默认清理误针对未加后缀的普通 applicationId。当前保留包 SHA-256 `23cde5b5faff0dd77a291eecd328481d0231d4122291dc8f4c67f35658305fdc`，v2 Debug 签名和 16 KB 静态 zipalign 检查通过。NDK 根 NOTICE 由准备脚本校验并作为生成资产打包，但不提交生成文件。
- 本项只证明固定离线样例的 clean-worktree 准备和 4 KB 真机集成；不同主机字节可复现、Node 26 集成、产品支持、完整许可/正式签名、16 KB 系统运行仍未验证。详见[阶段报告](android-a4-flutter-debug-probe-2026-12-04.md#2026-12-04-clean-checkout-准备与-4-kb-复验)。

### 2026-12-04 Debug 指定 npm 包与 JavaScript bin 实验

- 隔离分支 `codex/a4-local-npm-cli-20261204` 将 NodeProbe Debug 面板扩展为 `name@精确版本` / `@scope/name@精确版本` 安装，以及运行当前活动包登记的 JS bin。固定 npm registry 为 npm 官方 registry，安装禁用生命周期脚本；成功后以目录 rename 和 `active.json` rename 晋升，失败保留先前活动包。CLI argv 不经 shell，参数和输出都有界限，Node `process.exit()` 通过独立 `:node` 服务进程退出及结果文件恢复处理。
- 这是 Debug 实验，不是 Android 产品本地 npm/CLI 能力；NodeProbe 的 `:node` 是同一应用的私有进程，不设置 `isolatedProcess=true`，仍共用 app UID/权限，不能视为 OS 安全沙箱。实验不改变当前 `AndroidRuntimePort` 与普通 Release 的功能边界。用户重申本地执行目标后，已接受 ADR 0004 取代 ADR 0003 的“远程 Host 可替代本地目标”范围决定；ADR 0003 对具体技术失败的证据仍保留。测试、编译、arm64 Debug/普通 Release APK 哈希和静态 16 KB 对齐证据见[阶段报告](android-a4-flutter-debug-probe-2026-12-04.md#2026-12-04-debug-指定-npm-包与-javascript-bin-原型扩展)。
- `semver@7.8.6` 的 Android registry 安装与 JS bin 调用结果见下节；Node 26、完整许可/NOTICE/SBOM、正式签名、16 KB 真机和长期进程稳定性仍开放。后续单次 4 KB 复验在事件线程隔离后没有复现先前 SIGABRT；该样本不代表长期稳定性或产品集成完成。
- **目标范围重申（2026-12-04）：**用户明确确认 Android 设备本地 npm/CLI 仍是最终目标，Mac Host 远程执行不作为替代。此范围已记录为[ADR 0004](decisions/0004-android-local-npm-cli-target.md)，并取代 ADR 0003 中的“远程 Host 是本地能力替代”决定。当前 `.integration` Debug 探针仅验证可行性，普通产品包仍未接入。正式产品集成继续受 A3.6 来源/许可/NOTICE、Node 26 + NDK r30 运行时闭包、包和脚本信任/隔离、Play 分发、正式签名及 16 KB 系统运行门槛约束。

#### 2026-12-04 semver 真机用例与 Node Service 崩溃

- 通过 `app/tool/run_android_a4_user_package_test.py --run-device` 的 host-side preflight/安装目标校验，使用 `.integration` APK SHA-256 `6dc6bd391a02fd85516b1a012e63facc89cb42df42a98a8d032d3c0591302ab1`。LGE AN10 / Android 15 / API 35 / arm64 / `PAGE_SIZE=4096` 上，Flutter 集成用例中的 `semver@7.8.6` 安装和有效/无效 JS bin 断言通过，包含 `process.exit(1)` 后 `processExitRecovered=true`；Flutter 输出 `All tests passed`，runner 退出 0。
- 同一次运行的 logcat 记录 Node `:node` 进程线程 `a3-event-reader` 上 `pthread_mutex_lock called on a destroyed mutex`，随后 `SIGABRT`；ActivityManager 安排重启 `NodeProbeService`。当前日志不能精确关联到某个 npm/bin action，因此记录为“集成断言通过，但运行期间原生服务崩溃”；`process.exit()` 后 Binder 恢复尚未通过无崩溃验收。
- Runner 清理与设备读回成功：`.integration`、`.integration.test` 在所有 Android users 下均已卸载；Launcher 前台、`PAGE_SIZE=4096`。普通产品包在测试前后均不存在，package snapshot 未变化。未触碰 Mac Host、LAN、macOS Keychain、模拟器或设备设置。禁止将这次记为无条件真机通过，也不在修复前重跑设备。
- 证据边界：host-side runner 的 11/11 单测与 APK 静态签名、zipalign、35/35 PT_LOAD 16 KB 对齐检查仍通过；这些不能解释或豁免该 native SIGABRT。修复需落在 NodeProbe runtime 责任范围，之后重新构建并经相同 host-side gate 验证。普通 Android 产品 RuntimePort 尚未接入该能力，A3.6、A4 产品完成、正式签名与 16 KB 真机门槛仍开放。

#### 2026-12-04 Node event-reader 生命周期隔离复验

- 修复前的 10:16:29 真机运行在 `a3-event-reader` 线程复现 destroyed-mutex/SIGABRT。结合用户包/bin action 可调用 `process.exit()` 且 Service 的 `finally` 只有在 `nativeStart()` 返回后才 join 事件线程，将根因假设收敛到隔离 `:node` 进程退出与 Java event-reader 并发。用户包/bin action 不再启动 event-reader；STARTED Messenger 仍给 Dart 端建立 generation，最终结果继续通过 request-specific 文件和 Binder-death recovery 返回。其它 NodeProbe entrypoint 不变；该用户包操作不再转发实时事件。
- 重新构建 APK SHA-256 `1932a08a467030d8158554b2e5b3e3bf256b67f9932b6a8b4479a24fac3b4fa2`。受保护 runner marker 已确认真机用例实际执行；`semver@7.8.6` registry install、有效/无效 bin 及 `processExitRecovered=true` 全部断言通过，Flutter 汇总 `+2 ~11: All tests passed`，其中唯一 live semver case 通过、11 项其它测试被跳过。Node 测试 2/2、runner 单测 13/13、Gradle Kotlin/Java compile 80 tasks（9 executed）通过。
- LGE AN10 / Android 15 / API 35 / arm64 / 4 KB 页本轮 runner 返回 0；crash buffer 未清除，最近 `a3-event-reader` SIGABRT 的 epoch `1796350589.192`（10:16:29）早于本轮开始 epoch `1796350894`（10:21:34），本轮没有新增该线程的 SIGABRT/destroyed-mutex。`.integration`/`.integration.test` 已卸载，普通包状态未变且未安装，Launcher 前台。一次无崩溃复验支持上述原因假设，但不证明长期稳定、所有 Node action 安全，或 Android 产品功能已集成。A3.6、产品级本地 npm/CLI、Node 26/NDK r30、发布签名、Play `.node` 分发判断及 16 KB 真机门槛保持开放。

#### 2026-12-04 本地 npm 共享 Runtime 契约

- 新增 ADR 0005 和平台无关的可选 `LocalNpmPackagePort`。`NpmPackageSpec` 只接收精确语义版本的 npm 包名；安装/删除返回 operation ID，并通过有序、可取消的事件跟踪。`NpmCliReference` 只保存不透明 package ID 与导出 bin 名；`ConnectionSpec` 仅允许设备本地 CLI/stdio MCP 使用该引用，不序列化文件系统路径。
- 旧 `RuntimePort` 实现和既有连接 JSON 保持兼容。该契约本身不使 AndroidRuntimePort 或 Release 获得 npm 能力；Android adapter、包存储、Node 进程/会话生命周期、产品 UI、包与脚本信任策略及发布门槛仍未实现/关闭。
- 提交版根锁 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` 下，`PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` 成功。`packages/aggregate_contracts` 测试 9/9 通过；`dart analyze packages/aggregate_contracts/lib packages/aggregate_contracts/test` 无问题。该结果只验证共享数据/操作契约，不代表 Android 集成或真机行为。

## 2026-12-04 AndroidRuntimePort 本地 npm 包管理 Debug 纵切

- `AndroidRuntimePort` 通过平台无关的可选 `LocalNpmPackagePort` 接入 Debug NodeProbe：能力查询、包清单、固定精确版本安装、按 opaque ID 删除、可观察操作事件与取消。NodeProbe 维护多包 `packages.json` 并迁移旧 `active.json`；JS bin 调用必须携带明确 package ID，不回退到最近安装包。
- 验证：Node fixture 5/5；Flutter `android_node_probe_client_test.dart`、`android_node_runtime_lab_panel_test.dart`、`android_runtime_port_test.dart` 21/21；`packages/aggregate_contracts` 9/9；A4 host-side crash-gate runner tests 22/22。Dart analyze 无问题、format 检查无差异；Gradle Kotlin/Java 编译成功。根锁 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`，Pub 镜像/版本漂移未提交。
- 只关闭包管理 adapter 子项：本轮未组装 APK/操作设备；operation history 尚未持久化；普通产品 UI、`ConnectionSpec.cli`/stdio MCP、会话调用/取消/重启恢复未接入。此前一次 `.integration` 4 KB 无新增 SIGABRT 观察不消除历史 native 崩溃，不能证明长期稳定。
- A4 本地 npm/CLI 总目标、A3.6 来源/许可/NOTICE、Node 26 + NDK r30、包与 lifecycle-script 信任、Play native addon 政策、普通产品 Release/签名、产品包 4 KB 真机与 16 KB 真机门槛继续开放；A5/A6/A7.6 不由此关闭。

## 2026-12-04 本机 npm CLI 设置、连接与单次调用接线

- 在现有 Android 连接设置对话框加入 Debug-only npm CLI 适配器 UI：空包提示、精确版本输入和安装、读取包清单并选择包/bin，测试并保存连接。安装期间提供取消入口并禁用测试/保存/关闭；终态未知时刷新清单但不宣称成功。界面说明安装不会运行 lifecycle scripts，依赖 `postinstall` 的包可能不可用。
- `AndroidRuntimePort` 将 `NpmCliReference(packageId, bin)` 持久化到现有 `ConnectionSpec`，连接路径/工作目录/URL/凭证均不保存；重载时确认包/bin仍存在并生成一次性 `cliAction`。权限未确认时不派发；确认后通过 AndroidNodeProbe `runInstalledCli`，并由现有 run event/history 传回结果。执行输出与失败消息剥离 app-private 路径并受长度限制。
- 验证：`nice -n 19 flutter test --no-pub test/android_runtime_port_test.dart test/connection_setup_dialog_test.dart --reporter expanded` 31/31；`flutter analyze --no-pub lib/platform/android/android_runtime_port.dart lib/features/connections/connection_setup_dialog.dart test/android_runtime_port_test.dart test/connection_setup_dialog_test.dart` 无问题；Dart format 无变化。根 `pubspec.lock` SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。
- **范围边界：**Widget 使用内存 fake；RuntimePort 使用 MethodChannel fake。本轮未组装 APK、未调用实际 Node/npm、未运行设备/ADB。NodeBridge 仅在 `a3Probe=true` 的 Debug 构建引入，普通 Release 中该适配器不可用。本轮覆盖 install→连接设置/保存→单次 bin invoke；包卸载 UI 与引用保护由下方 2026-12-08 定向补充完成。操作重启恢复、stdio MCP、交互式终端未完成。安装脚本禁用不等于 npm 包完全可信；任意包/原生 addon 的信任策略、Play 分发、A3.6 来源与许可/NOTICE、正式签名、4 KB 产品包与 16 KB 真机门槛仍开放。A4 总目标及 A5/A6/A7.6 未关闭。
- **supersedes:** 本记录前一节将普通产品 UI 与 `ConnectionSpec.cli` invoke 标为“未接入”。当前只在 Debug NodeProbe 可用时接入有限本机 npm bin 流程；普通 Release、stdio/交互终端和产品发布资格仍未接入/验证，不替代原有开放项。

## 2026-12-08 A4 本机 npm 包移除与连接引用保护

- `LocalNpmPackagePort` 增加本机已保存连接引用查询，只向界面暴露连接 ID 与显示名称。连接设置页异步刷新所选包的引用；查到引用时显示占用项并禁用移除，查询失败时显示无法确认并同样禁用。无引用时要求二次确认，随后跟踪移除 operation 的终态；成功后刷新包清单，取消、失败或未知结果均保留状态并重新读取清单。
- `AndroidRuntimePort` 在串行写入区内重查引用后才开始移除，并在操作未结束前阻止同包连接保存。保存此前已测试的 draft 时还会重查包/bin 是否仍存在，避免移除期间或移除完成后保存陈旧引用。
- **验证：**两项 `android_runtime_port_test.dart` 用例覆盖引用阻止删除及移除中/后拒绝旧 draft 保存；四项 `connection_setup_dialog_test.dart` 用例覆盖已引用、引用查询失败、确认后成功移除并刷新，以及未知终态后刷新并保留包。六项定向测试均通过；contracts 文件 `dart analyze`、四个 Flutter 文件 `flutter analyze --no-pub` 无问题，六个文件 `dart format` 无变化，`git diff --check` 通过。验证使用提交锁输入 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`，没有重新解析依赖。
- **范围边界：**本轮只完成 Debug NodeProbe adapter 的包移除与连接引用保护，不组装 APK、不运行真实 npm/Node、不操作设备/ADB/Host/Keychain/Keystore/模拟器。普通 Release 不含 NodeBridge；持久化 operation recovery、stdio MCP、交互式终端、任意 lifecycle scripts/native addons、A3.6 来源/许可/NOTICE、Play 原生 addon 政策判断、正式签名及 16 KB 真机仍未关闭。A4 本地 npm/CLI 总目标及 A5/A6/A7.6 不由此完成。
- **supersedes:** 本文 2026-12-04 设置与调用纵切中“包卸载 UI与仍被连接引用时的处理未覆盖”这一局部状态；其他未完成门槛保持原状。

## 2026-12-08 A4 npm 操作记录恢复

- AndroidRuntimePort 在派发安装或移除前写入应用私有操作记录。开始记录写入失败时拒绝派发，并保留写入前的历史记录。最多保留 32 项，已确认的终态可按原 operation ID 回读。
- 重启后发现只有开始记录的操作时，补写“结果未知”，并在工作台提示查看已安装包清单。没有自动重试，也没有根据包清单推断旧操作是否成功。实时终态无法持久化时，当前会话仍收到终态并触发界面刷新，同时明确提示重启后将按旧记录显示结果未知。
- RuntimePort 与连接设置两个测试文件通过 39/39。覆盖已确认安装和移除的重启回读、缺失终态的恢复且没有再次派发、开始记录写入失败时阻止派发并保留满额历史、终态记录写入失败时当前提示和重启后的未知恢复。测试使用临时目录、内存凭证和 MethodChannel 夹具。Dart 格式和定向静态分析通过。真实 Android 进程强杀、Node Service 跨进程恢复和普通 Release 仍待验收。

## 2026-12-08 A4 连接引用与操作记录的隔离 APK

- 受保护的集成用例改用 RuntimePort 安装 `semver@7.8.6`，并将安装返回的 package ID 传给有效与无效参数的 CLI 调用。用例还会检查保存连接后的引用保护、解除引用后的实际移除，以及重新打开 RuntimePort 后对安装和移除终态的回读。此用例使用独立临时目录及空凭证实现。
- 基线 `3d10ed9` 加本次集成用例构建出 `io.github.guog962464.aggregate.integration` arm64 Debug APK，SHA-256 `98066b6986d2298ac311597acd7323de07d392362d1d04e741223ec99c36f751`。使用前一轮的 Node 24 探针资产和 NDK r28.2。在线 Maven 元数据请求遇到证书链错误，使用 Gradle 现有缓存离线构建成功。定向 Flutter analyze、APK v2 签名、`zipalign -c -P 16 4` 和 11 个 arm64 库的全部 35 个 `PT_LOAD` 静态对齐检查通过。Node 输入和合并产物哈希均为 `fd0212ffe75fe0e4843642644deffc2658174a5a2bf3803fecab4e8fafec651b`，经 Gradle 符号剥离后与包内哈希 `821406f3a709f18e631604ca99a2d0cc2fd7b8e208d179b0e201f03b2037d867` 一致。
- 只读设备前置检查在 4 KB LGE-AN10 上发现新闻 App task 47635 位于前台，拒绝启动。此次没有安装 APK，也没有执行集成用例。真实 npm/CLI、进程强杀恢复、普通 Release 和 16 KB 真机仍待验收。

## 2026-12-08 A4 Debug npm 依赖来源限制

- 用户包安装显式设置 npm 的 `--allow-directory=none`、`--allow-file=none`、`--allow-git=none`、`--allow-remote=none`。npm 解析出的 registry tarball 仍可正常下载与校验，安装继续禁用包脚本。此处约束 npm 安装来源，不能据此判定安装后的 JS 安全。
- Node fixture 6/6 通过，核对实际派发的四个选项。另用宿主 Node v24.14.1 和 APK 使用的 npm 12.2.2 运行探针脚本，真实 registry 安装 `semver@7.8.6` 并晋升成功，lock 的 registry URL 和 SHA-512 SRI 与固定样本一致。用同一 npm 验证四类直接输入均未安装：目录、tarball、Git 和测试用 tarball URL 均退出 1，后两项分别报 `EALLOWGIT` 与 `EALLOWREMOTE`。
- Node 26 Debug 隔离 APK 重建并通过 runner 的包名、签名、ZIP 对齐、候选库哈希与 npm 资产检查，SHA-256 `53037042850ce3650a3e0d37ec473305b3846819d02cfcd3c753f54800fc56bb`。设备只读前置检查发现新闻 App 仍在前台，本轮未安装或运行。普通 Release、包信任策略、正式签名和 16 KB 真机门槛保持开放。

### 2026-12-08 · Node 26 安装后建连与崩溃日志

LGE-AN10（Android 15，4 KB 页）运行基线 `c40ffd3` 的隔离 Debug APK 时报告 Node v26.14.0，通过 `semver@7.8.6` 安装回执和 bin 断言，随后在 `AndroidRuntimePort.addConnection` 失败。产物 SHA-256 为 `53037042850ce3650a3e0d37ec473305b3846819d02cfcd3c753f54800fc56bb`。该 API 已按 npm 引用选择本机 CLI 配置。错误处理复用了 MCP 提示，无法据此确定原生清单、CLI 引用或服务的具体失败原因。旧脚本未能从设备日志还原完整时间窗口，本次崩溃状态未知。

- 本机 CLI 配置现在单独报告入口缺失、运行时忙碌及其他清单验证错误。界面不会直接显示原生异常或应用私有路径。
- 受保护的实机用例增加安装回执与已安装清单的逐项核对，并要求重新打开 RuntimePort 后从保存的连接发现并调用 semver，检查标准输出。保留原生 bin 成功与失败退出码、删除保护和操作记录检查。
- 测试脚本在 Flutter 启动前等待日志流就绪并读回起始标记，运行中保留崩溃及关联进程记录，读回结束标记后判定结果。日志流中断或记录超限时拒绝判定通过。宿主机用独立脚本模拟 ADB 子进程，验证有目标进程崩溃时测试失败。
- 三个 Flutter 测试文件合计 46/46，Python 测试 32/32，三个 Dart 文件定向分析通过。新 Node 26 隔离 Debug APK 的 SHA-256 为 `3365051f41301a169f09377ce705eff0957763634f6ff6359a7386a9c522877a`，包名、Debug 签名、ZIP 对齐、固定运行库与 npm 资产检查通过。
- 手机使用期间只完成离线验证。新包尚未上机，安装后的连接恢复、产品调用、清理和新日志窗口都需在下一次真机运行中验收。普通 Release 本地 npm、正式签名及 16 KB 真机仍开放。

#### 12 月 8 日离线复核

- 实机日志脚本以 START 和 END 的时间戳界定窗口，两个端点都包括在内。收到 END 后继续读取至后续标记，关闭子进程并读完管道，再判定崩溃。宿主回归通过实际读取线程送入迟到及同毫秒的 SIGABRT。34 项 Python 测试通过。尚未在手机上验证这次采集改动。
- Android 首次查询本地 npm 能力时遇到忙碌会提示重试，下一次查询可重新访问服务。保存连接时遇到忙碌保留草稿，稍后可重试。安装回执与服务清单现在逐项比较包 ID、包规格和完整 bin 集合。回归用例分别覆盖顺序变化、缺少一个非 semver 入口和多出一个入口。
- 四个 Flutter 文件合计 50/50 通过，六个 Dart 文件定向分析无问题。只构建的 Node 26 Debug APK 的 SHA-256 为 `3f615ee4da305db9bee4d5973e8b47cd863650ce07149cfd8e0b5f13828d0139`，受保护脚本核对了隔离包名、签名、ZIP 对齐、Node 库及 npm 资产。手机正在使用，本轮未安装 APK。先前实机建连失败的原因和新包运行期间是否出现 SIGABRT 仍需复验。

#### 12 月 8 日多条本地 CLI 连接恢复与卸载记录

基线 `d9858e3` 启动时并发刷新已保存连接。原生 NodeProbe 通道一次只接受一个请求。在 Flutter 宿主测试中预存同一包的三个入口，模拟通道拒绝重叠读取，第二个有效入口被误标为不可用。修复后，并发的清单查询共享正在读取的结果，查询结束后立即释放。两个有效入口均就绪，缺失的入口仍不可用。随后改变清单，再并发手动刷新，状态随新清单更新，只发出一次读取请求。

卸载记录通过 RuntimePort 的公开接口单独验证。开始记录写盘失败时没有派发卸载，可以重新发起。原生返回成功但终态写盘失败时，本次会话显示成功并提示无法持久保存；重新打开后显示结果未知，没有再次卸载。安装记录写盘失败及重启回读的既有用例也随本轮运行通过。

四个 Flutter 测试文件合计 52/52 通过，两个改动的 Dart 文件定向分析通过。重新构建 Node 26 隔离 Debug APK，SHA-256 `324176ab0adb2af256f68ccb9a9b5db8fedaa8308b7c0c7e3ed2e5269354edd4`，通过受保护脚本的 build-only 检查。本轮未访问设备。此复现只针对多连接并发读取，无法确定此前真机单连接建连失败的原因。

#### 12 月 8 日 Android 包清单目录别名复核

在宿主 JVM 上直接运行 NodeProbeService 的清单读取方法。基线 `7dbf3fb` 的路径检查遇到指向同一应用数据目录的别名时，会把已有清单拒绝为 `package store root is not canonical`。修复后以 Android Context 提供的数据根目录的规范路径为基准，正常路径和该根目录的别名可读出同一份清单。应用根目录之下仍执行规范路径检查；测试确认重定向的 files 目录、包存储目录和旧版 active.json 指针均被拒绝，正常旧版指针仍可读取。

`:nodebridge:testDebugUnitTest --tests '*NodeProbePackageInventoryTest'` 的四个 JVM 测试均通过。此次 Gradle 离线解析未命中测试专用 org.json 仓库元数据，通过临时 init 脚本使用本机缓存的同版本 JAR，仅用于宿主测试。Node 26 隔离 Debug APK 构建及静态检查通过，SHA-256 `c0862e608f2d6c42a8cf9db5a3a0e543239c15e207dd6c99f453b32b675fa8c7`。未操作手机，没有原设备的数据路径或当时的原生异常证据，不能将此复现认定为此前实机建连失败的原因。

#### 12 月 8 日本机 CLI 参数和重试提示

基线 `57b594f` 的公开运行接口会把含空字符的参数报告为“结果未知”，尽管客户端还未向原生服务发送命令。另一个回归用例发现，输入 `args` 而非 `argv` 时会静默按空参数执行。现在运行接口和原生通道客户端共用参数检查；运行接口在派发前拒绝错误字段、非字符串数组、空字符及超限输入。测试核对了拒绝时的运行事件和零次原生调用，以及合法空数组、8192 个 UTF-16 码元的边界输入。原生明确返回 busy 或 invalidArgument 时提示命令未启动；派发后传输中断仍报告结果未知，不自动重试。

合入独立卸载记录恢复用例 `748be82`（源提交 `5b3fc8b`）。五个 Flutter 定向文件合计 61/61，四个 Dart 文件分析无问题。Node 26 隔离 Debug APK 通过 build-only 检查，SHA-256 为 `843b394595769801da0805bd10cefd939616b5c9406721204998dcda92a6928e`。本轮仅在宿主验证，未复验此前的真机建连失败。

#### 12 月 8 日固定 semver 样本的安装内容核验

隔离实机用例现在在安装回执和首次 CLI 建连之间执行只读校验。它检查 npm 锁文件的精确版本、官方 tarball 地址和 SHA-512 SRI，以及包元数据的 bin 映射。再以包内相对路径排序，对 54 个文件的 SHA-256 清单取摘要。预期值来自已核对 SRI 的 33,566 字节官方 tarball，54 个文件共 118,657 字节，清单摘要为 `bb28bf905fdc91e63f995e123253b99f833a1b1b835fcf6b8ad839fe59c72dfb`。此检查只约束本次固定的验收样本。

在宿主 Node 24.22.3 和项目 npm 12.2.2 下以离线缓存运行实际安装脚本，读取晋升后的目录通过校验；随后执行同一包的 semver，合法输入输出 `7.8.6`、退出 0，非法输入退出 1。提交内 Flutter 用例另外验证了错误 SRI，以及保持文件名、字节数和锁文件不变而只改变一个脚本字节的情况，两者均被拒绝。三个 Dart 文件分析通过。Node 26 隔离 Debug APK 重建后的 SHA-256 为 `943430faa6102149dd93d280f96fc3a1f8f203f711b40a1f4500d67d576a90ca`。未访问设备，尚未核对 LGE-AN10 上的安装内容和建连结果。

#### 12 月 8 日本机 stdio MCP 的会话层

Android MCP 客户端现在可以接管已启动 worker 的标准输入和输出，沿用 HTTP 路径的工具发现、目录限制和调用超时。会话层不选择可执行文件，不启动进程。启动方单独处理 stderr，并负责在关闭回调中结束 worker。对端退出、目录发现失败、调用超时或显式关闭都会释放会话；重复关闭只清理一次。

在宿主机用固定 Node 子进程通过管道交换 MCP 消息。五个用例覆盖握手和工具发现、两次连续调用（含中文和换行）、发现失败、调用超时、调用中退出，以及退出后清理失败对调用方可见。连同现有 HTTP 运行时、HTTP 客户端和会话限制用例，共 22/22 通过，两个 Dart 文件静态分析通过。此阶段未安装应用或操作手机。Android 原生服务仍需按已保存的包与 bin 建立双向管道、约束进程关闭，并从 RuntimePort 接入；普通 Release 尚未提供本机 stdio MCP。

#### 12 月 8 日 stdio MCP 原生进程和管道

NodeBridge 增加了未导出的 NodeStdioService。绑定接口只接受已保存的包 ID、bin 名称、会话所有者和三条管道。每个专用 `:mcp_node` 进程只启动一次 Node；调用方可关闭输入请求正常结束，或持所有者令牌终止进程。它与应用使用相同 UID。JNI 在调用 node::Start 前检查管道类型和方向，并连接 stdin、stdout、stderr。JS 入口复用现有本机 CLI 的包注册表、路径和 bin 检查，保留 Node 的标准流和退出行为，不经 shell。

宿主用受控安装器准备测试包，实际启动已登记的 JS bin，通过管道读取中文和换行参数的回包并单独读取 stderr。未知包 ID 和绝对路径均被拒绝；Node 文件共 7/7。POSIX C++ 子进程测试通过，覆盖管道方向、拒绝非管道、独立输出和输入 EOF。已有 MCP 会话及 HTTP 回归为 22/22。Node 26 隔离 Debug APK 构建通过，SHA-256 为 `9e2090bf0376476954a4cea4d67ed05ea22ad790b64d4b3311eed669624a664e`；已核对 APK 中的 Service 进程/导出属性、原生 JNI 符号和 JS 资源字节。未用 ADB 或启动应用。Flutter 端仍需绑定此服务、收发管道数据，并把连接的发现、调用和关闭接入 RuntimePort。Binder 断开/终止行为、Android 端实际通话、4 KB/16 KB 设备及 Release 分发尚未验收。

#### 12 月 8 日从连接设置调用已安装的 stdio MCP

含 NodeBridge 的内部 Debug 构建增加“已安装 npm MCP（stdio）”连接选项。测试连接会按包 ID 和 bin 启动 worker 并发现功能；保存、重新打开连接时重新握手。调用 MCP 工具沿用既有参数校验和权限确认。Flutter 经平台通道分块读写，每块最多 16 KiB，标准错误单独排空。单个进程同时服务一个会话。关闭先发送输入 EOF，再用所有者令牌结束未退出的进程。原生服务不再根据缺少所有者信息的 onUnbind 回调杀进程。JNI 重定向后 Java 立即关闭原始描述符，Node 自然返回时以其退出码结束专用进程。

六个 Flutter 文件 61/61 通过，五个 Dart 文件分析通过。连接设置 Widget 用例覆盖安装/选 bin、启动提示和保存。RuntimePort 测试用宿主 Node 子进程替代 Android Binder，实际收发 MCP 消息，验证测试和保存、拒绝未经确认的调用、跨分块的中文回包、重新打开后发现同一工具以及删除释放。POSIX 子进程另验同一 FIFO 的别名、输入输出共用 FIFO 被拒，以及子进程仍运行时关闭 stdout 即可观察 EOF。Android Binder 的实际解绑竞态、退出码和真机交互仍待实测。

从同一源码构建的隔离 Node 26 Debug APK SHA-256 为 `fd14baf249322d1a0d9d5562c797df4ee0e4858cbad152ae4ae6fafe5c7d2765`。普通 unsigned Release APK SHA-256 为 `d959ef250f4818a834052e8762597c76a9ae28da56cf8f29dfc14af71fbe504f`。从两个 APK 回读确认只有 Debug 含 Node 服务、JS 入口和 libnode，Debug 的 10 个及 Release 的 7 个 arm64 库通过 16 KiB ELF 和 APK ZIP 对齐检查。本轮未访问设备；4 KB 真机上的 stdio 会话、16 KB 实体设备、正式签名及发布许可仍未验收。

#### 12 月 8 日 stdio MCP 隔离实机测试包

受保护的运行器新增 `--scenario stdio`。在已配置且校验通过的 Node 26 输入环境中，运行 `python3 app/tool/run_android_a4_user_package_test.py --scenario stdio` 只构建和核验 APK。原 npm 安装场景仍是默认选项。stdio 场景单独核对 APK 的应用 ID、私有 `:mcp_node` 服务和 Dart 测试入口，沿用已有的签名、对齐、设备前置检查、崩溃日志及清理流程。两个场景各有完成标记，互不通用。

用例仅在隔离应用的空包目录中准备固定的 JS 包，不访问 registry，也不覆盖已有注册表。实机执行时将从 RuntimePort 测试和保存连接，检查第二会话被拒、未经授权的调用被拦截、长中文回包与 stderr 分离、服务报告 Node v26.14.0 且 PID 与 Flutter 进程不同。重新打开 RuntimePort 后须由新的 worker 实例完成调用，再删除连接。这项用例针对已保存 bin 的 Binder 运行路径，npm 在线安装仍由 semver 用例验证。

本轮完成宿主 Flutter 相关用例 8/8、Python 运行器用例 37/37，三个 Dart 文件定向分析通过。宿主 Node 使用正式 JS 启动入口读取同一测试包并完成双向通信。隔离测试 APK SHA-256 为 `c337950a67a1c42e52a17413c77696a6f44b1cbde2495d3d90e292bd9b78fb6d`。已读回测试入口与服务声明，未执行 ADB 或设备测试。Binder 实机的通过条件是对应的完成标记、测试成功退出、崩溃检查和设备清理均通过。

#### 12 月 8 日已安装 stdio MCP 的启动参数

内部 Debug 包可在连接设置中为已登记的 MCP bin 保存启动参数。测试连接时固定参数副本，保存和重新打开时沿用该副本。最多 32 个字符串，每项最多 2048 个 UTF-16 码元，总计最多 8192 个。拒绝空字符和无效 Unicode，允许空字符串。Binder 将参数和 bin 分开传递，JNI 使用标准 UTF-8，JS 入口原样传给已选 bin。参数保存于普通连接配置，请勿填写凭证。一次性 CLI 仍在每次调用时传参。

5 个 Flutter 测试文件共 53/53 通过，Node 测试文件 7/7 通过，8 个 Dart 文件分析通过。宿主实际 Node 子进程通过 MCP 回包确认了空参数、空格、中文、emoji 和字面量 `$HOME`。另一个 RuntimePort 用例覆盖保存、重启和调用方修改原参数列表后仍使用已测试的值。使用 `--scenario stdio` 仅构建并核验 Node 26.14.0 的隔离 Debug APK，SHA-256 为 `2f5add636c19fad7251191eb7f58b231db8f749524b286a3e3df13cf6a3c9c9d`。未连接手机，实际 Android Binder/JNI 参数回包留待实机执行。旧 semver 运行的 SIGABRT 仍为未通过证据，正式 Release 和 16 KB 真机门槛不变。

#### 12 月 8 日刷新中的 MCP 连接释放

在宿主机人为延迟平台通道的启动应答，原实现有三项回归失败。同一条已保存连接连续刷新时，第二次刷新会争用 worker。删除连接或关闭 RuntimePort 时，尚在握手的刷新仍能向调用方返回已就绪的连接。现在每条连接共享当前刷新任务，互不相关的连接仍可并行刷新。删除成功或运行时关闭后，正在完成的握手须释放其会话，不能再发布工具或返回有效连接。

六个 Flutter 测试文件共 64/64 通过，三个 Dart 文件分析通过。新增三项使用真实宿主 Node 子进程及替代 Binder 的平台通道，检查并发刷新只创建一个替代进程、晚到的 worker 全部关闭、删除后可再次添加。隔离实机用例增加连续刷新后调用新实例的断言。受保护的 `--scenario stdio` 构建产物 SHA-256 为 `2012fb8d601791882d503c484fad6d69bab252be9aba8791c251b4e6009d17b0`，仅组装和校验，未安装或执行。此修复与历史 semver 原生 SIGABRT 分开验收。

#### 12 月 8 日 semver 原生崩溃的日志判定

离线重放 Android epoch 日志格式时发现，单独出现 debuggerd 进程头、信号和回溯时，原运行器可能漏判目标进程的 SIGABRT。相似包名 `.integration.test` 的日志又可能被计入。运行器现按完整包名检查，并将 debuggerd 的报告进程和线程与同一报告内的目标 PID、TID、致命信号关联。只输出时间窗内匹配的信号和最多 24 个栈帧，每帧保留模块相对 PC、已知库名及日志提供的 Build ID。诊断摘要不包含完整文件路径、自由文本或原始命令参数。缺少可用栈帧时仍报告已确认的崩溃。

运行 `cd app/tool && python3 -m unittest -v test_run_android_a4_user_package_test`，41/41 通过；包含输入流乱序、两个进程输出交错、相似包名、时间窗以及通过宿主替身发送 END 后到达的同毫秒帧。此测试复现的是日志判定问题。现存两份宿主 semver 日志均没有历史故障的栈帧，不能确认哪一个 mutex 被销毁，也未据此修改 Node 退出流程。

本次只构建默认 npm 场景。Node 26.14.0 隔离 Debug APK SHA-256 为 `4c067c772d79cedde39be92dac2f0472eb977117af2049bbc13867b01d040234`。从包内 arm64 ELF 读得桥接库 Build ID `834e7a3a60645b936aad50b31265b7360a2906bc`，libc++ Build ID `48896bc02543d915439f872cc76d2a751e62fd98`。该 libnode 没有可读的 GNU Build ID，需按运行器校验的库 SHA-256 对应精确产物。这些标识只适用于此次构建。未访问手机，旧 4 KB SIGABRT 仍为未通过记录。

### 2026-12-08 本机 CLI 取消与退出回执

从连接运行已安装的 npm bin 时，运行和取消携带同一个 RunId。Android 通道只对匹配的活动请求转发取消，在绑定期保留请求，并合并重复取消。点击取消后，运行页保持订阅，直到命令返回退出码、输出或执行结果未知。控制请求未获确认时可以重试取消，原命令仍只执行一次。

以 `a9ac9f3` 为基线，四个新增的 RuntimePort 用例先失败，再验证了取消后返回退出码 0、非零、无回执，以及取消请求被拒后收到成功回执。运行页另有两个 Widget 用例验证等待提示和迟到的输出。三个文件 `android_runtime_port_test.dart`、`android_node_probe_client_test.dart`、`capability_run_page_test.dart` 合计 47/47 通过，`flutter analyze --no-pub` 通过。通过 `:app:testDebugUnitTest --tests '*PendingNodeProbeCancellationTest'` 运行的 4 个 JVM 用例均通过，覆盖不同运行编号、延迟绑定和重复取消。

受保护的 npm 场景仅构建 Node 26 隔离 Debug APK，SHA-256 为 `f053edc2e9f5b59fc29942530a7b955bd5b00e81aa9ead7b8553fbea99c11b22`。本轮未执行 ADB 或真机测试。取消请求与记录终态的时序已有宿主验证，Android 实际进程停止、历史 SIGABRT 和正式发布条件仍待验收。

### 2026-12-08 从活动页找回本机 CLI

修复前，已派发的本机命令在结束前不会出现在活动列表。从活动页查看一次运行时，导航也没有携带所选编号，遇到同一功能的多条记录可能订阅另一条。现在运行页按所选 RunId 订阅，用户可以继续等待或请求取消。命令正文和参数不写入活动文件。手动清空活动会清除已保存的历史，本次仍在运行的命令在内存中可见。

如果磁盘上保留了运行中摘要，重新打开运行时会将该记录转为“结果未知”，不会再次执行命令。写入活动摘要失败时会保留提示，无法据此保证重启后能找回该条记录。测试覆盖旧 Flutter 运行时销毁后的迟到回执，以及新运行时读取同一目录的行为。这里验证的是宿主文件读写与 Flutter 会话逻辑，未实测 Android 系统终止进程。

基线 `c31f163` 上回归用例先复现了活动列表中找不到运行。修复后，使用 Git 导出的源码和本次差异，以 `flutter pub get --offline --enforce-lockfile` 恢复提交锁。A8 既定范围内 75 个文件、462 个 Flutter 用例全部通过，`flutter analyze --no-pub` 通过。普通适配回归仍沿用 A8 记录中的三项排除。本机 Node 26 隔离 Debug APK 构建并核验通过，SHA-256 为 `071f2ab1c7ee7dbe62f26abfbb9388b02acc40cc1562e47c270338b8ab399f63`。本轮未执行 ADB，没有新增真机或正式 Release 验收结果。

### 2026-12-08 两个本机 stdio 会话与 semver 真机复验

在 LGE-AN10（Android 15、API 35、arm64、4 KB 页）上分别运行两个 Node v26.14.0 隔离 Debug APK。两次均使用 `app/tool/run_android_a4_user_package_test.py` 的 `--run-device`，验证包名、预期场景的完成标记、隔离包清理和有起止标记的崩溃日志窗口。

| 场景 | 实际结果 | 测试 APK SHA-256 |
| --- | --- | --- |
| `--scenario stdio` | 同一个离线 MCP 样本的两条连接同时返回正确结果，PID 与服务实例标识均不同。第三条连接被拒绝。重开 RuntimePort 后恢复两条连接，刷新并删除其中一条后，另一条仍由原进程响应。 | `a1ff19850a79a155d0779c83ed75c1be3e1c749f058e073f0d4b5f83c86d667d` |
| `--scenario npm` | 安装固定版本 semver@7.8.6 后核对安装回执和清单。有效参数返回版本，非法参数经进程退出回执返回 1。重开运行时后通过保存的连接再次调用成功，有引用时拒绝卸载，移除连接后卸载并读回操作记录。 | `68aacbe50794d5f20e23f5aa8ca0f78e910aaa38bfab8a67099be4c7d4b40fd6` |

stdio 初次运行因测试从能力回执外层取 applicationId 而提前失败。按实际协议读取 detail 后，两个场景分别输出 `A4_STDIO_BINDER_TEST_COMPLETED` 和 `A4_LIVE_NPM_TEST_COMPLETED`，运行器均退出 0，各自日志窗口均未发现隔离包原生或 Java 崩溃。此前 semver 场景的 SIGABRT 仍保留为历史失败，本轮不能确定被销毁的 mutex 或证明长期稳定。设备收尾检查确认桌面在前台，原新闻任务仍在后台，两个测试包已移除，普通包与测试前一样未安装。

两个 stdio 进程使用同一应用 UID，各自持有独立的 Node 实例和标准输入输出。最多同时占用两个名额，测试连接也会占用名额。Flutter 四文件定向回归 57/57，JVM 会话名额测试 1/1，Python 运行器测试 41/41，应用静态分析通过。此次未验证任意第三方包、系统强杀后的持久恢复、正式签名发行或 16 KB 实体设备。

未启用探针标志的普通 arm64 Release APK 离线组装成功（SHA-256 `35db6ec21d54d34ef124c0f8d9aa1fca162f7420c400274885577fc581531df8`）。清单未声明 NodeProbe 或两个 stdio Service，包内未发现上述 Node 库或实验入口脚本。APK 通过 16 KB ZIP 对齐检查，保持未签名，未安装到手机。

### 2026-12-08 取消正在运行的 CLI（离线验证）

上一轮真机测试覆盖 semver 主动退出以及两个 stdio 会话。为观察用户取消后工作进程是否退出，本次在隔离测试包的样本中增加一个等待命令。命令开始时通过原子重命名发布自己的 PID；若一直未被停止，30 秒后以 73 退出。

在 macOS 上，定向测试通过生产 JS 启动脚本运行样本，核对实际 PID 后终止该子进程。进程以 SIGKILL 退出，未留下退出回执；再次启动时使用了另一个 PID，写入了新请求对应的成功回执。宿主使用 Node v24.14.1。五个相关 Flutter 测试文件共 57/57，通过完整 app 静态分析；Kotlin 取消请求所属运行与延迟绑定测试 4/4 通过。

Android 设备用例调用公开的 RuntimePort 取消接口。它在收到已启动 PID 并确认运行出现在活动列表后请求取消，随后分别检查无回执时的“结果未知”、原 PID 消失、下一条 CLI 成功以及原有 stdio 会话仍能响应。该用例已编译进 Node v26.14.0 隔离 Debug APK，SHA-256 为 `91a729c3de3934cf72832d857316df5db1375d39f7a81683d00affd94d5d6b50`。按用户“先做离线验证”的要求，没有安装该包或执行手机操作。Android 的取消与跨会话隔离效果仍待此用例实测。

### 2026-12-08 已安装包版本显示与设置页恢复

连接详情根据已读取的设备清单显示包名、精确版本和命令入口。重装同名同版本包取得新安装 ID 后，原有连接仍指向原 ID。设备清单确认原安装已不存在时，提示以当前包新建连接；若安装仍在而 bin 消失，则提示改选入口。没有自动修改连接配置或迁移执行目标。

设置页区分“清单读取失败”和“清单为空”，可在原对话框刷新。刷新会丢弃先前测试成功的草稿，读取失败时不能使用旧选择测试、保存或移除包。若原安装或选中的 bin 已不在新清单，用户需重新选择并测试。用户指南已添加换版本步骤。

基线 `41cb0b2` 上两项回归先复现了读取失败时误报空清单、不同版本连接位置相同。修复后，四个相关 Flutter 测试文件 63/63 通过，另按 A8 既定范围在锁定依赖下运行 75 个 app 测试文件，467/467 通过；沿用 A8 排除的三个测试文件。完整 app 静态分析通过。以 `lib/main.dart` 构建的 Node v26.14.0 隔离 Debug 界面包 SHA-256 为 `8cf1a82d4861075d89861c99e2fbc2b14a0307bdfffd9c5f9100721cb5599a84`，已核对包身份、Node 库哈希、Debug 签名和 16 KB ZIP 对齐。未安装、未操作手机，未验证真实包升级或 Android 进程取消。

### 2026-12-08 本机 npm 安装和移除的取消请求

连接设置页取消安装或移除时，RuntimePort 将同一个操作编号用于启动和取消。原有实现仅在 Dart 一侧检查编号，传到 Android 时丢失了这个信息。现在 Android 在发送 Binder 消息前核对当前操作。旧编号、无编号或来自 CLI 调用的同名编号均无法取消另一次包操作。服务绑定期间，同一次操作的取消请求仍会排队，重复点击只发送一次。如果工作进程没有留下可靠的完成回执，结果仍显示为未知。

安装和移除各有一项回归在修改前复现了编号缺失。修改后，RuntimePort、NodeProbe 客户端、操作记录恢复和连接设置四个 Flutter 测试文件共 61/61 通过。Android JVM 的 PendingNodeProbeCancellationTest 通过 5/5，全应用 Flutter 静态分析通过。

已在 stdio 真机用例中加入跨操作检查。等待中的 CLI 会先收到一个使用相同编号的包取消请求，预期拒绝，再由原 CLI 运行请求取消并核对进程退出。Node 26 隔离 Debug 测试 APK 已离线构建并通过包名及运行时输入检查，SHA-256 为 `5ac6340e7829d63d425fbec1c078b7c2c528dd21e76adaa54d5f6c5bc621a655`。本轮没有连接或操作手机，该真机用例与原生工作进程退出仍待验证。

### 2026-12-08 重启后核对中断的安装或移除

启动 npm 安装前将校验过的包名和精确版本写入操作记录；移除记录保存原安装 ID。重启恢复未收到回执的操作时，工作台提示和该操作的失败信息显示当时的目标，仍为“结果未知”。旧版记录或目标字段损坏时保留操作类型、编号和结果，不展示损坏的字段，不重放操作。包选择器和移除确认框均显示安装 ID，便于核对重装后的同版本包。

基线 `f91899f` 上用终态写盘失败后重开 RuntimePort 的用例确认，先前安装和移除提示都没有目标信息。修复后四个 Flutter 文件共 62 个测试通过，覆盖旧格式、字段损坏、无重放和设置页核对；应用静态分析通过。宿主 Node v24.14.1 的八个探针脚本测试全部通过。新增用例用本地 npm 样本确认禁止重复安装精确版本，移除后重装产生新 ID，用旧 ID 再次移除会失败，新包仍可执行。以上均为离线验证，没有进行 Android 真机安装、取消或崩溃复验。


### 2026-12-08 移除 npm 包后的文件清理状态

NodeProbe 的移除回执可能显示包已从注册表移除但文件删除失败。RuntimePort 此前丢弃该信息，设置页会把操作作为普通成功处理。现在操作终态保留 cleanupPending，设置页提示文件可能仍占空间，重启后操作记录可回读该状态。旧记录没有该字段时仍可读取。当前尚无专用的清理重试功能，不应把注册表移除理解成文件已删除。

基线 `3a221e4` 的回归先复现状态丢失。修复后 RuntimePort、恢复记录和连接设置三个 Flutter 测试文件 59/59 通过，共享契约 10/10 通过，应用静态分析通过。回执模拟了文件清理失败，本轮没有制造 Android 实机文件系统错误或操作手机。


### 2026-12-08 历史事件线程 SIGABRT 复核

原有记录确认 12 月 4 日发生过两次 `a3-event-reader` destroyed-mutex SIGABRT。当前源码仍在用户包操作中跳过事件读取线程，其余入口在 nativeStart 返回后设置完成标志并等待读取线程退出。现有材料不足以确定崩溃的 mutex 所属或具体调用栈，不能把关闭顺序作为已证实的根因。

本轮在临时目录中按原始错误信息、tombstone 和 crash 日志名检索，未找到可重放的原始崩溃日志。当前崩溃过滤测试只能检验采集器，不能复现该原生竞态，因此没有据此更改线程实现。后续复验需在用户释放目标设备后，用受保护的隔离包及 crash gate 重跑对应的安装和 CLI 退出场景，保留带时间窗口、进程和线程归属的脱敏 debuggerd 栈。一次无新崩溃仅证明该次观察结果。


### 2026-12-08 清理状态重启提示

操作记录中的 cleanupPending 为真时，重新打开应用会在工作台显示此前的清理未完成提示及可用的安装 ID。测试先复现重启后的 startupNotices 为空，再核对提示和原有操作回执。RuntimePort、恢复记录、连接设置三个 Flutter 文件 59/59 与应用静态分析通过。该提示来自历史回执，不能证明当前文件仍存在；尚无专用清理或重试功能。本轮没有删除遗留文件或操作设备。


### 2026-12-08 已移除包的清理原型

在 NodeProbe 脚本中加入单个已移除安装 ID 的清理原型。它要求注册表存在且可读，拒绝仍注册的 ID、非法 ID 和符号链接或非规范目标；目标已不存在时返回已清理。它不会扫描目录或自动挑选清理对象。调用方仍须根据持久化移除回执确认该 ID 曾经清理失败，并取得用户对重试的明确操作。

宿主 Node v24.14.1 的九项脚本测试通过，覆盖注册包拒绝、目标清理、重复调用、缺失注册表、非法路径、符号链接以及其他包保持存在。该动作目前没有接入 Android Service 白名单、RuntimePort 或界面，不能从产品使用。下一阶段仍需补齐操作所有权、取消与结果持久化、用户确认和 Android 真机验证。没有删除真实设备文件或操作手机。


### 2026-12-08 已移除 npm 包的用户确认清理

在 Node 26 opt-in Debug 路径中，工作台列出有“移除成功、文件清理未完成”回执且包含安装 ID 的记录。用户确认后，RuntimePort 才将指定 ID 发往 NodeProbe 清理；脚本核对注册表存在、目标未注册和目录规范性，不扫描或清理其他版本。清理返回确认并成功持久化后才移除待处理提示。结果不明或记录保存失败时保留回执，支持幂等重试。每次重试使用独立执行编号，取消请求不复用原移除编号；请求取消后等待回执。待清理且有 ID 的记录不会为了保存新操作而被裁掉；32 条记录均待清理时拒绝新操作。

六个 Flutter 测试文件 79/79 通过，覆盖确认、取消、并发、操作编号、回执写入失败、运行时关闭、旧记录和上限。应用静态分析通过。隔离测试 APK SHA-256 `5bec8d4ee59e391991fcb259990ca088138d9525bf09f0d4d6726030c125b04e`，已检查隔离包身份和固定 Node 26 库。

LGE-AN10 / Android 15 API 35 / 4 KB 页真机在补充运行时关闭同步后再次通过受保护的 stdio integration 用例。用例在隔离测试包内构造未注册的遗留目录和清理失败回执，通过 RuntimePort 发起清理并确认目标消失、已注册包保留。它还检查两条 MCP 会话、CLI 取消后原 PID 消失、后续 CLI 成功和另一 MCP 会话仍可调用。同一带标记日志窗口的 crash audit 未发现隔离应用崩溃。测试后的普通包和两个 integration 包均未安装，Launcher 前台。此单轮不证明历史 a3-event-reader SIGABRT 根因或长期稳定，UI 的实机点击与真实文件删除失败尚未单独复现。普通 Release、本机 npm 签名发行和 16 KB 真机仍未验收。


### 2026-12-08 当前代码的 npm 安装与调用真机复验

以 `49af15d` 为源码基线，受保护 runner 构建并验证 Node 26 隔离 Debug integration APK，SHA-256 `dc61b68793f57f7c9a443739a255c272c68efe6b29008a453519592d615c2984`。在用户允许使用的 LGE-AN10（Android 15 / API 35 / arm64 / 4 KB 页）运行固定 `semver@7.8.6` 用例。用例通过 AndroidRuntimePort 安装并核对安装回执、包清单及与固定归档的文件摘要，保存 CLI 连接并重新打开运行时；有效参数调用成功，无效参数通过原生通道返回非零退出码。被保存连接引用时移除被拒，删除连接后包移除成功，重启后操作记录可回读。

Flutter runner 的该目标用例通过，其他未开启的探针用例跳过。标记窗口 crash audit 未发现隔离应用崩溃。测试后普通包与两个 integration 包均未安装，Launcher 前台。此次结果限固定 JS 包与 4 KB 单次运行；不会关闭普通 Release、本机任意 npm/CLI、历史 SIGABRT 根因或 16 KB 真机门槛。用户界面手动安装流程、真实文件清理失败和生产 Host 矩阵仍需分别验收。

### 2026-12-08 本机 npm CLI 界面真机验证与布局

以 `a0f5365` 的源码及 Node 26 opt-in Debug 变体构建实际应用入口，使用隔离 `.integration` 包在 LGE-AN10（Android 15 / API 35 / 4 KB 页）通过界面安装 npm registry 的 `semver@7.8.6`，选择已安装包与命令入口，测试并保存连接；在功能页面输入 `["7.8.6"]` 并确认执行后，界面显示运行成功、输出 `7.8.6`、退出码 0。截图分别保存在 `/private/tmp/aggregate-a4-real-ui-installed.png` 和 `/private/tmp/aggregate-a4-real-ui-result2.png`。这是一次真实界面及固定 JS 包的验证，本次手动操作没有受保护 runner 的标记窗口 crash audit，不作为历史 SIGABRT 已解决或长期稳定的证据。

实机发现安装 ID 与“命令入口”标签间距不足。为安装 ID 增加上下间距后，新增 Widget 断言先复现间距为 0，再验证间距不小于 12 逻辑像素；连接设置与 Android 短窗测试 30/30 通过，定向 Flutter analyze 无问题。修复后的隔离 Debug APK SHA-256 为 `ccaf70075e6530c48e7b703c0c1a1d52a18e2e9c56d376a1f85a992fe3a01e54`，签名和 16 KB ZIP 对齐静态检查通过；更新本次测试包后，实机截图 `/private/tmp/aggregate-a4-real-ui-fixed.png` 显示两项不再重叠，已保存连接仍可见。测试结束后卸载本次安装的隔离包，普通包及隔离包均未安装，手机回到 Launcher。该 Debug 验证不等于正式 Release、本机任意 npm 包或 16 KB 真机验收，真实文件清理失败和生产 Host 矩阵仍开放。

### 2026-12-08 本机 CLI 运行耗时

实机结果页曾显示“耗时 ? ms”：Android 本机 npm CLI 的结果块未提供 `durationMs`。现在从发起 NodeProbe 调用至收到回执使用单调计时器记录毫秒数，并在有效回执的结果块中提供该字段；它包含通道与服务开销，不是单独测量 JavaScript 执行时间。定向 RuntimePort 回归先确认字段缺失，再验证非负整数；RuntimePort 和操作记录恢复两个测试文件 41/41 通过，定向分析无问题。本轮未重建或实机复验耗时，历史 SIGABRT、正式 Release 和 16 KB 真机门槛仍开放。

2026-12-08 后续在 `b0ba422` 的隔离 Debug Node 26 真机用例中增加耗时断言，LGE-AN10 / Android 15 / 4 KB 上重新执行受保护 npm 用例：RuntimePort 的 `semver@7.8.6` 成功回执包含退出码 0 和非负整数 `durationMs`；固定包安装、调用及清理用例通过，同一标记窗口的 crash audit 未发现隔离应用崩溃。隔离测试 APK SHA-256 `9ab683b7175366a7459c08b5107ad1142f62088b726a30f023144c7678fc2dbb`。结束后测试包和普通包均未安装，Launcher 前台。本次验证不确认 UI 显示数值、历史 SIGABRT 根因、正式 Release 或 16 KB 设备行为。

2026-12-08 又在 `500c2c0` 的隔离 Node 26 真机用例中补验产品 RuntimePort 的非零退出路径：固定 `semver@7.8.6` 接收无效参数时，实际 `watchRun` 终态为 failed，结果块退出码为 1 并带非负耗时；此前只通过原生通道验证退出码。LGE-AN10 / Android 15 / 4 KB 上完整目标用例通过，标记窗口 crash audit 未发现隔离应用崩溃；APK SHA-256 `8c1b53c2f84468b26df743d42e14d56825e9b456e9e7d6e1c9765fa0a6d0b8a4`。结束后测试包和普通包均未安装，Launcher 前台。该用例不验证运行页错误文案、历史 SIGABRT 根因或其他包兼容性。

2026-12-08 进一步将 `e373497` 真实设备运行所得的非零退出事件交给 Flutter `ResultPanel`：LGE-AN10 / Android 15 / 4 KB 隔离 Node 26 测试在组件中断言“运行失败”和退出码/耗时可见，展开“查看错误详情”后显示 `CLI 以退出码 1 结束。`；固定 npm 安装及调用的目标用例通过，同一标记窗口 crash audit 未发现隔离应用崩溃。测试 APK SHA-256 `0fdf1625681794213ee6da062b248dac290a19990d0db5d936b8a603bee15878`，结束后测试包和普通包均未安装，Launcher 前台。此项是测试应用中的真实回执加结果组件验证，并非完整产品运行页面的手动操作或历史 SIGABRT 根因验证。

### 2026-12-08 本机 stdio 进程退出与恢复真机验证

以 `f9c2ed2` 为基线扩展隔离 MCP 夹具：仅测试专用输入使一个进程在工具调用回执前主动 `exit(0)`，不模拟原生崩溃。在 LGE-AN10 / Android 15 / 4 KB、Node 26 Debug 隔离包中，通过 RuntimePort 验证该调用终态为 outcomeUnknown、连接变为 unavailable，另一条 MCP 会话仍由原实例响应；手动刷新后新进程可再次完成调用。原有双会话、容量限制、CLI 取消及清理断言也通过；标记窗口 crash audit 未发现隔离应用崩溃。测试 APK SHA-256 `bc884f36d288cad3bc805948c442922b577de09d2c95c8245b7c69a044b86e24`。目标测试后隔离包和普通包均未安装，Launcher 前台。

宿主夹具 3/3 通过、相关 integration/fixture 文件定向 analyze 通过；首次在仓库根目录运行宿主测试时相对路径错误，随后从 `app/` 重跑通过。主动正常退出不能代表 SIGKILL、崩溃或系统强杀后的行为，也不能关闭历史 SIGABRT、正式 Release、其他第三方包及 16 KB 真机门槛。

### 2026-12-08 官方 npm MCP 示例包真机闭环

基于 `ae613b5`，在受保护的 Node 26 隔离 Debug 真机用例中，除已有 semver 检查外，通过 AndroidRuntimePort 从 npm registry 安装官方 [`@modelcontextprotocol/server-everything@2.4.1`](https://www.npmjs.com/package/%40modelcontextprotocol/server-everything)，选择其 `mcp-server-everything` bin 并传入 `stdio`，经产品 setup 接口测试并保存连接，发现 `echo` 后调用并收到 `Echo: Aggregate Android`；随后删除连接、移除包。LGE-AN10 / Android 15 / 4 KB 的目标用例通过，标记窗口 crash audit 未发现隔离应用崩溃；隔离 APK SHA-256 `be6b35fb3a0c0e513959488534d23b70ecae4474c228da5fbc78a46897461201`。测试结束后普通包和隔离包均未安装，Launcher 前台。integration 文件定向 analyze 无问题。

仅顶层包版本固定，依赖按本次 registry 解析，未记录完整依赖锁或逐项来源哈希；本地另行下载的顶层 tarball SHA-512 与 registry SRI 对应，但未将该文件与设备安装内容逐字节比较。此项验证一个真实第三方 MCP 的 RuntimePort 安装、stdio 握手、发现和调用，不证明任意 npm 包、产品 UI 操作、正式 Release、历史 SIGABRT 根因或 16 KB 真机兼容。

2026-12-08 以 `1fb7071` 为基线扩展同一官方 `server-everything@2.4.1` 隔离真机用例：经已保存的 Android 本机 stdio 连接发现并读取 `demo://resource/collection/summer-specials`，验证返回五项且包含 Summer Hat；发现并获取 `simple-prompt`，验证预期提示文本。原有 echo 工具调用、连接与包清理也通过。LGE-AN10 / Android 15 / 4 KB、Node 26 Debug 目标用例与标记窗口 crash audit 通过；APK SHA-256 `2c02d29a15894fa23d2a74a0985def3f941b756fd322174e5d2ead6d901fb64e`。结束后普通包及隔离包均未安装，Launcher 前台。该结果限固定顶层版本和当次依赖解析，未验证产品页面手动资源/提示交互、任意服务、正式 Release 或 16 KB 真机。

2026-12-08 在 `8a584ae` 基础上保留官方 `server-everything@2.4.1` 的真实 Android stdio 会话，用设备 integration test 装载产品 `CapabilityRunPage`：分别点击资源“读取”和提示“预览提示”，断言运行成功且显示 Summer Hat 与预期提示文本；随后移除连接和包。LGE-AN10 / Android 15 / 4 KB、Node 26 隔离 Debug 目标用例及标记窗口 crash audit 通过，APK SHA-256 `73973bfff1d5730bd9bc1b2f227ca03d22a367a67256bdffe3d08c502a097c71`；测试包清理，Launcher 前台。该项为测试驱动的真实页面与服务交互，非手动视觉验收；仅固定顶层版本，依赖按当次解析，正式 Release、历史 SIGABRT 和 16 KB 实机仍开放。

同日按用户授权复核当前 `stdio_pipes_test.cpp`：已有同 fd 与 dup 别名、同 FIFO 两端、输出提前关闭后输入 EOF 的断言。macOS 宿主执行 `clang++ -std=c++17 -Wall -Wextra -Werror app/android/nodebridge/test/stdio_pipes_test.cpp -o /private/tmp/aggregate-stdio-pipes-1208` 后运行该二进制，退出码 0；Linux 专属匿名 pipe 同 inode 分支不在此次 macOS 宿主运行范围。

### 2026-12-08 真实 MCP 恢复与 Android 匿名管道检查

在 `527763d` 基线扩展固定 `server-everything@2.4.1` 真机用例：真实服务经 AndroidRuntimePort 保存连接并完成资源/提示页面操作后，关闭 RuntimePort，再用同一数据目录重新打开；已保存连接恢复 ready，重新发现 echo 并调用得到 `Echo: after runtime restart`，随后删除连接和包。LGE-AN10 / Android 15 / 4 KB、Node 26 隔离 Debug 目标用例及标记窗口 crash audit 通过；APK SHA-256 `a5a1f15fd020efee725e7577e882f687ce6f47341bdd7adcce2296f64de00c1b`。这是同一应用进程内重新打开 RuntimePort，不是应用被系统杀死或手机重启；依赖按当次解析。

使用 NDK r30 的 `aarch64-linux-android29-clang++ -std=c++17 -Wall -Wextra -Werror -static-libstdc++` 编译现有 `stdio_pipes_test.cpp` 的临时副本，在同一真机 shell 执行。首次仅将命名 FIFO 临时目录改为 `/data/local/tmp`，该位置 `mkfifo` 失败导致断言退出 134；没有将其记为通过。随后临时副本仅移除该命名 FIFO 片段，保留原有其余断言，Android 进程退出 0：包括 `__linux__` 同匿名 pipe 两端拒绝、dup 别名拒绝、stdout/stderr 分离以及输出关闭后 stdin EOF。二进制 SHA-256 `37816d19825ce64ba8c173e612be97fd3ee305930ab911e1c5694b9b97b09a28`；设备临时二进制和首次尝试创建的空目录已删除。命名 FIFO 在 Android 上仍未验，macOS 对应断言此前通过；此 standalone shell 测试不是应用 Binder 集成或 16 KB 设备验收。

两项测试结束后隔离包和普通包均未安装，Launcher 前台；正式 Release、历史 SIGABRT 根因及 16 KB 真机门槛仍开放。

### 2026-12-08 真实本机 MCP 应用进程停止与恢复

以 `d5f1673` 源码构建实际应用入口的 Node 26 隔离 Debug 包，APK SHA-256 `0834f5ad859e20c97a018c6c76c720190e8c038c0c8990223653dfeb584cfda2`，包名、签名及 16 KB ZIP 静态对齐检查通过。在 LGE-AN10 / Android 15 / 4 KB 的应用界面安装官方 `@modelcontextprotocol/server-everything@2.4.1`，选择 `mcp-server-everything`、启动参数 `["stdio"]`，测试并保存连接；工作台显示 35 项能力。随后仅对本次新安装的 `.integration` 包执行 `am force-stop`，重新启动应用；应用 PID 从 2910 变为 6569，工作台再次显示 35 项能力，经页面确认运行 echo 得到 `Echo: after_restart`。截图 `/private/tmp/aggregate-mcp-restart-saved.png`、`/private/tmp/aggregate-mcp-restart-after.png`、`/private/tmp/aggregate-mcp-restart-result.png`。

结束后卸载本次测试包，普通包及隔离包均未安装，Launcher 前台。这是主动 force-stop 后的单轮界面恢复，不代表系统低内存杀进程、设备重启或长期稳定；手动操作没有受保护 runner 的标记窗口 crash audit。依赖按当次 registry 解析，历史 SIGABRT、正式 Release 及 16 KB 真机仍开放。

### 2026-12-08 Android 应用 UID 伪终端基础探针

基于 `8ba964c`，在仅由隔离 stdio integration 用例引用的 Dart FFI 夹具中调用 Android libc：`posix_openpt`、`grantpt`、`unlockpt`、打开 slave 并检查 `isatty`，设置 raw 模式及 80×24 窗口，通过主从两端分别传输一个字节，再关闭描述符。该探针在 LGE-AN10 / Android 15 / API 35 / arm64 / 4 KB 的隔离应用 UID 下通过；同一 stdio integration 目标及标记窗口 crash audit 通过。隔离测试 APK SHA-256 `cde71126a84e8ccdbf1ba6ff36bfbd5c4e5368fe80145e63af717f6e96111f6a`，定向 Flutter analyze 无问题。结束后隔离包和普通包均未安装，Launcher 前台。

这证明该设备上应用进程可使用基本 PTY API，不启动 Node 或子进程，也没有实现 terminal session、控制终端、resize 事件传递、输入输出流或实际 TUI。其结果不能外推到其他 Android 设备、16 KB 设备或正式 Release，也不解决历史 SIGABRT；交互式本机 CLI 与 A4 产品目标仍开放。

### 2026-12-08 本机终端 PTY 从端接入底层切片

在用户确认独立伪终端描述符测试边界后，新增 `connect_terminal` 原生接缝，要求可读写的 PTY 从端并在校验后映射到专用进程的 stdin/stdout/stderr；拒绝普通文件、PTY 主端和只读从端。MCP `connect_stdio` 仍保留独立管道及 stderr 分离约束。失败的 dup2 需要一次性工作进程退出，不能继续运行。

新增 POSIX 子进程测试先因接口缺失编译失败，随后在 macOS 通过，核对三个标准流的 isatty、从主端输入及 stdout/stderr 返回；既有 MCP 管道测试也通过。NDK r30 arm64/API 29 编译同一测试，在 LGE-AN10 Android 15 / 4 KB 的 shell 进程执行退出 0，二进制 SHA-256 `d549badd0b58da6e4ca83523535fba11d6c11e2f6174387613e338dfd2c81625`，设备临时二进制已删除。Node 26 隔离 stdio Debug APK 仅构建及静态校验通过，SHA-256 `94b7bb65f55915d2d03f87efab4853329616a67b703c005abe1721d1bb65be47`。

在当前基线 `057bd7c0ded4fb311b18a39d79cf32041d8fcf10` 上重新编译并运行 `terminal_stdio_test.cpp` 与独立的 `stdio_pipes_test.cpp`：两者均使用 `clang++ -std=c++17 -Wall -Wextra -Werror`，编译和运行退出码均为 0。该次是 macOS POSIX 宿主复验，不是新的 Android 或应用 UID 设备证据；Android shell 的既有范围见上文。

该接缝尚无 JNI、Binder、Node 启动、终端输入/resize/中断或 Flutter 产品接口接入；真机 shell 不是应用 UID，不能替代应用内终端运行。本机交互 CLI、正式 Release、历史 SIGABRT 和 16 KB 真机仍开放。

### 2026-12-08 隔离 Node 工作进程的 PTY 纵切

在 `3f2d25d` 的从端描述符接缝上，扩展仅 Debug 可用的 `aggregate/node_stdio` 通道和私有 Binder：终端模式创建 PTY 主从端，将从端传给独立 Node 工作进程并映射三个标准流；主端用于收发，沿用工作进程名额、owner 及终止清理。MCP 模式仍使用三条独立管道，stderr 不混入 MCP stdout。运行入口仍使用已登记的包 ID/bin 校验，不通过 shell。

先在 LGE-AN10 / Android 15 / 4 KB 上用隔离 JS bin 验证新模式，旧实现报告 `TTY:false,false,false`，测试失败且标记窗口无隔离应用崩溃。接入后同一真机用例报告三个流均为 TTY、启用 raw 模式并从主端收到输入 `x` 后回显；同一用例的双 MCP 会话、退出恢复及 CLI 取消等既有断言通过，标记窗口 crash audit 未发现隔离应用崩溃。隔离 APK SHA-256 `dc3c6f32796870524c3554ebb5815e6907fb3c5537b5f785f0f57f7e118a6e6f`。三个 Flutter 宿主测试文件 13/13、两个 POSIX 测试和 integration 文件定向 analyze 通过；测试包清理、Launcher 前台。

这只是 Debug 通道与 Node 进程的基础纵切：尚未接入 RuntimePort 的终端会话或 Flutter 终端界面，未实现终端尺寸调整、控制终端/信号语义或真实 TUI 验收；TTY 将 stdout/stderr 合流。主应用进程为创建 PTY 加载 NodeProbe native library；该行为及资源占用需后续审查。历史 SIGABRT 根因、正式 Release 与 16 KB 实机仍开放。

### 2026-12-08 本机 CLI 的 RuntimePort 终端会话

在 Debug NodeBridge 可用时，`AndroidRuntimePort` 可为已保存且就绪的本机 npm CLI 连接打开 PTY、读取输出、写入和关闭；删除连接或释放 runtime 时关闭其本机会话。入口仍使用受管理的 package ID/bin 和参数校验。Mac Host 终端及 MCP 管道保持原有路径。

LGE-AN10 / Android 15 / 4 KB 隔离包回归覆盖 RuntimePort 打开会话、三个标准流为 TTY、输入及回显、调用关闭、删除连接后会话不可写；同一 stdio 集成文件 2/2 通过，标记窗口无隔离包崩溃。APK SHA-256 `d939f12053a6acd4a46da9bf709e2f78438adaf8133a8c314d54c932edd42ab2`。三个相关 Flutter 宿主测试文件 46/46 通过，修改文件定向分析无问题。旧版本机终端入口在该实机回归中先以 UnsupportedError 失败。

此阶段尚未接入终端界面、尺寸调整、控制终端与中断信号，不代表通用 TUI 已可用；PTY 合并 stdout/stderr。普通 Release 仍不包含 NodeBridge。12 月 4 日历史 SIGABRT 根因、正式签名和 16 KB 真机验收仍开放，本轮无新增崩溃不消除历史记录。

### 2026-12-08 本机终端尺寸调整

Debug NodeBridge 的本机终端通过 RuntimePort 按列和行设置 PTY 窗口尺寸，使用与 Mac Host 终端相同的参数范围。LGE-AN10 / Android 15 / 4 KB 隔离包验证了拒绝 0 列、设置 93 列 × 27 行后由 Node 读回实际尺寸，以及既有终端输入、关闭和 MCP 用例。集成测试 2/2，标记日志窗口未发现隔离包崩溃，相关宿主测试 37/37，定向分析通过。APK SHA-256 `8c8b4aa9186c4795ac967ccdec19a3c2cb3bd853613d4ca966dc9e2ca5a37d79`。终端界面、控制终端及中断信号仍待实现。

### 2026-12-08 本机 CLI 终端中断

Debug NodeBridge 支持通过 RuntimePort 向当前本机终端的专用 Node 进程发送 SIGINT。Binder 服务验证调用 UID 和终端 owner，MCP 会话继续使用原有管道。该接口以专用进程为信号目标。控制终端、前台进程组和键盘 Ctrl+C 的信号语义仍待实现。

LGE-AN10 / Android 15 / 4 KB 上，隔离 CLI 收到 RuntimePort 中断后报告 SIGINT 并退出。隔离 stdio 测试 2/2，标记日志窗口未发现隔离包崩溃，测试包已清理。APK SHA-256 `c5da371aae68a3aa0b9c6b54a658ad7ea727a7731a3ba02a0f6b079b13673f1e`。相关 Flutter 宿主测试 37/37，定向 analyze 通过。终端界面和 Release 可用性仍待接入，历史 SIGABRT 根因仍未确认。

### 2026-12-08 本机 npm CLI 运行页终端入口

包含 NodeBridge 终端的 Debug 构建会为就绪的本机 npm CLI 命令显示「终端」。运行页保留确认对话框，允许无参数启动，复用现有 TerminalPage。原有 cliAction ID 继续用于运行记录和收藏，终端可用性由 RuntimePort 单独声明。

运行页 Widget 验证确认后打开会话、空参数、返回时关闭。相关 Flutter 宿主测试 51/51，定向 analyze 通过。LGE-AN10 / Android 15 / 4 KB 隔离测试 2/2，通过实际安装的 npm CLI 发现验证终端能力，并经 RuntimePort 验证尺寸、输入回显、SIGINT 和删除连接的会话清理。标记窗口未发现隔离包崩溃，隔离包已清理。APK SHA-256 `6aa69d5c586931e77b41668b81df05aeeac5bf1fa0d8c2789389b63f0697a229`。设备回归覆盖运行时，真实触控、系统键盘、前台进程组和 Release 仍待验收。

### 2026-12-08 本机终端页面真机闭环

LGE-AN10 / Android 15 / 4 KB 的隔离集成测试通过运行页「终端」及确认对话框启动已安装 CLI，从终端输入接口发送 x 并读取 PTY 回显，再点击「中断程序」，确认最后的 SIGINT 输出仍可查看、会话显示已结束并能返回运行页。键盘尺寸变化曾在工作进程退出、输出流收尾前触发迟到的 resize，导致页面误报尺寸同步失败。现允许主描述符在 Binder 解绑后继续完成尺寸更新和输出读取，PTY 从端关闭触发的 EIO 按流结束处理。

隔离测试 2/2、标记日志崩溃检查、针对性宿主测试 25/25 及定向分析通过。APK SHA-256 `1c56a3766adc8207aeda9b5c018a7a2ccbb8458319dd761901499b9c5dec23ac`，隔离包已清理。界面操作由 Flutter 集成测试在实体机执行，输入通过终端组件的文本接口注入，系统输入法按键输入、控制终端和前台进程组行为仍待验收。

### 2026-12-08 本机 CLI 控制终端与前台信号

专用 Node 工作进程建立自己的会话并取得 PTY 从端作为控制终端。「中断程序」由持有该会话的 Binder 调用定位终端前台进程组，再发送 SIGINT。PTY 的标准管道与现有 MCP 工作者分开。

LGE-AN10 / Android 15 / 4 KB 隔离测试用默认终端模式启动 npm CLI，设置 91 列 × 23 行后观察到 Node 的 resize 事件，然后经 RuntimePort 写入 Ctrl+C 字节并观察到 SIGINT。原有终端页显式中断、退出和 MCP 流程一并通过。隔离集成 2/2、崩溃日志检查、两个 macOS POSIX C++ 回归及定向 Dart 分析均通过。APK SHA-256 `836964515ddbc23081bfd2db6c6b1947e8da29f6acf4464014c349d11a712165`，隔离包已清理。此轮验证前台 Node 本身，独立子进程作业控制、实体系统输入法键入、正式 Release 和 16 KB 真机仍待验收。

### 2026-12-08 前台子进程信号与会话隔离

LGE-AN10 / Android 15 / 4 KB 的隔离回归让本机 Node CLI 启动一个同前台组的 Android shell 子进程。分别从终端写入 Ctrl+C 字节和调用 RuntimePort 的中断接口。两次都观察到 Node 与子进程处理 SIGINT，子进程退出码为 0。并行 MCP 会话在每次中断后仍由原 PID 和同一实例响应，调用计数连续。窗口变化事件及既有终端页面流程也通过。

隔离集成 2/2、定向分析和标记日志崩溃检查通过，隔离包已清理。APK SHA-256 `b26f1859dc5de4e8d4c2ff3d4f29b6ac4f82a5b62a159d604fba7dcaf4a64483`。独立后台进程组、shell 作业切换、实际系统输入法、正式 Release 及 16 KB 真机仍待验证。

### 2026-12-08 Android 原生输入连接的中文组合回归

LGE-AN10 / Android 15 / 4 KB 隔离测试进入本机 npm CLI 终端页，使用焦点窗口内的 Android InputConnection 模拟输入法组合 nihao 并确认「你好」。真实 Node CLI 收到 UTF-8 回显「你好」，未收到未确认的拼音；回显后页面中断和正常退出仍通过。测试方法只接受 .integration Debug 包中的焦点 FlutterView，输入为固定夹具。

隔离集成 2/2、定向分析和崩溃日志检查通过，隔离包已清理。APK SHA-256 d8abebe77ccf21a2c18d977ea70c55c35e5efd5e60e2d7433d0173cb2da99713。这覆盖 Android 原生输入连接到本地 PTY 的路径，厂商键盘候选交互、正式 Release 和 16 KB 真机仍待验收。

### 2026-12-08 本机终端批量清理失败边界

删除本机 CLI 连接和释放 AndroidRuntimePort 时，会从可用会话列表移除全部目标终端并分别尝试关闭。单个工作进程退出未确认时仍会关闭兄弟会话。若连接删除已持久化，运行时会保留删除结果，并提示有终端未确认关闭。

两个宿主回归先复现单个终端的关闭超时中断整个清理，再验证删除和 RuntimePort 释放两条路径。相关宿主测试 45/45，定向分析通过。Node 26 隔离 stdio APK build-only 通过签名、身份、10 个 arm64 ELF 和 ZIP 对齐检查。APK SHA-256 7c9fc6f9a7b9d44a47a4fb2c82701a33bda4c5fd01d90ba1ec689216774c1bbb。本轮未安装测试包；真机上的关闭超时故障注入仍未验证。

### 2026-12-08 本机终端输出背压

Dart 订阅暂停时，终端和本机 stdio MCP 的共享读取端停止发出新的 Android 读取请求。允许已经派发的一次读取完成；订阅恢复后继续读取，关闭时也会唤醒等待中的读取循环，使暂停状态不会挡住清理。

回归先在旧版观测到订阅暂停后仍发出 9 次读取，再验证改动后的暂停、恢复以及暂停期间关闭。相关宿主测试 46/46，定向分析通过。Node 26 隔离 stdio APK build-only 通过身份、签名及 10 个 arm64 库的 ELF/ZIP 对齐检查，SHA-256 2b1fdde5284abeb880a5ecc92bf7df32b1760eb3fe54266a788f67e607319870。本轮未执行实体机压力测试。

### 2026-12-08 绑定 Node 26 头文件到固定源码归档

从 SHA-256 已固定的 Node v26.14.0 tar.xz 独立枚举 src、V8 include 和 libuv include 三个前缀下的 617 个构建输入文件。逐个比对准备目录与归档完全一致。将按路径排序、无多余空白的 JSON 路径到 SHA-256 映射摘要固定为 5001ee90f45bbfe14205a3521e759eeb9a71bf3f5e8eaa36ef4bf584af9a8275。

A4 runner 在启动构建前同时核对固定映射及实际文件。修改本地头后同时改写清单、缺失或额外输入、符号链接均被拒绝。Android 工具测试 69/69，Node 26 stdio APK build-only 通过，10 个 arm64 库 ELF 与 ZIP 对齐通过。APK SHA-256 仍为 2b1fdde5284abeb880a5ecc92bf7df32b1760eb3fe54266a788f67e607319870。该门禁核对实际编译输入，正式构建签名证明、最终 NOTICE 与发行法律审查仍待完成。

### 2026-12-08 Node 26 隔离 APK 的许可原文

Node 26 的隔离 Debug APK 新增 assets/a4-node26-notices 内三份已校验原文：固定 Node v26.14.0 源码归档的 LICENSE，以及当前 r30 NDK 的根 NOTICE 和 LLVM NOTICE。prepare_a4_node26_probe.py 在外部输入目录生成这些资产，A4 runner 分别验证输入目录与最终 APK 的文件哈希及唯一性。旧准备目录需用更新后的脚本重建；可通过 --ndk 指定安装的 NDK r30 根。

本轮重新准备的输入见 /private/tmp/aggregate-node26-notices.GRJ8uD/inputs。Node LICENSE、NDK 根和 LLVM NOTICE 的 SHA-256 分别为 8e603aa87c70d36e497004f0dec63111511cb61b7d65ace12e10ea791599286c、a3c12eee897f63991da71464b690433a15d0d74a508ce0e275436279bdcaff58 和 f96f763beb66a7ba7a667647fc64c0226ace875e590c831fdd9579ec1c1d91e1。

Android 工具 70 项及独立准备器 2 项测试均通过。隔离 stdio APK build-only 通过 10 个 arm64 库的 ELF/ZIP 对齐、签名、身份、许可文本与原生库哈希校验。APK SHA-256 3f82cb47e3469e841134a2a200afffd3da3d502aa5953a1a1b64385f59645c98。随包原文只证明上述文件已交付，完整组件表达式、额外 NOTICE 义务、正式来源证明和法律发行审批仍开放。

### 2026-12-08 当前 Node 26 的 4 KiB 真机复验

在 adc39d5 的最新 Node 26 输入和许可资产下，LGE-AN10（API 35，PAGE_SIZE=4096）连续通过 stdio 与 npm 两个隔离场景。stdio APK 3f82cb47e3469e841134a2a200afffd3da3d502aa5953a1a1b64385f59645c98，结果 2/2，覆盖本机终端、前台子进程信号、输入连接和 MCP。npm APK c56075a277b44e506a5016823bc40d958445724594d3300b5cf14d1e65f4df29，结果 2 项通过、11 项按场景跳过；实际 Node v26.14.0，semver@7.8.6 安装、有效及无效参数退出码、已保存 CLI 与实际 npm stdio MCP 配置恢复、调用和清理均通过。

两轮均通过隔离包签名、16 KiB 静态对齐、二进制/许可哈希和标记窗口 crash audit；测试包已卸载，普通包状态保持一致，最后在 HONOR Launcher。12 月 4 日 SIGABRT 在本轮未复现，历史根因仍开放。本轮验证 4 KiB 实体 Debug 路径，正式 Release 的本机 Node 和 16 KiB 运行仍待验收。

### 2026-12-08 操作日志恢复与管道的宿主复验

基线 `8a63790`。执行 `flutter test --no-pub --reporter expanded test/android_runtime_port_journal_recovery_test.dart test/android_runtime_port_test.dart` 共 41/41 通过。已提交的 RuntimePort 接缝覆盖安装和移除日志写入失败、重开后回读结果未知及不重放。用 `clang++ -std=c++17 -Wall -Wextra -Werror` 编译并运行现有 `stdio_pipes_test.cpp`，退出 0。已有断言覆盖重复 fd 别名、命名 FIFO 的读写端共用、stdout 提前关闭后仍可独立观察 stdin EOF。macOS 此轮未执行 Linux 专属匿名 pipe 分支；此前 Android shell 验证范围记录如上。本轮复用已有用例，未使用设备。

### 2026-12-08 隔离 Release 验证本机 Node、npm 和 CLI

新增 `a4IsolatedNodeRelease=true` 构建开关，必须同时选择 `a3Probe=true`、`a4Node26Probe=true` 和 `aggregateIsolatedIntegration=true`。隔离 Release 使用 `io.github.guog962464.aggregate.integration` 与测试签名，保留 Release AOT，Android 标记为非 debuggable。stdio worker 仍在非导出的独立服务进程中，并仅接受同 UID 客户端。NodeProbe 通道和服务均限制 Release 为已安装包的能力查询、包管理、运行和取消；实验入口及主动崩溃指令保持关闭。该模式的 Gradle 项目图排除独立 `:nodeprobe` App，避免未加隔离后缀的 standalone Release 获得此候选运行时。同 UID 的进程边界不构成独立权限沙箱。

在 `app/` 中，用现有 `tool/run_android_a4_user_package_test.py` 的 `gradle_environment()` 先校验 Node v26.14.0 的归档、二进制、头文件和 NOTICE 输入。仅为验收构建向返回的环境加入 `ORG_GRADLE_PROJECT_a4IsolatedNodeRelease=true`，分别执行 `flutter build apk --release --no-pub --target-platform android-arm64` 和 `flutter build appbundle --release --no-pub --target-platform android-arm64`。候选 APK SHA-256 `d4c0d77d8a8bc0950300d8454f77ca1cc66678547e0646e718ba15c527217f40`，AAB SHA-256 `2d974d4a2e63c229c2ae192f767c550e8be3ed9410a5dc1ea9293be69d5e4b81`。10 个 arm64 库及三份许可原文在 APK 与 AAB 间逐字节相同。APK 签名、非 debuggable、包名、私有 Service、ZIP 对齐及两份产物的 16 KiB ELF 对齐均通过。Bundletool 1.18.3 验证通过并报告 `PAGE_ALIGNMENT_16K`。

以 `6da1392` 加本节实现为构建输入，在 LGE-AN10 / Android 15 API 35 / 4 KiB 真机先经隔离应用页面安装 `semver@7.8.6`、测试包引用并保存。加上服务端门控后，重新构建并仅更新本次安装的隔离包，冷启动恢复同一连接。最终 APK 在实际运行页确认 `["1.2.3"]` 后显示 stdout `1.2.3` 和退出码 0；同一命令从终端页启动，PTY 显示 `1.2.3` 并结束，输出仍可查看；`["bogus"]` 显示运行失败和退出码 1。终端证据保留在 `/private/tmp/aggregate-a4-node-release.1QAF7Q/27-final-terminal.png`。本轮快速结束的终端场景未覆盖键入、输入法或作业控制。

普通 Release 重建后仍使用普通包名，只有七个 arm64 库，无 NodeBridge 服务、库或 npm 资源。只给新开关但缺少其它前置开关、请求 Node 26 Release 但缺少新开关，以及试图构建 standalone `:nodeprobe:assembleRelease` 均被拒绝。Android runner 测试 52/52、Debug JVM 取消所属关系回归 5/5，Flutter 静态分析通过。另由候选 AAB 生成目标设备四个分包，签名与 ZIP 对齐通过，原生分包包含 10 个通过 ELF 检查的 arm64 库。APKS SHA-256 `50ab55db264a9b47ce23fb31eeea38a71e8345fe003127628f9c47ab1f711e48`。

最终 APK 还在手机产品页面安装 `@modelcontextprotocol/server-everything@2.4.1`，使用 `["stdio"]` 进行本机握手、发现并保存连接。工作台列出 36 项能力（含先前的 CLI）；调用 Echo 返回 `Echo: aggregate_release_4k`。随后以四片 AAB 分包更新同一隔离包，逐片在设备端读回哈希，冷启动恢复连接，再调用得到 `Echo: split_release_4k`，对应本机 MCP worker 仍存活。最终 APK 和分包的核验时间窗内 crash buffer 无匹配；历史 SIGABRT 根因仍未确定。卸载本次隔离包后普通包仍未安装，Launcher 恢复前台。证据摘要 `/private/tmp/aggregate-a4-node-release.1QAF7Q/final-device-audit.txt` SHA-256 `19712e2caa26f09d96818f66b7026f4b30baee9e85a3789e4563e5d3881af163`。

本轮适用范围是内部测试签名、固定 Node 候选、已验证的 npm 包及 4 KiB 实机。Release 的 MCP 资源和提示、长期压力、独立权限隔离、正式签名、分发许可、普通 Release 纳入 Node，以及 16 KiB 实体运行仍待验收。

### 2026-12-08 回收 npm 安装中断留下的暂存

npm 工作进程被强制终止时，进程内的清理回调不能执行。下一次通过安装前置检查后，串行 NodeProbe 工作进程会清理 `.staging` 中由安装生成的目录，再创建新的暂存。只匹配直接子目录的安装 ID 格式，保留链接及未知名称。若暂存根被重定向，安装失败并保留重定向目标。运行中的 stdio/PTY 从已登记的 `versions` 读取，注册表、已登记包和 npm 缓存都不参与回收。该步骤不推断上次操作的结果；已经移动到 `versions` 但尚未写入注册表的目录仍需单独恢复。

以 `2e3ac33` 加本项改动为输入，两个宿主回归先失败再通过：实际 SIGKILL 后的下一次安装清除残留并保留原包的 CLI，链接目标和非安装目录保持原状。Node v24.14.1 脚本回归 11/11，Android runner 单测 52/52，集成测试文件的格式与定向分析通过。

LGE-AN10 / Android 15 API 35 / 4 KiB 用受保护 npm 场景，先在隔离包内构造残留，再调用公开 RuntimePort 安装 `semver@7.8.6`，断言残留被清除。既有 CLI、npm stdio MCP 及运行时重开回读用例继续通过。Node v26.14.0，2 项通过、11 项按场景跳过，标记窗口内无隔离包崩溃。该轮模拟的是残留状态，未在手机上强杀正在安装的工作进程。隔离包已卸载、普通包仍未安装、Launcher 前台。Debug 测试 APK SHA-256 `30a2f9db23d665ecc93178b7dfdd7fe2cfbbf682add93aac5a1efb7e9c27fff0`，日志 `/private/tmp/aggregate-a4-staging-recovery.W98IOy`。

非 debuggable 的 Node 26 隔离 Release 也重新构建并校验，APK SHA-256 `db9300c0040f8d81771340b455de976186576da2746414565b3ec4d535b1074d`。该包包含相同的脚本字节，包身份、测试签名及十个 arm64 库的 ELF 和 APK ZIP 对齐均通过。本轮新增 Release 未安装。历史 SIGABRT、正式签名、发行许可和实体 16 KiB 验收仍开放。

### 2026-12-08 npm 晋升中断恢复

为覆盖安装目录已从 `.staging` 移到 `versions`、但 `packages.json` 尚未发布的窗口，安装晋升前会在 `.staging` 写入与目标 package ID 绑定的 `promotion-<id>.json` 标记。下次受支持的安装先读取已登记包，再回收暂存与标记：已登记 ID 只清标记；未登记 ID 仅在目标是 `versions` 下真实、规范的直接目录时删除该目录；目标缺失时只清标记。损坏/不匹配标记、符号链接及没有匹配标记的目录保留。注册表仍是判断包是否已发布的权威来源；恢复不会推断上次操作结果或重放包安装。

宿主测试先在两处原子文件移动后执行实际 `SIGKILL`，旧逻辑下 2 项均失败；加入恢复标记后 `node --test app/android/nodebridge/test/a4-user-package-probe.test.js` 在 Node v24.14.1 下 13/13 通过。回归分别断言移动后、注册表发布前会回收未登记目录且保留既有包和无标记目录；注册表发布后即使同包重试被拒绝，也保留已登记包并清除残留标记。`node --check` 与 `git diff --check` 通过。

以 Node v26.14.0 固定输入构建 arm64 Debug APK 和测试签名、非 debuggable 的隔离 Release APK；两份 APK 内 `a4-user-package-probe.js` 都与源码逐字节相同，脚本 SHA-256 `a84076ecab9f161dabbee3c227ef19ef0db93ea907877c754799a8e51a990192`。Debug APK SHA-256 `a45bf785565aaa0343320c84aeb4a0c865b8d3b16634fe8c818a74f7fd8dcc8e`；隔离 Release APK SHA-256 `ce08caa85d4ba5389d25264e2b12f3ad349cce672e5189cfae91c991b9954129`。隔离 Release 的签名、包身份、非 debuggable、10 个 arm64 ELF 的 16 KiB 对齐与 APK ZIP 对齐校验通过。此次只做离线宿主 SIGKILL 与 APK build-only；没有在 Android 上强杀实际 npm worker，也没有验证突然断电/fsync 耐久性。12 月 4 日 NodeProbe `a3-event-reader` 历史 SIGABRT 根因、正式签名、发行许可和实体 16 KiB 运行仍开放。

以 `6b08bc6` 加上述隔离用例，在 LGE-AN10 / 4 KiB 通过 RuntimePort 安装 `semver@7.8.6`，验证已移动但尚未登记的版本目录及其恢复标记被清除，无标记的版本目录保留。执行 `python3 -u app/tool/run_android_a4_user_package_test.py --run-device`，Node v26.14.0，2 项通过、11 项按场景跳过，退出码 0。隔离包 APK SHA-256 `43e3f1e341a8699cc822e2f69d188dd6b77774d91395ce597f8e72e91b61e31c`，标记窗口没有发现隔离包崩溃。这里在手机上构造中断后的磁盘状态，实际安装进程的强制中断仍只在宿主测试覆盖。

补充宿主回归：恢复标记包含合法 JSON `null` 时会保留标记及其关联目录，继续安装并正常回收其他有效标记。旧实现因读取空值属性在安装前退出，定向回归先失败。修复后 Node 探针测试 13/13 通过，语法和差异检查通过。此修补尚未重建 APK 或在设备运行。

以 `29b7d1b` 加同一用例的无效标记夹具重建隔离 Debug APK，在 LGE-AN10 / 4 KiB 上确认合法 JSON `null` 标记及关联目录原样保留，有效标记仍回收，RuntimePort 安装成功。受保护 runner 退出 0，2 项通过、11 项跳过，标记窗口无隔离包崩溃。APK SHA-256 `4c6c346cf9ceb976ab7353ae4f564a358018872b0cdc41f4a09c86be7bd6316b`，日志 `/private/tmp/aggregate-a4-invalid-promotion.8Mt5Js`。隔离包已清理，Launcher 前台。

以 `33c9427` 和固定 Node v26.14.0 输入执行 `flutter build apk --release --no-pub --target-platform android-arm64`，测试签名的隔离 Release APK SHA-256 为 `5e81bcca9a988a75390e866c2d14283d006d5cea63fd6ba1050d388a99ae6e8c`。包内恢复脚本与源码逐字节一致，包名、非 debuggable、签名、10 个 arm64 库的 ELF 和 APK ZIP 对齐均通过。使用 `run_android_release_cold_start.py` 在 LGE-AN10（现场页大小 4096 字节）冷启动，runner 退出 0，MainActivity resumed，PID 3680，系统报告启动耗时 1564 ms；隔离包已卸载。该轮覆盖 Release 应用冷启动，Release 的 npm 命令和 MCP 资源/提示仍需单独复验。

以 `f387004` 与相同 Node 输入运行 `flutter build appbundle --release --no-pub --target-platform android-arm64`。AAB SHA-256 `5cc6a6e8348ddd38be256619fcf7c82847d5d12701031dee6b0f6a60b06a8028`。Bundletool 1.18.3 校验通过并报告 `PAGE_ALIGNMENT_16K`。读取 LGE-AN10 设备配置生成测试签名 APKS，SHA-256 `ff8036ef4370812bebed2747696d5f74c0852f08d4fb6a0bc7c9367a6707e030`。分包签名校验通过。现有产物核对器确认该设备选出的完整分包与 AAB、上段 APK 的 1793 项载荷一致，ELF 与 ZIP 对齐通过。报告留在 `/private/tmp/aggregate-current-aab.iQETpy/parity.json`。本轮为交付分包静态校验，未安装该组分包。

将上段 APKS 的四个已验签分包用 `adb install-multiple` 安装到 LGE-AN10，现场页大小 4096 字节。使用一次性包装调用现有冷启动 runner，沿用隔离包预检、崩溃检查和清理，启动前核对设备四个分包 SHA-256 与本地完全一致。MainActivity 冷启动成功并保持前台，PID 7403，系统报告 2141 ms，崩溃检查通过。隔离包已卸载，普通包安装状态与测试前一致。日志 `/private/tmp/aggregate-current-aab.iQETpy/device-cold-start.log`。该轮覆盖 4 KiB 分包冷启动。

使用同一组隔离 Release 分包，在 LGE-AN10 的真实产品界面安装 `@modelcontextprotocol/server-everything` 精确版本 `2.4.1`，以 `["stdio"]` 测试并保存本机连接。握手和发现通过，共 35 项能力（资源 8 项、提示 4 项）。读取 `architecture.md` 返回 `demo://resource/static/document/architecture.md` 的 Markdown，预览 `Simple Prompt` 返回 `This is a simple prompt without arguments.`，两页均显示运行成功。证据见 `/private/tmp/a4-release-ui.efVrHr/resource-result.xml` 和 `prompt-result.xml`。测试前的两次包名输入错误已纠正。隔离包已卸载，Launcher 前台。本轮覆盖 Release 产品界面下的 npm 安装、MCP 资源读取及提示预览，未采集独立崩溃审计窗口。

同一组隔离 Release 分包的本机 CLI 复验：LGE-AN10 产品界面安装并保存 `semver@7.8.6`。对 `["1.2.3"]` 执行得到 stdout `1.2.3`、退出码 0，对 `["bogus"]` 执行得到失败状态及退出码 1。界面证据见 `/private/tmp/a4-release-cli-current/valid-result.xml` 和 `invalid-result.xml`。隔离包已卸载。此轮覆盖单次 CLI 执行，未采集独立崩溃审计窗口。

冷启动 runner 已支持将 `--aab` 与 `--split-dir` 传给原有 `--apk` 命令。它会检查隔离包身份、签名和载荷一致性，安装完整分包并回读设备上的哈希，再进入原有冷启动与清理。以相同四个分包在 LGE-AN10（4096 字节页）直接运行通过，四个哈希一致，PID 17870，冷启动 1522 ms，隔离包已卸载。原单 APK 验证单测 2/2 通过。

分包冷启动工具现要求现场页大小匹配 `--page-size`（默认 4096）。在 LGE-AN10 以 `--page-size 16384` 运行，预检读到 4096 并拒绝安装，隔离包仍未安装。改用 `--page-size 4096` 后，四个安装分包哈希一致，MainActivity 冷启动成功（PID 19407，1204 ms），隔离包已清理。16 KiB 设备分支仍需实际设备验收。

冷启动工具在安装前和启动后均要求 crash buffer 查询成功。一次性模拟分别令两次查询返回非零：安装前失败阻止安装，启动后失败进入隔离包卸载，不返回通过。原单测 2/2 通过。同一组分包在 LGE-AN10 实际查询成功并冷启动通过，四片哈希一致，PID 20769，系统报告 1322 ms，隔离包已卸载。

### 2026-12-08 本机 npm 的独立 UID 文件接入验证

现有 NodeProbeService 和 NodeStdioService 均为非导出服务，但使用应用 UID。前者通过 `getFilesDir()` 访问注册表、包目录及回执；后者校验调用 UID 等于自身 UID，读取同一包目录并把入口路径交给 JNI。因此仅给现有服务加 `isolatedProcess` 会破坏文件访问及调用校验。[Android 服务文档](https://developer.android.com/guide/topics/manifest/service-element#isolated)

用 SDK 36 的 javac、d8 和 Build Tools 36.0.0 生成单独测试签名 APK，包名 `io.github.guog962464.aggregate.uidprobe`，SHA-256 `65e5f7404094ea392f1ea20264bb967e60ef22630ff52c8b0684b5c02bafc2ed`。LGE-AN10 4 KiB 上，非导出的 `isolatedProcess=true` 服务与绑定应用 UID 不同，按路径打开应用私有哨兵文件失败，通过 Binder 传入的只读 ParcelFileDescriptor 读取同一文件成功（字节 65）。临时包安装前不存在，验证后已卸载。源码及日志位于 `/private/tmp/aggregate-uid-probe.FCMGWd/`。该验证未启动 Node。

后续接入边界：应用侧保留 registry、包目录及回执提交，worker 接收当前操作所需的只读输入和专用输出通道。先验证固定单文件 JS 经描述符启动并返回 stdin/stdout/stderr，再验证多文件模块解析和 npm 下载/安装由有明确权限的宿主管理。执行 worker 不应接收应用私有目录句柄、凭证或通用文件代理；两端需重新绑定调用身份及会话所有权。普通 Release 接线、Node 模块加载、网络和数据权限及安全验收仍开放。

### 2026-12-08 独立 UID 加载 Node 并执行描述符中的脚本

独立测试 APK 的最小源码保留在 `tool/android/fixtures/isolated-node-fd/`。用固定 Node v26.14.0 输入的库及头文件、NDK r30 arm64/API 29、SDK 36 编译 JNI 和 Java，经 d8/aapt 打包，16 KiB ZIP 对齐，使用本机测试签名。APK SHA-256 `513781d406ec53c4efeb438dd844a4176efa7a3e21d999b5f36f72dc8f7a3883`。

LGE-AN10 4 KiB 真机上，isolatedProcess 服务加载 JNI，Node 通过 Binder 传来的只读描述符读取脚本，`vm.Script` 执行固定 fixture。脚本只有在 Node 版本为 v26.14.0 时才设置退出码 23，宿主日志实测 `distinct=true direct=-1 nodeExit=23`。这里的 direct=-1 表示按路径读取失败。测试包已卸载。日志 `/private/tmp/aggregate-uid-node.Y6hrlZ/result.log`。下一层仍需验证该独立 UID 下的标准流、带包根的模块加载及产品安装和执行服务接线。

同一独立 UID 探针经 Binder 传三条独立管道，JNI 复用产品 `connect_stdio`。LGE-AN10 4 KiB 上，宿主向 stdin 写入 `I`，Node 从标准流读取后向 stdout 写入 `J`、向 stderr 写入 `E`，宿主分别读回 74 与 69，Node 仍返回预期退出码 23。探针 APK SHA-256 `2e8e5b2aa95252c7046427fb63073add4f52fc44eccae54e5f142b4953b02404`，日志 `/private/tmp/aggregate-uid-stdio.n8LOzd/result.log`，测试包已卸载。这是固定脚本单次标准流验证；长会话、PTY、包模块解析与生产接线仍待验。

独立 UID 的 PTY 真机尝试尚未通过。临时变体由宿主打开 raw PTY，经 Binder 传从端给 worker，预期 Node 三流为 TTY 并在主端读回 `JE`。初始同步读取版和改成 Node 就绪字节后发送输入的有界版本均未出现通过标记。用带分阶段日志的同一 APK（SHA-256 `fd19ffe0ff407b32e26a0f2bd07b7f43bc0fd7a30473bdb01f613781973d9331`）分别冷启动普通管道与 PTY 模式并各观察 12 秒，均无应用阶段日志；系统日志能确认该包 Activity 和隔离 Worker 进程已启动，但没有证据定位到 Binder 回调、PTY ioctl 或 Node。故未将问题归因于 PTY，并保留此前已验的仓库管道 fixture。诊断源码及两个模式的日志在 `/private/tmp/aggregate-uid-pty.fatVJW/`，临时包已卸载。后续先恢复可观测的绑定回调，再验控制终端、输入回显和退出。

同一诊断 APK `fd19ffe0…d9331` 后续复验改用完整 threadtime 日志再筛标记。系统服务记录证实 Binder 已发布（`requested=true received=true hasBound=true`）；宿主进入绑定回调并成功打开 PTY，但提交传从端的事务时报 `DeadObjectException: Transaction failed on small parcel`。隔离 Worker 日志只有系统 Binder 查询，没有进入 PTY 应用事务。随后同一 APK 的标准管道模式经同一绑定路径进入事务 1、执行 Node 并返回 `nodeExit=23 stdout=74 stderr=69`。因此首个已定位失败点在 PTY 描述符跨 Binder 交接，尚无足够证据区分系统拒绝描述符或其他 Binder 错误，Node TTY 和控制终端代码尚未验证。日志为 `/private/tmp/aggregate-uid-pty.fatVJW/full-log-markers.txt`、`service-state.txt` 与 `pipe-control-full.log`。临时包已卸载。下一可验证方案是在独立 worker 内创建 PTY，应用通过现有三条管道收发，先验证 worker 本身的 PTY 能力与流关闭行为。

Worker 内部 PTY 对照（LGE-AN10，4 KiB）：沿用已通过的 Binder 普通管道，JNI 在独立 UID 内调用 `posix_openpt`，日志确认主端已打开，`grantpt`、`unlockpt`、`ptsname_r` 均已成功。随后按解析出的路径打开从端返回 `errno=13`（EACCES），返回探针诊断码 32，未进入 `connect_terminal` 或 Node。第二次运行复现并记录 errno。诊断 APK SHA-256 `574fb8f54ef1cadd5ab54e0cf32a7537b8739437a9e6dfd86c1193d2475abf1a`，临时源码及日志在 `/private/tmp/aggregate-worker-pty.28D9da/`，包已卸载。此结果与宿主传从端时的 Binder 错误分别记录。当前设备上的独立 UID PTY 两条路径均未验收；普通管道仍可用于继续验证独立 UID 的非交互 CLI 与 MCP。

独立 UID 的普通管道增加固定 MCP 消息夹具。以 `--ez mcp true` 启动探针，宿主批量写入 initialize、initialized 通知、tools/list、tools/call 并关闭 stdin。Worker 的 Node v26.14.0 执行只读描述符中的脚本，宿主逐行核对三条 JSON-RPC 响应、匹配的请求 ID、工具及 Echo 内容，并独立核验 stderr 诊断和退出码 23。LGE-AN10 4 KiB 的实时 logcat 观察到通过标记，临时包已卸载。首次事后读取未取得标记；最终使用实时日志复验。APK SHA-256 `2fae9c8716dd263df8c88c46f55043ae180d86217331abc6db9dd4892271a876`，日志 `/private/tmp/aggregate-uid-mcp.XeQF9Y/live.log`。该夹具验证消息及通道，不包含产品 MCP 客户端、真实 npm 服务、多文件解析或持续交互会话；独立 UID PTY 仍未通过。

独立 UID MCP 夹具改为逐条交互。Node 通过 readline 处理每行输入，宿主后台线程只有拿到 initialize 和 tools/list 的响应后才分别发起下一阶段，并在验证 tools/call 的响应后关闭 stdin。客户端按行设等待上限，Node 夹具也设会话上限。LGE-AN10 真机日志确认 `MCP sequential responses before EOF; stderr separate; nodeExit=23`，隔离包已卸载。APK SHA-256 `5c51e6c2e723777d87562c704dfe59f0ebb12996e6e3e59eddad5d0575f42b09`，日志 `/private/tmp/aggregate-uid-interactive.PBl4KR/live.log`。这覆盖同一进程内的逐请求响应与正常 EOF；故障取消、真实 npm MCP 服务及多文件解析仍待验收。

独立 UID 下补验已发布 npm 代码：固定 `server-everything@2.4.1`，从它的发布文件导入真实 `registerEchoTool`，用已解析的 MCP SDK `@modelcontextprotocol/server@2.4.0` 建立 stdio 服务。预先以 `npm install --ignore-scripts` 得到锁，复跑使用 `npm ci --ignore-scripts`；用锁定的 esbuild 0.25.12 执行 `esbuild entry.mjs --bundle --platform=node --target=node26 --format=cjs --metafile=metafile.json --outfile=server-bundle.js`，将 bundle 放在临时 probe APK 的 `assets/`，以 `--ez npm true` 运行。实际夹具和锁见 `tool/android/fixtures/isolated-node-fd/npm/`。Node 依旧从只读 PFD 读取代码，经 JNI 的 `node::Start -e` 与 `vm.Script` 执行。

LGE-AN10 暂存 APK SHA-256 `1841927b4b79829c8900359c755743ec67f6a8d463c81d8b9074506891eb059a`。逐请求返回 initialize/list/call，校验服务器标识、Echo 内容、独立 stderr 及退出 23 通过，临时包已卸载。锁 SHA-256 `703186419683fcb59dca801b5d610c45fdc8a08559724a6c09f0e7b2e1dee895`、bundle `fb26c6a90bdc84ef8ce966bdcd91468d39624cbc540837c454ac694075b7be50`、metafile `409fcfcaec1471a0a16f454f6491eb6175dc5d7e5e7d6793cce7a8393b72ef50`，实时日志 `/private/tmp/aggregate-real-mcp.ZlPYCh/live.log`。覆盖包发布的 Echo 实现及真实 SDK；原 npm launcher、多文件运行时加载、动态安装及产品交付仍待验证。

固定多文件 CLI 夹具：`build-semver-bundle.py` 校验仓库 `semver-7.8.6.tgz` 的 SHA-512 SRI 后，把原包 JS/JSON 放入只读模块映射，不改写原 bin。Node 通过同步 `registerHooks` 按运行时请求提供原始模块正文，夹具负责限制路径和解析相对路径、扩展名、目录 index；Node 执行原始 CommonJS 入口并读取真实 package.json。首次宿主运行在根目录 `require('../')` 失败，修正根 index 选择后输出 `1.2.3`。LGE-AN10 独立 UID 以 `--ez semver true` 确认 stdout `1.2.3`、stderr 空、退出码 0，私有文件按路径不可读，临时包已卸载。APK SHA-256 `57eb55cb391d49b703af6677913702cd9a46868096e1156a4bf6fc71f2a934cd`，模块映射脚本 `7776e823fa1643f8ef7efd720960b61a5edf660c8d01da87826794add93b3e9f`，日志 `/private/tmp/aggregate-uid-semver.y6qeGI/live.log`。该样本支持固定包的内存模块解析；Node 的常规文件系统模块加载、完整 npm 解析语义及产品安装接线仍待验证。

独立 UID semver 探针现在可从仓库直接构建：使用 A4 固定 Node 26 环境变量运行 `python3 app/tool/build_android_isolated_node_fixture.py <新的 APK 路径>`。工具校验 Node 输入，编译 JNI 和 Java，生成固定 semver 模块映射，核对签名、隔离测试包名、三个 arm64 库的 ELF 与 ZIP 对齐。构建产物 SHA-256 `d7154bc7465a428906485356881e3205896bc522586f9ff54653538af50c0926`；在 LGE-AN10 通过 `--ez semver true` 启动得到 stdout `1.2.3`、退出码 0，测试包已卸载。日志 `/private/tmp/aggregate-uid-build.r0x0z9/live.log`。构建命令本身无需设备，打包范围为独立 UID 固定探针。

独立 UID 探针以 `--ez cancel true` 验证最后一个绑定释放后的工作进程退出。Node 输出 ready 后原定继续运行 20 秒；宿主读到 ready 才解除绑定，系统随后记录杀掉隔离 Worker（`isolated not needed`），从启动 Binder 事务到收到 DeadObjectException 约 529 ms，未收到正常回执。该机未发出独立 death recipient 回调，因此现场结论使用系统终止日志与事务结果，而非依赖该回调。APK SHA-256 `7098218670c08c4553353d0649d2212e778f094a1e0b57c674e55bd300cd81a6`，日志 `/private/tmp/aggregate-uid-unbind.v23AHm/live.log`，测试包已卸载。该结果覆盖单绑定夹具，不证明生产 RuntimePort 取消、多客户端或意外崩溃的处理。

产品 RuntimePort 的单次 CLI 与 stdio/PTY 现在共用 Dart 参数校验，拒绝未配对 UTF-16 surrogate，保留合法中文和非 BMP 字符。Kotlin 与 Java 在进入 npm 执行前也拒绝不可编码参数，Java 拒绝非字符串 JSON 元素。Flutter probe client / RuntimePort 39 项与 stdio runtime 8 项通过，定向 Dart analyze 通过；隔离 arm64 Debug APK 构建、固定 Node 输入与对齐预检通过（SHA-256 `361f7663c4342dfad7f96b54f5d622fc149cf2cc87558eb87aaff6c711119436`）。本轮未安装，独立 Worker 的 RuntimePort 接线仍开放。

### 2026-12-08：本机 CLI Unicode 参数真机回归

在 `ba4abe8` 基线上，经 `run_android_a4_user_package_test.py --run-device --scenario stdio` 运行隔离 Debug 包。LGE-AN10 使用 4096 字节页，Node 版本为 v26.14.0，APK SHA-256 为 `c979abcd715d36226ef2f128bf0b3259dbf1facfb075dd29129c3e6622a2d0b5`。两项集成测试通过。经公开 RuntimePort 派发的中文、emoji 和音乐符号由 Node 原样回显。单独的代理码元在 RuntimePort 返回 `invalidArguments`，运行记录没有进入 running，未在原生层直接注入非法字符串。

首次运行因测试等待长期开放的事件流结束而中止，runner 因缺少完成标记拒绝通过。改为在失败事件处停止读取后复跑退出 0。复跑的标记日志窗口未见隔离包崩溃，结束后确认隔离包已卸载且桌面在前台。12 月 4 日历史 SIGABRT 根因、独立 UID 产品执行链和 16 KiB 真机验证仍开放。

### 2026-12-08：Worker 终止请求失败的回执边界

现有 stdio/PTY 通道关闭时先关闭输入，再以会话 owner token 请求终止。Binder 请求失败且无法确认连接已经断开时，关闭仍会回收本地描述符、绑定和会话槽，向 Dart 报告退出未确认。确认 Binder 已断开时可完成清理。此处不改变 CLI 副作用的回执与 outcomeUnknown 规则，也不证明远端退出码。

`flutter test --no-pub test/android_node_stdio_runtime_test.dart` 8/8 通过，其中终端关闭未确认由模拟 MethodChannel 覆盖。隔离 Debug stdio runner 构建模式退出 0，APK SHA-256 `792672263c62b2e88f2257aa06a327766fd2ab8d796e2689011728bf3a17bf10`，未运行 ADB。实际 Binder 异常与独立 UID 执行需另做真机验收。

独立 UID 产品接线的下一步是让应用侧按已选 package ID/bin 验证并准备只读执行输入，通过内部 Binder 交给非导出的独立 Worker；首个用例限定为已验证的 semver 7.8.6 样本，验收从 RuntimePort 调用读取 stdout 和退出回执。现有应用 UID 路径继续覆盖其他包和 PTY，不能把该样本扩展成任意包兼容保证。

### 2026-12-08：从已安装 semver 生成独立 Worker 输入

`build_android_isolated_node_fixture.py --installed-semver <package-dir>` 可从已安装的 semver 7.8.6 生成独立 Worker 探针脚本。构建器校验固定 npm 归档，再通过目录描述符逐级读取归档列出的 JS/JSON 文件，拒绝符号链接和非普通文件，并逐字节核对。脚本只包含这些已核验模块。

宿主通过 `npm install --offline --ignore-scripts --no-audit --no-fund` 安装固定归档，生成脚本与直接使用归档生成的脚本逐字节一致，Node 输出 `1.2.3`。修改入口或以同内容的符号链接替换入口均拒绝生成。隔离 Worker 探针 APK 构建、测试签名及三份 arm64 ELF 对齐检查通过，APK SHA-256 `08e9860a45e32735f6fec6ff5dfd17fecf297ec5ec354b685a21e83a24d41975`。本轮未操作手机。该输入验证在宿主构建工具中运行，Android 应用仍需接入包 ID/bin 选择、内部 Binder、调用参数和退出回执。

同一 Worker 的并发关闭请求现在共用终止结果。关闭尚未完成时，后续请求等待同一次资源回收和 Binder 终止结果；看门狗先完成时，迟到的结果不会重复释放资源或改写回执。Kotlin `StdioWorkerCloseTest` 2/2 通过，覆盖并发关闭超时和调用方加入服务断开时已开始的清理。隔离 Debug APK build-only 通过，SHA-256 `fe897ce002439c9103c1449ca7e665ae5306d86ae33d686d39c208f1a726a5f7`。本轮没有运行真机 Binder。

### 2026-12-08：集成 APK 中的独立 UID CLI Worker

隔离 Debug APK 现在声明非导出、独立 UID 的 `:isolated_cli` 服务。内部 AIDL 接受只读脚本描述符、argv 和三个独立标准流管道。Worker 不接收应用目录路径，并复用现有 UTF-8 参数校验。JNI 对脚本设 512 KiB 上限，拒绝可写描述符及非普通文件；每个进程只启动一次 Node。Node 自然返回时通过 Binder 传递退出码，描述符校验失败使用负值。若 Worker 在回复前退出或 Binder 断开，调用方没有退出回执，仍需按结果未知处理。

隔离 Debug stdio runner build-only 退出 0，APK SHA-256 `327d1605c19504b4cf02c88275baedb54673589fb2900951c36f23945a3d2e9e`。合并后 manifest 实测 `exported=false`、`isolatedProcess=true`，APK ZIP 和 10 份 arm64 ELF 静态对齐检查通过。本轮未操作设备。此提交完成服务入口，应用端仍需选择并校验已安装包、绑定服务、并行收集管道输出、区分 Binder 退出回执与丢失，再从 RuntimePort 驱动真机用例。

### 2026-12-08：Flutter 调用独立 CLI Worker 的真机诊断

新增受保护 runner 的 `--scenario isolated-cli`，通过 Flutter MethodChannel 绑定集成包内的真实独立服务，先核对 Binder 对端 UID，再传入固定只读脚本、argv 和三个标准流。测试要求 stdout 保留中文、非 BMP 字符及以连字符开头的参数，stderr 独立，并收到退出码 23。构建前置保证集成包身份、私有且启用独立进程的服务声明、目标 kernel marker 和 Node 26 输入。既有 npm 与 stdio 场景保持独立。

LGE-AN10（4 KiB）最终诊断 APK SHA-256 `b59773caa6c550e0386083c3f086741d18e8776c8bcebb1c0159b5d921af6a4a`。独立 UID 查询通过，但真实执行在回执前出现 `DeadObjectException`，stdout/stderr 为空，runner 退出 2。先前加临时阶段标记的构建确认 Binder 执行入口、标准流接入、JNI 脚本读取及进入 `node::Start`，进程随后消失，未观察到 Node 返回。标记日志窗口未检出应用崩溃记录，仍不能把该运行记为通过或确定进程终止原因。独立场景日志 `/private/tmp/aggregate-actual-isolated-cli.WQhsPQ`，阶段诊断日志 `/private/tmp/aggregate-actual-isolated-cli.sglvSU`。隔离包已卸载，设备回到 Launcher。Python runner 测试 51/51，Dart 定向分析通过。RuntimePort 与已安装包仍未连接该服务。

### 2026-12-08：集成包独立 CLI 真机固定脚本通过

A/B 诊断中移除 argv 仍丢失 Binder 回执；复用 standalone 的 VM 入口也重现。后者在同一 Worker UID/PID 的 `ApplicationExitInfo` 返回 `REASON_CRASH_NATIVE`（5），设备原生回溯显示 `TriggerUncaughtException → node::Exit → libc exit → ART Mutex::~Mutex → SIGABRT`。给固定脚本加异常捕获后，真机返回退出码 24 和 `TypeError process.getuid is not a function`。早期日志窗口未检出崩溃的判定因此不能作为无崩溃证据；OEM 进程名可附加两段冒号限定符，runner 已覆盖该名字、对应 PID 与近似包名负例。无 argv 构建另观察到清理期间重启的不同 PID 报包已不存在，该 Java 崩溃与上述 Node 原生路径分开记录。

修正后仍使用原本的只读描述符和 argv 路径。Binder 直接核对独立 UID，Node 的 `process.pid` 与 Binder 返回的 Worker PID 相同。LGE-AN10 4 KiB 使用 `--run-device --scenario isolated-cli` 成功，固定脚本验证 stdin、独立 stdout/stderr、标准 UTF-8 参数（中文、非 BMP 及 `--help`）和退出码 23；完成标记存在，runner 退出 0，标记窗口未发现崩溃。APK SHA-256 `e736f4b2ad161f2f761ca202bb00ab6a712d8586860a0047535155d85c36bf05`。隔离包已卸载，Launcher 前台。Python runner 52/52，Dart 定向分析通过。诊断日志位于 `/private/tmp/aggregate-worker-vm-entry.3F0fvb`、`/private/tmp/aggregate-worker-trap-js.HzuAGI`，通过日志位于 `/private/tmp/aggregate-worker-android-pid.ctnCWH`。此轮覆盖固定脚本自然结束；任意脚本显式退出或未捕获异常仍需受控回执设计，尚未接通 RuntimePort 或已安装 npm 包，也不能解释 12 月 4 日历史 NodeProbe 崩溃。

### 2026-12-08：独立 UID CLI 显式退出和未捕获异常

独立 Worker 改用 Node 嵌入式 Environment 和 `SetProcessExitHandler`，在环境退出时记录退出码并停止执行，再经 Binder 返回。这样已覆盖的 JS 退出不会调用 Android 进程的 libc `exit()`。CLI 收到标准 Node argv（应用名、入口、用户参数），NodeProbe 和既有应用 UID stdio 继续使用原入口。[Node C++ 嵌入文档](https://nodejs.org/api/embedding.html)

LGE-AN10 4 KiB 的 `--run-device --scenario isolated-cli` 通过，三次调用使用不同的独立 Worker PID。自然结束返回 23，并验证 Unicode argv 和流分离；显式 `process.exit(17)` 返回 17，退出后的语句未执行；异步未捕获异常返回 1，保留异常前 stdout。诊断轮观察到异常 stderr 为空，因此当前尚无异常文本交付保证。最终 runner 退出 0，标记窗口无崩溃记录，隔离包已卸载、设备回到 Launcher。APK SHA-256 `a84c0cfb2b6a6187652229912787185341b2e790f0c4e227d77af3138602ae19`，日志 `/private/tmp/aggregate-worker-exit-receipts.1pNok9`。Python 52/52，Dart 定向分析通过。此证据限于 Node 26 隔离 Debug 固定脚本。进程被杀或 Binder 未回复仍属结果未知，RuntimePort 安装包接线、正式 Release 和 16 KiB 真机仍开放。

### 2026-12-08：RuntimePort 执行已安装的 semver（独立 UID）

在隔离 Debug 验收包中，RuntimePort 通过原包管理通道实际安装 `semver@7.8.6`，再通过显式注入的测试通道，将已保存连接的 package ID、bin、argv 交给应用侧。应用侧验证 registry 和入口元数据，用固定归档的 54 文件/118657 字节树摘要校验读取到的内容，将匹配的 JS/JSON 组装为只读描述符输入。构建工具与 Android 复用同一模块加载器。独立 Worker 保持与应用不同的 UID，按照真实调用参数执行已安装 bin。未收到有效 Binder 退出回执时仍返回结果未知。

LGE-AN10 4 KiB 上 `--run-device --scenario isolated-cli` 退出 0。通过 RuntimePort 保存连接后，有效参数输出 `7.8.6`、退出 0，无效参数返回退出 1；将已安装入口追加内容后，应用侧重新核验并在派发前拒绝，测试随后还原入口。标记窗口内未检出隔离包崩溃，隔离包已卸载、Launcher 前台。APK SHA-256 `31de2babb9f18cfc88acea6ad25d8961b83135afd033857393afbc6905946ea8`，日志 `/private/tmp/aggregate-installed-semver-uid.ywE5ql`。Dart 定向 39/39、analyze、Python 52/52，宿主原模块加载夹具输出 `1.2.3`。范围为测试包内特定纯 JS 样本，现有产品路径仍走原运行时；该独立路由的取消、其他 npm 包、普通签名 Release、16 KiB 实体机仍待验收。

### 2026-12-08：独立 CLI 取消与 RunId 所有权

隔离 Debug 的 CLI 执行和取消使用相同 RunId。仅匹配当前执行的取消能释放其独立 Worker 绑定；若取消先于连接完成，稍后建立的绑定也会直接释放。原调用仍独立等待 Binder 终态，收到的有效退出码仍有效，未收到退出码按结果未知处理。取消请求的成功回复仅表示已接受该控制请求。

LGE-AN10 4 KiB 真机 `--run-device --scenario isolated-cli` 退出 0。固定等待脚本先写入 ready，错误 RunId 被拒绝；正确 RunId 释放绑定，原 Binder 调用返回 `DeadObjectException`，保留 ready 输出且没有退出码。随后 RuntimePort 安装并经新 Worker 执行 semver 的用例通过。标记窗口无隔离包崩溃，隔离包已卸载，桌面在前台。APK SHA-256 `2eb53c096c909e2a747255c146926fb74a63da7a06d447e29733398be96a7452`，日志 `/private/tmp/aggregate-isolated-cancel.rm1BRW`。Dart 定向 40/40 和静态分析通过。真机取消覆盖固定等待脚本的独立 Binder 路径，已安装样本的 run/cancel 参数一致性由 Dart 用例验证；此轮未在真机取消一个正在执行的 npm 包，未验证任意包或正式 Release。

### 2026-12-08：通过正常 RuntimePort 入口选择独立 CLI

`AndroidRuntimePort.open()` 现在在使用 `A4_ISOLATED_NPM_CLI=true` 构建、隔离 Debug Android 通道确认可用、且已登记的包版本和入口为 `semver@7.8.6 / semver` 时选择独立 UID Worker。运行记录记住选中的执行路径，取消沿同一路径和 RunId 发送。包内容核验失败或派发后丢失回执时不会重新交给应用 UID Worker。构建开关默认关闭，其他版本与入口继续沿用既有执行路径；本次只改变一次性 CLI，交互终端和 MCP 保持现有接线。

4 KiB LGE-AN10 上的 `--run-device --scenario isolated-cli` 使用正常 RuntimePort 构造，不再注入测试客户端。真机通过实际 npm 安装、保存连接、有效/无效 argv 及篡改后拒绝，以及固定脚本的 RunId 取消回归。runner 退出 0，标记窗口未检出崩溃。APK SHA-256 `ee9e524868e33e2d57dc4e7f78a3e6e48c7f2b2a6e574c96dfae9fbf29914306`，日志 `/private/tmp/aggregate-default-runtime-isolated.08MQRt`。隔离包已卸载、桌面在前台。Dart 定向 41/41 覆盖默认关闭、包版本/入口不匹配及没有原生能力时的选择，静态分析通过，Python runner 52/52。正式签名 Release、通用 npm 模块、正在执行的 npm CLI 取消和 16 KiB 实体设备仍需验收。

### 2026-12-08：独立 CLI 扩展到安装时封存的 CommonJS 包

显式启用独立 CLI 的隔离 Debug 包现在按已安装 package ID/bin 查询资格。npm 晋升前，对 lockfile 只有根项目和目标包、锁定到官方 HTTPS registry 且具备 SHA-512 SRI 的依赖空树封存本地模块摘要。封存限制为 CommonJS 入口、最多 128 个文件和 256 KiB 原始内容，拒绝符号链接、嵌套依赖目录和原生库。派发前重新核对注册表、树摘要和已验证的 `package.json` 入口，再由独立 Worker 读取只读快照。旧 semver 7.8.6 仍按固定归档摘要核对。封存绑定的是安装时内容，记录与包本身仍由应用 UID 管理；未达到资格的包保留原运行时路由，已选独立路由的内容核验失败会拒绝派发。

LGE-AN10 4 KiB 以 `--run-device --scenario isolated-cli` 验证真实 registry 安装的 `semver@7.8.6` 和 `json5@2.2.3`。正常 RuntimePort 验证有效和无效 semver、JSON5 `--version` 返回 `2.2.3` / 退出 0，以及两包入口修改后派发前拒绝。固定脚本取消也通过，runner 退出 0，标记窗口无崩溃记录。APK SHA-256 `8e5465ec525a2a3f0518d1c7cec72dc639c8474995963e23ddf14dfea285a9cb`，日志 `/private/tmp/aggregate-commonjs-isolation.W3hzOJ`。隔离包已卸载，Launcher 前台。Dart 定向 41/41，分析通过；安装器 JS 13/13，runner 52/52，standalone semver loader 宿主输出 `1.2.3`。依赖图、完整 Node 文件系统/ESM 语义、MCP/PTY 的独立 UID 路由、正式 Release 与 16 KiB 真机仍开放。

### 2026-12-08：独立 CLI 支持平铺 CommonJS 依赖闭包

封存格式 v2 把 npm lockfile 中平铺、由入口包可达的每个 CommonJS 包纳入文件清单，校验 registry/SRI、包名/版本、路径和整棵闭包摘要。独立 Worker 从同一快照解析相对导入、已封存的裸包名、CommonJS package main/index 和 JSON。依赖内部的相对路径不能跨出自己的包。格式 v1 与固定 semver 7.8.6 仍可读。当前限制仍包括最多 16 包、128 文件和 256 KiB 原始内容，不支持嵌套重复版本、exports/imports、optional/peer、ESM 或原生附件。开关依然限定隔离 Debug 中选择这条执行路径。

LGE-AN10 4 KiB 通过实际 npm 安装的 `semver@7.5.4`、`lru-cache` 和 `yallist` 运行范围计算 `-r ^1 1.2.3`，RuntimePort 收到 `1.2.3` 与退出码 0。更改传递依赖 `yallist/yallist.js` 后在 Binder 派发前拒绝。首轮安装和资格查询已通过，测试随后因比较连接 ID 对象而没有选中能力；改为比较 ID 值后复跑通过。同一场景也保留之前的 semver 7.8.6、json5 和固定脚本取消覆盖。最终 runner 退出 0，标记窗口内未检出崩溃；已卸载隔离包，Launcher 前台。APK SHA-256 `03ab00d8bd6e60b4c83a2be57c1215727b4134ab26c126e4715f244dc0ab9d34`，日志 `/private/tmp/aggregate-isolated-flat-graph.n9r5Jx`。安装器 JS 13/13、runner 52/52、Dart 分析通过，standalone loader 宿主输出 `1.2.3`。通用依赖解析、MCP/PTY、正式 Release 和 16 KiB 实机验收仍开放。

### 2026-12-08：独立 CLI 支持嵌套 CommonJS 依赖

封存格式 v3 以 lockfile 的安装路径标识包实例，支持同名包在不同层级具有不同版本。安装器按最近的 `node_modules` 查找锁定依赖并核验可达闭包；加载器按调用文件所在的最深包根向外查找，保留各包实例身份和各自的相对路径范围。v1/v2 快照仍可读，限制仍为最多 16 包、128 文件和 256 KiB，暂不支持 exports/imports、optional/peer、ESM 或原生附件。

宿主 14/14 测试包括受控模拟 npm 安装，把 `leaf@1` 与某依赖内的 `leaf@2` 封存为两个实例，用实际 loader 验证输出 `outer:inner`。LGE-AN10 4 KiB 将同样结构预置为 v3 测试快照，通过 RuntimePort 和独立 Binder Worker 验证相同输出和退出 0。同场景继续实际安装官方 registry 的 semver 7.5.4 平铺闭包，验证版本范围计算和传递依赖篡改拒绝。尚未用真实 registry 包在真机重现嵌套多版本的安装。

首轮平铺回归在定位测试连接时因比较 ID 对象而失败，修正为比较 ID 值后通过。最终 runner `--run-device --scenario isolated-cli` 退出 0，标记窗口无崩溃；隔离包已卸载，桌面前台。APK SHA-256 `452d884537949ac117a43a2197560432459b7a68ca241777dedb91f0823f4894`，日志 `/private/tmp/aggregate-nested-graph-device.HPlZsb`。Python 52/52、Dart 定向分析和 standalone semver loader 通过。正式签名 Release、16 KiB 实机、独立 UID MCP/PTY 仍开放。

### 2026-12-08：独立 CLI 的 CommonJS 条件导出和 Node shebang 入口

封存快照支持根导出、精确子路径和按声明顺序匹配的嵌套 `node`、`require`、`default` 条件。导出目标必须是当前包内实际存在的快照文件。显式封闭或未声明的子路径拒绝访问，不会通过 `main` 改走其他入口。支持带精确 Node shebang 的无扩展名 CLI，且在快照读取时再次检查头部。当前仍不支持导出通配/数组、imports、ESM、`module-sync` 和原生附件。[Node 包与条件导出](https://nodejs.org/api/packages.html#conditional-exports)

LGE-AN10 4 KiB 上，RuntimePort 从 registry 安装 `uuid@8.3.2` 并经独立 UID Worker 运行其无扩展名入口，得到符合 v4 的 UUID 和退出码 0。预置的嵌套依赖夹具另验证了 `require` 条件、精确公开子路径、显式封闭路径和同名多版本；UUID 的版本命令本身不验证其所有 exports。测试标记、runner 退出 0、标记窗口崩溃审计通过，隔离包已卸载、Launcher 前台。APK SHA-256 `46b6ad89b407f9b86c17ec39342159e3927afb83982bec916ddc6141a86a9a65`，日志 `/private/tmp/aggregate-isolated-exports.naSGgt`。宿主模拟安装夹具曾因生成脚本的换行转义失败，修正后 JS 14/14；Python runner 52/52、Dart 定向分析通过。独立 UID MCP/PTY、正式 Release 与 16 KiB 实机仍开放。

### 2026-12-08：独立 CLI 的 ESM 入口

隔离快照现在保存 `.mjs`，并按最近包声明为 `.js` 选择格式。ESM 入口通过 Node 主加载器异步导入；相对导入要求目标文件精确存在，裸包导入沿封存的依赖图查找并匹配精确的 `import` 条件。入口 Promise 拒绝返回 1，入口未完成且事件循环已空时返回 13。现有 CommonJS 调用仍使用原加载方式，CommonJS 的 `require(ESM)`、导出通配/数组、包 imports 与原生附件仍未接入。[Node 同步加载钩子](https://nodejs.org/api/module.html#synchronous-customization-hooks)

4 KiB LGE-AN10 上，RuntimePort 从官方 registry 安装 `nanoid@5.1.6` 并经独立 UID Worker 生成 12 字符 ID，退出 0；非法长度返回 1。宿主测试覆盖顶层 await、导出 import 条件、入口 Promise 拒绝和未完成等待；首轮宿主夹具省略了模拟入口参数，修正后 15/15 通过。既有 CommonJS、嵌套图、篡改拒绝和取消回归在同一真机场景通过。APK SHA-256 `8b7bef4e69fdbbad2eaa965f21f363c0aaaf32b760d8621b813f5b6f40e2bf06`，日志 `/private/tmp/aggregate-isolated-esm.Te4DfT`，runner 退出 0，标记窗口无崩溃，隔离包已卸载并回到 Launcher。Python 52/52、Dart 定向分析通过。独立 UID 的 MCP/PTY、正式 Release 与 16 KiB 实机仍待验收。

### 2026-12-08 · 独立 UID MCP 流式会话

隔离 Debug 测试包用 `A4_ISOLATED_NPM_MCP` 显式选择独立 UID Worker，默认关闭。RuntimePort 经现有 stdio transport 建连，Worker 接收已校验的包快照和独立的 stdin、stdout、stderr 管道。开始派发后不会回退到应用 UID。关闭先发送 EOF，必要时解除绑定，未确认退出时保留未确认状态。

LGE-AN10（4 KiB）受保护 runner `--run-device --scenario isolated-cli` 通过 2/2，完成 marker 和标记窗口崩溃审计均通过。最终 APK SHA-256 为 `6d6b03b0d2aad9388776a145ae8ee72a1012c4a5a16487954d6be4024ddc6f6d`，日志在 `/private/tmp/aggregate-isolated-mcp-stream.EQykkI`。预置并封存的 Echo 包经过 RuntimePort 设置、握手、发现和调用，在 stdin 保持打开时由同一 PID 返回两次响应；大量 stderr 不污染 MCP，应用私有哨兵文件不可读。删除并重建连接后由新进程响应。调用派发后对端提前退出且无回执时仍记为 `outcomeUnknown`。

同一改动的原应用 UID stdio 路线回归通过 2/2，标记窗口崩溃审计通过，APK SHA-256 为 `2950a94c7d55dd37da58f40d0d2a1c576a85d07f8aba3aef3695bfd29a48b016`，日志在 `/private/tmp/aggregate-standard-mcp-regression.bD5Shj`。该 APK 在加入仅影响独立路线的关闭保护之前构建。Flutter 定向测试 11/11、Python runner 测试 52/52，定向 analyze 与 diff 检查通过。

本轮 MCP 样本为预置包。当前产品路线下 registry 实装的 MCP SDK 包、独立 UID PTY、普通 Release 接线、16 KiB 实体设备及历史 SIGABRT 根因仍待验证。

### 2026-12-08 · registry MCP 包的独立 UID 准入核查

在 `0d93e57` 上，将未改动的 `a4-user-package-probe.js`、仓库 npm manifest 与生成的 npm CLI 资产复制到新建私有临时目录，写入 `action=install`、`packageSpec=@modelcontextprotocol/server-everything@2.4.1` 的请求，运行 `node "$root/a4-user-package-probe.js" "$root/result.json" 0 "$root/events.jsonl" 0 "$root/request.json"`。宿主 Node v24.14.1 与 npm 12.2.2 有版本警告。进程和 npm 均退出 0，回执为 `promoted=true`，列出 `mcp-server-everything`，但晋升元数据没有 `isolatedCliSeal`。未操作设备，未运行服务入口。

本次解析的安装锁列有 82 个包，安装树包含 2,358 个常规文件、共 21,616,132 字节，超出当前 16 包、128 文件、256 KiB 快照上限。依赖树也含 peer declarations，当前封存器拒绝该输入。锁 SHA-256 `dc4d479ca331a16a5efa59ba389e39cf4c95a4a86c12d46621fbfa2e80c2b7d5`，安装元数据 SHA-256 `e6ae2c2caff4e0ea39c1a5ea53d110d7ae1194225869c8d21bb91cbe4e5dcef5`，宿主证据目录 `/private/tmp/aggregate-real-mcp-probe.wwtLzu`。这组输入不满足独立 Worker 路由资格；此前同 UID 实装证据和独立 UID 预置 Echo 仍各自有效。后续需要验证较大闭包的有界加载与锁定 peer 依赖解析，随后以原始发布 bin 验证握手、工具发现和调用。

独立快照现在接受安装清单与 npm lock 声明一致、且按运行时搜索规则可在依赖者同级或祖先找到的必需 peer。仍由 npm 负责版本范围求解；封存器验证锁定节点、晋升树和可达闭包。缺失、声明不一致或被依赖者自己的嵌套包遮蔽时，安装仍可晋升，但不会获得独立运行封存。宿主回归先红后绿，真实快照 loader 可读取合格 peer，三个负例拒绝封存；`node --test app/android/nodebridge/test/a4-user-package-probe.test.js` 16/16。包数、文件数和字节上限保持原值，server-everything 独立运行仍待后续验证。本轮未构建或操作设备。

Android 快照读取按已打开描述符的 `fstat` 大小分配缓冲区，附加一个字节检测读取期间增长，并拒绝短读。此前每个文件都按整个剩余快照配额分配，直接提高配额会放大重复分配。总配额、路径检查与摘要验证保持不变。真实 registry 树中仅 JS/CJS/MJS/JSON 扩展名文件就有 1,076 个、8,193,927 字节，仍超过 512 KiB 单脚本传输上限，后续需把模块数据与启动脚本分离。Node 26 隔离 Debug runner `--scenario isolated-cli` build-only 退出 0；APK SHA-256 `b3ecef35c084de90a13f2f2c8a1c690031d9a2a59252e65839b4e79a30193e62`，通过包名、固定 Node 资产及 10 个 arm64 库的静态 16 KiB 检查。日志 `/private/tmp/aggregate-snapshot-bounds-build.log`。未运行设备回归。

启动脚本与已校验模块 JSON 通过两个只读文件描述符交接。JNI 保留 512 KiB 启动脚本限制，并独立检查最多 16 MiB 的常规模块数据文件，拒绝同一文件别名。Node 按已核对大小读取，拒绝变长、短读及无效 UTF-8 后再解码 JSON。独立 CLI 和独立 MCP 共用该交接，原有脚本探针可省略模块描述符；安装侧封存配额保持不变。

LGE-AN10（4 KiB）Node 26 隔离 Debug runner `--run-device --scenario isolated-cli` 退出 0，2/2 和标记窗口崩溃审计通过。新增 Binder 探针实际读取 768 KiB 固定模块数据并回报字节数，同一套件还验证既有独立 CLI 和 MCP 预置 Echo 路径。APK SHA-256 `5cd88d017f43d2ffacf3eafaec7f259762f19f8eb82be731fc5d606b4f299438`，日志 `/private/tmp/aggregate-snapshot-split-device.log`。隔离包已卸载，Launcher 前台。Python runner 52/52，集成测试 Dart analyze 无问题。真实 registry MCP 包仍需扩大安装闭包准入并验证原始 bin；本轮使用固定测试数据验证传输。

### 2026-12-08 · 真实 MCP 原始入口的宿主对照

以 `fd91357` 为基线，在临时实验中把封存上限提高到 96 包、3,072 文件和 24 MiB。生产安装脚本使用 npm 12.2.2 实装 `@modelcontextprotocol/server-everything@2.4.1`，产生 82 包、2,357 文件、21,577,733 字节的封存，逐文件摘要重算与 seal 一致。封存不包含安装目录里的 npm bin shim 和锁文件。取生产 loader 使用的 JS/CJS/MJS/JSON 文件组成 1,075 项 JSON，宿主 Python 序列化输出为 8,701,452 字节，SHA-256 `ef884f67bdae55562fe01a5f78a757f1148fb9af60ae91e0584143eb788a5c48`。锁 SHA-256 `dc4d479ca331a16a5efa59ba389e39cf4c95a4a86c12d46621fbfa2e80c2b7d5`。这是宿主编码大小，实际 Android JSON 大小尚未测量。

在同一宿主 Node v24.14.1 上，直接运行原始 `dist/index.js stdio`，逐次发送 initialize、initialized、tools/list、tools/call；收到 Everything Reference Server 2.4.1、16 个工具和 `Echo: aggregate-large-registry`，关闭 stdin 后退出 0。用原样生产 loader 和同一封存的原始入口运行 `launch.cjs stdio`，initialize 收到 EOF 且进程退出 0。发布入口通过 `realpathSync(argv1)` 和 `realpathSync(fileURLToPath(import.meta.url))` 判断是否启动服务，并吞掉路径解析异常。loader 提供的是虚拟快照 URL，模块加载钩子不为该 URL 提供真实文件系统路径。这个判断与观察到的静默退出一致。证据目录 `/private/tmp/aggregate-mcp-large-probe.YD7zwJ`，未操作设备。

临时配额调整未进入提交。提高上限可以封存这个样本，但原始入口仍需能执行文件系统语义。后续应以已验证、只授权包文件的执行环境覆盖原始入口与资源读取，避免把定制 Echo 入口或静默退出当作产品通过。

### 2026-12-08 · registry 原始 MCP 服务经独立 Worker

快照为已封存模块提供同步 canonical path，包含 ESM 的 Node fs 命名导出；其他路径仍由系统处理。模块解析接受本包内的快照绝对路径，拒绝跨包绝对路径。真实服务由此能进行原始入口的 realpath 判断，以及经 createRequire 按绝对路径读取同包 package.json。宿主使用上一节封存和未改动发布入口完成 initialize、发现 16 个工具并收到 `Echo: aggregate-large-registry`。现有快照仍未提供通用的虚拟资源文件 API。

安装封存和 Android 校验统一限制为 96 包、3,072 文件、24 MiB 原始树；序列化模块 JSON 由 Kotlin 与 JNI 分别限制为 16 MiB。Node 26 隔离 Debug 受保护 runner `--run-device --scenario isolated-cli` 在 LGE-AN10（4 KiB）通过 2/2。新增验收经 RuntimePort 从 registry 安装 `server-everything@2.4.1`，断言独立路由资格，使用原始 `mcp-server-everything stdio` 建连、发现并运行 Echo，随后移除连接与包。此路由启动前检查 Worker UID 不同，进入独立路径后不会自动回退。APK SHA-256 `96ae3d42178d5051c037b6d7d86089912ae31cb532cde2760835e7ef48d8dcc0`，日志 `/private/tmp/aggregate-registry-mcp-device.log`，完成标记和标记窗口崩溃审计通过。隔离包已卸载且 Launcher 前台。宿主 Node 16/16，集成测试 Dart analyze 无问题。固定顶层包版本，依赖按当次解析；Android 序列化字节数未单独采录。独立 UID 资源文件访问、PTY、普通 Release、历史 SIGABRT 根因和 16 KiB 真机仍开放。

独立 Worker 现在可通过同步只读目录列举、文件类型与大小查询以及读取接口访问封存的 UTF-8 Markdown 和文本资源。资源与模块分别序列化，资源不参与模块解析，总 JSON 仍限 16 MiB；不可解码文本仍计入树的完整性摘要，但不暴露为文本文件。虚拟视图只包含封存路径，未授权 Android 应用目录访问，文件写入、二进制资源、完整 stat 元数据和异步文件 API 未纳入此范围。

宿主真实 registry 安装树原始入口复现了资源列表缺失，再用新 loader 验证 `resources/list` 和 `resources/read` 返回发布包里的 `architecture.md`。LGE-AN10（4 KiB）Node 26 隔离 Debug runner `--run-device --scenario isolated-cli` 复跑 2/2，独立 UID 路线经 RuntimePort 发现 `demo://resource/static/document/architecture.md`，读取并断言 URI、`text/markdown` 和正文标题，原 Echo 后续与清理保持通过。首次真机已返回文档，但测试错按字符串断言结构化块；修正后退出 0，标记窗口无隔离包崩溃，测试包已卸载且 Launcher 前台。APK SHA-256 `9aa1902a845cf90c45ca6cb0079e5fe4b5bcd9deff9d478d515fca943dc25940`，日志 `/private/tmp/aggregate-registry-mcp-resource-verified.log`。Node 16/16、Python 52/52、定向 Dart analyze 通过。独立 PTY、普通 Release、历史 SIGABRT 和 16 KiB 真机仍开放。

### 2026-12-08 · 独立 UID PTY 从端权限对照

以 `a91a2b8` 为基线，沿用临时 `io.github.guog962464.aggregate.uidprobe` Activity／非导出 isolatedProcess Service 骨架。两边运行同一个 JNI 诊断函数，分别新建自己的 PTY。诊断仅调用 `posix_openpt`、`grantpt`、`unlockpt`、`ptsname_r`、`stat` 和常规 `open(O_RDWR | O_NOCTTY | O_CLOEXEC)`，随后关闭描述符。JNI 用 NDK r30 构建，APK 通过本机测试签名验证。APK SHA-256 `c5b27b3fa7a2fcb43670bde4f01c8dbec273f862750b4987bb894fc8deabeee6`，源码与日志在 `/private/tmp/aggregate-pty-access.xUbpXq`。

LGE-AN10 / 4 KiB / SELinux Enforcing。应用 UID/GID 11357 对自己的从端 `stat_errno=0 owner=11357 group=11357 mode=600 open_errno=0`；独立 Worker UID/GID 99867 对自己的从端 `stat_errno=0 owner=99867 group=99867 mode=600 open_errno=13`。同一构建和调用序列下，独立 Worker 能查到从端且其 UID/GID 与所有者、组一致，常规所有者读写位不能解释拒绝。可读 logcat 中未找到匹配 AVC，证据不足以定位具体 Android 安全规则。该探针未调用 Node、未附着控制终端，也未更改权限或系统策略。测试包安装前不存在，运行后已卸载并确认 Launcher 前台。

这个结果把独立 PTY 阻点收敛到从端的读写打开。现有应用 UID 的 PTY 路线和独立 UID 的管道路线仍适用各自已验范围；普通产品独立终端仍待受支持的分配方式或平台证据。

### 2026-12-08 · 内部隔离 Release 独立 Worker 门控

在既有四个隔离 Release 构建条件下，应用通道与 Worker 服务都使用各自变体的 `A4_ISOLATED_NODE_RELEASE` 编译字段。已安装包的能力查询、运行、取消及 MCP stdio 可走独立 Worker；原测试脚本及测试就绪入口仍要求 debuggable 隔离包。Worker 仍为 non-exported、`isolatedProcess=true`，校验来源为宿主 UID 且自己的 UID 不同。普通 Release 的依赖配置及工作进程保持原样，Dart 两个开关默认关闭。

以 `d31fb5f` 加此变更为输入，由现有 `gradle_environment()` 验证 Node 26 输入，设置 `ORG_GRADLE_PROJECT_a4IsolatedNodeRelease=true`；`flutter build apk` 和 `flutter build appbundle` 均使用 `--release --no-pub --target-platform android-arm64 --dart-define=A4_ISOLATED_NPM_CLI=true --dart-define=A4_ISOLATED_NPM_MCP=true`，退出 0。APK SHA-256 `9de2d0aa667099fbdd755230102982ea38011b70aae0a7f24c9b67346c27e3a2`，AAB SHA-256 `8a2daf9a2752d5b9d8bc2356707b3c5b1b7e99edc8cc3ec7185c6010d730ab99`。隔离包名、APK 测试签名、非 debuggable、私有 Worker 声明、APK ZIP 对齐和两包各 10 个库 ELF 静态对齐通过，Bundletool 1.18.3 验证成功且配置为 `PAGE_ALIGNMENT_16K`。workspace 锁未变。

LGE-AN10（4 KiB）安装上述 Release APK 和同证书的临时仅测试 APK，以 `am instrument -w -r` 从目标应用进程直接驱动真实私有 Binder 接口。断言目标非 debuggable，Worker UID 99869 区别于应用 UID 11361，工作进程 PID 26908，从固定只读脚本获得 Node v26.14.0、退出码 23 和 instrumentation code -1。首次未使用 raw 输出，外层脚本未见预期状态行，虽有成功 marker 仍重新执行。复跑完成，crash buffer 未见新增匹配记录，两个测试包均已卸载，普通包安装状态一致且 Launcher 前台。源码证据、命令和日志在 `/private/tmp/aggregate-a4-release-uid-final.tBYi8L/test` 及 `device-worker-check-raw.log`。

该证据覆盖非 debuggable 内部 Release 的服务门控和真实 UID 边界。通过 Release Flutter 界面或 RuntimePort 实装 registry 包并执行 CLI/MCP、AAB 分包实机、普通 Release、正式签名、独立 UID PTY 和 16 KiB 实体运行仍开放。

### 2026-12-08 · 内部隔离 Release 产品界面实装 CLI 与 MCP

复用 `a481612` 产物，安装前重新核对 APK SHA-256 `9de2d0aa667099fbdd755230102982ea38011b70aae0a7f24c9b67346c27e3a2`。LGE-AN10 实测 4 KiB，Launcher 前台，普通包及隔离包均未安装。仅安装该测试签名、非 debuggable 的隔离 Release APK。操作实际 Flutter 界面，并读取该包的 accessibility 树留证。

- 从 registry 安装 `semver@7.8.6`，保存其 bin，运行参数 `["1.2.3"]`。页面显示执行端为此设备、成功、stdout `1.2.3`、退出 0。点击确认前后 `am_proc_start` 差分记录私有 `NodeIsolatedCliService` PID 29546／UID 99871，应用 UID 11363。
- 从 registry 安装 `@modelcontextprotocol/server-everything@2.4.1`，选原始 `mcp-server-everything`，以 `["stdio"]` 握手和发现成功并保存。工作台显示总计 36 项（含 semver）。Echo 返回 `Echo: isolated-release-e2e`，同一会话读取 `architecture.md` 返回对应 URI、`text/markdown` 和发布文档标题。保存后的服务进程 PID 31559 为 `u0_i9873`，应用 PID 27789 为 `u0_a1363`。

日志窗口从 semver 安装前至资源读取后，crash buffer 未见新增隔离包匹配行。卸载本轮隔离包并移除临时 UI dump，普通包仍未安装，Launcher 恢复前台。证据目录 `/private/tmp/aggregate-a4-release-uid-final.tBYi8L`，包括 `ui-semver-output.xml`、`ui-mcp-handshake.xml`、`ui-mcp-echo.xml`、`ui-mcp-resource.xml`、进程差分与前后崩溃日志。依赖版本由两次实际 npm 安装解析；本轮只验证上述包与资源。带此变更的 AAB 分包、普通产品 Release、生产签名、独立 UID PTY、历史 SIGABRT 根因与 16 KiB 设备仍待验收。

### 2026-12-08 · RuntimePort 强制使用独立 UID 的运行策略

可选 `A4_REQUIRE_ISOLATED_NPM=true` 用于验证产品过渡策略。启用后，RuntimePort 的本机 npm CLI/MCP 在独立资格查询失败时拒绝启动，且不回落到应用 UID。CLI 设置测试与已保存连接刷新使用相同条件；旧连接保留并显示不可用。该模式不提供同 UID 的本机 PTY，Mac Host 终端路径不受影响。默认值仍为 false，保持现有兼容行为。该开关约束 Flutter RuntimePort 的路由，不更改进程或 Binder 权限规则，也不覆盖以应用 UID 执行的 npm 安装过程。

Flutter 定向三文件 50/50，覆盖旧连接按新策略回读、无合格 Worker 时拒绝 CLI/MCP、拒绝本机终端及默认 stdio 回归。定向 Dart analyze 和 Python runner 52/52 通过。受保护 `--run-device --scenario isolated-cli` 现启用此开关；LGE-AN10／4 KiB 上 2/2 通过，覆盖合格的真机 CLI、registry MCP Echo/Markdown，以及隐藏本机终端。APK SHA-256 `605caf6149d50a69841159e85fa74b75a2a53dd18706000256a50498b9d28416`，日志 `/private/tmp/aggregate-required-isolation-device.log`，完成标记、crash audit 和隔离包清理通过。严格模式未用于普通 Release，独立 PTY、发布策略、正式签名与 16 KiB 真机仍开放。

内部隔离 Release 可显式配对原生 `a4RequireIsolatedNpm=true` 与 `--dart-define=A4_REQUIRE_ISOLATED_NPM=true`。缺少既有隔离 Release 开关或缺少唯一正确的 Dart 值时 Gradle 拒绝构建。启用后 Flutter 通道与实际原生服务都拒绝同 UID 的 npm CLI、stdio 和 PTY 启动。独立 Worker 和既有 npm 安装/移除进程保留；该选项不赋予独立进程 PTY 权限，不能当作独立终端通过。

以 `69309f0` 加此变更所建非 debuggable 内部 Release，使用固定 Node 26 输入、四项原有隔离构建条件与上述新开关。APK/AAB 均成功，SHA-256 分别为 `e6c358aab168162e6cd0ab2b1858f7893d3039840d6614d9139c4df88104fece` 与 `5b92458ea3eb602ee9c3c8888d12256ce4aba0181e73dc47d3e8e29ae726536e`。APK 测试签名、包名、ZIP 对齐、两包各 10 arm64 ELF 对齐及 Bundletool validate 均通过。两个 Gradle 拒绝路径经定向 dry-run 验证。

LGE-AN10（4 KiB）用临时同签 instrumentation 直接对原生服务发请求。包 CLI 的 `run-cli` 明确被拒绝；stdio 和 PTY 启动事务在参数校验前返回权限拒绝。正向独立 Worker 仍以 UID 99894 区别于应用 UID 11368，固定脚本返回 Node v26.14.0 和退出码 23。instrumentation code -1，窗口内无新增匹配崩溃，隔离包及夹具卸载并恢复 Launcher。证据目录 `/private/tmp/aggregate-a4-native-strict.0clbSb`，日志 `device-strict-worker.log`，夹具源码位于 `test/`。本轮验证原生拒绝和同包正向 Binder，未复跑严格 Release 的 registry UI 与分包。普通产品、正式签名与 16 KiB 真机仍待验收。

### 2026-12-08 · 普通包名的本机 Node Release 构建候选

ADR 0004 的设备本地目标现在有一个普通包名的显式构建候选。选择 `a4NodeProductCandidate=true` 时，必须同时启用 `a3Probe=true`、固定输入的 `a4Node26Probe=true`、`a4RequireIsolatedNpm=true` 及唯一的 Dart `A4_REQUIRE_ISOLATED_NPM=true`，拒绝 `.integration` 构建属性与 Debug 产物任务，排除 standalone probe。Release APK 使用普通 ID `io.github.guog962464.aggregate` 且保持未签名。渠道与私有 Binder 服务按编译候选和精确包名开放管理及独立 Worker，继承原生同 UID CLI/stdio/PTY 拒绝逻辑；测试入口保持关闭。提取原生库是 npm 启动器的现有依赖。此候选不更改当前发行范围或默认 Android 构建。

以 `e78eed0` 加本节源变更为输入，通过现有 `gradle_environment()` 验证 Node 资产后清除 `ORG_GRADLE_PROJECT_aggregateIsolatedIntegration`、设置候选和严格开关，分别执行 `flutter build apk`、`flutter build appbundle`，参数为 `--release --no-pub --target-platform android-arm64 --dart-define=A4_REQUIRE_ISOLATED_NPM=true`，均退出 0。缺少 Dart 严格值、混用隔离属性、请求 Debug 的 dry-run 均被预期规则拒绝。本机默认无开关 APK 另行构建成功，只有 7 库且无 Node 资产，SHA-256 `3eb899f27614e7fad302212ff5e5f9b2218848fea65c87cfad00d0840f47eb3d`。

候选 APK SHA-256 `d2a8e90539aa84fcb290dbff9bb8ca1e94bea7f8a5ea0f98c1b04c142d4b34f6`，AAB SHA-256 `a58a12d723a5ec50486bb212e3e7fe71a5e71462fa82e8d5e11794e60c895c7a`。包名和非 debuggable、未签名、私有 `isolatedProcess` 服务声明、APK ZIP、两包 10 个 arm64 ELF 静态对齐、Bundletool validate 和配置 PAGE_ALIGNMENT_16K 均已核对。两包 ZIP CRC、10 库及 1,686 项 A3/A4 资产的字节一致，Node 26 固定资产检查通过。产物与日志在 `/private/tmp/aggregate-node-product-candidate.fXzMpk`。

未安装普通包名候选，也未使用生产签名。本候选仍包含部分实验资产，需在分发前审查裁减；普通包名 runtime 验收、发布许可与完整来源、发行策略、生产签名、独立 PTY 和 16 KiB 实机仍开放。

普通包名 Node 候选的 Release assets 现在由 Android Variant API 接入白名单生成目录，保留 npm 管理脚本、独立模块加载器、固定 npm CLI/生成资源，以及已有 Node/NDK 和 nodejs-mobile 许可／NOTICE。与 `de1a7f8` 产物比较，APK 与 AAB 都移除 8 个实验 JavaScript 入口，保留的 1,683 项 Node 资产与 10 个原生库逐项字节一致。没有依据本次裁减推定旧许可文件可以删除。

使用上一节同一普通包名候选构建条件重建 APK/AAB，均退出 0。APK SHA-256 `2d929a3031bb619ba2bef9a66cd8d8ae1cdbca1eeaf3dc8435cb0cc0aaee72e9`，AAB SHA-256 `703cff9d8a589a5543109a6beecb80ddb4c3ae26302cc0e49da71472faa0b3c3`，固定 Node 输入、ZIP CRC、APK zipalign、10 库 ELF 静态 16 KiB 对齐及 Bundletool validate 通过。隔离 Debug 的 `--scenario isolated-cli` build-only 对照也通过，APK SHA-256 `838c517b4d0d813f6713b7366f433f9389300667ca35c8c75f40bd4474005082`，实验脚本仍在 Debug 产物中。日志、APK/AAB 和移除清单位于 `/private/tmp/aggregate-node-product-assets.TE0my5`。本轮未安装、启动或访问设备，普通包名正式签名和实机运行、发行来源及 16 KiB 实体运行仍开放。

### 2026-12-08 · 普通包名候选的 4 KiB 真机运行

将 `d0b67f1` 候选未签名 APK（SHA-256 `2d929a3031bb619ba2bef9a66cd8d8ae1cdbca1eeaf3dc8435cb0cc0aaee72e9`）另存为本地测试签名副本。Build Tools 36.0.0 校验签名和 ZIP 对齐，原始 1,992 个容器条目在签名副本中逐字节一致。实际安装副本及设备回读 SHA-256 为 `829e9ae5db029878795a48ca171e5afc7a06858b70fd14ef0841f146085e831d`，测试证书 SHA-256 `55057a5288c78c7e42492db9141df637c17c606179b78cbb50972a822be89832`。

LGE-AN10 / 4 KiB 预检 Launcher 前台且普通及隔离包均未安装。安装时使用非增量方式，普通包名 `io.github.guog962464.aggregate` 冷启动成功（单次 1695 ms）。实际 Flutter 界面从 registry 安装 `semver@7.8.6`，保存并以 `["1.2.3"]` 运行，显示 stdout `1.2.3` 和退出码 0。系统事件记录独立 Worker PID 23199 / UID 99899，界面无本机终端入口。

从 registry 安装 `@modelcontextprotocol/server-everything@2.4.1`，通过原始 bin 的 stdio 握手及功能发现，工作台显示 36 项。Echo 返回 `Echo: product-candidate-4k`，资源页显示 `architecture.md` 的 URI、Markdown MIME 及正文标题。应用 PID 21407 / `u0_a1371`，独立 Worker PID 24510 / `u0_i9901`。仅停止并重启本次安装的候选后，工作台恢复 36 项，新应用 PID 25777、新独立 Worker PID 25884；未复跑重启后的工具调用。

安装前到恢复检查后的 crash buffer 无新增该包匹配行。卸载本次候选并核对包不存在、Launcher 前台。候选和 UI XML、PID、签名与崩溃日志位于 `/private/tmp/aggregate-node-product-assets.TE0my5`。此项覆盖普通包名候选整包在本地测试证书下的运行。生产签名、更新已有正式安装、普通包名的 AAB 分包运行、发行许可与渠道、独立 PTY 和 16 KiB 实体设备仍未验收。

### 2026-12-08 · 独立 UID 已安装 CLI 经 RuntimePort 取消

将已有封存包夹具作为 Android 本机 CLI 保存连接，从 RuntimePort 启动等待命令。独立 Worker 写出就绪标记后，通过同一个公开运行编号发出取消。原调用在 8 秒内收到 `RunState.outcomeUnknown` 和对应错误码，保留缺失有效退出回执时的产品语义。随后同一已保存连接成功运行第二条命令并得到固定输出，测试移除临时连接。这个子项使用预置封存脚本，不将另有真实 registry 安装覆盖的包计作取消目标，也未单独读取被取消 Worker 的 PID。

LGE-AN10 现场 4096 bytes/page，运行受保护的 Node 26 Debug `--run-device --scenario isolated-cli` 退出 0，完成标记和标记窗口崩溃审计通过。APK SHA-256 `631a6c1fe60aba33ff9942ed1cabef604494899776a4d6e53a2355a10a47def1`，日志 `/private/tmp/aggregate-a4-installed-cli-cancel.MZ6078/runner.log`。定向 Dart 分析通过，临时包清理后 user 0 无 Aggregate 包，HONOR Launcher 在前台。普通正式签名包、16 KiB 设备及历史 SIGABRT 根因仍开放。

补齐进程级证据。在隔离 Debug 专用测试入口，按正运行的 RunId 绑定独立 CLI Worker 的 Binder 死亡通知，以有界超时等待回调。就绪之后、取消之前注册，取消后观察到准确 PID 25116 的死亡回调。宿主在测试包 PID 23733 仍运行时只读查看设备进程表，已无旧 PID 25116；同一连接再次运行仍成功。公开 RuntimePort 在没有有效退出回执时继续呈现 outcomeUnknown；测试专用观察入口不会用于普通发行包。

LGE-AN10、4 KiB，`--run-device --scenario isolated-cli` 退出 0，完成标记和标记窗口 crash audit 通过。最终 APK SHA-256 `851a2389f7cf0c25cf555bff79b94f3e142ac365320540ab31a33e7bf4729e02`，日志 `/private/tmp/aggregate-a4-worker-death.FhIQke/runner.log`，直接设备读数见同目录 `worker-pid-observation.log`。首轮遗漏测试日志函数导入，构建即失败，未安装；修正后定向分析及真机复验通过。包已卸载、HONOR Launcher 恢复。该证据限封存夹具及当前隔离 Debug APK，未复现历史 SIGABRT，正式 Release 与 16 KiB 真机仍待验收。

### 2026-12-08 · 历史 SIGABRT 只读证据回收

读取 LGE-AN10 留存 crash/all 缓冲区，两个已知时间窗口均保留同一 PID/TID 上的 FORTIFY 与后续 SIGABRT 配对：`1796348046.875 → 1796348046.883` 对应 `23787/23812`，`1796350589.180 → 1796350589.192` 对应 `4473/4501`，两条 SIGABRT 的线程名均为 `a3-event-reader`。窗口内另有其他 PID 的 destroyed-mutex 行，未归入这两次崩溃。没有匹配的 debuggerd 调用栈或 Build ID；可见的 12 月 4 日 tombstone 头部没有这两组 PID/时间。找到的旧普通隔离 APK 哈希是修正后的 `1932a08a…`，未找到首次崩溃的 `6dc6bd39…`。脱敏报告 `/private/tmp/aggregate-a4-historical-stack.vi89c0_f/filtered-native-stacks.json` SHA-256 `bdcbc06b0418283eae5c4444fe05a4a99f4aef6993ebe2886515ee3049cea605`。

更新 crash audit。对于已经通过包归属过滤、但没有 debuggerd 栈的 libc fatal-signal 行，输出信号、时间、与日志发出者一致的 PID/TID、以及白名单线程名。不会凭进程短名将未知事件归于测试包，也不输出原始日志正文。61 项 Python runner 测试通过，覆盖真实格式的截断进程名、已归属 PID 和不一致的线程编号。历史 SIGABRT 的具体 mutex 所属及销毁调用仍未确认。本轮没有安装、启动应用或清除设备日志。

### 2026-12-08 · 已安装隔离 CLI 的执行时间

将等待 11 秒后输出并退出的封存命令经 RuntimePort 在 4 KiB 真机运行。旧代码共用诊断探针的 10 秒 Binder 等待上限，实际返回 `outcomeUnknown`。修正后已安装命令使用现有本机 CLI 的 60 秒执行预算，诊断探针仍为 10 秒。达到等待上限时先释放 Worker 绑定，再收取流和诊断。没有终态回执时仍按结果未知呈现。

同一个 `--run-device --scenario isolated-cli` 场景得到预期失败与修正后通过，后者也通过取消、后续调用和标记窗口崩溃审计。失败日志 `/private/tmp/aggregate-a4-cli-budget-red.5a0mTA/runner.log`，通过日志 `/private/tmp/aggregate-a4-cli-budget-green.U1NTyL/runner.log`。通过 APK SHA-256 `db3f5fa00f5f107564cee9c64be98459f8ba82a3314dde3167179e6a24b61655`。61 项 runner Python 测试和定向 Dart 分析通过，测试包已卸载且桌面恢复。此次真机测试覆盖超过原上限的正常结束，未专门等满 60 秒触发新上限。正式 Release、16 KiB 真机和历史崩溃根因仍待验收。

补验 60 秒上限。在同一封存包中启动一个有 95 秒备用退出时间的已安装命令，等就绪后只观察 Binder，不调用取消。4 KiB 真机在 60,373 ms 收到 PID 7529 的 Binder 死亡通知；测试应用 PID 6030 仍运行时，设备进程表已无 7529。原调用报告 `outcomeUnknown`，随后同一连接成功再执行，既有主动取消和正常长命令回归也通过。测试观察时限仅可在隔离 Debug 入口调整。

受保护的 `--run-device --scenario isolated-cli` 退出 0，完成标记和标记窗口崩溃审计通过。APK SHA-256 `8bd28a705e67f37e6ad7ca47b99af7013faace5e48ba00a65d52c0db9db08d81`。证据目录 `/private/tmp/aggregate-a4-cli-deadline.zNzmUC`，包括 `runner.log` 与 `deadline-pid-observation.log`。61 项 Python runner 测试、Dart 定向分析通过。测试包已清理，HONOR Launcher 在前台。

### 2026-12-08 · 普通包名 Release 候选的已安装 npm CLI 实测

用 `86b3bde` 产出的普通包名 AAB 测试签名四片（APKS SHA-256 `6d4d66f546adf44f02ee81af374cce16cb8fda8d49c754aba247b59b410b8dcb`），在 LGE-AN10、4 KiB 页上通过真实设置界面从 registry 安装无运行依赖的 `sleep-ms@2.0.1`，保存 `sleepms` 连接。宿主核对固定 tarball 的 SHA-512 SRI `sha512-XLTZv4jCHkBIltkAHHjVjBYZyM8s0AMOthD9OWjItArkiAupsXrUXpiYMRMWbiYLu/JHvU+ga+ZzDRjMGps2VA==`。未改包文件或注入执行脚本。

- 参数 `["11000"]` 在产品界面显示退出 0、耗时 11262 ms。首次自动读取时系统键盘遮挡结果区，收起键盘后读取成功。
- 参数 `["95000"]` 时没有发取消。复验通过进程表观察到独立 Worker PID 20240，在提交后约 63,017 ms（含宿主交互、启动及轮询开销）已消失，界面显示结果待确认。
- 后续参数 `["50"]` 先出现“确认重新执行”；按实际“仍然执行”按钮后，新命令退出 0、耗时 272 ms。首次尝试脚本寻找初次授权按钮而停止并清理，复验按二次确认流程通过。

两轮均先检查 user 0 无 Aggregate 包，安装回读四片哈希与留存一致，完成后移除测试包并恢复 HONOR Launcher。复验的 crash buffer 时间范围内，按候选包名及观察到的应用/超时 Worker PID 筛查未见匹配致命记录；该筛查不替代标记窗口全量审计。证据目录 `/private/tmp/aggregate-product-runtime-refresh.0rcsfvhz`，包括 `npm-full-deadline-recheck.log`、`ui-delay-11s-result.xml`、`release-retry-95-result.xml` 与 `release-retry-50-result.xml`。验证范围为测试签名普通候选、4 KiB 系统及此 npm 包，正式签名、16 KiB 和历史 SIGABRT 根因仍开放。

### 2026-12-08 · 普通候选主动取消与 npm 连接生命周期

同一普通包名 Release 测试签名四片，在 LGE-AN10 4 KiB 上重新全新安装，四片哈希回读一致。通过产品界面安装固定版 `sleep-ms@2.0.1` 并保存连接。提交 30 秒命令后确认独立 Worker PID 23940 存在，点击界面“取消”后约 2515 ms（含界面操作和轮询）设备进程表已无该 PID。界面显示结果待确认。后续 50 ms 命令经二次确认执行成功，退出 0、耗时 282 ms。记录的 crash buffer 时间范围内，按包名及观察到的 PID 筛查未见匹配致命记录。

保留连接时，连接设置页显示使用该 npm 包的具体连接，XML 中“移除已安装包”的 `enabled=false`。删除测试连接后，连接列表显示为空。再次打开已安装 npm CLI 设置，包显示无引用，确认移除后包列表为空，手动刷新仍为空。随后卸载本次测试应用并确认 HONOR Launcher 恢复。此步骤验收 UI 防误删及刷新后的 RuntimePort 包清单，没有直接检查应用私有目录释放的字节数。

日志 `/private/tmp/aggregate-product-runtime-refresh.0rcsfvhz/npm-user-cancel.log` 及同目录的 `release-cancel-result.xml`、`release-package-referenced.xml`、`release-deleted-connection.xml`、`release-package-remove-confirm.xml` 与 `release-package-removed-refreshed.xml` 保留本轮证据。正式发布证书、16 KiB 设备与历史崩溃根因仍开放。

### 2026-12-09 · 普通 Release 独立 Worker 的未捕获异常

对照设备保留的旧事件与 `/private/tmp/aggregate-worker-vm-entry.3F0fvb`，确认 12 月 8 日 19:09:11 的 PID 14695/TID 14712 属于已记录的旧 Worker 探针：`TriggerUncaughtException → node::Exit → libc exit → ART Mutex::~Mutex`。该事件与 12 月 4 日的 `a3-event-reader` SIGABRT 分开。

在 `e4aadbc` 普通包名 Release 的测试签名四片上，用同证书 instrumentation 经私有 Binder 注入固定脚本。4 KiB 真机逐片回读匹配，应用 UID 11410、Worker UID 99044，Worker PID 21844、Node 26.14.0。脚本输出标记后异步抛出未捕获异常，Binder 返回退出码 1，预定后续输出未执行。Instrumentation 成功；前后 crash buffer 未有新增匹配目标包记录，两临时包已卸载，桌面恢复。日志 `/private/tmp/aggregate-release-worker-uncaught.ZYJXwz/probe.log`，SHA-256 `5b9229231ca05ad8eae49a3574a591c7d0a27bbda536dd6ffe8e928f689eaa5e`；探针 APK SHA-256 `7c9f0c66b92d65fd490420f47ed79c89bbb585d7e1f862ba43c493972fce3d02`。这补足普通 Release 固定脚本的回执证据，未验证 npm 包的异常 stderr、12 月 4 日历史根因或正式签名。

### 2026-12-09 · 已安装隔离 CLI 的未捕获异常诊断

给既有封存 CommonJS 测试入口增加异步抛错，走 AndroidRuntimePort 的正常运行与结果块路径。旧版本在 LGE-AN10 4 KiB 保留了异常前 stdout 并返回退出码 1，但无 stderr，新增断言先失败。独立快照加载器现在通过 Node 的 `uncaughtExceptionMonitor` 补充一条 stderr 诊断，消息截取最多 512 个 UTF-16 代码单元，去掉内嵌换行；保留已安装脚本自有异常处理器和 Node 正常退出语义。结果仍经原有输出限制与脱敏路径返回。

同一 `--run-device --scenario isolated-cli` 复跑通过，结果块含预期 stderr 和退出码 1，原 stdout 保留。取消、60 秒 Worker 回收和既有 registry/MCP 场景仍通过，完成标记及标记窗口崩溃审计通过，测试包已卸载，桌面恢复。失败 APK SHA-256 `efd2bfad9c2ffc92cedcdced0d311bf37622c23eef11d8f4fca44ebb1ea4f1cf`，通过 APK SHA-256 `106417bcebd491d328faa0adfb19eda4238941df8fdad25b4791f0d2c7f5bb3c`。证据目录 `/private/tmp/aggregate-a4-cli-diagnostic.sU2KTi/`。16 项 Node 宿主测试和 Dart 定向分析通过。新的诊断验证覆盖隔离 Debug 预置封存入口，普通 Release 尚未重建，历史 SIGABRT 根因仍开放。

### 2026-12-09 · 普通 Release 候选的 CLI 异常诊断复验

用 `fc29fa2` 和固定 Node 输入重建普通包名 Release。未签名 APK SHA-256 `604fc0e3633ae1d3d0df621c95ecb714575380149e2c1b3a6cb7c816b4235062`，未签名 AAB SHA-256 `3d364cdb215aace015807be1b68538ff70cb45e4c34980ce0d23d2f3d31c2163`。Bundletool 验证与 `PAGE_ALIGNMENT_16K` 通过，四个测试签名分包与 APK/AAB 的 1788 项内容匹配，16 KiB 静态对齐通过。包内加载器与源码逐字节一致，SHA-256 `abf9e32897f930123f4809d9b6dd66b7c6610b7645705a2ec306f5faaa6df399`。

LGE-AN10 4 KiB 上四个分包逐片回读匹配。同证书 instrumentation 从目标包读取实际加载器资产，前置一个固定的封存 CommonJS 样本，通过独立 Worker 的私有 Binder 执行。PID 31563、独立 UID 99081，与应用 UID 11414 不同；返回异常前 stdout、退出 1 及 `Uncaught CLI exception: release CLI diagnostic fixture`，没有执行预定后续输出。Instrumentation 退出成功。崩溃缓冲区比对未见新增目标包记录，系统事件记录该 PID 在解绑后因 `isolated not needed` 清理。卸载时命令会话另有一条未带时间/PID 的 FORTIFY 输出，未在同期设备过滤日志找到对应记录，无法归属，也不据此宣称整个清理过程无崩溃。测试包均已卸载，手机回到桌面。

证据目录 `/private/tmp/aggregate-release-cli-diagnostic.E6Hr0K/`。分包对照报告 SHA-256 `b7281074de1d201914c451a6b49de9adf301e76df4ddbaa393b7935c58f3f8f6`；`probe/probe.log` SHA-256 `46178b621a1ce34aa114206e6e384226faceb23f2fa395c734748ef26f4094cb`。本轮覆盖普通候选包内加载器和私有 Binder；该普通候选的产品 UI 诊断、正式签名、16 KiB 真机与历史崩溃根因仍待验收。

同一 `fc29fa2` 普通 Release 测试签名四片，通过产品设置从 npm registry 实际安装 `json5@2.2.3` 并保存 `json5` 命令。宿主单独核对 registry 归档 50,318 字节、SHA-512 SRI `sha512-XmOWe7eyHYH14cLdVPoyg+GOH3rYX++KpzrylJwSW98t3Nk+U8XOl8FWKOgwtzdb8lXGf6zYwDUzeHMWfxasyg==`。未修改已装包或注入脚本。向命令传入预先确认不存在的固定文件，实际运行失败，结果区向下滚动后显示退出码 1 和该文件的 `Uncaught CLI exception: ENOENT` stderr。首次只查首屏读到「运行失败」，复跑滚动后补齐文本断言。确认运行后的 crash buffer 窗口内无新增精确包名匹配记录，脚本退出 0，卸载测试包并恢复桌面。

`/private/tmp/aggregate-release-cli-diagnostic.E6Hr0K/` 保留 `json5-diagnostic.log`、`diagnostic-result.xml` 与 screenshot `diagnostic-result.png`。该轮补足当前 4 KiB 普通候选的产品 UI 证据，未覆盖正式签名或历史 12 月 4 日崩溃根因。

### 2026-12-09 · 新版普通候选 npm 移除保护复验

在 LGE-AN10 4 KiB 设备上安装 98904b9 归档的 `ba6f047` 普通候选测试签名四分包，安装回读与已归档报告一致。产品页面实际安装 `sleep-ms@2.0.1` 并保存本机 CLI 连接；已安装包设置显示引用信息且移除按钮禁用。删除测试连接后，包显示无引用、移除按钮可用。二次确认后移除，主动刷新仍为空，测试连接按钮禁用。测试包已卸载，Launcher 前台，目标包标记窗口崩溃审计通过。

首轮在“连接”页遇到两个同名“添加连接”，脚本停止并清理，未完成移除步骤。复验选择顶部入口，退出 0。首轮日志 `/private/tmp/aggregate-a7-current-npm-remove.Zk5Mfg/check.log`，通过日志 `/private/tmp/aggregate-a7-current-npm-remove-recheck.5WMBIh/check.log` SHA-256 `c88fc06ab53e31d3e4e9723225553419e42be475c2b07506d13069fdaa3c8f37`；同目录保存了引用、确认及刷新后的 XML。未执行 CLI 或测量实际释放空间。

### 2026-12-09 · 新版普通候选 json5 CLI 真机复验

在 LGE-AN10 4 KiB 现场使用 98904b9 归档的同一普通候选四分包，签名、包名、回读哈希一致。通过产品 UI 从 registry 安装 json5@2.2.3 并保存连接。执行 --version 得到版本 2.2.3 和退出码 0；传入预先确认不存在的固定文件，显示运行失败、ENOENT 和退出码 1。标记窗口无目标包崩溃记录，卸载测试包并确认 Launcher 前台。

从仓库根以 ALLOW_DEVICE_TEST=1、PYTHONDONTWRITEBYTECODE=1、PYTHONPATH=app/tool 运行 python3 -u /private/tmp/aggregate-a4-current-json5.QCWBf8/product-npm-cli.py，退出 0。日志 /private/tmp/aggregate-a4-current-json5.QCWBf8/check.log，SHA-256 1f6d0f99926f2c10c8fa022c1fbe41ca3ae2ef6057200061b30ab46e93a1e21a。同目录留存两次运行结果 XML 与截图。范围仅为该候选及固定 npm CLI，历史 SIGABRT、正式签名、16 KiB 和其他包兼容尚未关闭。

### 2026-12-09 · 新版普通候选本机 npm MCP 冷启动复验

用 98904b9 归档的普通候选测试签名四分包，在 LGE-AN10 4 KiB 实际安装并回读一致。产品界面从 registry 安装 Everything Server、完成本机 stdio MCP 握手并保存连接。强停应用再冷启动，未重装 npm 包已恢复工具；前后均观察到独立于应用 UID 的 Worker（PID 7884 与 8179）。Echo 返回固定文本，读取 architecture.md 得到目标 URI、text/markdown 及 Everything Server 标题。标记窗口崩溃审计通过，测试包卸载并恢复 Launcher。

在仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONDONTWRITEBYTECODE=1、PYTHONPATH=app/tool，运行 `python3 -u /private/tmp/aggregate-a4-current-npm-mcp.ns4UKy/product-npm-mcp.py`，退出 0。日志 `check.log` SHA-256 `0a52f9f6e6df6b479bc213a660d5a2720bf8b387425b836ee7b97096f4dc2712`，同目录留存 Echo 与资源截图。范围限指定包、文本资源、测试签名和 4 KiB。

### 2026-12-09 · 历史原生崩溃符号化前置核对

离线复核历史脱敏报告，crash 和 all 两份记录的过滤后回溯均为空，仍无法识别 destroyed mutex 的所有者。用 NDK r30 的 `llvm-readelf -n` 检查留存的当前普通候选 APK/AAB 和既有隔离 Release APK。三份容器各有 10 个 arm64 ELF，均有 8 个 GNU Build ID；普通 APK 与 AAB 的逐库摘要和 Build ID 一致。三个包内 `libnode.so` 的 SHA-256 均为 `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5`，与固定构建输入逐字节一致，输入和包内库都未声明 GNU Build ID。另一未声明 Build ID 的库为 `libflutter_pty2.so`。

当前候选的 `libaggregate_node_probe.so` 有 Build ID `bfa8d3af04a56206729667cc5adae20e256126f1`。将来若该候选发生崩溃，应按准确容器及库 SHA-256 留存 `libnode.so` 和对应符号输入，同时记录报告中的模块、相对 PC、PID/TID、请求及代次。当前制品的摘要不能反推历史崩溃二进制，历史 SIGABRT 仍开放。清单 `/private/tmp/aggregate-native-build-id.Cewf2u/build-id-inventory.json` SHA-256 `2308136f1a42efc63d2f0006d7e66afcc547b42a49caa1c7324341c0e529a52f`。本轮未操作设备。

### 2026-12-09 · 严格隔离本机终端拒绝路径

使用 RuntimePort 公开接口构造已就绪、能走独立 UID 单次执行的本机 npm CLI。断言能力不显示交互入口，直接请求打开终端也不会调用 Worker。旧拒绝提示未告知可单次运行；新提示指向运行页。stdio 与运行页两个测试文件共 24 项通过，定向 analyze 通过。日志 `/private/tmp/aggregate-a4-pty-policy-green.log`。此改动不增加 PTY 支持，本轮无构建或设备操作。

Android 运行页在确认目标为本机 CLI 且无交互终端时，直接提示仍可点「运行」执行单次命令。新增手机布局 Widget 用例，断言提示存在、终端按钮隐藏、确认单次执行后仅派发一次且未打开终端。运行页与 stdio 共 25 项测试、定向 analyze 通过，日志 `/private/tmp/aggregate-a7-single-run-hint.log`。尚未重建或实机验证此界面改动。

以 `8dd16f8` 重建 arm64 严格隔离普通候选 APK/AAB，1788 项载荷对照、AAB 清单及 16 KiB 配置、ELF/ZIP 检查和四分包测试签名通过。APK SHA-256 `7cf8384ad3aa12b9ec4a46f61dec11bf4213014a4e34eeac4317c93034fa5f13`，AAB `9167abc26e3af629a0e3245c268801c8acd72da37f1e854da3c1a0715faeeff8`，分包报告 `4c31506a02bae57afcf9e4233cde3eb9d988ba856c3ad4dae16d5b82278a7068`。

LGE-AN10 现场 4 KiB，四片安装回读一致。产品 UI 实装 json5@2.2.3，运行页显示单次运行提示且未提供交互终端按钮；确认执行 `--version` 后显示 2.2.3 与退出码 0。标记窗口崩溃审计通过，卸载测试包并确认桌面恢复。验证日志 `/private/tmp/aggregate-a4-single-run-release.MG9gxb/check.log` SHA-256 `3115f7fb5358167b01ccac359f45c7202a854bb607d1f073528b0f826016880f`，同目录提示截图 `cli-single-run-hint.png` SHA-256 `e8fae66e8e71695a0a94f5a2ac90c359aa9f280cceb30481b5c910ea1e4968b6`。此轮只复验本机 CLI 提示和所测命令，独立 UID PTY 与正式发布门槛仍待验收。

### 2026-12-09 · 普通候选独立 UID 本机 MCP 带参数提示

使用 c35d75b 的普通包名严格隔离四分包在 LGE-AN10 4 KiB 真机验收。产品 UI 实装 Everything Server 2.4.1，通过 stdio 握手，观察到独立 Worker PID 23348，App PID 21383。预览 Arguments Prompt 时，填写必填城市 Hangzhou 和可选州 Zhejiang，结果页显示「运行成功」及包含两值的预期提示文本。四分包设备回读一致，目标包标记窗口崩溃审计通过，测试包卸载后桌面前台。

首次定位匹配到搜索框与提示条目，脚本退出并清理；第二次打开正确表单，但因空输入框的 UIAutomator 转储没有输出字段标签而未通过脚本等待。按两项 EditText 及预览操作定位后复验通过，退出 0。这些转储不足以判断 TalkBack 行为。首两次日志分别位于 `/private/tmp/aggregate-a4-local-prompt.L6T9J8/check.log` 和 `/private/tmp/aggregate-a4-local-prompt-recheck.bmw17Q/check.log`；通过日志 `/private/tmp/aggregate-a4-local-prompt-fields.0HljFF/check.log` SHA-256 `cc07c4dff1c6cedfa469ff029c568b85debf1c7c4d5bfd8b426d0561abc83255`。同目录保存表单、结果和截图。验证范围限指定包的本机参数化提示。

针对前述 UIAutomator 转储缺少字段名的观察，新增 Android Widget 回归，确认 SchemaForm 的两个输入节点均有编辑语义，且字段名称存在于 Flutter 语义标签或提示中。产品代码未变。SchemaForm 与运行页共 19 项通过，定向分析通过，日志 `/private/tmp/aggregate-a7-prompt-semantics.log`。未测实体设备上的 TalkBack 播报。

### 2026-12-09 · npm 清理回执绑定回归

通过公开 RuntimePort 接口复验重启后待清理的已移除包。原生夹具首次返回成功但安装 ID 不匹配，运行时拒绝该回执并保留待处理项与逐字节相同的 journal；重试收到正确 ID 后才清除提示。43 项 RuntimePort 与 journal 回归及定向 analyze 通过，日志 `/private/tmp/aggregate-a4-npm-cleanup-receipt.log`。现有产品逻辑已满足断言，本轮只补测试，无设备操作或真实文件删除。

### 2026-12-09 · Android 15 独立进程 PTY 平台边界

固定到 AOSP `android-15.0.0_r1`。应用隔离服务由 `seapp_contexts` 分入 `isolated_app`，普通第三方应用的策略通过 `create_pty(untrusted_app_all)` 为自身从端赋予专用类型和打开权限。通用策略允许域搜索 devpts 目录及操作 ptmx 主端；通用应用域对默认 devpts 字符设备的规则含 getattr/read/write/ioctl，但不含 open。核对的隔离进程策略没有对应的 `create_pty` 声明。[普通应用政策](https://android.googlesource.com/platform/system/sepolicy/+/android-15.0.0_r1/private/untrusted_app_all.te) · [隔离应用政策](https://android.googlesource.com/platform/system/sepolicy/+/android-15.0.0_r1/private/isolated_app.te) · [应用域规则](https://android.googlesource.com/platform/system/sepolicy/+/android-15.0.0_r1/private/app.te) · [域通用规则](https://android.googlesource.com/platform/system/sepolicy/+/android-15.0.0_r1/private/domain.te) · [宏与进程标签规则](https://android.googlesource.com/platform/system/sepolicy/+/android-15.0.0_r1/public/te_macros) · [seapp_contexts](https://android.googlesource.com/platform/system/sepolicy/+/android-15.0.0_r1/private/seapp_contexts)。

这与留存 LGE-AN10 日志中主端成功、从端所有者与独立 UID 一致且 mode 0600、open 返回 EACCES 的现象一致。设备日志没有记录命中的 AVC 或完整厂商策略，不能据此定位具体生效规则。跨 Binder 传递从端失败也继续作为单独的设备观察。严格候选继续提供独立 UID 单次 CLI 与普通管道 stdio，交互终端保持未支持。本轮只读上游源码和留存日志，未访问设备或改变隔离策略。

### 2026-12-09 · 本机交互终端架构评估

当前 Android RuntimePort 已提供会话打开、输入输出、尺寸更新、中断和关闭接口。若支持第二种终端实现，连接、参数校验、输出上限与退出确认继续留在同一接口之后。能力查询仅在目标连接确实能建立对应隔离级别的会话时才公开终端入口。独立 UID 单次执行及 MCP 管道走既有接口，与终端生命周期分别验证。

| 路线 | 本机 TTY 与隔离 | 当前判断 |
| --- | --- | --- |
| 单 APK 的 `isolatedProcess` | 隔离进程无应用自身权限。现有设备从端打开与传递均未成立。 | 保留现有严格行为。普通管道可支持 stdio，无法提供真实 TTY、尺寸更新及前台进程组语义。 |
| 单 APK 内同 UID 终端进程 | 已有非严格实现能用实际 PTY，与 Aggregate 分享应用权限及私有数据访问边界。 | 仅适用于现有允许同 UID 的构建。严格构建不得自动回退。 |
| 单独安装的最小权限终端 APK | Android 给予不同应用独立 UID。受控命令在终端 APK 的常规应用域创建自己的 PTY，主应用只通过受保护的绑定接口传递已批准的输入和接收输出。 | 概念可行性待验证。它更换了部署和信任模型，需接受第二 APK、双包升级与签名策略，不能直接计入当前单包严格目标。 |

若产品选择允许第二 APK，最小纵切以固定随包脚本验证 PTY，终端 APK 不申请网络、共享存储或运行时权限。绑定需签名权限并核对预期应用身份与会话所有者；不共享 UID、数据目录或凭据。固定场景须检查真实 TTY、回显、尺寸更新、退出状态和关闭回收，另验证错误签名、其他调用方与重复关闭。实际 npm 入口、数据导入范围和发行来源仍需单独设计并验收。现阶段只完成架构核对，未实现或安装第二 APK。

平台依据：[Android 应用沙箱](https://source.android.com/docs/security/app-sandbox) · [Service 的 isolatedProcess 和 permission](https://developer.android.com/guide/topics/manifest/service-element) · [签名权限](https://developer.android.com/guide/topics/manifest/permission-element)。

### 2026-12-09 · 24425ac 普通候选本机 npm MCP 真机复验

使用 A8 页首哈希绑定的 `24425ac` 普通包名 arm64 严格隔离候选四片。安装前确认 LGE-AN10、4096 字节页、用户 0、桌面前台和同名包不存在。未使用覆盖安装。逐片测试签名及设备回读哈希匹配。产品页面实际安装 `@modelcontextprotocol/server-everything@2.4.1`，经 stdio 握手发现功能并保存。强停冷启动后无需重装即可恢复目录。应用 PID/Worker PID 从 11606/13929 变为 14078/14188，两次 Worker UID 均与应用不同。

重启后产品页面显示运行成功及 `Echo: 24425ac-npm-mcp-4k`。读取资源得到 `demo://resource/static/document/architecture.md`、`text/markdown` 和 Everything Server 标题。标记窗口目标包崩溃审计通过，runner 退出 0，卸载本轮安装的包并确认 Launcher 前台。首轮脚本将页大小字符串用整数比较，安装前退出，修正类型后复跑。

命令在仓库根执行 `ALLOW_DEVICE_TEST=1 PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=app/tool python3 -u /private/tmp/aggregate-24425ac-npm-mcp.q4ivf4/product-npm-mcp.py`，ADB 在 PATH。日志 `check.log` SHA-256 `08a969bd4dbfe0dc1e9f42d623657a14323b7aa62674c863cafc29f1e1d45148`，runner SHA-256 `1aa95e2f25a12a4a6245c508706733f55fd11bdf0ba3304598cb4750b9d3824d`。同目录保留脚本、首轮日志、结果 XML 与截图。结论限该测试签名候选和指定包，通用 npm 兼容、普通 CLI 复验、生产 Host、信号诊断、正式签名和 16 KiB 实机均不由本轮覆盖。

### 2026-12-09 · 24425ac 普通候选本机 npm CLI 退出复验

使用 A8 页首哈希绑定的 `24425ac` 普通包名严格隔离候选四片。LGE-AN10 实测页大小 4096，用户 0，Launcher 前台，同名普通包不存在。无覆盖安装，测试证书和设备端逐片 SHA-256 回读匹配，MainActivity 冷启动 1859 ms。

产品界面从 npm registry 安装 `json5@2.2.3` 并保存本机 CLI 连接。执行 `--version` 显示版本 2.2.3 和退出码 0。向同一连接传入预先确认不存在的 `/aggregate-a4-fixture-missing-42d1.json5`，界面显示运行失败、ENOENT 和退出码 1。标记窗口目标包崩溃审计通过，运行器退出 0。卸载本轮安装包后另行核对用户 0 下无 Aggregate 包，Launcher 前台。范围限该包、两个 CLI 调用及 4 KiB 测试签名候选。

在仓库根以 `ALLOW_DEVICE_TEST=1 PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=app/tool python3 -u /private/tmp/aggregate-24425ac-npm-cli.TMTsLL/product-npm-cli.py` 运行，ADB 在 PATH。日志 SHA-256 `cd7ec370ebaf00a9de1a67361110a87c7f8d371f25196d90e46baea95bee9b87`，runner SHA-256 `b8101937573f8b125684564f0b1d0c7c2f94e83586d699556b626759e207b303`。同目录留存两次结果 XML 和截图。历史 SIGABRT、独立 Worker 信号诊断、正式签名与 16 KiB 真机保持开放。

### 2026-12-09 · 24425ac 普通候选 npm 包引用与移除保护

使用 A8 页首哈希绑定的 `24425ac` 普通 arm64 严格隔离候选四片。预检确认 LGE-AN10 实体 4 KiB、用户 0、Launcher 前台、同名包不存在，四片校验固定测试证书并无覆盖安装，设备回读哈希一致。

产品 UI 安装 `sleep-ms@2.0.1` 并保存本机 CLI 连接。存在引用时，移除按钮语义状态为禁用。删除本轮创建的连接后，包显示无引用，移除按钮启用。二次确认移除后刷新列表，空状态保留且测试连接按钮禁用。目标包标记窗口崩溃审计通过，runner 退出 0。卸载本轮安装包后另行确认用户 0 无 Aggregate 包、Launcher 前台。本轮未执行 CLI 或测量释放空间。

运行 `ALLOW_DEVICE_TEST=1 PYTHONDONTWRITEBYTECODE=1 python3 -u /private/tmp/aggregate-24425ac-npm-remove.1Z2j4f/check.py`，工作目录为仓库根，ADB 在 PATH。日志 SHA-256 `e65f70c58d41094b64f1181e5b1154df261b047499f77a0d5dae7f0d1361b334`，脚本 SHA-256 `792ad70caa6c16b11dcbc3d7f022c3e1a07a188589086945c97c182ec10533e3`。同目录保留引用、移除确认和刷新状态 XML。
