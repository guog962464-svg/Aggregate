# Ada / IDNA Unicode 表来源追溯（有限核查）

日期：2026-12-04
范围：Node.js v26.14.0 固定源码树中 vendored Ada `singleheader` 的 IDNA/Unicode 表生成来源。仅记录源码、版本和上游资料事实；不作法律结论或 SPDX 判断，不修改 Aggregate 仓库、BOM、知识索引或 Git refs。

## 结论

来源链已能分成两段：

1. **IDNA 映射及标识符表**：Ada v4.0.0 的单头发布物来自 ada-url/idna amalgamation。固定 idna 表打包器说明 `table_blob.inc` 是压缩表的写出文件；IDNA 映射和 `ID_Start`/`ID_Continue` 有各自生成脚本。已有固定快照对照记录称 Node v26.14.0 的这两类表可由 Unicode 17.0.0 输入重现。
2. **旧的规范化、Bidi 和组合标记表**：固定 idna 生成器快照明确说这些段没有生成器，会从已有 `table_blob.inc` 读取并保留。后来 ada-url/idna PR #100 新增 Unicode 17 生成器；该 PR 回溯说明旧 Bidi/combining 数据对应 Unicode 13.0.0，旧 normalization 对应 Unicode 15.0.0 且来自 UniLib。因而版本和内容来源线索已找到，但 Node 固定构建实际使用的历史输入文件、UniLib 仓库/修订、生成器及生成动作仍未由公开固定构建记录证明。

Node v26.14.0 的 updater 下载 Ada 版本化 `singleheader.zip`，并单独下载 `LICENSE-MIT`；它不在 Node 仓库内生成这些表。固定 Node 树文件与 Ada v4.0.0 发布物的逐字节匹配及 Unicode 数据重建是既有研究记录中的结果，本报告没有重新下载/复算这些大文件。因此，**内容对应不等同于固定 Node 构建 provenance**。

## 固定版本与打包边界

- Ada 官方 v4.0.0 发布页将 release 绑定到 commit `b12a893`，页面标示 GitHub verified signature；既有项目记录给出完整 tag commit `b12a893a45809da8103bb4f1e2f6f5ee13f9100b`，并记录发布资产 `singleheader.zip` SHA-256 `d7fa5aea7b3805c91111231d1aaaeefc39ae20562a9f599e13c22471ee576b9f`。Ada 的 commit `790c4a4` 标题为更新 ada-idna，并说明 vendored 最新 ada-url/idna amalgamation。
- Node 固定 tarball SHA-256：`41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。本轮复算固定树：`deps/ada/ada.cpp` `1c722f8f5355d6bf2bf3601870684edc875aa8f56b4d4735440d96263dd0207c`、`ada.h` `0010b17b3ff489e13998e86d921b16e1643e370ee3276c584f1b0c4b72bdf628`、`LICENSE-MIT` `af0d7d2cef91fc243cf4ad98570b03d1f26f5e0227cad0f5f4a7376e2feb3160`。
- Node v26.14.0 [`update-ada.sh`](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-ada.sh#L11-L25) 从 Ada GitHub Releases API 取 latest tag；[第 39–55 行](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-ada.sh#L39-L55) 下载该 tag 的 `singleheader.zip` 并校验归档哈希，随后从 `ada-url/ada/HEAD/LICENSE-MIT` 取许可文件。固定 Node 树中不存在 `deps/ada/scripts/pack_tables.py`、`deps/ada/src/table_blob.inc` 或 `deps/ada/src/normalization_tables.cpp`；`ada.cpp:663–665` 只保留生成注释和内嵌压缩 blob。

## 表生成记录

### 映射与标识符段

- Ada v4.0.0 release notes 列出更新 `ada-idna` 至 0.5.0；Ada 固定 commit `790c4a4` 说明 vendor ada-url/idna amalgamation。固定 Ada v4.0.0 tag 对应来源因此是 `ada-url/ada` 发布，再向 `ada-url/idna` 追踪。
- ada-url/idna 固定快照 `008c6f91d2488dd47aaf39e87b1dbfbf3c457487` 的 [`scripts/pack_tables.py`](https://github.com/ada-url/idna/blob/008c6f91d2488dd47aaf39e87b1dbfbf3c457487/scripts/pack_tables.py#L1-L35) 说明它把各表段打包成 `src/table_blob.inc`。该快照的 [`scripts/idna_table.py`](https://github.com/ada-url/idna/blob/008c6f91d2488dd47aaf39e87b1dbfbf3c457487/scripts/idna_table.py#L17-L29) 从 `IdnaMappingTable.txt` 读数据并解析文件版本；[`scripts/derived_table.py`](https://github.com/ada-url/idna/blob/008c6f91d2488dd47aaf39e87b1dbfbf3c457487/scripts/derived_table.py#L49-L59) 指向 Unicode 17.0.0 `DerivedCoreProperties.txt`。
- Node 固定 `ada.cpp` 中旧的 `ada.h` 注释仍链接 IDNA 15.0.0 映射页（`ada.h:6980–6983`）；该注释不是内嵌表数据版本证明。既有独立复现记录将当前映射/标识符表的内容对应到 Unicode 17.0.0，并记录输入 SHA：`IdnaMappingTable.txt` `87f05505dc026fdb2bff16132bdc68a8014675836882a9a2b1844540ad3be382`；`DerivedCoreProperties.txt` `24c7fed1195c482faaefd5c1e7eb821c5ee1fb6de07ecdbaa64b56a99da22c08`。这组复现输入哈希不是 Node 历史构建时下载记录。

### 旧 normalization / Bidi / combining 段

- 固定 idna 上游打包器 `008c6f91...` 的 `pack_tables.py` 第 33–34 行直述 normalization 与 bidi/combining 数据在当时仓库中“没有 generator”，而是读取现存 blob 后保留。因此在这个被 vendored 的历史快照里，能定位 blob 打包器，不能从该快照定位这些旧段的初始生成器。
- ada-url/idna PR [#100](https://github.com/ada-url/idna/pull/100) 于 2026-10-09 合并。PR 讨论第 147–157 行由维护者说明：旧 combining mark 与 Bidi 表为 Unicode 13.0.0，旧 normalization 表为 Unicode 15.0.0（from UniLib）；PR 增加新 `scripts/unicode_data_table.py`，用 Unicode 数据重新生成这些段。对应固定提交 `36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906` 的 [`unicode_data_table.py`](https://github.com/ada-url/idna/blob/36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906/scripts/unicode_data_table.py#L1-L45) 将 `UNICODE_VERSION` 固定为 `17.0.0`，说明输入是 `UnicodeData.txt` 和 `CompositionExclusions.txt`；[`pack_tables.py`](https://github.com/ada-url/idna/blob/36a8bd9c63dfd2bb2ca3cef3663bfb8c8f012906/scripts/pack_tables.py#L15-L24) 将这条新流程写入维护说明。
- 同一 PR 记录的旧表内容回放为：Unicode 13.0.0 `UnicodeData.txt` 可重现 `combining_flat` 与 `dir_*`；Unicode 15.0.0 `UnicodeData.txt` 可重现 decomposition/composition 数据及 `ccc_index`/`composition_index` 等内容。Aggregate 的既有固定输入比较另记录：UCD13 `UnicodeData.txt` SHA-256 `bdbffbbfc8ad4d3a6d01b5891510458f3d36f7170422af4ea2bed3211a73e8bb`；UCD15 `UnicodeData.txt` SHA-256 `806e9aed65037197f1ec85e12be6e8cd870fc5608b4de0fffd990f689f376a73`。这些是后来的内容重建输入，不证明原始 Node 构建实际读取了相同字节或执行了同一脚本。
- Unicode 官方 [UCD 15.0.0 目录](https://www.unicode.org/Public/15.0.0/ucd/)提供有版本号的原始 UCD 文件；[Unicode Terms of Use](https://unicode.org/copyright.html#Unicode_Data_Files) 将 `/Public/` 下计算机数据文件列为 Unicode Data Files，并指向 Unicode License v3。Unicode 文件适用条款是源数据许可线索；本报告不判断其对 Ada/Node 二进制的具体适用，也未找到可绑定到 UniLib 生成阶段的精确仓库修订和许可文件。

## 事实与推断边界

**已从上游固定源码/官方 PR 可确认：** 当前 Node 固定 Ada 源码内嵌了由 `scripts/pack_tables.py` 标记生成的 blob；Ada v4.0.0 发布与 ada-url/idna amalgamation 有关联；idna 固定历史快照有映射和标识符生成器；固定 packer 快照没有旧 normalization/Bidi/combining 生成器并保留旧 blob；上游维护者后来陈述了旧段的 Unicode 13/15 内容版本，并加了 Unicode 17 重生成器。

**仍未确证：** Node v26.14.0 固定发布物的实际生成命令、当时实际读取的数据文件及其下载哈希；Unicode 15 normalization 表所称 UniLib 的精确 repo/tag/commit、原始生成文件与可绑定许可文本；旧表版本线索与具体 Node 发布动作之间的 provenance。后来的输出重建、表内容相同或上游说明不能替代构建输入记录或签名的构建证明。

## 核验边界

只进行固定本地 Node source snapshot 的哈希和路径存在性检查，以及 Ada/IDNA、Node 和 Unicode 官方页面/固定 commit 内容核对；未运行 generator/build/test，未访问设备、Host、LAN 或 Keychain。官方仓库历史查询在本报告里限制为上述固定 tag/commits/PR，不推断“没有其他历史”以外的仓库全量事实。

## Primary sources

- [Ada v4.0.0 release](https://github.com/ada-url/ada/releases/tag/v4.0.0)（固定 tag/commit、release notes）。
- [Ada commit 790c4a4](https://github.com/ada-url/ada/commit/790c4a4)（更新并 vendoring ada-url/idna amalgamation）。
- [Node v26.14.0 Ada updater](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-ada.sh)（tagged asset 与许可文件获取方式）。
- [ada-url/idna packer at 008c6f91](https://github.com/ada-url/idna/blob/008c6f91d2488dd47aaf39e87b1dbfbf3c457487/scripts/pack_tables.py)；[IDNA mapping generator](https://github.com/ada-url/idna/blob/008c6f91d2488dd47aaf39e87b1dbfbf3c457487/scripts/idna_table.py)；[identifier generator](https://github.com/ada-url/idna/blob/008c6f91d2488dd47aaf39e87b1dbfbf3c457487/scripts/derived_table.py)。
- [ada-url/idna PR #100](https://github.com/ada-url/idna/pull/100) 与 [提交 36a8bd9](https://github.com/ada-url/idna/commit/36a8bd9)（旧表维护者说明及 Unicode 17 重生成器）。
- [Unicode UCD 15.0.0](https://www.unicode.org/Public/15.0.0/ucd/)；[Unicode UCD 13.0.0](https://www.unicode.org/Public/13.0.0/ucd/)；[Unicode Terms of Use](https://unicode.org/copyright.html)。
