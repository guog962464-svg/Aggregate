# Node 26.14.0 SQLite 源码范围补核（2026-12-03）

基线：Aggregate `a241d476a9e89d6f95d5c06116b6833e00891fe2`，以 `git archive` 导出快照。本报告是已核源码范围的工作候选，不是完整组件或最终二进制 SPDX/NOTICE 闭包，也不是法律批准。原候选表将 sqlite 标为 `blessing`、部分证据；本次补充上游发行对应和逐对象范围，不将观察自动转换为 SPDX 表达式。

## 固定来源与上游

固定 Node 源归档 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz` SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。对照本地树与 tar 成员，以下每项逐字节相同：

| Node 路径 | SHA-256 |
| --- | --- |
| `deps/sqlite/sqlite3.c` | `0c657666d819f261cc4007526ad57e1669de9949df7a8ea847aa284a2bf0ee52` |
| `deps/sqlite/sqlite3.h` | `d6c84557261893439b341d2e6c35187ae3ea24fbfd843ad94616f72d89242b8c` |
| `deps/sqlite/sqlite3ext.h` | `48963abfefb41ac329ef9d706acb5eadba952a99a748285c9ded6b5e0942721b` |
| `deps/sqlite/sqlite.gyp` | `66d47d8ed22d8828d372f7b611cdd05d4636a1c644d26d4be72f7f1faddcd665` |
| `tools/dep_updaters/update-sqlite.sh` | `9856c33e87ae6b01fddd3da28da4a7dca668e1b7b4c933802c7be9b1e5f04740` |
| `doc/contributing/maintaining/maintaining-dependencies.md` | `b7c8719c6dba65f7571df911373610a8bfc668302764e8c334a3094ed03ad7ee` |

Node 维护文档将 sqlite 指向 SQLite 项目；更新脚本从 sqlite.org 下载 amalgamation，解压后复制上述三个源码/头文件。脚本表明更新方法，不单独证明本次执行历史。`sqlite3.h:149-151` 指示版本 3.54.1 和 source ID `2026-10-16 14:45:20 555e07ef33f69a0957d24d8e555b702464a131d6f1607f4c3c1e4551e8e6ca76`，与 [SQLite release history](https://sqlite.org/changes.html) 的条目相对应。

从 [SQLite 官方 3.54.1 amalgamation ZIP](https://www.sqlite.org/2026/sqlite-amalgamation-3540100.zip) 取得 2,990,966 字节，SHA-256 `0a9c8e34352dad46006aa82836d5383bff9dc6bc9ce5a60553c05aa30e6ad1f9`；解压后 `sqlite3.c`、`sqlite3.h`、`sqlite3ext.h` 分别与 Node tar 中对应文件逐字节相同，哈希见上表。这证明所列发行文件的字节对应，不证明 Node 的下载历史或独立重建过程。SQLite [下载说明](https://www.sqlite.org/download.html)区分合并文件和原始源码树。

## 许可及合并源码边界

`sqlite3.c:31-40` 和 `sqlite3.h:1-10` 是作者版权放弃文字与 blessing；`sqlite3ext.h:1-10` 亦有同类文字。合并文件包含众多以 `Begin file` 标记的来源，不能把单个开头注释无条件套用到所有段落。SQLite 官方 [版权说明](https://www.sqlite.org/copyright.html)声明项目交付代码由作者投入公有领域、交付代码从头编写，同时区分可能使用其他许可的构建脚本；这是上游对其交付代码范围的声明，而非对本产品完整依赖、辖区效力或每条来源的独立法律认定。

`sqlite3.c:32727-34466` 标记 `printf.c` 段，头部 32728–32732 说其 printf 代码源于 1980 年代并处于公有领域；自身未给 SPDX 标识或 blessing。以 source ID 固定的 [SQLite canonical `src/printf.c`](https://sqlite.org/src/raw/src/printf.c?ci=555e07ef33f69a0957d24d8e555b702464a131d6f1607f4c3c1e4551e8e6ca76) 获取 55,114 字节，SHA-256 `1a3592fcc02461b98824ed18a4472541824b926ff2c469ff90a95448111bba2e`；合并段不含标记行是 55,517 字节，SHA-256 `5fa73bf93469ff183194bf49baa73b7b599ece3747da11ea194e2066ad3aa15d`，两者不逐字节相同。差异包括去除行尾空格、注释掉 `sqliteInt.h` include 和添加 `SQLITE_PRIVATE`/`SQLITE_API` 前缀；头部公有领域声明文字保留，不能由此断言所有差异均仅由已验证生成器造成。其历史来源和合并生成转换未逐项独立审计；不把该声明解释为额外限制或另一个 SPDX ID。完整合并文件所有潜在第三方段落及生成输入未穷尽核实，仍 unresolved。

## 实际对象和依赖的界限

实物 archive 名为 `libsqlite.a`（非 `libsqlite3.a`）：`out/Release/obj.target/deps/sqlite/libsqlite.a` SHA-256 `98f03e8b258096052271aa2cc1ede9e570d695b62e5f6c413ef68cd013fc592d`；NDK `llvm-ar t` 仅列一个 thin 成员 `out/Release/obj.target/sqlite/deps/sqlite/sqlite3.o`，其 SHA-256 `ca16d71ad0f0fb269f0f282c5f0731e849b64446a6ef812d7656ef483d8cf767`，与基线静态对象侧车一致。编译命令直接源是 `../deps/sqlite/sqlite3.c`，启用 FTS3/FTS5、GEOPOLY、PERCENTILE、RBU、RTREE、SESSION 等定义；此对应不证明源文件每个分支的机器码都被保留。

现存 GYP `.o.d` 侧车 SHA-256 `8f6359a6307b41b1a0278f795646ba1f15dd2b2c5ae98c07261538667b213fd4`，依赖行只列 `../deps/sqlite/sqlite3.c`；其命令带 `-MMD` 并指向 `.o.d.raw`，但此次未找到该原始文件，故无法直接复核原始 depfile，不能声称原始依赖完整。基线广泛 compile-input inventory 为对象记录 126 个预处理输入，并在组件同根列出 `sqlite3.c` 和 `sqlite3.h`；那是较广清单，不等同于现存侧车证明 `sqlite3.h` 被这个对象直接读取。合并 C 文件内已嵌入头内容；该事实不替代原始 depfile 证据。

## 复验与未做事项

- `git archive a241d476a9e89d6f95d5c06116b6833e00891fe2 | tar -x -C /private/tmp/aggregate-sqlite-audit-a241d47`。
- `shasum -a 256` 检查上表和对象；用 Python `tarfile.extractfile` 逐路径比较 tar 与树，`urllib.request` 下载 ZIP 后用 `zipfile` 逐文件比较。对于 printf，用上面的固定 URL 下载原始文件，将合并文件两个 `Begin/End file printf.c` 标记之间的字节取出后比较及计算哈希。
- NDK `llvm-ar t out/Release/obj.target/deps/sqlite/libsqlite.a`，读取 `out/Release/.deps/.../sqlite3.o.d` 并核对基线 `docs/android-a3-node26.14.0-compile-commands.jsonl` 与 `docs/android-a3-node26.14.0-compile-input-inventory.json`。
- 项目知识检索采用 Aggregate A3.6 的既有候选和对象清单作为定位线索，并以固定源码/实物核验；本次不改知识记录、BOM、其他报告、Git index/refs，不构建、不测试、不操作设备、Host 或 Keychain。未验证归档签名、完整跨根依赖和构建生成输入、最终二进制代码存留或发货通知。
