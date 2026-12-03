# Node 26.14.0 Highway 源码许可范围补核

2026-12-03；仓库基线 `5fc4bd543a08e5046e864591c5cb29b212c0cd1f`。仅为 Android arm64 API 24 的既有静态链接候选整理源码范围工作候选；不是完整组件或最终二进制 SPDX/NOTICE 闭包，也不是法律批准。

## 来源与声明

固定 Node 源码包 [node-v26.14.0.tar.xz](https://nodejs.org/dist/v26.14.0/node-v26.14.0.tar.xz) 的本次 SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`，与既有签名清单记录一致；本次未重验签名。包内 [V8 DEPS:266-267](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/DEPS#L266-L267) 指向 Highway `84379d1c73de9681b54fbe1c035a23c7bd5d272d`，而 [README.chromium:6-10](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/highway/README.chromium#L6-L10) 的 `8295336dd70f1201d42c22ab5b0861de38cf8fbf` 和 Apache 声明是另一份元数据，不能将其 revision 视作实际源码版本。七个所列 `.cc` 和 `abort.h` 均与 DEPS revision 上游同路径字节一致；`abort.cc` 和 `abort.h` 均与 README.chromium revision 同路径不一致。以上是所核文件的版本证据，不证明整个目录均相同。README.chromium 的 `Local Modifications: None` 亦不能替代逐文件核对。

固定上游 [README:9](https://github.com/google/highway/blob/84379d1c73de9681b54fbe1c035a23c7bd5d272d/README.md#L9) 称 Highway 为 Apache 2 / BSD-3 双许可；同 revision 的 [LICENSE](https://github.com/google/highway/blob/84379d1c73de9681b54fbe1c035a23c7bd5d272d/LICENSE) 是 Apache 2.0 全文，[LICENSE-BSD3](https://github.com/google/highway/blob/84379d1c73de9681b54fbe1c035a23c7bd5d272d/LICENSE-BSD3) 是 Highway Project Authors 的 BSD 三条款全文。这是项目级声明和许可文本，并非独立第三方片段的证明。Node 包中 Highway 根 LICENSE 与上游 Apache 文件相同；上游 BSD 文本通过固定 revision 另行读取，不能声称 Node 包内也有该文件。上游 README 的项目级双许可声明加上完整文本，为下述双标记文件作为 `Apache-2.0 OR BSD-3-Clause` **源码工作候选**提供依据；不是从两个 SPDX 行本身推断 OR，也不构成最终授权判定。

[abort.cc:1-6](https://github.com/google/highway/blob/84379d1c73de9681b54fbe1c035a23c7bd5d272d/hwy/abort.cc#L1-L6) 声明 Google 和 Arm 版权及两个独立 SPDX 标记；[abort.h:1-9](https://github.com/google/highway/blob/84379d1c73de9681b54fbe1c035a23c7bd5d272d/hwy/abort.h#L1-L9) 声明 Arm 版权和同样两标记，并称为空兼容头。二者没有明示连接词，也没有将标记定位到独立片段；已审阅文件本身未给出 AND 或各自独立范围依据。项目级双许可支持 OR 的上述有限推断，仍需处理文件权利人、分发与任何其他片段范围。其余六个 `.cc` 的文件头明确 Apache-2.0 与 Apache 许可说明，故 `Apache-2.0` 是这些文件的保守工作候选；不据项目概述自动断言其 BSD 可选范围。依赖输入 `ops/arm_neon-inl.h`、`ops/generic_ops-inl.h`、`ops/set_macros-inl.h` 亦有两个 SPDX 行；前两者另有 Apache 许可说明，暂不把它们连同所有头文件归结为一个已审定表达式。代码中的算法或论文引用不单独证明代码复制或另有许可；未全面完成第三方片段核查。

## 静态映射与哈希

已有 [static-link inventory](android-a3-node26.14.0-static-link-inventory.json) SHA-256 `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`，记录 `libhighway.a` SHA-256 `df3e4ec6c7413fb4a09ccce1d3d8d279c841ce4ec63420db0fd13bdba05974e6`，7 个唯一 member，97 个 link-map output-section 行。此次重新散列 archive 与七个 object 均匹配 [object rows](android-a3-node26.14.0-static-link-objects.jsonl)（SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`）；原记录报告七个 member payload 与 object 字节一致，本次没有重新提取 thin archive payload。七条源文件均与 Node tar 成员、DEPS revision 上游源文件、各自 object 行记录的 SHA 一致：

| archive member | 源文件 SHA-256 |
| --- | --- |
| abort.o | `ba6ecab5b0e329b4d874151fca3126dd592ec011ca7aac7418686f00ec173ff0` |
| aligned_allocator.o | `e17dd30bee26274e78b634d73f79c73104bc32da9dc496042ae66d9674619ed5` |
| per_target.o | `ea0610df651c54dbea20442acbf89777ce0399b245cf56b2bb2ec201557b022e` |
| print.o | `e9fec87e5b4368c61959b49772affddaaccd57c2ebac4b9da3eeb3fac995b62d` |
| stats.o | `a1c4f26a75982899ad9a83fa57917655c46e2f6c10db8e63bdae3a994142545f` |
| targets.o | `0c33adce4b2637242c8762730276a8cad7717db87d9d8f2b0f9ced36aaec362a` |
| timer.o | `ad7016048d67ddd124ded6f7e5d334f0bbcfb66b580bd572dcb4d069a03ecdb2` |

七个 `.o.d` 哈希与 [compile input inventory](android-a3-node26.14.0-compile-input-inventory.json)（SHA-256 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`）各对象条目相符。对其 depfile 中 28 个 Highway 源码路径重新散列，均匹配输入 inventory 且与 tar 成员字节一致。`abort.o.d` 明列 `abort.cc`、`abort.h`、`base.h`、`detect_compiler_arch.h`、`highway_export.h`；`abort.h` SHA-256 `2d0f4f0b6e9390324efa4e45258adf3a19308936c15d9a30cd4d2bb46f19062b`。命令行记录于 [compile rows](android-a3-node26.14.0-compile-commands.jsonl)（SHA-256 `ea42f4a65e1c7577889bbc100ed6ef647de8424e148192f5b9c98f4b6c4aa094`），指定 NDK 30 clang++、`-MMD`、`-O2`、`-ffunction-sections` 与 `HWY_BROKEN_TARGETS=HWY_ALL_SVE`。depfile 表示编译依赖，不表示每一段参与预处理或最后保留机器码。`abort.cc:16-19,94-112` 存在 sanitizer、架构与 debug 条件分支；各分支实际生效情况未重放。工具链及生成输入的许可链未在本次闭合。

元数据/许可 SHA-256：Node tar 中 DEPS `51a6d11bf330221f4581dd8e3212d123d23dc728a7a15506e37a2c6a33d635a7`、README.chromium `18471659d77acf7e8a569f4b606d2c31d857a97c891afffba3221141be81c800`、LICENSE `43070e2d4e532684de521b885f385d0841030efa2b1a20bafb76133a5e1379c1` 均与本地固定树字节一致；固定上游 README `ccf3fa9d31f2f268e2ac290846cc338b2edf5246623229e21df320873b179efd`、LICENSE-BSD3 `d25e82e26acd42ca3ccc9993622631163425b869b9e16284226d534cff6470f2`。

## 复验与未闭合

可在固定树及仓库基线下复验：

```sh
shasum -a 256 /private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz
shasum -a 256 docs/android-a3-node26.14.0-static-link-objects.jsonl docs/android-a3-node26.14.0-compile-input-inventory.json
rg '"archive":"libhighway.a"' docs/android-a3-node26.14.0-static-link-objects.jsonl
rg '"archive":"libhighway.a"' docs/android-a3-node26.14.0-compile-commands.jsonl
# 对上表每个源文件，比较 tar、固定树和固定上游原始字节：
P=deps/v8/third_party/highway/src/hwy/abort.cc
T=/private/tmp/aggregate-node-26.14.0-static-2026-12-01
 tar -xOf "$T/node-v26.14.0.tar.xz" "node-v26.14.0/$P" | shasum -a 256
shasum -a 256 "$T/node-v26.14.0/$P"
curl -fsSL https://raw.githubusercontent.com/google/highway/84379d1c73de9681b54fbe1c035a23c7bd5d272d/hwy/abort.cc | shasum -a 256
```

link-map 的 section 行和 member 关联不证明每个文件的全部机器码在最终产物中保留；未做段到行级映射或完整片段审查。分发时实际选择、Apache NOTICE 的适用范围、BSD 版权与许可文本放置、文件到 NOTICE 的映射，以及完整工具链、头文件与生成输入闭包仍未证实。BOM 和其 license 字段未修改。未构建、测试、操作设备/ADB/Host/Keychain、提交或推送；报告在隔离快照中生成。知识检索采用项目既有候选表及 A3.6 note 的证据边界，针对固定版本差异补核，并未更新共享知识记录。

## 2026-12-03 V8-object header marker follow-up

The later full-target depfile scan found four V8 object depfiles referencing eleven Highway headers. Ten headers have literal SPDX markers; three contain both Apache-2.0 and BSD-3-Clause lines. Five c-ares API headers referenced by Node core objects also carry MIT markers. All 15 file hashes match the fixed cross-root, compile-input and SPDX-observation inventories. See [cross-root SPDX header intersection](android-a3-node26.14.0-cross-root-spdx-header-intersection-2026-12-03.md) and [JSON evidence](android-a3-node26.14.0-cross-root-spdx-header-intersection-2026-12-03.json), SHA-256 `8d4f753a8bff1fc916cd8da0b5e0ca5218bfee036b0040921002bbdd3bb0323a`.

The additional headers are compile-input paths, not proof of code copying or DSO retention. The separate marker lines do not choose an SPDX expression. Highway/c-ares source closure, NOTICE applicability and legal review remain open; no BOM field changed.
