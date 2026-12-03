# A3.6 Node 26.14.0 ada 源码许可范围补核

基线 `20329e0d64d0bfa83d15e96a9a555aed7edceba3`；只审计该次 Android arm64 构建的 `ada`，不作法律结论或最终 BOM 表达式。

## 结论

**原结论不变：仅可列出源码范围候选，组件完整表达式仍待定。** 对所核 Ada 自有源码与内嵌 expected 段，MIT 和 CC0-1.0 是两项并存的来源线索；如把这两段作为一个组合范围描述，`MIT AND CC0-1.0` 可作为仅覆盖这两项的工作假设，而不是整个组件已闭合的表达式。`OR` 意味同一范围许可可择一，现有两段文本未提供这样的选择依据。即便 AND 也不是二进制中保留代码或权利义务的判断。

`ada.cpp` 的压缩表来源已部分追到独立上游 `ada-url/idna`：Unicode 17.0.0 的 IDNA 映射表与 `ID_Start` / `ID_Continue` 输入可重生成与 Node 源码完全相同的 blob。其余规范化、双向文本和组合标记表仍没有在该生成流程中找到原始输入；uni-algo 引用也未证明代码复制。Unicode-3.0 是已追到的 Unicode 数据子集的来源许可线索，不是完整 Ada 表或组件的最终表达式；跨根编译输入、最终链接和 NOTICE 仍未闭合。

## 证据

- Node 固定源码归档 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz` SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；本地保存的发行清单可查同名条目，但本次未复验签名。直接解包流哈希分别匹配现有树：`ada.cpp` `1c722f8f5355d6bf2bf3601870684edc875aa8f56b4d4735440d96263dd0207c`、`ada.h` `0010b17b3ff489e13998e86d921b16e1643e370ee3276c584f1b0c4b72bdf628`、`LICENSE-MIT` `af0d7d2cef91fc243cf4ad98570b03d1f26f5e0227cad0f5f4a7376e2feb3160`。对应 Node 固定版本一手源：[cpp](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.cpp#L1-L3)、[header](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L1989-L2007)、[license](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/LICENSE-MIT#L1-L18)。
- NDK `llvm-ar t` 实测薄归档 `libada.a` 仅列一个实际路径 `out/Release/obj.target/ada/deps/ada/ada.o`；archive SHA-256 `27b19594b679baf9ec80c6aca8c2b1ec37b4f4619b7e4e4bc74c87eef80f3821`，实际对象 `78725afaaa934952b28be640da54bb3323164a35f473e7e2210031f446648e41`。项目对象侧车第 111 行记录源映射及链接 map 中该标签 196 行；编译输入清单 1970–1989 行记录 depfile 与 926 预处理依赖。原 depfile 命令行和第 3 行直接列 `ada.cpp` 和 `ada.h`，且 `ada.cpp:3` include `ada.h`；[ada.gyp:3,7–21](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.gyp#L3-L21) 指定该源和 simdutf 依赖。薄归档是引用对象，系统 `ar` 无法读取该格式；未以此声称头文件内容一定全部进入机器码。
- [Node ada.h:1989–2007,4499](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L1989-L2007) 的 amalgamated expected 段落标明作者与 CC0 dedication，版本宏为 1.1.0（2013–2015 行）。[ada v4.0.0 expected.h](https://github.com/ada-url/ada/blob/v4.0.0/include/ada/expected.h#L1-L19) 也保留对应声明；[tl::expected v1.1.0 头](https://github.com/TartanLlama/expected/blob/v1.1.0/include/tl/expected.hpp#L1-L17) 与 [COPYING](https://github.com/TartanLlama/expected/blob/v1.1.0/COPYING) 提供上游一手对照。这是声明和版本线索，未完成全段逐字节同一性及改动历史核验。
- [Node ada.h:11606–11616](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L11606-L11616) 标版本 4.0.0，[Ada v4.0.0 MIT 许可](https://github.com/ada-url/ada/blob/v4.0.0/LICENSE-MIT#L1-L18) 和 Node 所带文本对应。Node [更新脚本:43–55](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-ada.sh#L43-L55) 将 singleheader 与从 HEAD 获取的 MIT 文件分开下载；因此版本宏本身不是两份上游文件逐字节证明。
- 针对 `ada.cpp`、`ada.h` 和根许可搜索 copyright、license、public domain、SPDX、permission、derived/adapted 等词，明确许可文字命中为 MIT 根文本与 expected CC0；这不是来源完备性证明。`ada.cpp:377,664–665` 提到压缩 Unicode/IDNA 表，`5245–5256` 提到 uni-algo 布局及[固定上游文件](https://github.com/uni-algo/uni-algo/blob/c612968c5ed3ace39bde4c894c24286c5f2c7fe2/include/uni_algo/impl/impl_norm.h#L467)；`ada.h:6980–6982` 提及 Unicode 表。仅凭注释不能决定来源和许可归属。

## 复核方法与未完成门槛

在 Node 构建根执行 `shasum -a 256 node-v26.14.0.tar.xz node-v26.14.0/deps/ada/{ada.h,ada.cpp,LICENSE-MIT} node-v26.14.0/out/Release/obj.target/{deps/ada/libada.a,ada/deps/ada/ada.o}`；对三个源文件分别执行 `tar -xOf node-v26.14.0.tar.xz node-v26.14.0/deps/ada/<文件> | shasum -a 256`；以 NDK `toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-ar t` 查看薄归档，以 `rg -n` 检查 depfile 和上述许可/来源关键词。侧车 SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`，编译清单 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`。

仍需追清压缩 blob 中未由 Unicode 17 映射/标识符输入生成的规范化、Bidi/组合标记数据，以及 uni-algo 引用的实际关系和通知；还需闭合全部跨根依赖、构建配置、最终二进制/分发 NOTICE 并经法律复核。不修改 SPDX BOM，不对完整 Node DSO 或产品包作推断。

## retrieval_feedback

检索 `A3.6`、`ada`、`许可`、`license`；查看 Aggregate `2026-11-24/aggregate/01a1c4f2-53d2-7c80-889d-ea988fc30461__daily-task.md:15,25`（partly adopted：沿用来源许可闭包未完成的边界，具体组件结论以固定源码核验为准）。仓库 `docs/android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md:10` 和对象/编译输入侧车（partly adopted：复核对象与 expected 记录，新增 Unicode/uni-algo 待核线索）。本轮再核 Ada/IDNA 固定上游提交和 Unicode 17 原始数据（adopted：修正“生成脚本与输入未找到”的范围，限 IDNA 映射及标识符表；未将其扩成完整组件许可结论）。

## 2026-12-03 Unicode 数据与 uni-algo 追踪补充

- 对照 [Ada v4.0.0 官方发布资产](https://github.com/ada-url/ada/releases/tag/v4.0.0)：下载 `singleheader.zip` 在内存中计算 SHA-256 `d7fa5aea7b3805c91111231d1aaaeefc39ae20562a9f599e13c22471ee576b9f`，ZIP 内 `ada.cpp` / `ada.h` 的 SHA-256 分别是 `1c722f8f5355d6bf2bf3601870684edc875aa8f56b4d4735440d96263dd0207c` / `0010b17b3ff489e13998e86d921b16e1643e370ee3276c584f1b0c4b72bdf628`，与 Node tar 成员逐字节哈希一致。`ada.cpp:663–665` 标注 `src/table_blob.inc` 由 `scripts/pack_tables.py` 生成并称包含压缩 Unicode/IDNA 数据，`4898–4908` 使用 raw DEFLATE 解码并核 CRC；后续复现见下节。
- [Ada v4.0.0 标签](https://api.github.com/repos/ada-url/ada/git/ref/tags/v4.0.0) 指向 commit `b12a893a45809da8103bb4f1e2f6f5ee13f9100b`；该 Ada 仓库 tag 树没有生成脚本或原始 Unicode 数据。该观察只说明 Ada tag 树不含这些文件；后续在独立 `ada-url/idna` 仓库找到了相应映射/标识符生成脚本，详见下节，不能把生成历史范围扩大到其他表区段。
- Node [ada.h:6980–6983](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L6980-L6983) 的 Unicode 15 映射表 URL 是旧说明，不是此版本实际表数据的证据；发布单头中的生成映射表版本为 IDNA 17.0.0。精确的 Unicode 17 数据输入哈希和复现范围见下节。
- `ada.cpp:5245` 提到 uni-algo 布局，`5255–5266` 在链接之后定义 Hangul 常量；对照链接的 [uni-algo 固定提交 impl_norm.h:464–480](https://github.com/uni-algo/uni-algo/blob/c612968c5ed3ace39bde4c894c24286c5f2c7fe2/include/uni_algo/impl/impl_norm.h#L464-L480)，两者包含相同数值的 Hangul 基值与计数，名称、类型、组织方式不同；上游常量处于分解函数内，Ada 将常量放在不同函数之前。对上游 465–500 与 Ada 5255–5320 进行 `difflib.SequenceMatcher` 精确行比较，仅匹配单独空行或单行括号，没有连续多行精确匹配。这个有限窗口支持“存在算法/常量对应线索”，**不能证明全文件没有复制，也不能证明引用处复制了受许可保护的表达**；不据此加入 uni-algo 许可证。
- 复核方法：Python `urllib.request` 在内存读取 GitHub release API、ZIP、recursive tree、Unicode 数据和固定 uni-algo raw 文件；`hashlib.sha256`、`zipfile.ZipFile` 测资产字节，`difflib.SequenceMatcher(..., autojunk=False)` 比较所列行窗口。无需写下载文件。后来确认了 IDNA 映射/标识符表的上游脚本、固定版本数据文件并复现表 blob；规范化、Bidi/组合标记表的源输入、全部链接依赖和随包通知仍未闭合，完整组件表达式继续待定，BOM 不变。

## 2026-12-03 固定 uni-algo 上游许可标记复核

- 打开固定提交 `c612968c5ed3ace39bde4c894c24286c5f2c7fe2` 的 [`impl_norm.h`](https://github.com/uni-algo/uni-algo/blob/c612968c5ed3ace39bde4c894c24286c5f2c7fe2/include/uni_algo/impl/impl_norm.h#L1-L3)，文件头把其许可描述为 Public Domain 或 MIT，并指向同文件末尾的 notice。该页面只说明 uni-algo 上游文件自身的声明。
- Node `ada.cpp` 的链接文字和有限行比较未建立该上游实现被逐字复制进 Ada 的证据；该文件的常量对应与算法布局引用仍只是来源线索。因此不把该标记计入 Ada 组件 SPDX，也不据此改变根 MIT / 内嵌 expected CC0 的有限范围工作假设。
- 本次只核对固定上游文件头及已有本地比较结论；对 uni-algo 而言，复制/改写关系和 notice 的实际适用范围仍未闭合。IDNA mapping/identifier 输入已在下节部分追到；norm、Bidi/combining 数据仍未解决，Ada 完整组件表达式继续待定。

## 2026-12-03 IDNA 上游生成来源与表复现

- Ada 上游 [PR #1180 的合并提交](https://github.com/ada-url/ada/commit/790c4a4)说明它 vendor 了最新 `ada-url/idna` amalgamation；该 IDNA 上游 [PR #83](https://github.com/ada-url/idna/pull/83) 加入 DEFLATE 表和生成流程。固定 PR head `008c6f91d2488dd47aaf39e87b1dbfbf3c457487` 中的 `scripts/idna_table.py` 从 `https://www.unicode.org/Public/idna/latest/IdnaMappingTable.txt` 读映射数据并从文件头取版本；`scripts/derived_table.py` 固定读 Unicode 17.0.0 的 `DerivedCoreProperties.txt`，生成 `ID_Start` / `ID_Continue`。PR 说明映射/标识符生成器之后由 `scripts/pack_tables.py` 组合到压缩 blob。
- 固定官方输入本轮下载 SHA-256：Unicode [IdnaMappingTable 17.0.0](https://www.unicode.org/Public/17.0.0/idna/IdnaMappingTable.txt) `87f05505dc026fdb2bff16132bdc68a8014675836882a9a2b1844540ad3be382`；[DerivedCoreProperties 17.0.0](https://www.unicode.org/Public/17.0.0/ucd/DerivedCoreProperties.txt) `24c7fed1195c482faaefd5c1e7eb821c5ee1fb6de07ecdbaa64b56a99da22c08`。前者头部写 `Version: 17.0.0`；后者文件名/头部亦为 `17.0.0`。映射生成脚本使用可变的 `idna/latest` URL，固定表文件哈希因此是本轮复现锚点，不是其历史构建时留存的下载记录。
- 在隔离的 `ada-url/idna` PR head 快照中，以预下载文件运行 `idna_table.py --write` 和 `derived_table.py --write` 后，`src/table_blob.inc` SHA-256 为 `f2502ea0a07379c70c5c6a25187c4cc0c97e35c1fbd1cfba147bbc1d7dc7ed71`；Node tar 的 `ada.cpp` 行 664–4624 表 blob 片段及同一上游提交的 `src/table_blob.inc` 字节完全相同。Node 的 `ada.cpp`、`ada.h` 已在前述 Ada release asset 校验为逐字节匹配。这里对输入和输出做了固定版本复现，但不是从空白输入独立构建完整 blob。
- 边界：`pack_tables.py` 列出的 blob 同时含 Mapping、Norm、Identifier、Validity 段，并明确称 decomposition/CCC/composition、Bidi 和 combining 数据没有本仓库生成器、会从现有 blob 保留。因此这次确证只覆盖 Unicode IDNA mapping 和 ID_Start/ID_Continue 段；norm/Bidi/combining 的更早生成输入和许可仍未解决。压缩前 `normalization_tables.cpp` 写明其布局参考 uni-algo `data_norm.h`，但“reference”注释不证明复制关系。
- 两份 Unicode 17 输入文件头均标 Unicode, Inc. © 2025 并链接 Unicode 使用条款；Unicode [Terms of Use](https://www.unicode.org/copyright.html) 将 `/Public/` 下数据文件纳入 Unicode Data Files，并说明除特别另行注明外适用 Unicode License v3。故 `Unicode-3.0` 是这两类生成数据的来源许可候选线索；是否应作为 Ada 组件表达式的一部分、所需 NOTICE 如何随具体 Node 发行提供，仍交法律/发布审查决定。本次不修改 CycloneDX，不将候选扩展到整个表 blob 或整个 Ada 组件。

## 2026-12-03 compile depfile cross-root clarification

- Rechecked the actual ada.o dependency file from the fixed Node candidate tree. Its SHA-256 ec9116fbb6d3d36dfbfaeb91dabd777241f91ab554277910615575fa3cd32de7 matches the compile-input inventory. The recorded command defines ADA_USE_SIMDUTF=1, and the dependency rule lists ada.cpp, ada.h, and deps/v8/third_party/simdutf/simdutf.h. ada.cpp calls simdutf UTF conversion APIs; ada.gyp also declares the simdutf target dependency.
- NDK r30 llvm-ar lists one absolute-path member in libada.a. llvm-ar pP output byte-matches ada.o; archive SHA-256 is 27b19594b679baf9ec80c6aca8c2b1ec37b4f4619b7e4e4bc74c87eef80f3821, object SHA-256 is 78725afaaa934952b28be640da54bb3323164a35f473e7e2210031f446648e41. ada.cpp, ada.h, LICENSE-MIT, ada.gyp, and simdutf.h match their members in the fixed Node v26.14.0 tar.
- The exact simdutf.h SHA-256 is 0ace8c5b81085678b586e12ca6a99a6ea65a707f007a1121ee54356ff1991359; its embedded isadetection.h section carries a BSD three-condition notice/disclaimer. This confirms a compile-input/source-attribution edge, not that all header code is retained in ada.o or a final SPDX expression. Ada's Unicode/expected-source questions, complete include/link closure, NOTICE and legal review remain open. The CycloneDX BOM is unchanged.
- The fixed source, license, depfile, inventory, and candidate archive/object inputs were read-only and were not changed. No device, ADB, Host, LAN, Keychain, or UI was accessed; no build or test was run.
