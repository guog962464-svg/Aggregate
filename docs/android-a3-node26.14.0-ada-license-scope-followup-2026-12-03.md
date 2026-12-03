# A3.6 Node 26.14.0 ada 源码许可范围补核

基线 `20329e0d64d0bfa83d15e96a9a555aed7edceba3`；只审计该次 Android arm64 构建的 `ada`，不作法律结论或最终 BOM 表达式。

## 结论

**原结论不变：仅可列出源码范围候选，组件完整表达式仍待定。** 对所核 Ada 自有源码与内嵌 expected 段，MIT 和 CC0-1.0 是两项并存的来源线索；如把这两段作为一个组合范围描述，`MIT AND CC0-1.0` 可作为仅覆盖这两项的工作假设，而不是整个组件已闭合的表达式。`OR` 意味同一范围许可可择一，现有两段文本未提供这样的选择依据。即便 AND 也不是二进制中保留代码或权利义务的判断。

新增的边界线索是 `ada.cpp` 中 Unicode/IDNA 压缩表以及对 uni-algo 实现的引用，需要核查其来源、生成输入和适用通知；单个引用不证明复制或引入额外许可证，因此不添加推测的 SPDX 标识。跨根编译输入、最终链接和 NOTICE 均未闭合。

## 证据

- Node 固定源码归档 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz` SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；本地保存的发行清单可查同名条目，但本次未复验签名。直接解包流哈希分别匹配现有树：`ada.cpp` `1c722f8f5355d6bf2bf3601870684edc875aa8f56b4d4735440d96263dd0207c`、`ada.h` `0010b17b3ff489e13998e86d921b16e1643e370ee3276c584f1b0c4b72bdf628`、`LICENSE-MIT` `af0d7d2cef91fc243cf4ad98570b03d1f26f5e0227cad0f5f4a7376e2feb3160`。对应 Node 固定版本一手源：[cpp](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.cpp#L1-L3)、[header](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L1989-L2007)、[license](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/LICENSE-MIT#L1-L18)。
- NDK `llvm-ar t` 实测薄归档 `libada.a` 仅列一个实际路径 `out/Release/obj.target/ada/deps/ada/ada.o`；archive SHA-256 `27b19594b679baf9ec80c6aca8c2b1ec37b4f4619b7e4e4bc74c87eef80f3821`，实际对象 `78725afaaa934952b28be640da54bb3323164a35f473e7e2210031f446648e41`。项目对象侧车第 111 行记录源映射及链接 map 中该标签 196 行；编译输入清单 1970–1989 行记录 depfile 与 926 预处理依赖。原 depfile 命令行和第 3 行直接列 `ada.cpp` 和 `ada.h`，且 `ada.cpp:3` include `ada.h`；[ada.gyp:3,7–21](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.gyp#L3-L21) 指定该源和 simdutf 依赖。薄归档是引用对象，系统 `ar` 无法读取该格式；未以此声称头文件内容一定全部进入机器码。
- [Node ada.h:1989–2007,4499](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L1989-L2007) 的 amalgamated expected 段落标明作者与 CC0 dedication，版本宏为 1.1.0（2013–2015 行）。[ada v4.0.0 expected.h](https://github.com/ada-url/ada/blob/v4.0.0/include/ada/expected.h#L1-L19) 也保留对应声明；[tl::expected v1.1.0 头](https://github.com/TartanLlama/expected/blob/v1.1.0/include/tl/expected.hpp#L1-L17) 与 [COPYING](https://github.com/TartanLlama/expected/blob/v1.1.0/COPYING) 提供上游一手对照。这是声明和版本线索，未完成全段逐字节同一性及改动历史核验。
- [Node ada.h:11606–11616](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L11606-L11616) 标版本 4.0.0，[Ada v4.0.0 MIT 许可](https://github.com/ada-url/ada/blob/v4.0.0/LICENSE-MIT#L1-L18) 和 Node 所带文本对应。Node [更新脚本:43–55](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-ada.sh#L43-L55) 将 singleheader 与从 HEAD 获取的 MIT 文件分开下载；因此版本宏本身不是两份上游文件逐字节证明。
- 针对 `ada.cpp`、`ada.h` 和根许可搜索 copyright、license、public domain、SPDX、permission、derived/adapted 等词，明确许可文字命中为 MIT 根文本与 expected CC0；这不是来源完备性证明。`ada.cpp:377,664–665` 提到压缩 Unicode/IDNA 表，`5245–5256` 提到 uni-algo 布局及[固定上游文件](https://github.com/uni-algo/uni-algo/blob/c612968c5ed3ace39bde4c894c24286c5f2c7fe2/include/uni_algo/impl/impl_norm.h#L467)；`ada.h:6980–6982` 提及 Unicode 表。仅凭注释不能决定来源和许可归属。

## 复核方法与未完成门槛

在 Node 构建根执行 `shasum -a 256 node-v26.14.0.tar.xz node-v26.14.0/deps/ada/{ada.h,ada.cpp,LICENSE-MIT} node-v26.14.0/out/Release/obj.target/{deps/ada/libada.a,ada/deps/ada/ada.o}`；对三个源文件分别执行 `tar -xOf node-v26.14.0.tar.xz node-v26.14.0/deps/ada/<文件> | shasum -a 256`；以 NDK `toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-ar t` 查看薄归档，以 `rg -n` 检查 depfile 和上述许可/来源关键词。侧车 SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`，编译清单 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`。

仍需核查 Ada 生成数据、uni-algo 引用的实际关系及通知、全部跨根依赖和构建配置、最终二进制及分发 NOTICE、法律复核；不修改 SPDX BOM，不对完整 Node DSO 或产品包作推断。

## retrieval_feedback

检索 `A3.6`、`ada`、`许可`、`license`；查看 Aggregate `2026-11-24/aggregate/01a1c4f2-53d2-7c80-889d-ea988fc30461__daily-task.md:15,25`（partly adopted：沿用来源许可闭包未完成的边界，具体组件结论以本次固定源码核验为准）。仓库 `docs/android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md:10` 和对象/编译输入侧车（partly adopted：复核对象与 expected 记录，新增 Unicode/uni-algo 待核线索）。未更新知识库 note/index。

## 2026-12-03 Unicode 数据与 uni-algo 追踪补充

- 对照 [Ada v4.0.0 官方发布资产](https://github.com/ada-url/ada/releases/tag/v4.0.0)：下载 `singleheader.zip` 在内存中计算 SHA-256 `d7fa5aea7b3805c91111231d1aaaeefc39ae20562a9f599e13c22471ee576b9f`，ZIP 内 `ada.cpp` / `ada.h` 的 SHA-256 分别是 `1c722f8f5355d6bf2bf3601870684edc875aa8f56b4d4735440d96263dd0207c` / `0010b17b3ff489e13998e86d921b16e1643e370ee3276c584f1b0c4b72bdf628`，与 Node tar 成员逐字节哈希一致。`ada.cpp:663–665` 标注 `src/table_blob.inc` 由 `scripts/pack_tables.py` 生成并称包含压缩 Unicode/IDNA 数据，`4898–4908` 使用 raw DEFLATE 解码并核 CRC；这是该发布资产与 Node 合并文件之间的字节关系，并未重建生成过程。
- [Ada v4.0.0 标签](https://api.github.com/repos/ada-url/ada/git/ref/tags/v4.0.0) 指向 commit `b12a893a45809da8103bb4f1e2f6f5ee13f9100b`；[该提交递归树](https://api.github.com/repos/ada-url/ada/git/trees/b12a893a45809da8103bb4f1e2f6f5ee13f9100b?recursive=1) API 返回 `truncated: false`。查询未发现 `scripts/pack_tables.py`、`src/table_blob.inc` 或 `IdnaMappingTable` 文件，直接获取前两者 v4.0.0 raw URL 返回 404。Node tar 的 `deps/ada/` 也不带这些生成输入。**发布单头资产虽与 Node 一致，其表生成脚本、实际数据及生成时提交仍未建立**；不能把标签源码树缺文件解释为数据不存在或确认某种生成来源。
- Node [ada.h:6980–6983](https://github.com/nodejs/node/blob/v26.14.0/deps/ada/ada.h#L6980-L6983) 将 Unicode 15 的 IDNA 映射表作为说明链接。Unicode 官方 [IdnaMappingTable 15.0.0](https://www.unicode.org/Public/idna/15.0.0/IdnaMappingTable.txt) 原始字节 SHA-256 `cc8522199541d60326a42a8f91f8748fd15630a42502dd2cf4878e81e2066ead`，头部标版本 15.0.0、2022 版权与使用条款链接；它是可能的来源线索，尚无生成脚本、输入哈希或重生成证明 Node blob 使用该文件或此版本。[Unicode 当前许可文本](https://www.unicode.org/license.txt) 标 Unicode License V3、对数据/软件列出许可与通知条件；该当前文本不能单凭日期或链接确定 2022 文件、生成物及最终发行的适用许可版本或通知范围。故不将 `Unicode-3.0` 写入组件表达式。
- `ada.cpp:5245` 提到 uni-algo 布局，`5255–5266` 在链接之后定义 Hangul 常量；对照链接的 [uni-algo 固定提交 impl_norm.h:464–480](https://github.com/uni-algo/uni-algo/blob/c612968c5ed3ace39bde4c894c24286c5f2c7fe2/include/uni_algo/impl/impl_norm.h#L464-L480)，两者包含相同数值的 Hangul 基值与计数，名称、类型、组织方式不同；上游常量处于分解函数内，Ada 将常量放在不同函数之前。对上游 465–500 与 Ada 5255–5320 进行 `difflib.SequenceMatcher` 精确行比较，仅匹配单独空行或单行括号，没有连续多行精确匹配。这个有限窗口支持“存在算法/常量对应线索”，**不能证明全文件没有复制，也不能证明引用处复制了受许可保护的表达**；不据此加入 uni-algo 许可证。
- 复核方法：Python `urllib.request` 在内存读取 GitHub release API、ZIP、recursive tree、Unicode 数据和固定 uni-algo raw 文件；`hashlib.sha256`、`zipfile.ZipFile` 测资产字节，`difflib.SequenceMatcher(..., autojunk=False)` 比较所列行窗口。无需写下载文件。余项：定位发布资产的实际生成提交与脚本，取得确切输入和许可版本，复现 blob 或对解码内容作可重复语义比对，检查其他生成表及链接依赖和随包通知；这些未完成之前完整组件表达式继续待定，BOM 不变。

## 2026-12-03 固定 uni-algo 上游许可标记复核

- 打开固定提交 `c612968c5ed3ace39bde4c894c24286c5f2c7fe2` 的 [`impl_norm.h`](https://github.com/uni-algo/uni-algo/blob/c612968c5ed3ace39bde4c894c24286c5f2c7fe2/include/uni_algo/impl/impl_norm.h#L1-L3)，文件头把其许可描述为 Public Domain 或 MIT，并指向同文件末尾的 notice。该页面只说明 uni-algo 上游文件自身的声明。
- Node `ada.cpp` 的链接文字和有限行比较未建立该上游实现被逐字复制进 Ada 的证据；该文件的常量对应与算法布局引用仍只是来源线索。因此不把该标记计入 Ada 组件 SPDX，也不据此改变根 MIT / 内嵌 expected CC0 的有限范围工作假设。
- 本次只核对固定上游文件头及已有本地比较结论；生成数据输入、复制/改写关系、notice 的实际适用范围和 Ada 完整组件表达式仍未闭合。
