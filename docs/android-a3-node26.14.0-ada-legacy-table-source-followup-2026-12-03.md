# A3.6 Ada 旧 Unicode 表来源补核

固定仓库基线 `fb02b48c20ca5715152999a66933a70460bf9041`，已用 `git cat-file` 确认提交存在。本报告只追踪 Node v26.14.0 的 Ada 压缩表中规范化、Bidi 与 combining 段；不重新声称 IDNA mapping 和 identifier 以外的整个组件许可已经闭合。

## 新证据和边界

- [ada-url/idna PR #100](https://github.com/ada-url/idna/pull/100) 作者报告：旧 Bidi 与 combining 表为 Unicode 13.0.0，旧 normalization 表为来自 UniLib 的 Unicode 15.0.0；用后续生成器输入旧版本数据时，`combining_flat` 与 `dir_*` 字节一致，`decomposition_data`、`composition_data`、`ccc_index`、`composition_index` 字节一致，所有码点的分解、CCC 和组合对查询结果一致，而 block 数组因共享零块而不同。以上是**上游作者的复现声明**；本轮没有独立运行生成器或复验其全码点比较，也不能把查询等价写成所有数组字节相同。
- 该 PR 合入提交 [36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906](https://github.com/ada-url/idna/commit/36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906) 新增的 [`scripts/unicode_data_table.py:1–39,49–50,268–286`](https://github.com/ada-url/idna/blob/36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906/scripts/unicode_data_table.py#L1-L39) 将这些表从 `UnicodeData.txt` 与 `CompositionExclusions.txt` 生成；该脚本文件 SHA-256 `0c347c31a910c60b634595c4ecc3c5ed5c4d6f10f2f1cb12826d49f0e27ef438`。它是**后续**生成器，不能证明原始历史生成命令、输入下载记录或构建环境。上游同时将目标表更新至 Unicode 17，不能把更新后的 blob 当成 Node 旧 blob。
- 本轮读取 Git 对象，PR 合入前父提交 `be54915df6f7d354a1963946c7cb5b5f76e93383` 的 `src/table_blob.inc` SHA-256 `f2502ea0a07379c70c5c6a25187c4cc0c97e35c1fbd1cfba147bbc1d7dc7ed71`；此前固定输入 `008c6f91d2488dd47aaf39e87b1dbfbf3c457487` 同路径文件哈希完全相同，`git diff` 该文件无差异。固定 Node tar SHA-256 本轮重算为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。既有 Ada 报告已记录 Node `ada.cpp` 内 blob 与该固定上游文件字节一致；该 Node-to-blob 比较本轮未重跑。因此，上游对 PR 之前旧 blob 的描述有具体字节锚可关联到既有 Node 证据，限定于上述表段和既有验证边界。
- Unicode 官方数据本轮内存读取并计算 SHA-256：

| 版本 | 官方文件 | SHA-256 |
| --- | --- | --- |
| 13.0.0 | [UnicodeData.txt](https://www.unicode.org/Public/13.0.0/ucd/UnicodeData.txt) | `bdbffbbfc8ad4d3a6d01b5891510458f3d36f7170422af4ea2bed3211a73e8bb` |
| 13.0.0 | [CompositionExclusions.txt](https://www.unicode.org/Public/13.0.0/ucd/CompositionExclusions.txt) | `38badafd818d8405324fe298c0676be0c95186368c84b5368375fd871a645144` |
| 15.0.0 | [UnicodeData.txt](https://www.unicode.org/Public/15.0.0/ucd/UnicodeData.txt) | `806e9aed65037197f1ec85e12be6e8cd870fc5608b4de0fffd990f689f376a73` |
| 15.0.0 | [CompositionExclusions.txt](https://www.unicode.org/Public/15.0.0/ucd/CompositionExclusions.txt) | `3b019c0a33c3140cbc920c078f4f9af2680ba4f71869c8d4de5190667c70b6a3` |

  这些是当前官方固定版本文件的下载哈希，不是历史生成时记录的输入哈希；本轮没有将其喂入生成器。Unicode [Terms of Use](https://www.unicode.org/copyright.html) 将 `/Public/` 中的数据文件纳入 Data Files，并对适用授权和特定材料限制作说明；具体旧版文件、派生表与发布时 notice 义务须单独核查，不能仅凭当前网页推出最终许可表达式。
- 上游历史 [e08a708](https://github.com/ada-url/idna/blob/e08a708da93a61be34acca8d5f510dab77ffbc7d/src/unilib/uninorms.cpp#L1-L11) 的 `src/unilib/uninorms.cpp` 文件头声明 UniLib 3.3.1-dev、Unicode 15.0.0、Mozilla Public License 2.0；该历史文件 SHA-256 `f7412832d25755b75c04998bb7af67c7466d1841c60d0cfb376fb7a26a8ea932`。后续 [07bf6bb](https://github.com/ada-url/idna/commit/07bf6bb6ddfd842f0a9d6c0e505fd0e7d9264ba7) 的 Git diff 将该路径识别为改写后的 `src/normalization_tables.cpp`，统计为 2235 行新增、2433 行删除；新文件 SHA-256 `22389b4cb4a998550bfc34aea70d79c25c4f3c041800b0f0e9ceca44f6b7888c`，头部标 IDNA 15.0.0 并链接 uni-algo 作为参考。Git 的重命名识别和上游 PR 的来源描述是强线索，**不是**对旧文件各表段与最终 blob 的逐段字节映射，也不能仅凭文件头断定 MPL 适用于当前分发物。应核对改写、表生成与许可/notice 的适用范围，保留该线索供发布和法律审查。
- **数组比较更正（复核 `97def30` 初版报告）：** 固定 `07bf6bb` 的 `normalization_tables.cpp` 实际声明六个数组：`decomposition_index`（4352/4352）、`decomposition_block`（17219/17219）、`decomposition_data`（9102/9102）、`composition_index`（4352/4352）、`composition_block`（6168/17219 个显式值）和 `composition_data`（1883/1883）。用同提交的 `pack_tables.py` 解压 blob，并按其节类型做小端编码后，六个对应节均逐值相同。`composition_block[67][257]` 剩余 11051 个元素按 C++ 聚合初始化规则为零；补齐后仍与 blob 的 17219 个值相同，SHA-256 为 `bdf9717c99a0d0c427d6292460cdca221ec27d97fd5433cd097b11ae0c31b1f0`。其余五节的哈希依次为：`decomposition_index` `9944c1dcc0a9e2ae8c3833e8b09cc3cb3a9591ec0345f29dc95ddf547a7bd9f1`、`decomposition_block` `29aecf61d529745f4be33fad0bf2e5759c3a09b6578f130b618310a502b7834d`、`decomposition_data` `61f05e44c93a32d33d67c62f64c9c54c1700fc45782b8de5d4b24717f66fd111`、`composition_index` `f95c4b15c966d657154cf86c194603498c4703a9501ff936085bed5587c534c6`、`composition_data` `158ae8f848ccc37355f3351a9c3b6947c096f1cb066063cc3d2f36030d471666`。此前将 `ccc_index`/`ccc_block` 当作这些 C 数组并给出 16896/17152 计数是错误标注；该固定 `normalization_tables.cpp` 没有 `ccc_index` 或 `ccc_block` 初始化器，blob 中这两个独立节的历史源码映射仍未闭合。
- `normalization_tables.cpp` SHA-256 为 `22389b4cb4a998550bfc34aea70d79c25c4f3c041800b0f0e9ceca44f6b7888c`，同提交 `pack_tables.py` SHA-256 为 `ae66da1127e5651f676cec905be0a4f2631c77409a87e12f882252f5e74be9cb`，固定 `table_blob.inc` SHA-256 为 `f2502ea0a07379c70c5c6a25187c4cc0c97e35c1fbd1cfba147bbc1d7dc7ed71`。后者是 Node 固定 `ada.cpp` 中逐字节相同的子串；Node `ada.cpp` SHA-256 为 `1c722f8f5355d6bf2bf3601870684edc875aa8f56b4d4735440d96263dd0207c`，Node-to-blob 关系由本轮直接复核。GitHub compare API 确认 `07bf6bb` 是固定 `008c6f91` 的祖先（83 个提交差），而 PR #100 合入提交不在该祖先链，故其 Unicode 17 生成记录是后续证据，不是固定 Node 构建时的历史输入清单。

## 未决及方法

未独立重生成 Unicode 13/15 表，未确认原始生成器和历史输入文件哈希；Unicode 13 Bidi/combining 与旧 blob 的直接生成输入、blob 中 `ccc_index`/`ccc_block` 的源码映射及 UniLib 到 blob 的完整逐段映射仍未闭合。未判断历史 MPL 声明是否适用于当前表、代码或分发 NOTICE；uni-algo 引用和其来源关系、全部依赖与二进制保留范围仍需核实。不得将 Unicode 13/15、MPL 或 Unicode 许可直接扩展成 Ada 组件或 Node DSO 的完整 SPDX 结论。没有修改 BOM，也没有运行构建、测试或访问设备、Host、Keychain。

方法：读取本地上游 Git 对象，使用 `git show ... | shasum -a 256` 和 `git diff` 比较固定 blob；以 Python `urllib` 在内存下载上述 Unicode 官方数据并用 `hashlib.sha256` 计算。既有报告中 Node 固定 blob 比较作为历史证据引用，未冒充本轮重验。

## retrieval_feedback

检索 Aggregate 项目索引 `ada`、`Unicode`、`table`，采用本仓库既有 `android-a3-node26.14.0-ada-license-scope-followup-2026-12-03.md`（partly adopted：沿用固定 Node blob 对应及已复现 IDNA 17 范围，旧表来源继续以本轮上游一手证据界定）。按交接约束不改共享知识索引；跨项目检索未开展，因当前项目记录与上游原始材料已足够界定本次新增证据及未决范围。
