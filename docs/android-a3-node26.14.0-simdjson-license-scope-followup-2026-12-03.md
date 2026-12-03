# Node 26.14.0 simdjson 列明源码许可范围补核

## 结论与边界

对固定 Node 归档中列明的 `deps/simdjson/simdjson.cpp`，在保留各来源声明、且假定根 Apache 适用于 simdjson 自有部分、fast_float 内嵌段选择 Apache 的前提下，`Apache-2.0 AND BSL-1.0 AND BSD-3-Clause` 可作为**已核四类声明的局部工作候选**；等价地可记其尚未选择分支为 `Apache-2.0 AND BSL-1.0 AND BSD-3-Clause AND (Apache-2.0 OR MIT OR BSL-1.0)`。括号只表达内嵌 fast_float 明示的选择，不能理解成整个组件三选一；表达式不涵盖尚未归属的其他引用或提取代码，也不代表分支已被发行者选择。此候选更完整地列出原表漏掉的 string-view-lite 和 Fuchsia 线索，但仍非完整组件或最终二进制 SPDX、NOTICE 交付证明或法律批准。BSD 为文本比对得到的候选标识；具体来源与适用范围尚待复核。

## 固定源码和构建证据

- 固定 Node 源归档 `node-v26.14.0.tar.xz` SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；本次以流式读取归档，对下列五个成员和已解压本地文件逐字节相等：`deps/simdjson/simdjson.cpp` `3ea5f501cef6c2e16e28095b566feeb56021ca473aaf50aad32102f45d734195`；`simdjson.h` `f3e5ee5f39051960b5ce65762ee4b6919caf270675eb52240ebd92f21a5bcefd`；`LICENSE` `5fa8894e890bd77958f93b165433e0fb0dffa5bc982bfb147e4748e95bad24e5`；`simdjson.gyp` `2dcdf50a5cdf3f3c24391cd9574bbaced5416732470459a0692de96d0a8e5826`；`tools/dep_updaters/update-simdjson.sh` `ce6990e733ed179c1bee25b7e1bff4c8b279774a230113dc0f9f11a51ae9cdc0`。归档位置 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/`；此处哈希是字节身份核对，不是新签名或供应链证明。
- [Node gyp](https://github.com/nodejs/node/blob/v26.14.0/deps/simdjson/simdjson.gyp#L2-L16) 指定唯一直接源码 `simdjson.cpp`。实际 `libsimdjson.a` 是 thin archive（SHA-256 `576c6e16b5b318fed799c1b1161c6cdbbd36a00f41010804f714913dc29eb429`），NDK `llvm-ar t` 列唯一成员 `out/Release/obj.target/simdjson/deps/simdjson/simdjson.o`；现有链接对象侧车第 2062 行记该成员、42 条 link-map 段标签和对象 SHA-256 `9210ef779373586820d98e04ba588291614db08c5d6d2228f82db0933fda1ec4`，本次重算对象一致。thin archive 引用外部对象，侧车的 `archiveMemberPayloadEqualsObjectBytes=true` 是既有记录，不应理解为 archive 内含独立对象字节。
- 同对象 `simdjson.o.d` SHA-256 `0d00b506bbd7183560f840b54b49f2519e689696e7b6f31b271b64caf41e5be7`；实际命令为 Android NDK 30 clang++、`-std=gnu++20 -MMD`，直接源及 depfile 唯一列出的非系统依赖均为 `../deps/simdjson/simdjson.cpp`；未列独立 `simdjson.h`。`-MMD` 不列系统头，不能从此断言完整编译闭包。已有编译输入清单中另有按预处理核查得到的 910 个依赖，和全局 `simdjson.h` 路径；这不是该原始 depfile 将独立头列为输入的证据。该头包含同类 Boost、BSD、fast_float 声明，但未在本次逐段审计，不能用本报告关闭其他编译单元中的头文件许可。
- [Node updater 39–50 行](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-simdjson.sh#L39-L50) 获取 simdjson tag 归档并复制 singleheader `.cpp`、`.h` 和根 LICENSE；本脚本描述常规导入过程，不能单独证明本次具体运行、来源完整性或来源字节一致。固定 `.cpp:1` 自记生成时间、版本 5.1.1，固定 `.h:2718` 同为 5.1.1。上游 [v5.1.1 HACKING](https://github.com/simdjson/simdjson/blob/v5.1.1/HACKING.md) 说明从各 include 展开，generic 代码可能多次复制；本次未成功取得上游 singleheader 原始字节做 SHA 比较，也未重跑生成过程，tag 的对应关系仍是版本与声明线索。

## 逐项声明及来源

以下行号均为固定 Node `.cpp`，上游链接为相应材料；源码中 `begin file` 标记指示合并前的文件边界。完整文件按大小写不敏感 `license|copyright|spdx|permission|public domain|attribution|derived|based on|taken from|adapted from|https?://` 与 `credit` 等词扫描，并人工阅读下述命中上下文。这是关键词覆盖，不能证明所有隐含复制、生成表或没有关键词的归属都已找到。

| 范围 | 可核内容与来源 | 工作判断及限制 |
|---|---|---|
| simdjson 自有部分 | [Node 固定根 LICENSE](https://github.com/nodejs/node/blob/v26.14.0/deps/simdjson/LICENSE) 为 Apache 2.0 文本；`.cpp:1-3` 标为合并生成文件。 | `Apache-2.0` 是自有部分候选；根文本不能覆盖或取消下面的独立声明。 |
| string-view-lite | `.cpp:859-879` 属于条件 `#ifndef SIMDJSON_HAS_STRING_VIEW` 内合并的 `simdjson/nonstd/string_view.hpp`；Martin Moene copyright、Boost 1.0、版本宏 1.8.0。对应 [上游 simdjson 5.1.1 文件](https://github.com/simdjson/simdjson/blob/v5.1.1/include/simdjson/nonstd/string_view.hpp#L1-L20)。 | `BSL-1.0` 源码段候选；此条件分支是否进入该构建预处理结果或机器码未核实。版本宏并不锁定 string-view-lite 的上游提交。 |
| Dragonbox | `.cpp:3589-3614` 的 `to_chars.cpp` 声明对 simple_dragonbox 的移植明确采用 Boost 1.0；参考缓存还标从参考实现逐字取用（`.cpp:3717`）。对应 [上游 simdjson 5.1.1 to_chars.cpp](https://github.com/simdjson/simdjson/blob/v5.1.1/src/to_chars.cpp#L1-L45)。 | `BSL-1.0` 源码段候选；原始 Dragonbox 具体版本/提交未锁定，不能把它未选的其他选项扩大到该移植。 |
| fast_float 内嵌 | `.cpp:4784-4897` 将 `simdjson/internal/fast_float.h` 标为 v8.2.10，明示 `Apache-2.0 OR MIT OR BSL-1.0` 并附三份声明；作者和转换说明保留。对应 [上游文件](https://github.com/simdjson/simdjson/blob/v5.1.1/include/simdjson/internal/fast_float.h#L1-L110) 与 [生成脚本](https://github.com/simdjson/simdjson/blob/v5.1.1/tools/vendor_fast_float.sh#L1-L78)：默认 v8.2.10，下载 release 单头或接受本地文件，重命名符号并将署名转 ASCII。 | OR 仅是该内嵌段的明文选项；脚本允许本地输入，未核生成实际输入/哈希或最终发行者选择。`.cpp:15912-15914,16174` 的另一些 generic 代码也称改编自 fast_float，且在多个架构重复；其确切上游版本及与内嵌段选项的关联没有独立证明，不自动并入 OR 的范围。 |
| PyTorch 指令检测 | `.cpp:12798-12843` 的 `simdjson/internal/instruction_set.h` 与 `.cpp:13130-13175` 的 `internal/isadetection.h` 各有完整三条件 BSD 风格正文、多个权利人和同一第三方 PyTorch URL，标高度修改；对应 [上游 instruction_set.h](https://github.com/simdjson/simdjson/blob/v5.1.1/include/simdjson/internal/instruction_set.h) 和 [isadetection.h](https://github.com/simdjson/simdjson/blob/v5.1.1/src/internal/isadetection.h)。 | 两份均为 `BSD-3-Clause` 工作候选；应保留各权利人和条款，不因重复声明删去。所引 PyTorch URL 为移动的 master，未确定原始提交或版本。 |
| Fuchsia | `.cpp:79715` 在 fallback `validate_utf8` 前注明基于 Google Fuchsia 代码、Apache Licensed。 | 提供 Apache 来源线索；注释未列精确 Fuchsia 文件、修订及 LICENSE 版本；不声称已核具体原始文件或通知。 |
| 其他源码归属线索 | `.cpp:5801,5927` 记 Jakub Jelinek；`.cpp:14383` 及多处架构副本将八位解析 credit 给 Johnny Lee；`.cpp:16249-16255` 等称 Jsonifier 为 prior related work；`.cpp:15912,16174` 等称 adapted from fast_float。 | credit/related work 不自动证明复制范围或新增许可证；这些上游精确版本及代码对应未闭合，尤其 fast_float generic 改编不得直接归于内嵌头的已核 OR。前述 4794 行 Wuffs 是被替换旧路径说明，不以此推断旧代码仍在当前对象。其他算法、论文和 URL 指向均为线索，不一概认为是代码许可。 |

各 `.cpp` 段的固定来源也可直接按 [Node v26.14.0 合并源](https://github.com/nodejs/node/blob/v26.14.0/deps/simdjson/simdjson.cpp) 的上述行号定位。大文件网页可能不呈现，固定归档是本次直接读取依据。

## 尚待闭合

- `.cpp` 中各架构条件、泛型副本、工具链优化及最终链接存留尚未逐段映射到机器码；无需以源码存在推断运行或发行使用。独立 `.h` 在其他对象的消费、910 条预处理依赖的跨根许可证，以及所有生成输入和其他第三方来源仍须核查。
- 将原始来源及适用 NOTICE、第三方版权/分发文件映射到实际发布包；核明 Apache NOTICE、Boost 源码/二进制条件与 BSD 文本适用范围；检查 cross-root、NDK、全构建与发布闭包。未更新 BOM、主计划或候选审计；A3.6 仍 unresolved。
- 上游 `singleheader` 字节、Dragonbox/PyTorch/Fuchsia/fast_float generic 与具体版本的精确匹配、全部无显式关键字的潜在引用尚未核。远程网页不可呈现大文件并不证明源码缺失。全文关键词扫描有词汇与人工识别盲区；不是全面法律清查。

## retrieval_feedback / verified_scope

- 当前项目检索 `A3.6`、`Node26`、`simdjson`、`license scope`；读取 `2026-12-02/aggregate/01a23471-2a73-7c83-9658-182ffb789911__android-apk-bom-verification.md` 的源码候选、Ada 和后续状态，以及仓库现有候选表。`partly adopted` 固定归档、直接对象与局部工作假设的边界；本次以归档字节和实际 depfile 重核，并明确原始 depfile 未列 simdjson.h。项目知识未发现专门 simdjson 补核；未扩大跨项目搜索为无相关结果证明。随后查阅 Node 和 simdjson 官方固定版本材料；未进行全站、全历史检索。
- 仓库隔离 worktree 基线 `5fc4bd543a08e5046e864591c5cb29b212c0cd1f`；仅静态读取现有源码、产物、清单与官方上游材料；未 build/test、重生成、访问设备、ADB、Host、LAN 或 Keychain。未验证上游 singleheader 和 Node 合并源的字节同一性。
