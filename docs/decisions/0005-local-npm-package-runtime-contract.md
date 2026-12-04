# ADR 0005：通过可选共享契约管理本地 npm CLI

状态：已接受，2026-12-04。

## 背景

ADR 0004 已确定 Android 手机本地 npm 与 CLI 是产品目标。现有 `RuntimePort` 提供连接、调用、运行事件和终端接口，但没有 npm 包安装、列出、删除或包 bin 身份；Android NodeProbe 则是独立 MethodChannel 实验，不能直接成为共享应用契约。连接配置目前将外部 executable 路径与连接参数分开保存。

## 决定

- 将 npm 包管理定义为可选的 `LocalNpmPackagePort` capability，不强迫现有 `RuntimePort` 实现和远程 Host 提供本地 npm 功能。
- 共享契约接收包名和精确语义版本；不接收 registry URL、tarball 路径、git spec、版本范围、脚本开关或文件系统路径。生命周期脚本、registry 信任与完整性验证仍由后续产品策略和运行时实现负责。
- 安装后的包使用 runtime 生成的不透明 `NpmPackageId` 标识；CLI/stdio MCP 连接通过 `NpmCliReference(packageId, bin)` 引用导出 bin。连接 JSON 不携带 package root、可执行文件路径或工作目录。
- npm install/remove 作为可观察、可取消的操作返回 handle 和有序事件；成功安装事件必须返回安装收据，失败事件必须携带结构化 RuntimeFailure。CLI/stdio MCP 连接复用既有 connection/capability/run/watch/cancel 与 terminal session 路径，不复制 RuntimePort 的运行事件 API。
- `NpmCliReference` 只能出现在 device-local CLI 或 stdio MCP 的 `ConnectionSpec` 中，不能与 executable、working directory、HTTP URL、manifest path 或 Host execution target 混用。
- 新字段为可选；旧 `ConnectionSpec` JSON 继续读取。当前平台不因定义此契约而自动获得 npm 能力，直到它实现 `LocalNpmPackagePort` 并贯通包存储、CLI 启动和 UI。

## 理由

独立 capability 能让 app 通过类型能力发现包管理，同时保持现有 Mac/Host runtime 兼容。opaque package ID 和 bin 名把底层 Node/npm 路径留在 runtime 内；连接仍复用现有 MCP/CLI 生命周期，减少新的执行通道和权限状态机。

## 后果与未决事项

- Android adapter 后续需实现 atomic staging/promotion、锁文件及 integrity policy、无批准脚本的安装策略、并发/取消、package/connection 删除关系、Service 崩溃后的 outcome 状态，以及对本机 CLI 和 stdio MCP 的持久化恢复。
- 当前接口限制首次实现为精确 semver 的 npm registry package；是否支持 tags、ranges、tarballs、Git、lifecycle scripts、native addons 或多个 registry，须单独评估并扩展契约。
- Node 来源/许可证/NOTICE、Play 动态代码策略、Node 26 + NDK r30 runtime、正式签名和 16 KB 页设备仍是发布门槛。此 ADR 不把 Debug NodeProbe 变成正式产品支持。
- `@music163/ncm-cli` 的真实登录、搜索、播放、TTY 和声音仍需独立验收。

## 考虑过的方案

1. **把 npm 方法加到 `RuntimePort`**：会让每个 Host、Mac、Preview 和 fake adapter 都暴露 Android 目前不支持的操作。
2. **只复用 `ConnectionSpec.executable`**：持久化绝对路径会泄漏 runtime 私有目录，并使升级后失效。
3. **把 NodeProbe MethodChannel 作为 app API**：会把 Android 通道和 Debug 实验模型泄漏进共享 UI，也无法表达正式 runtime 的包身份和恢复语义。
