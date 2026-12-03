# A3.6 Ada 旧 Unicode 表来源补核

固定仓库基线 `fb02b48c20ca5715152999a66933a70460bf9041`，已用 `git cat-file` 确认提交存在。本报告只追踪 Node v26.14.0 的 Ada 压缩表中规范化、Bidi 与 combining 段；不重新声称 IDNA mapping 和 identifier 以外的整个组件许可已经闭合。

## 新证据和边界

- [ada-url/idna PR #100](https://github.com/ada-url/idna/pull/100) 作者报告：旧 Bidi 与 combining 表为 Unicode 13.0.0，旧 normalization 表为来自 UniLib 的 Unicode 15.0.0；用后续生成器输入旧版本数据时，`combining_flat` 与 `dir_*` 字节一致，`decomposition_data`、`composition_data`、`ccc_index`、`composition_index` 字节一致，所有码点的分解、CCC 和组合对查询结果一致，而 block 数组因共享零块而不同。以上是**上游作者的复现声明**；本轮没有重演其完整历史生成器，也没有复验分解/组合的全码点查询比较。下文单独记录 CCC 与 Bidi/combining 数据的内容重建；不能把查询等价扩展为所有数组字节相同。
- 该 PR 合入提交 [36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906](https://github.com/ada-url/idna/commit/36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906) 新增的 [`scripts/unicode_data_table.py:1–39,49–50,268–286`](https://github.com/ada-url/idna/blob/36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906/scripts/unicode_data_table.py#L1-L39) 将这些表从 `UnicodeData.txt` 与 `CompositionExclusions.txt` 生成；该脚本文件 SHA-256 `0c347c31a910c60b634595c4ecc3c5ed5c4d6f10f2f1cb12826d49f0e27ef438`。它是**后续**生成器，不能证明原始历史生成命令、输入下载记录或构建环境。上游同时将目标表更新至 Unicode 17，不能把更新后的 blob 当成 Node 旧 blob。
- 本轮读取 Git 对象，PR 合入前父提交 `be54915df6f7d354a1963946c7cb5b5f76e93383` 的 `src/table_blob.inc` SHA-256 `f2502ea0a07379c70c5c6a25187c4cc0c97e35c1fbd1cfba147bbc1d7dc7ed71`；此前固定输入 `008c6f91d2488dd47aaf39e87b1dbfbf3c457487` 同路径文件哈希完全相同，`git diff` 该文件无差异。固定 Node tar SHA-256 本轮重算为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。既有 Ada 报告已记录 Node `ada.cpp` 内 blob 与该固定上游文件字节一致；该 Node-to-blob 比较本轮未重跑。因此，上游对 PR 之前旧 blob 的描述有具体字节锚可关联到既有 Node 证据，限定于上述表段和既有验证边界。
- Unicode 官方数据本轮内存读取并计算 SHA-256：

| 版本 | 官方文件 | SHA-256 |
| --- | --- | --- |
| 13.0.0 | [UnicodeData.txt](https://www.unicode.org/Public/13.0.0/ucd/UnicodeData.txt) | `bdbffbbfc8ad4d3a6d01b5891510458f3d36f7170422af4ea2bed3211a73e8bb` |
| 13.0.0 | [CompositionExclusions.txt](https://www.unicode.org/Public/13.0.0/ucd/CompositionExclusions.txt) | `38badafd818d8405324fe298c0676be0c95186368c84b5368375fd871a645144` |
| 15.0.0 | [UnicodeData.txt](https://www.unicode.org/Public/15.0.0/ucd/UnicodeData.txt) | `806e9aed65037197f1ec85e12be6e8cd870fc5608b4de0fffd990f689f376a73` |
| 15.0.0 | [CompositionExclusions.txt](https://www.unicode.org/Public/15.0.0/ucd/CompositionExclusions.txt) | `3b019c0a33c3140cbc920c078f4f9af2680ba4f71869c8d4de5190667c70b6a3` |

  这些是官方版本文件的本地下载哈希，不是历史生成时记录的输入哈希。本轮内容重建只将两份 `UnicodeData.txt` 输入 `build_ccc`/`build_validity` 纯函数；未使用 `CompositionExclusions.txt`，也未执行固定 blob 的生成或写入流程。Unicode [Terms of Use](https://www.unicode.org/copyright.html) 将 `/Public/` 中的数据文件纳入 Data Files，并对适用授权和特定材料限制作说明；具体旧版文件、派生表与发布时 notice 义务须单独核查，不能仅凭当前网页推出最终许可表达式。
- 上游历史 [e08a708](https://github.com/ada-url/idna/blob/e08a708da93a61be34acca8d5f510dab77ffbc7d/src/unilib/uninorms.cpp#L1-L11) 的 `src/unilib/uninorms.cpp` 文件头声明 UniLib 3.3.1-dev、Unicode 15.0.0、Mozilla Public License 2.0；该历史文件 SHA-256 `f7412832d25755b75c04998bb7af67c7466d1841c60d0cfb376fb7a26a8ea932`。后续 [07bf6bb](https://github.com/ada-url/idna/commit/07bf6bb6ddfd842f0a9d6c0e505fd0e7d9264ba7) 的 Git diff 将该路径识别为改写后的 `src/normalization_tables.cpp`，统计为 2235 行新增、2433 行删除；新文件 SHA-256 `22389b4cb4a998550bfc34aea70d79c25c4f3c041800b0f0e9ceca44f6b7888c`，头部标 IDNA 15.0.0 并链接 uni-algo 作为参考。Git 的重命名识别和上游 PR 的来源描述是强线索，**不是**对旧文件各表段与最终 blob 的逐段字节映射，也不能仅凭文件头断定 MPL 适用于当前分发物。应核对改写、表生成与许可/notice 的适用范围，保留该线索供发布和法律审查。
- `normalization_tables.cpp` SHA-256 为 `22389b4cb4a998550bfc34aea70d79c25c4f3c041800b0f0e9ceca44f6b7888c`，同提交 `pack_tables.py` SHA-256 为 `ae66da1127e5651f676cec905be0a4f2631c77409a87e12f882252f5e74be9cb`，固定 `table_blob.inc` SHA-256 为 `f2502ea0a07379c70c5c6a25187c4cc0c97e35c1fbd1cfba147bbc1d7dc7ed71`。后者是 Node 固定 `ada.cpp` 中逐字节相同的子串；Node `ada.cpp` SHA-256 为 `1c722f8f5355d6bf2bf3601870684edc875aa8f56b4d4735440d96263dd0207c`，Node-to-blob 关系由本轮直接复核。GitHub compare API 确认 `07bf6bb` 是固定 `008c6f91` 的祖先（83 个提交差），而 PR #100 合入提交不在该祖先链，故其 Unicode 17 生成记录是后续证据，不是固定 Node 构建时的历史输入清单。
- **Unicode UCD 内容重建（不是历史构建重放）：** 固定 `008c6f91` 的 `pack_tables.py` 注释说明 normalization 与 Bidi/combining 数据在该仓库没有生成器，重打包时从已有 `table_blob.inc` 保留。为核对内容来源，使用上游提交 [Unicode table generator `36a8bd9`](https://github.com/ada-url/idna/blob/36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906/scripts/unicode_data_table.py) 中 `build_ccc` / `build_validity` 的纯函数（文件 SHA-256 `0c347c31a910c60b634595c4ecc3c5ed5c4d6f10f2f1cb12826d49f0e27ef438`），分别解析 Unicode 官方版本化 UCD 文件；没有运行其默认 Unicode 17 下载或写 blob 流程。官方 [Unicode 13.0.0 `UnicodeData.txt`](https://www.unicode.org/Public/13.0.0/ucd/UnicodeData.txt) SHA-256 `bdbffbbfc8ad4d3a6d01b5891510458f3d36f7170422af4ea2bed3211a73e8bb`：`combining_flat` 580 项、`dir_start`/`dir_final`/`dir_value` 各 1449 项均与固定 blob 逐项相同；对应哈希依次为 `11110e3383e4a0ed5e83f0e4c025ff1fa3ab7afc94e9e7afe80ef1320ec43760`、`0a08c7a2ec4389558922e9a283a90348364b2b2a42a5558105f4dad29ce485e5`、`c2e75a53dabe9efc7cf9a8af6a040fb9497996bfb6d766b325c4561dc7dbf962`、`c9b51f6ddfb9a6ecdf79b78c38d7ceaad358ac3450d3bcc52b12de10b7ebe01f`。官方 [Unicode 15.0.0 `UnicodeData.txt`](https://www.unicode.org/Public/15.0.0/ucd/UnicodeData.txt) SHA-256 `806e9aed65037197f1ec85e12be6e8cd870fc5608b4de0fffd990f689f376a73`：`ccc_index` 4352 项逐字节相同；重建的 16896 个 `ccc_block` 值等于固定 blob 前 66 行，固定节另外有一行 256 个零且没有被索引引用。解码固定索引后逐个比较全部 1,114,112 个码点，CCC 值与 Unicode 15.0.0 完全一致（0 差异）；与 Unicode 13.0.0 相比有 50 个 CCC 值不同。因此，内容级映射支持 `combining_flat`/Bidi 数据来自 UCD 13.0、规范化 CCC 数据匹配 UCD 15.0；这不证明固定 Node 构建实际下载或调用过这些文件/生成器。

## 未决及方法

独立内容重建已把有效性 Bidi/combining 表与 UCD 13.0 对齐，并把 blob 的 CCC 解码值与 UCD 15.0 对齐；仍未证明 Node 固定构建实际使用的原始输入文件、下载哈希或生成步骤，也未完成 UniLib 到全部 blob 的完整历史映射。未判断历史 MPL 声明或 Unicode 数据许可对当前表、代码与分发 NOTICE 的适用范围；uni-algo 引用、其来源关系、全部依赖与二进制保留范围仍需核实。不得将内容匹配、Unicode 13/15、MPL 或 Unicode 许可直接扩展成 Ada 组件或 Node DSO 的完整 SPDX 结论。没有修改 BOM，也没有运行产品构建、测试或访问设备、Host、Keychain。

方法：读取本地上游 Git 对象，使用 `git show ... | shasum -a 256` 和 `git diff` 比较固定 blob；以 Python `urllib` 在内存下载上述 Unicode 官方数据并用 `hashlib.sha256` 计算。既有报告中 Node 固定 blob 比较作为历史证据引用，未冒充本轮重验。

## retrieval_feedback

检索 Aggregate 项目索引 `ada`、`Unicode`、`table`，采用本仓库既有 `android-a3-node26.14.0-ada-license-scope-followup-2026-12-03.md`（partly adopted：沿用固定 Node blob 对应及已复现 IDNA 17 范围，旧表来源继续以本轮上游一手证据界定）。按交接约束不改共享知识索引；跨项目检索未开展，因当前项目记录与上游原始材料已足够界定本次新增证据及未决范围。
