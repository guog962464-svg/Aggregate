# A3.6：Node 26.14.0 V8 生成输出的候选重放树字节复核

日期：2026-12-02。对已存在的隔离 `candidate-config/node_base` 重放树做只读哈希复核；本轮没有重新构建。目标是确认重放树中的 V8 generated-source 字节是否与固定 Node 26.14.0 来源映射一致，并记录映射/许可证据边界。

## 字节核验

- 候选为 Node `v26.14.0`，源码归档 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`，arm64-v8a/API 24/NDK `30.0.16248370`。检查树为 `/private/tmp/aggregate-node26.14.0-candidate-config-replay-2026-12-02/node-v26.14.0`；此前的独立重放记录报告 `node_base`/`libnode_base.a` 目标构建成功，本补充只读取已有文件。
- 从候选树读取并重新计算 V8 的 506 个 generated-source 文件 SHA-256，506/506 与 [generated-source map](android-a3-node26.14.0-generated-source-map.json) 一致，无缺失或哈希不匹配。按 action 分布为 Torque 495、Inspector protocol 7、regexp special case 1、postmortem metadata 1、mksnapshot 2。
- 506 条输出路径均以 archive ordinal 与 object path 唯一匹配 [static-link object map](android-a3-node26.14.0-static-link-objects.jsonl)；源文件 SHA 与对象映射一致，506/506 个归档 member payload 与对象字节相同。路径匹配不使用 member basename 单独定位。
- 同时复核五个 V8 generator actions 的 347 个唯一声明输入：343/343 source-tree 文件与 manifest 相符；4 个 generated-build 输入中 3 个相符。唯一差异是 `build/out/Release/mksnapshot`：map 记录 SHA-256 `5de278c8cde1dddfde0fecf8afc634aed6cb91d40651bae43751d633fffa2e90`，候选重放树中的对应 executable 为 `2544241b23b335e32aedca6bedbea6715926769a63ee09ecf5c8adabf4b9a07d`。本次未确定差异原因；尽管该差异存在，重放树中的 `snapshot.cc` 与 `embedded.S` 输出字节仍分别匹配来源映射记录。
- 重放树中的 `tools/v8_gypfiles/v8.gyp` 和 `deps/v8/src/torque/implementation-visitor.cc` 哈希与前述 Torque 映射基线一致；245/245 个 Torque `.tq` 输入也与映射记录相符。

## 与独立 Torque 全输出复放记录交叉核验

- generated-source map 中 Torque action 0751d8039097e72e4238 的 1,245 条声明输出路径，在去除 build/ 前缀后与 Torque 输出 JSONL 的 1,245 条路径集合完全相等；无缺失、额外或重复路径。所有行均绑定同一 action ID，manifest 中 match=true。
- 该记录指向独立的 fresh 输出树 /private/tmp/aggregate-node26.14.0-generators-2026-12-01/node-v26.14.0/out/Release/obj/torque-replay-2026-12-02/gen/torque-generated 和候选比较树。当前只读复核两树均有 1,245 个文件，fresh 输出逐个匹配 freshReplaySha256，候选文件逐个匹配 baselineSha256；fresh torque executable SHA-256 与重建证据记录一致。generated-source map 中的 495 个 V8 Torque 输出路径全部包含于该 manifest，495/495 哈希与 fresh replay 列一致。
- 边界：上面这一节本身是对既存 replay 记录和输出文件的只读交叉核验；其历史 torque-full-replay-2026-12-02.log 为零字节，没有命令输出或退出码。本轮随后另在新建且执行前不存在的输出目录中重跑 Torque action，退出码为 0，结果见下节和 JSON 的 freshEmptyOutputRun。该 macOS host action replay 仍不等于原始 Linux release 构建复现或正式 build attestation。

## 新建空目录重跑 Torque action

- 使用 fresh host executable SHA-256 8a4d4a3e24a906c30ca31d94fb8bf91a7eab2a01df74e7ffcb08c80275df4417 在新的 isolated output root 执行 recorded Torque action。执行前 torque-generated 输出目录不存在；动作退出码为 0，耗时约 2.082 秒，stdout/stderr 均为空。
- generated-source map 中的 1,245 条声明路径与新输出目录的 1,245 个文件路径集合完全相等；1,245/1,245 新生成文件哈希与记录的候选 baseline 一致。逐文件新运行 SHA 与 baseline 保存在 [fresh empty-output replay JSONL](android-a3-node26.14.0-torque-fresh-empty-replay-2026-12-02.jsonl)，命令模板、退出码、空目录前置条件及树级计数保存在 [replay summary JSON](android-a3-node26.14.0-torque-fresh-empty-replay-2026-12-02.json)。
- generated-source map 中 495 个 V8 Torque generated-source path 均出现在新 manifest，495/495 哈希与本次输出一致。该结果加强了固定候选 Torque 输出的可复现性，但仅覆盖 macOS arm64 host generator 对 Android-target 输入的动作复放；不证明原始 Linux release 生成器、环境或 build attestation，也不证明生成输出独占来源、许可适用性或法律批准。
- 2026-12-03 对 Torque action 的新鲜生成树做只读输入/Makefile 交叉核验：246/246 个声明输入哈希匹配（245 个 `.tq` 源文件及 1 个 fresh `torque` 可执行文件）；候选基准 `run_torque.target.mk` 的文件 SHA-256 与 map 完全一致，action 命令模板也逐字节匹配。重新 configure 的 fresh 树 Makefile SHA-256 不同；其 action 命令仅在 8 个互不依赖的 `mkdir -p` 参数排序上有差异，排序后命令完全一致；两份 Makefile 声明的 1,245 个输出路径集合都与 map 相同。该结果不声称 Makefile 文件整体字节复现。详情见 [structured replay cross-check JSON](android-a3-node26.14.0-v8-generated-output-replay-hash-followup.json) 和 [fresh Torque summary](android-a3-node26.14.0-torque-fresh-empty-replay-2026-12-02.json)；各自 SHA-256 为 `181540a7030c834b2cd356698a3c679d58f580194e337efd852954fc4df60976` 和 `5c0ce8734e20633bfdab8a11c9d4cc5889cb8098bc64ff46fd57b925a5c4ad16`。

## Inspector Protocol 与 postmortem action 空目录复放

- 使用记录中的 Python 3.15.2 和 action command template，在新建的 macOS arm64 临时树分别重放 V8 Inspector Protocol 与 postmortem metadata actions。99/99 个声明输入路径哈希匹配 generated-source map inventory；postmortem 输入 instance-types.h 来自前述 fresh Torque replay，哈希匹配对应声明输入。两个 action 进程退出码均为 0。
- 两个 action 的 19 条声明输出路径全部生成且与候选 baseline 哈希一致；其中 7 个 Inspector Protocol generated-source 和 1 个 debug-support.cc 共 8/8 与 generated-source map 相符。逐文件记录见 [protocol/postmortem replay JSONL](android-a3-node26.14.0-v8-protocol-postmortem-fresh-replay-2026-12-02.jsonl)，执行摘要见[JSON](android-a3-node26.14.0-v8-protocol-postmortem-fresh-replay-2026-12-02.json)。
- Inspector Protocol 的 Jinja FileSystemBytecodeCache 在声明输出树下生成了 12 个额外的 __jinja2_*.cache 文件；这些是未声明缓存副作用，摘要 JSON 保留其路径与哈希，未混入 19 条声明输出比较。
- 这两项为 macOS host action replay，不是原始 Linux release 构建或正式 attestation；全路径/字节吻合不证明独占源码贡献、许可适用性、NOTICE 闭包或法律批准。

## 证据解释与许可状态

这次观察加强了“当前隔离候选重放树实际包含与固定来源映射相同的 506 个 V8 generated-source 字节”的证据。它没有证明原始 Linux release build 使用相同的输入、host generator 二进制、命令或环境，也没有逐项确认成功的 `node_base` 目标调用中每个 action 是新执行还是复用了 up-to-date 输出。`mksnapshot` generated-build 输入的哈希差异进一步要求保留这一限制；本次不将原因推断为路径差异或其他既有解释。

路径范围仍为：490 个 Torque 输入到两个主要 C++ 输出路径的确定性关联，以及 16 个其余输出的 action-scope 关联。字节相等不证明任何输出的独占源码贡献或许可证适用性；V8 六个 archive 的 SPDX/license/NOTICE 与法律复核仍未闭合。此记录不修改 CycloneDX、不分配 SPDX、不构成法律审查或分发批准，A3.6/A4.7、Node/npm/CLI 产品 gate 继续开放。

## 结构化证据与操作范围

- [重放输出哈希 JSON](android-a3-node26.14.0-v8-generated-output-replay-hash-followup.json) 保存 506 个输出 SHA、对应 archive/object 记录及 347 个 action 输入核验结果。基线 SHA-256：generated-source map `29c6ebcc13210d64a64724be1b697d869982ace79fb39cdb7f954b121e92383e`；static-link objects `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`；Torque 逐输入映射 `9a4924be44c45fd6615d1a685525548c47f113eb864262bf7e6458e416cea16e`；剩余 action-scope 映射 `3c9deb282177c164b7da60facc8a415e2dfabb1260eb9451552cb83e37569bf0`。
- 本轮只在本机读取候选重放树、清单和既有构建日志，并计算 SHA-256；没有运行构建或测试，没有操作设备/ADB、Host、LAN、UI、Keychain 或 Keystore。
