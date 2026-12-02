# A3.6：Node 26.14.0 V8 生成许可路径补核

日期：2026-12-02。范围仅为一个已出现在候选静态链接映射中的 Torque 生成路径：`typed-array-sort.tq`；它不同于既有 `third_party/v8/builtins/array-sort.tq` TimSort 路径。

## 结论

证据把 Node `v26.14.0` 候选中的 `deps/v8/src/builtins/typed-array-sort.tq`，连接到 Torque action `run_torque_action` 的同 stem 输出 `typed-array-sort-tq-csa.cc`，再连接到候选链接图中的 `libv8_initializers.a(typed-array-sort-tq-csa.o)`。源文件的 V8 BSD-style 头标指向 V8 根 `LICENSE`。这只形成该单一路径的来源和许可文本观察；action 是多输入/多输出，缺少逐输入到逐输出的独立 provenance 证明，因此不据此分配 SPDX，也不关闭 V8 或 A3.6 许可门槛。

## 精确证据

- **固定候选：**官方 [Node `v26.14.0` 发布/tag 页面](https://github.com/nodejs/node/releases/tag/v26.14.0)指向 commit `193c052e408b17c35a6c867858c16bcdfe89f5da`。生成来源清单记录 Node 源码归档 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`、arm64-v8a/API 24/NDK `30.0.16248370`、未剥离 `libnode.so` SHA-256 `5400c783147db73b59a2ed392a82d472a8ae36cedaf8f5e3c5751c72d6b692f8`、APK SHA-256 `2395fa325a06dc390f1b75deef45f1a7d0698e041f7ecf895bf58afccefe7bb7`，以及 link map SHA-256 `191743b8111c001610a8372356eaf82ddef1c2f9a529fdddd1cabcaeeef28722`。
- **输入与许可文件：**`deps/v8/src/builtins/typed-array-sort.tq` 为 6,392 bytes，SHA-256 `b55beb385d91b212f9aca5bfac375612ed84d33afde54b22f8f20c641dfde66b`；首部声明 V8 project authors 版权，并称其受 BSD-style license 管辖、条款见 `LICENSE`。最近的许可文件 `deps/v8/LICENSE` 为 3,093 bytes，SHA-256 `6ab33af8774a0f396ee3aeeb761e3229057682d6f9fa7f572e390c2cb3a6e509`；正文说明其适用于非外部维护的 V8 部分，并含 BSD 三条件及免责声明。固定 tag 中的[源文件](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/src/builtins/typed-array-sort.tq)和[V8 根许可文本](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/LICENSE)与本机 Node 源码归档对应路径一致。
- **Action：**来源映射记录 action ID `0751d8039097e72e4238`，名称 `run_torque_action`，makefile `out/tools/v8_gypfiles/run_torque.target.mk` SHA-256 `519c54fff76ca9a8095478151e5f2e9343ce4dd94be5adbc28bc7fa2260e3124`，command-template SHA-256 `1718aa2157ce2c8136e29f89b235ec16886cd566a54e48e3135d89a976defbfc`。action 声明 Torque 可执行文件 `build/out/Release/torque`（SHA-256 `8a4d4a3e24a906c30ca31d94fb8bf91a7eab2a01df74e7ffcb08c80275df4417`）及 `typed-array-sort.tq` 为输入；输出包含 `build/out/Release/obj/gen/torque-generated/src/builtins/typed-array-sort-tq-csa.cc`，大小 59,793 bytes、SHA-256 `de7eaa5ae9c40c11ed9f7dc07cc7e2861bffce9ca0da41d422950ed65e78376b`。Node tag 的[`v8.gyp`](https://github.com/nodejs/node/blob/v26.14.0/tools/v8_gypfiles/v8.gyp)（本地源码 SHA-256 `db3439be58ec278283952c473a097659c071fd8dea0d47bd1ec3f834c548ffa3`）将 `run_torque_action` 输入定义为 Torque 工具和 `torque_files`，并将 `torque_outputs_csa_cc` 纳入输出；其 source list 从 [`deps/v8/BUILD.gn`](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/BUILD.gn)（本地源码 SHA-256 `24acc61121905599dd64dceba6eb5e518107cfc76d9d9cffea9875190273848e`）提取，包含 `src/builtins/typed-array-sort.tq`。
- **静态链接落点：**对象清单记录 `libv8_initializers.a` member ordinal `194`、`typed-array-sort-tq-csa.o`，object SHA-256 `ed9bce5b8e894ad03c147c7e7bd200ee5595fdf2de8701d356d54ca0c6cba7d5`，source SHA 与上述生成输出相同；归档 member payload 与对象字节相同，且 link map 对该 member label 记录 22 条输出段行。对象清单内该来源标记为 `v8`。
- **生成器标记：**该 action 运行的 Torque 二进制已按 hash 识别；上游 `deps/v8/src/torque/torque.cc`（SHA-256 `6139e63dc6725b054e5f79fe7068babb0a6c053bfc52ae6d019bf6f31f26499d`）具有相同的 V8 BSD-style 头标，[Node 固定 tag 源文件](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/src/torque/torque.cc)。这只是一个 generator 源文件的标记观察，不代表 Torque 二进制的完整编译/依赖许可闭包。

## 2026-12-03 最小输入重放尝试

- 以候选树内 `out/Release/torque`（SHA-256 `8a4d4a3e24a906c30ca31d94fb8bf91a7eab2a01df74e7ffcb08c80275df4417`）和现有 `typed-array-sort.tq` 执行器为基础，在独立 `/private/tmp` 输出目录尝试只传入 `src/builtins/typed-array-sort.tq`。Torque 以 `-6` 退出并报告 `cannot find "constexpr string"`，没有生成目标 C++ 文件。
- 第二次尝试在同一独立输出策略下增加 action 输入 `src/builtins/base.tq`，仍以 `-6` 退出，报告 `cannot find "HeapObject"`，也没有生成目标 C++ 文件。两次尝试都没有改候选源码树或本仓库生成产物。
- 这说明上述单输入与 `base.tq` 加目标输入两个子集不足以独立重放该输出；它不推翻既有完整 Torque action 的输出哈希证据，也不证明单个输入对输出的独立贡献。没有继续逐项补齐其余 action 输入，也没有声称 V8 许可路径已经闭合。
- 本次仅运行两条低优先级的离线生成器诊断，没有运行测试或触碰 Keychain、手机/ADB、Host、LAN、模拟器或 UI。

## 未闭合范围

Torque action 一次声明了大量输入和多个输出；同 stem、action 声明、哈希及对象映射支持该来源路径，但不能独立证明单个 `.tq` 输入对该单个 C++ 输出的完整贡献。候选证据也未递归映射 Torque 可执行文件的完整编译/链接输入闭包。既有 506 个 V8 生成源码范围仍需逐项处理；V8 组件保持 unresolved，不写入 CycloneDX SPDX，不声称 NOTICE/legal 闭包或法律批准。2026-12-02 的原静态追溯未运行构建或测试；2026-12-03 两次最小输入 Torque 诊断见上一节。本项没有运行测试，未访问设备、ADB、Host、LAN、UI 或 Keychain。

本记录仅依据以下既有证据文件，未改写它们：[generated-source map](android-a3-node26.14.0-generated-source-map.json)（SHA-256 `29c6ebcc13210d64a64724be1b697d869982ace79fb39cdb7f954b121e92383e`）、[static-link inventory](android-a3-node26.14.0-static-link-inventory.json)（`9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`）、[static-link objects](android-a3-node26.14.0-static-link-objects.jsonl)（`26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`）及 [V8 generated-license ancestry follow-up](android-a3-node26.14.0-v8-generated-license-ancestry-followup.json)。

**项目知识检索反馈（partly adopted）：**检索 Aggregate/A3.6/V8/Torque；采用 `/Users/guo/Projects/Codex/2026-12-01/aggregate/01a1c4f2-53d2-7c80-889d-ea988fc30461__daily-task.md:415-421` 中“action-level 关联不是逐输入到逐输出证明、V8 整体仍未解决”的边界；候选、对象映射、源文件和许可文本均在本轮按当前 checkout 重新核对。未从既有记录继承 SPDX 或法律结论。
