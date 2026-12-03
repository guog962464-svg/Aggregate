# Node v26.14.0 Brotli compress_fragment / Snappy 来源追溯

日期：2026-12-04

## 范围

只追溯固定 Node v26.14.0 源包中的 deps/brotli/c/enc/compress_fragment.c，以及 Brotli 注释所指的 Snappy CompressFragment 来源、公开历史范围和对应上游许可文本。本报告不判定最终法律适用，不推导 Brotli 整组件 SPDX，也不修改 CycloneDX/BOM。

## 已证实

### 固定 Node 文件与 Brotli 上游文件相同

固定源码包 /private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz 的 SHA-256 为 41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622。归档内 deps/brotli/c/enc/compress_fragment.c 的 SHA-256 是 0e14cfce93c2a461a5d6be626e9ed30340bab980ccc76f502a23d2c112c7c94f。它与 [Brotli 官方 v1.2.1 tag，commit db24a98](https://github.com/google/brotli/blob/db24a98aed38a16de78cc05ca15cdd8dc2a0d92d/c/enc/compress_fragment.c#L1-L13) 中该文件逐字节同哈希。Node 文件第 1–5 行标注 2015 Google copyright 和 MIT；第 12–13 行写明改编自 Snappy CompressFragment，并链接到未固定修订的 google/snappy/blob/master/snappy.cc。

### Brotli 公开历史确认改编注释从何时存在

Brotli 官方 [commit 417107b3，2016-01-11](https://github.com/google/brotli/commit/417107b3ddb04cfd4ddfa7592fed0eb886186281) 新增了 692 行 enc/compress_fragment.cc。初始文件第 1–13 行已经带有 MIT 标记和 Snappy master/snappy.cc 改编注释；第 458 行起将最小匹配长度设为 5，第 485、493 行用 skip = 32 与 skip++ >> 5 做匹配扫描。[初始文件标记](https://github.com/google/brotli/blob/417107b3ddb04cfd4ddfa7592fed0eb886186281/enc/compress_fragment.cc#L1-L13)、[匹配扫描及 Brotli 命令输出](https://github.com/google/brotli/blob/417107b3ddb04cfd4ddfa7592fed0eb886281/enc/compress_fragment.cc#L458-L574)。后续历史把 .cc 改为 .c（[Brotli commit c2a9b2d2，2016-06-03](https://github.com/google/brotli/commit/c2a9b2d276c55e122ac47155e2b21e84199f66a3)），再把 enc/ 移到 c/enc/（[commit 6ece1d87，2017-04-23](https://github.com/google/brotli/commit/6ece1d8791a887c1b3fd500435be97d42921cee7)）；当前 Node 路径不同于最初新增路径。

### 可见 Snappy 祖先范围

Snappy 官方仓库最早可见的公开快照之一是 [commit 28a6440239，2011-03-18](https://github.com/google/snappy/commit/28a64402392c791905d6e1384ea1b48a5cb0b281)。该快照的 snappy.cc 已包含 CompressFragment（第 283 行起）和相同的逐渐增加扫描步长策略（第 316–340 行）。这证明该策略至少在这个公开快照中已存在；仓库未提供可据此判定的更早公开来源。

在 Brotli 初始提交前，检出的 Snappy 主线历史最近提交是 [commit 0800b1e4，2016-01-08](https://github.com/google/snappy/commit/0800b1e4c7a9683af0ab3760f1e29e163b0d0f10)。该提交的 snappy.cc SHA-256 为 b21b1760b4393988cffd0fccda918152d7327a39a19dbd8efd5e6b8d7c0402a6；函数位于第 329–453 行。它与 1 月 11 日 Brotli 新文件在日期上相邻，也保留相同的 skip = 32 / skip++ >> 5 扫描策略、hash-table 候选查找和连续 match 扫描。[Snappy 固定函数](https://github.com/google/snappy/blob/0800b1e4c7a9683af0ab3760f1e29e163b0d0f10/snappy.cc#L329-L453) 是本次找到的最接近且可固定的公开参照。

两个函数不是逐字相同的完整实现。该 Snappy 版本寻找 4-byte match（snappy.cc:362），随后写 Snappy literal/copy tags（约第 403–424 行）；Brotli 版本要求 5-byte match，并写 Brotli insert、literal、distance 和 copy-length 命令（初始文件第 458、530–554 行）。两边的匹配扫描/表更新结构有明显对应，但这只能支持算法与代码谱系判断，不能划定具体复制的行或范围。

### Snappy 对应许可文本

固定 Snappy commit 0800b1e4 的 snappy.cc:1–27 带 Google 2005 copyright 和三项再分发条件；同一提交的 COPYING:1–28 给出对应 BSD-style 三条件文本，SHA-256 为 55172044f7e241207117448a4d9d6ba1d0925c8ad66b5d4c08c70adfa9cc3de6。[源文件头](https://github.com/google/snappy/blob/0800b1e4c7a9683af0ab3760f1e29e163b0d0f10/snappy.cc#L1-L27) 和 [COPYING](https://github.com/google/snappy/blob/0800b1e4c7a9683af0ab3760f1e29e163b0d0f10/COPYING#L1-L28) 都要求保留源码通知、在二进制再分发材料中复现通知，并限制未经许可使用 Google/贡献者名称作背书；另含免责声明。COPYING 第 30 行以后单列测试数据的其他许可，不据此扩大到 snappy.cc 代码。

这个上游证据与 Brotli 文件自身的 MIT 标记并列记录；本报告不判断衍生部分的法律范围、许可如何组合，或是否需要额外 NOTICE。

## 版本边界、差异与未知

### 可支持的判断

- 已证实：CompressFragment 和递增跳过步长策略在 Snappy 2011-03-18 可见快照中已经存在，2016-01-08 固定主线提交仍采用 skip++ >> 5；Brotli 在 2016-01-11 添加的文件也采用该公式。证据为 [Snappy 2011 源码第 283、316–340 行](https://github.com/google/snappy/blob/28a64402392c791905d6e1384ea1b48a5cb0b281/snappy.cc#L283-L340)、[Snappy 2016 源码第 362–386 行](https://github.com/google/snappy/blob/0800b1e4c7a9683af0ab3760f1e29e163b0d0f10/snappy.cc#L362-L386) 和 [Brotli 初始源码第 458–506 行](https://github.com/google/brotli/blob/417107b3ddb04cfd4ddfa7592fed0eb886186281/enc/compress_fragment.cc#L458-L506)。
- 推断：最有根据的公开参照区间是 2011 已公开的 Snappy 实现至 2016-01 初的 Snappy 主线；commit 0800b1e4 是 Brotli 初始文件出现前最近的可见主线快照。Brotli 自己的注释支持“改编自”关系，算法结构对照也与此一致。
- 未知：Brotli 作者实际使用的确切 Snappy commit、release tag 或代码副本无法由 moving master URL 确认。没有证据证明 0800b1e4 就是实际 donor revision。

### 排除的精确快照

Snappy [v1.1.8，tag commit 537f4ad，2020-01-14](https://github.com/google/snappy/blob/537f4ad6240e586970fe554614542e9717df7902/snappy.cc#L538-L597) 和 [v1.1.9，tag commit 2b63814，2021-05-04](https://github.com/google/snappy/blob/2b63814b15a2aaae54b7943f0cd935892fae628f/snappy.cc#L731-L812) 仍包含 CompressFragment，但都晚于 Brotli 新文件。它们的扫描步长更新改为 bytes_between_hash_lookups = skip >> 5; skip += bytes_between_hash_lookups; 而非候选 2016-01 版本的 skip++ >> 5。两份 tag 可作为相关后续实现，不能当作 Brotli 文件新增时的精确 donor snapshot。

Snappy [commit d53de187，2016-04-05](https://github.com/google/snappy/commit/d53de18799418e113e44444252a39b12a0e4e0cc) 记录了更激进的 match-skipping 实现调整；因此在 Brotli 添加文件之后也存在该算法策略继续演变的上游历史。不能因为后续 tag 与 Brotli 仍有结构相似就反推其为来源版本。

### 许可结论边界

目前可证明的是：Brotli 当前文件及最初公开文件都明确作 MIT 标记；Brotli 自身注明参考 Snappy CompressFragment；被固定的近时点 Snappy 源文件具有 BSD-style 三条件文本。不能仅凭算法相似或该注释判定哪些行构成 Snappy 受保护表达、适用哪一版许可、MIT 标记是否完整覆盖改编部分，或最终发行物的 SPDX/NOTICE 义务。以上问题需保持待法律/许可复核；本报告不作最终法律意见。

## 可复现输入与命令

固定 Node 输入：

- 源包：/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz
- 归档 SHA-256：41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622
- 归档内文件：node-v26.14.0/deps/brotli/c/enc/compress_fragment.c
- 固定 Git 输入：Brotli db24a98aed38a16de78cc05ca15cdd8dc2a0d92d（v1.2.1 tag）、Brotli 初始文件 417107b3ddb04cfd4ddfa7592fed0eb886186281、Snappy 2011 28a64402392c791905d6e1384ea1b48a5cb0b281、Snappy 近时点 0800b1e4c7a9683af0ab3760f1e29e163b0d0f10、Snappy heuristic change d53de18799418e113e44444252a39b12a0e4e0cc、Snappy tags 537f4ad6240e586970fe554614542e9717df7902 和 2b63814b15a2aaae54b7943f0cd935892fae628f。

关键文件哈希（来源均为固定文件或固定 commit:path）：

| 输入 | SHA-256 |
| --- | --- |
| Node tar 内 deps/brotli/c/enc/compress_fragment.c | 0e14cfce93c2a461a5d6be626e9ed30340bab980ccc76f502a23d2c112c7c94f |
| Brotli 417107b3:enc/compress_fragment.cc | be800d8d3fe55e8799a0c64a2917445a83022b919a4ce9874b4a90794fcda188 |
| Snappy 28a644:snappy.cc | e1e54cd12580e5d69bcb3de632d35d14486a87a5c931c17c575f433e8cd478f9 |
| Snappy 0800b1e4:snappy.cc | b21b1760b4393988cffd0fccda918152d7327a39a19dbd8efd5e6b8d7c0402a6 |
| Snappy 0800b1e4:COPYING | 55172044f7e241207117448a4d9d6ba1d0925c8ad66b5d4c08c70adfa9cc3de6 |
| Snappy v1.1.8:snappy.cc | fbb402c5337d44129c665edd9d84afc2fbcd15ba427e51b8b30c06cb815f688e |
| Snappy v1.1.9:snappy.cc | 568f09e91b63cff8e592d070ad571a8c9e88d657829326aaf7ec03cf95f9cd7a |

检出与历史展开命令（需网络）：

    git clone --depth 100 --single-branch --branch master https://github.com/google/brotli.git brotli
    git -C brotli fetch --deepen=2000 origin master
    git -C brotli fetch --depth=1 origin tag v1.2.1
    git clone --depth 100 --single-branch --branch main https://github.com/google/snappy.git snappy
    git -C snappy fetch --deepen=2000 origin main
    git -C snappy fetch --depth=1 origin tag 1.1.8
    git -C snappy fetch --depth=1 origin tag 1.1.9

哈希复算命令：

    shasum -a 256 /private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz
    tar -xOf /private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz node-v26.14.0/deps/brotli/c/enc/compress_fragment.c | shasum -a 256
    git -C brotli show v1.2.1:c/enc/compress_fragment.c | shasum -a 256
    git -C brotli show 417107b3ddb04cfd4ddfa7592fed0eb886186281:enc/compress_fragment.cc | shasum -a 256
    git -C snappy show 0800b1e4c7a9683af0ab3760f1e29e163b0d0f10:snappy.cc | shasum -a 256
    git -C snappy show 0800b1e4c7a9683af0ab3760f1e29e163b0d0f10:COPYING | shasum -a 256
    git -C snappy log --all --before='2016-01-12 00:00' -1 --format='%H %ad %s' --date=iso-strict
    git -C snappy log --all --format='%H %ad %s' --date=short -S'skip++ >> 5' -- snappy.cc

Git history was retrieved only from the official repositories https://github.com/google/brotli.git and https://github.com/google/snappy.git. The clones were isolated under /private/tmp. No builds or tests were run. No shared checkout, Git refs, knowledge files, devices, Host, LAN, Keychain, or UI were changed or accessed.
