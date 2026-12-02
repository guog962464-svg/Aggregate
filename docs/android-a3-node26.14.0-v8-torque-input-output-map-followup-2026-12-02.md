# A3.6：Node 26.14.0 V8 Torque 输入到 C++ 输出路径映射

日期：2026-12-02。此补充把既有 `typed-array-sort.tq` 单路径记录扩展到固定候选中的全部 Torque `.tq` 输入，重点验证源输入和生成 C++ 输出的路径关联及其链接对象落点。

## 结果

- 固定候选为 Node `v26.14.0`、源码归档 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`、arm64-v8a/API 24/NDK `30.0.16248370`。本地候选源目录是归档解压树，没有 `.git` 元数据；身份依据是归档哈希、映射基线哈希和逐文件哈希，不将缺少 Git 元数据视为内容校验失败。
- 固定 action 为 `run_torque_action`，ID `0751d8039097e72e4238`。声明的 246 个输入包括 Torque 可执行文件和 245 个 `.tq` 文件，总共声明 1,245 个输出。候选 `v8.gyp` 与 `implementation-visitor.cc` 文件快照哈希分别为 `db3439be58ec278283952c473a097659c071fd8dea0d47bd1ec3f834c548ffa3` 和 `2c01f9da7442f3199b934d9794abd4edaaec4dcb3fdfc38714f8eeee9498dd50`。
- 对 245 个输入重新计算 SHA-256，均与 declared-input manifest 及记录的 Torque 输入哈希匹配。按候选 `v8.gyp` 的相对路径转换和 Torque writer 的 `-tq-csa.cc`/`-tq.cc` 写入规则，每个输入对应两条主要 C++ 输出路径，共 490 条唯一映射；490 条均是 action 声明的输出，且在 generated-source map 中有唯一对应项和 action ID `0751d8039097e72e4238`。
- 490 条生成源映射均在静态链接对象表中找到对应归档成员。对象表记录的源哈希与 generated-source map 一致，490/490 个归档 member payload 与对象字节相同。生成源和对象哈希来自已有映射/对象证据文件的交叉核对；本次没有重新生成这些源，也没有对当前解压树里的输出文件逐字节重算，因此不宣称一次干净构建或独立生成 attestation。
- 这组逐输入 C++ 路径覆盖 V8 506 个 generated-source 路径中的 490 个。其余 16 个路径里，5 个是 Torque 的共享输出：`class-verifiers.cc`、`enum-verifiers.cc`、`exported-macros-assembler.cc`、`factory.cc`、`objects-printer.cc`；另外 11 个来自其他生成器，本报告未逐项追溯。

## 输入头标记与许可边界

245 个 `.tq` 输入中，244 个头部含 V8 BSD-style 标记且最近的 `LICENSE` 是 `deps/v8/LICENSE`；一个输入 `deps/v8/third_party/v8/builtins/array-sort.tq` 含 Python Software Foundation 版权标记，最近的许可文本位于同目录 `LICENSE`，既有记录仅把 `Python-2.0` 作为待法务审查的文件范围候选。这些是输入文件观察，不自动确定生成输出或最终机器码的许可表达式。

官方 Node `v26.14.0` 的 [`v8.gyp`](https://github.com/nodejs/node/blob/v26.14.0/tools/v8_gypfiles/v8.gyp) 描述 Torque 输入与派生输出；[`ImplementationVisitor::GenerateImplementation`](https://raw.githubusercontent.com/nodejs/node/v26.14.0/deps/v8/src/torque/implementation-visitor.cc#L1712-L1743) 写出每个 `SourceId` 的 C++ 文件，并显示 CSA 生成过程还会插入其他 `SourceId` 的 required builtin headers。该规则支持输出路径映射，但不能证明输出内容仅由同名 `.tq` 文件贡献。action 同时消费 Torque 工具及全部 `.tq` 输入，工具自身的递归源码、构建输入与许可闭包也未完成。

因此本补充不为 V8 分配 SPDX，不宣称 NOTICE 闭包、法律审查或分发批准；六个 V8 archive 和 A3.6 许可 gate 继续 unresolved。CycloneDX 未修改，仍为 70 个组件、42 个依赖节点、0 个 component `licenses`，`composition=incomplete`；A4.7 与 Node/npm/CLI 产品 gate 也保持开放。

## 证据与核验

- [结构化逐输入/输出映射](android-a3-node26.14.0-v8-torque-input-output-map-followup.json)：记录 245 个输入、490 个输出及对象路径。其依据为 [generated-source map](android-a3-node26.14.0-generated-source-map.json) SHA-256 `29c6ebcc13210d64a64724be1b697d869982ace79fb39cdb7f954b121e92383e`、[static-link object map](android-a3-node26.14.0-static-link-objects.jsonl) SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`，以及 V8 generated-license ancestry JSON SHA-256 `ae00951d74a95c428c9c38b4bdf7be714fea61129cbf15d3b689df380ef2f79e`。
- 核验重算 245 个本地 Torque 输入哈希；复核 action 的 246 个输入和 1,245 个输出声明；逐项对比 490 个预期输出路径、generated-source map action/hash、静态对象行及 member-payload 相等标记，全部通过。未对生成输出重新构建或重哈希。
- 本轮仅作本地文件/JSON/静态映射核验与文档更新；未运行测试或构建，未访问 Keychain、设备/ADB、Host、LAN 或 UI。
