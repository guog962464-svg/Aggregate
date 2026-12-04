# ADR 0004：Android 设备本地 npm 与 CLI 是目标能力

状态：已接受，2026-12-04；不代表当前产品已实现或具备发布资格。

用户再次明确 Android 的目标是在手机上本地使用 npm 包和 CLI，Mac Host 远程执行不能替代该目标。因此 Android 产品路线继续评估和实现设备本地 npm 安装与 CLI 执行；Flutter 负责界面和共享应用层，Node 运行时与原生通道作为平台实现边界。Mac Host 路径可作为独立能力保留。

本决定不指定最终 Node Android 构建、ABI、运行时版本、包信任策略或允许的 npm 生命周期脚本范围。现有 A4 `.integration` NodeProbe 仅为 Debug 可行性原型，不算普通 Android 产品支持。正式集成与发布仍须闭合 A3.6 来源/许可证/NOTICE、Node 26 + NDK r30 runtime 闭包、进程/权限隔离、动态代码发行策略、正式签名和 16 KB 页设备运行验证。`@music163/ncm-cli` 的登录、搜索、播放与声音链仍需单独验收。

ADR 0003 记录的 TTY、平台依赖、搜索命令、mpv 和真实业务链路失败证据仍有效；它们约束具体包和业务验收，不能再被解释为取消设备本地 npm/CLI 目标的决定。
