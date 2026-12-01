# Node 26.14.0 Android 静态候选的许可证据核对

> **范围与结论：**核对本机 Node 26.14.0 源码树、NDK r30 与已记录的 package-only APK。28 个源码组件登记的证据文件均能在本机重算出清单中的哈希，并与 26.13.1 清单中同组件、同路径的证据哈希一致。这是文本证据的复用，不是对新二进制的许可闭包或法律批准。旧清单对这些源码组件的 `spdxExpression` 也均为空，因此没有可直接继承的最终表达式。

## 输入与方法

- [26.14.0 静态链接清单](android-a3-node26.14.0-static-link-inventory.json) SHA-256 `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`，绑定上游 Node 源码压缩包 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`、未剥离 DSO `5400c783147db73b59a2ed392a82d472a8ae36cedaf8f5e3c5751c72d6b692f8`、已剥离 DSO `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5` 与 APK `2395fa325a06dc390f1b75deef45f1a7d0698e041f7ecf895bf58afccefe7bb7`。源码入口为 [Node v26.14.0 官方源码树](https://github.com/nodejs/node/tree/v26.14.0)；本地源码归档与官方 checksum 内容一致，签名本地核验仍未完成。
- [26.13.1 静态链接清单](android-a3-node26.13.1-static-link-inventory.json) SHA-256 `044a3a7e333e87c86af3f981d6d7483aca8b933d0cbb7f2d078debe4e720959b` 用作文本证据对照，不用于替代 26.14.0 的链接关系或 APK 身份。
- 逐条按清单 `licenseEvidence` 的路径读取 26.14.0 源码树或 NDK `30.0.16248370` 并计算 SHA-256，共 38 条、35 个不同的路径及哈希组合；38/38 与清单相符。再按组件 ID 比较两个清单的有序路径/哈希列表，28/28 相同。路径与完整哈希见上述 26.14.0 清单，比较未检查所有源码文件的许可证头、包含头文件或生成器输入。

## 文本证据相同的组件

| 类别 | 组件 ID（与清单一致） | 本次复用范围 |
|---|---|---|
| Node 与其内置代码 | `node`, `nbytes`, `ncrypto`, `zlib` | 登记的根 LICENSE、nbytes LICENSE、zlib LICENSE 等文本哈希相同；ncrypto 仍为项目范围推断，见下文。 |
| V8 及相关代码 | `v8`, `abseil`, `highway`, `simdutf`, `v8_zlib`, `inspector_protocol` | 登记的 V8 许可文件及各组件 LICENSE 哈希相同；未复核整个头文件和来源闭包。 |
| 其余第三方源码 | `ada`, `brotli`, `cares`, `histogram`, `icu`, `libffi`, `llhttp`, `merve`, `nghttp2`, `openssl`, `simdjson`, `sqlite`, `uv`, `uvwasi`, `zstd` | 已登记的许可文件或 SQLite 源文件哈希相同；SQLite 两条是整份源文件哈希，不等同独立许可证文件。 |
| NDK 代码 | `ndk_compiler_rt`, `ndk_cpufeatures`, `ndk_libunwind` | NDK NOTICE 与登记的 cpufeatures 源文件哈希相同；归档成员许可适用范围仍需审查。 |

同名文本哈希一致不证明新增或变更的源文件均受该文本覆盖，也不证明该许可证及其版权声明已随新 APK 分发。本次没有向 CycloneDX 写入 SPDX 表达式。

## 需要单独保留的歧义

- **ncrypto：**[上游 README](https://github.com/nodejs/node/blob/v26.14.0/deps/ncrypto/README.md) 把它描述为从 Node.js 内部加密实现抽出的库；本地该 README SHA-256 `eac7f233d33572e73765164256a7c92c207099722d59bd32c0e5e3a82b0ce292`。目录未发现独立 LICENSE；清单引用 Node 根 `LICENSE`（SHA-256 `8e603aa87c70d36e497004f0dec63111511cb61b7d65ace12e10ea791599286c`）是基于项目范围的推断，不能据此认定所有相关代码的最终许可或通知义务。
- **compiler-rt / libunwind：**[26.14.0 NDK 源映射](android-a3-node26.14.0-ndk-runtime-source-map.json) SHA-256 `bf74143b72cc154349f4b6e1bdcf982352d508c06abdbbe5beb2dadca92ffd9b`。`libunwind.a` SHA-256 `bfbe474acf75b59fd2f19f0b7210588aa662410d5d8d0996812fe50e9e0143ab` 有 5 个保留成员标签，对应 5 个源文件；compiler-rt archive SHA-256 `7e900bcdd0bb6f05824fd7e96c9309ee9c47c22751a1b3c98242d1f4902e4632` 有 55 个保留成员标签，对应 16 个源文件。这两组保留成员的名称、源路径与源哈希集合均与 26.13.1 映射一致。映射来自归档标签和固定版本构建规则，未重建 NDK 对象。
- [此前 NDK 源码许可复核](android-a3-node26.13.1-ndk-license-research.md) 对上述同一组 21 个保留源文件记录了 `Apache-2.0 WITH LLVM-exception` 文件头；NDK toolchain NOTICE 对 compiler-rt，以及固定 Android LLVM revision 的 [libunwind LICENSE](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/libunwind/LICENSE.TXT) 对 libunwind，另记有 NCSA/MIT 组件级说明。两类证据的适用范围和二进制分发所需表达式仍待法务核对，不把文件头直接提升为整个归档的最终表达式。
- **cpufeatures：**已登记的 NDK `cpu-features.c` 哈希 `1b8a88eb7d3a5437d17e12475539398d3e1c5eef13d85941679841254af0a8f5`；其头部明确要求二进制分发时在文档或其他随附材料中保留指定声明。候选所需完整通知材料及范围仍须审查。

## APK 和交付边界

重新计算该临时 APK 的 SHA-256 与清单一致；枚举 ZIP 条目时没有 `assets/` 条目，也没有路径名含 `license`、`notice` 或 `copyright` 的条目。因此本次无法在该 APK 中找到这些许可文本或通知资产；按名称枚举不证明其他文件的内容。该 APK 用于打包静态验证，无产品入口。现有 [CycloneDX](android-a3-node26.14.0-packaging-only-static-link.cdx.json) 的 composition 仍为 incomplete，不能将历史 26.13.1 APK 的 NOTICE 打包结果转移到它。

后续需逐项审查源码与头文件/生成器闭包、明确适用表达式与通知交付，核对 NDK 和 Node 各组件的实际分发材料，并完成法律复核。正式构建证明、产品集成和签名、该 DSO 的 4 KB 设备运行及 16 KB 真机运行仍未完成；A3.6 与产品 npm/CLI 门槛保持开放。本次未操作手机、Host 或钥匙串。

## 2026-12-01 编译输入中的 SPDX 标记观察

- 以 [Node 26.14.0 compile-input inventory](android-a3-node26.14.0-compile-input-inventory.json) 绑定的 8,760 个唯一预处理输入为范围，逐文件重算哈希与尺寸后扫描完整文件中的字面 `SPDX-License-Identifier:` 行。8,760/8,760 输入哈希匹配，合计 222,114,997 bytes。
- 1,124 个文件包含标记，共 1,129 行：NDK package 966 个文件、Node source/generated 158 个文件。出现的表达式文本为 `Apache-2.0 WITH LLVM-exception`、`MIT`、`Apache-2.0`、`BSD-3-Clause` 和 `BSD-2-Clause`；逐行原文、输入路径、类别和 SHA-256 在 [SPDX header observations JSONL](android-a3-node26.14.0-spdx-header-observations.jsonl)，summary SHA-256 `b1c133051f174ff96bac59163cea0de210f7606eb025114daa984d40491ca186`，JSONL SHA-256 `5959f3649d2a4605472737bdc8857ed4a739f8cf1f6a28d60994e89c72db3a07`。
- 其余 7,636 个文件未发现该字面标记；这不表示其无许可文本，也不说明其受哪个组件 LICENSE 覆盖。该扫描没有把源文件 marker 推导成二进制 SPDX 表达式，也没有评估 NOTICE 义务、分发材料完整性或法律合规。详情和工具见 [SPDX marker scan summary](android-a3-node26.14.0-spdx-header-observations.json) 与 [generator](../tool/android/generate_node_spdx_header_observations.py)；定向单测 3/3 通过。
