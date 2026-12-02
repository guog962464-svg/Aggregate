# A3.6：Node 26.14.0 V8 剩余生成输出的 action-scope 映射

日期：2026-12-02。此补充检查 Torque 245 个输入到 490 个主要 C++ 输出路径映射以外的 16 个已链接 V8 generated-source 路径。结论限定为“路径属于哪个生成 action 及其链接对象”，不把多输入 action 伪装成逐源文件 provenance。

## 核验结果

V8 的 506 个 generated-source 路径中，前一份补充已对 490 个建立逐 `.tq` 输入到两个主要 C++ 输出路径的确定性关联。其余 16 个路径逐一与 generated-source map、对应 generator action 的 `outputPaths` 及静态对象表交叉核对：16/16 在 action 输出中，16/16 有静态 archive object，16/16 的 archive member payload 与对象字节相同。

| action | 未纳入逐输入映射的链接输出 | action 输入 / 输出数 | 能确认的范围 |
| --- | ---: | ---: | --- |
| `protocol_generated_sources` | 7 | 14 / 18 | Inspector protocol 的 `js_protocol.pdl`、配置、生成器和模板共同参与；不能从 action 记录拆出每个 `.cpp` 的独占输入。 |
| `run_gen-regexp-special-case_action` | 1 | 1 / 1 | 可把输出连接到作为 action 输入的 `gen-regexp-special-case` 可执行文件；此记录不展开该工具的源码/构建输入。 |
| `run_torque_action` | 5 | 246 / 1,245 | 5 个共享输出由同一个 Torque action 声明；它同时接收 Torque 可执行文件和全部 245 个 `.tq` 文件。 |
| `gen-postmortem-metadata` | 1 | 85 / 1 | 一个输出对应多个 V8 头文件、生成的 `instance-types.h` 和生成脚本输入；不能拆分每个输入对输出的贡献。 |
| `run_mksnapshot` | 2 | 1 / 2 | `snapshot.cc` 与 `embedded.S` 连接到作为 action 输入的 `mksnapshot` 可执行文件；该工具自身的源码/链接输入闭包不在 action 记录中。 |

逐条输出路径、源哈希、action ID、archive ordinal、member/object path 和对象哈希见[结构化记录](android-a3-node26.14.0-v8-generated-action-scope-followup.json)。归档对象匹配使用 archive ordinal 与 object path；仅凭 `factory.o`、`objects-printer.o` 等 member basename 会与同一归档中的直接源码成员产生歧义。

## 边界与结论

- 这让 506 个已链接 V8 生成源码路径都具备 generated-source-map 和 action 级关联；其中 490 条为逐 Torque 输入到主要 C++ 输出路径映射，另外 16 条仍只到 action 级。action 输入/输出对应关系不能证明单个输入对单个输出的独占内容贡献。
- 生成源哈希、对象哈希和归档 payload 相等结果来自现有固定清单。本次没有重新执行生成器或对生成源文件做现场字节重算；也没有给 `gen-regexp-special-case`、`torque`、`mksnapshot` 等 host 工具建立完整编译来源/许可闭包。
- 因此本报告不分配 SPDX、不宣称 V8 许可或 NOTICE 闭包完整，也不构成法律审查或分发批准。六个 V8 archive 及 A3.6 许可 gate 继续 unresolved，CycloneDX 不变。

## 核验基线

- Node `v26.14.0`，源码归档 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`，arm64-v8a/API 24/NDK `30.0.16248370`。
- 基线为 [generated-source map](android-a3-node26.14.0-generated-source-map.json)、[static-link objects](android-a3-node26.14.0-static-link-objects.jsonl)、[V8 Torque 逐输入映射](android-a3-node26.14.0-v8-torque-input-output-map-followup.json)及 [V8 action-scope JSON](android-a3-node26.14.0-v8-generated-action-scope-followup.json)。该 JSON 固定并记录了各基线 SHA-256。
- 本轮只运行本地 JSON/清单交叉断言并更新文档；未运行构建或测试，未访问 Keychain、设备/ADB、Host、LAN 或 UI。
