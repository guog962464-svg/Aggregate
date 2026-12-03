# Node 26.14.0 simdutf 源码许可范围补核（工作候选）

基线：Aggregate `5fc4bd543a08e5046e864591c5cb29b212c0cd1f`，以 `git archive` 导出隔离快照；本报告是该快照唯一新增文件。目标为已有 Android arm64 API 24 静态构建的 simdutf 源码范围，不是完整组件、最终二进制 SPDX、NOTICE 完整性或法律批准。未重建、运行测试或操作设备。

## 固定输入和构建证据

- Node v26.14.0 本地源归档 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；分别从 tar 成员读字节并与构建树文件逐一比较，相同：

| `deps/v8/third_party/simdutf/` 文件 | SHA-256 |
|---|---|
| `LICENSE` | `fc8dbc04e03ad4efc08a647ffe7f995b811a95bc04c0e85a56d5277c6593fa5f` |
| `README.chromium` | `6473dd8c53339fc113f3c5de62a3a74b3b25fc222e986a1fe43daa49ccb2bb80` |
| `simdutf.cpp` | `0fba908670006a7e22d7a602e8cd348763502f3b95e5880f2a131e43ed5af0e2` |
| `simdutf.h` | `0ace8c5b81085678b586e12ca6a99a6ea65a707f007a1121ee54356ff1991359` |

[Node 固定版元数据](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/simdutf/README.chromium) 写明版本 7.7.0、revision `da645ece`、MIT 及使用单头文件发布物。[上游该 revision 页面](https://github.com/simdutf/simdutf/blob/da645ece412601e9d05d58a4f4764918ff6a34a0/README.md) 展开该短 revision 为 `da645ece412601e9d05d58a4f4764918ff6a34a0`。这不证明整个生成合并文件与上游发布物逐字一致；本次仅核下述对应片段。

- 对现存 target 归档用 NDK `llvm-ar t` 实查，只有一个 thin 成员，路径指向 `out/Release/obj.target/simdutf/deps/v8/third_party/simdutf/simdutf.o`。实算对象 SHA-256 `85efe7e1c38ef9bfd482268610a3d4038dd0093f8cae3ce76fc12c02328905fe`。基线 `android-a3-node26.14.0-static-link-objects.jsonl:2063` 绑定该对象与上述 `.cpp`，记录成员 payload 等于对象、链接 map 标签有 417 个输出段行；这不单独证明所有源段均保留到最终产物。
- 基线 `android-a3-node26.14.0-compile-commands.jsonl` 的该对象条目记录 API 24 NDK clang++、ARM64 Android、`-MMD`、对象及源哈希，命令哈希 `a92faf0bbca703adfe30c989e3883667d8acf2a813daf153438a022b674a385f`。实查 GYP 保存的 `.o.d` 哈希 `63de5e879d1fe6e38929f9bbfb741f11f569353cf903bc5ecb74a1d354bf93c2` 与侧车一致，依赖规则仅列 `.cpp` 和 `.h`；这是保存的命令加依赖规则，不是声称仍存在的 `.d.raw`。`-MMD` 不列系统头，不能当完整编译器输入闭包。
- 较宽的 `android-a3-node26.14.0-compile-input-inventory.json` 全局 dependencies 也列这两个文件及相同哈希；该全局集合包含其他对象的预处理依赖，不能据其存在推断属于 `simdutf.o`。直接归属以该对象 `.o.d` 为准，系统头和条件编译、最终保留情况另待查。

## 分段归属与条件候选

1. Node 所带 [LICENSE](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/simdutf/LICENSE) 是 simdutf 作者 MIT 文本；[上游固定 revision README 的 License 节](https://github.com/simdutf/simdutf/blob/da645ece412601e9d05d58a4f4764918ff6a34a0/README.md#license) 说明其代码可选 Apache-2.0 或 MIT，且上游有对应 [MIT](https://github.com/simdutf/simdutf/blob/da645ece412601e9d05d58a4f4764918ff6a34a0/LICENSE-MIT) 和 [Apache](https://github.com/simdutf/simdutf/blob/da645ece412601e9d05d58a4f4764918ff6a34a0/LICENSE-APACHE) 文本。`MIT OR Apache-2.0` 仅作为上游自有代码的选择线索；Node metadata 和本地 LICENSE 支持 MIT 工作路径，但不能由此推定已实际选择，也不能把选择覆盖第三方部分。
2. `simdutf.h:802-847` 在合并的 `include/simdutf/internal/isadetection.h` 边界中明确注明源自 PyTorch、经过大量修改，含版权、三条 BSD 风格条件和免责声明；[上游固定 revision 对应源文件](https://github.com/simdutf/simdutf/blob/da645ece412601e9d05d58a4f4764918ff6a34a0/include/simdutf/internal/isadetection.h) 同样有该文字。此段以 `BSD-3-Clause` 为工作候选；所引 PyTorch URL 使用浮动 `master`，原始文件版本、修改边界和具体被编译/保留的代码范围仍 unresolved。原文要求源码保留声明、二进制分发在文档或其他材料中复现声明、条件及免责声明；当前尚未映射到实际产品材料。
3. `simdutf.cpp:13145` 起的合并 `src/scalar/utf8.h` 中，`13151-13154` 在 `SIMDUTF_IMPLEMENTATION_FALLBACK || SIMDUTF_IMPLEMENTATION_RVV` 条件内标明 `validate` 基于 Google Fuchsia Apache 许可代码；[上游固定 revision 对应文件](https://github.com/simdutf/simdutf/blob/da645ece412601e9d05d58a4f4764918ff6a34a0/src/scalar/utf8.h) 同样标明。来源路径、Fuchsia revision、所指具体 Apache 版本和可能 NOTICE 尚未定位；不能仅凭此注释认定具体 Apache-2.0 授权文本、适用 NOTICE 或证明函数最终被保留。
4. `simdutf.cpp:21945-21975` 及 `31296, 36484, 39769, 43965, 46698, 52366, 55547, 59519, 66623` 附近的多个 Base64 片段列论文、RFC、Alfred Klomp 的源码仓库等参考文献。这些文字本身是参考线索，不证明复制或许可选择；原始代码来源与可能归属尚未逐项闭合。关键词检索覆盖两份合并文件的 copyright、license、permission、derived、adapted、第三方名称和 URL；未发现其他明确许可选择文字，不等于已证明不存在未标注来源。

如果进一步证实所列 simdutf 自有部分可任选且 BSD 来源部分适用，讨论范围可暂写为 `(MIT OR Apache-2.0) AND BSD-3-Clause`；若选择 MIT 分支，则是 `MIT AND BSD-3-Clause` 的条件工作假设。Fuchsia 代码及其他来源若适用且存在独立义务，需另行 AND 或按原始授权关系修订；不能先将其当成已解决的 OR 分支。这些均非整个组件或二进制的最终表达式。

## 待闭合与检索记录

- 定位 Fuchsia 原始文件和固定修订、许可/NOTICE，以及合并代码继承关系；检查构建宏、对象及最终链接保留范围。定位 PyTorch 原始固定版本；对 Base64 参考逐项判断是否有代码复制及对应归属。核对实际发布材料中的版权、条款和 NOTICE 映射，并由适当人员审查。上游自有代码许可选择也需由发行方确认。
- 已检索项目知识 catalog 的 A3.6 条目及同项目任务笔记，未见 simdutf 专门补核；部分采用基线 `android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md` 的 MIT、BSD 和 Fuchsia 线索，再对当前固定源、侧车与上游固定文件复核。该检索不证明其他项目或网络中没有相关记录。遵照隔离写入范围，本次不写共享 knowledge note/index，交由主任务合并记录。
- 未修改共享工作树、BOM、主线文档、Git index/refs；未提交、推送、构建、测试或操作设备、Host、Keychain。源归档签名及完整供应链验证沿用既有证据，本次未重复验证。
