# A3.6 nghttp2 直接源码与编译输入范围补核

基线采用固定 Node v26.14.0 arm64-v8a/API 24 候选构建树、Node 源码 tar、静态链接对象清单、compile-input inventory 和原始 linker map。此记录只说明可核对的源码范围与对象映射，不是完整 SPDX、NOTICE 适用结论或法律批准；未构建或运行测试。

## 固定构建证据

- 固定 Node `v26.14.0` 源 tar SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。`libnghttp2.a` 在候选树中的 SHA-256 为 `57b2064830fac9b0f3ea8428e1f5f6b4dfb3daf9bfe8893099618bfc18fc6adc`，清单记录 26 个 member；静态对象 JSONL SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`，compile-input inventory SHA-256 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`。
- 26/26 对象和 `.o.d` 哈希匹配两份 inventory；26 个 thin-archive payload 均与对应对象字节相同。逐对象 depfile 有 272 条 `deps/nghttp2/**` 路径引用、55 个唯一输入；55/55 哈希匹配 compile-input inventory、候选树及固定 Node tar。输入闭包仅指 `-MMD` 收集的组件内路径，系统头文件不在其中。
- 原始 map SHA-256 为 `191743b8111c001610a8372356eaf82ddef1c2f9a529fdddd1cabcaeeef28722`。26 个 member label 均唯一，逐对象 section 行数与清单相同，共 62 条。map 和 archive payload 说明这些归档对象有对应链接输入记录；不映射具体源代码行到最终机器码。

## MIT 文本与归属范围

- Node 树 `deps/nghttp2/COPYING` SHA-256 为 `6b94f3abc1aabd0c72a7c7d92a77f79dda7c8a0cb3df839a97890b4116a2de2a`，标题为 MIT License。26 个 archive 直接 C 源均含 MIT grant；55 个唯一编译输入中，54 个源/头的许可 grant 正文在忽略 C 注释格式后与该 COPYING 正文一致，未发现 SPDX 标识。唯一没有 MIT 头的输入为生成的 `lib/includes/config.h`，其生成来源/许可归属不由本次文件头检查决定。
- `sfparse.c` 与 `sfparse.h` 的 MIT grant 正文与根 COPYING 同文，但各自增加 `sfparse contributors`、`nghttp3 contributors` 与 `nghttp2 contributors` 版权行。归档/发布资产应保留适用的完整归属；本项没有裁定根 COPYING 是否足以履行整个归档的通知义务。
- 扫描到的组件根许可命名文件为 `deps/nghttp2/COPYING`。依赖输入虽支持 MIT 源码范围候选，但不闭合生成输入、系统头、所有包内许可条款、最终分发通知或完整组件 SPDX。

## 待闭合

whole-component SPDX、精确上游/生成 provenance、system/generated input 完整闭包、NOTICE 适用与产品交付、最终 DSO 保留范围和法律复核仍开放；CycloneDX 未改，A3.6 不关闭。逐对象/逐路径机器证据见 [JSON](android-a3-node26.14.0-nghttp2-source-scope-followup-2026-12-03.json)，SHA-256 `2d368c60f05b3bbc412130b736ff493d7cbd6f6887db0262247fddd81fb14b71`。本轮仅读取既有候选产物并生成报告；未 build/test、触碰设备/ADB、Host/LAN、Keychain/Keystore 或 UI。
