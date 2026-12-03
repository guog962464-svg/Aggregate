# 2026-12-03 Node v26.14.0 OpenSSL 3.5.9 source-scope follow-up

## 范围和固定输入

本核查仅处理固定 Node v26.14.0 源码包中 OpenSSL 3.5.9 的许可来源线索及 `libopenssl.a` 对象源路径。Node 源归档 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz` SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；其中 `deps/openssl/openssl/VERSION.dat` 标明 3.5.9。

核验输入为静态链接侧车 `android-a3-node26.14.0-static-link-objects.jsonl`（SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`）和编译输入清单 `android-a3-node26.14.0-compile-input-inventory.json`（SHA-256 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`）。此处比较的是固定解包树和已存在的清单/侧车，不是干净重建，也没有验证上游 tag 签名或最终动态库中的代码保留范围。

从固定源树读取 `VERSION.dat` 指向的 `openssl-3.5.9` 上游 tag 原始文件，并逐字节比较了下表六个文件；每项 Node 树与 tag 文件 SHA-256 完全一致。这是逐文件匹配，不表示整个 Node vendored tree 都等于 OpenSSL 上游 tag。

| 文件 | SHA-256 |
| --- | --- |
| `LICENSE.txt` | `7d5450cb2d142651b8afa315b5f238efc805dad827d91ba367d8516bc9d49e7a` |
| `README.md` | `f68c351048c11bd8499b9d6ef8b283386d4544cc556fd2679a2ff2b1c50a378b` |
| `crypto/siphash/siphash.c` | `c4ccb2e4b59c5cce86918cb5858a856dd0834ad245dafdb3716de9d740af7f32` |
| `crypto/aes/aes_core.c` | `a70bf52702b68dbd07c7ef376e88c5b926b1a99ccfb43bef1225a59e3ab98287` |
| `crypto/LPdir_unix.c` | `5b08afaef95f9fae98635c98d767c3180fb237aa70da612df8fe76dae127d895` |
| `crypto/rbtree/rbtree.c` | `0accdbb47d1c02bf55ac482d937319956c5bb01f6c05c09fb11b7fe9a9dd59e0` |

## 对象和源路径核对

`libopenssl.a` 有 1,107 条静态对象记录，每条记录恰有一个源路径：1,097 条 `sourceComponentId=openssl`，另 10 条是 `deps/openssl/config` 下的生成源并标作 Node。1,107 条源路径均唯一；逐条重算固定 Node 解包树的源 SHA-256，1,107/1,107 与静态侧车一致。10 条 config 源的文件头也均含 OpenSSL Apache-2.0 声明。静态侧车与编译输入清单按归档序号、对象路径/哈希和源路径/哈希逐项对应，1,107/1,107 一致；静态侧车为 1,107 条记录均标记归档成员 payload 等于对应对象字节。`external/perl/Text-Template-1.56/LICENSE` 不在这 1,107 条直接归档源路径中。

| 直接归档源 | 成员 | 侧车序号 | 对象 SHA-256 | 本地观察到的声明边界 |
| --- | --- | ---: | --- | --- |
| `crypto/siphash/siphash.c` | `siphash.o` | 747 | `9352c416e87a0f9526fec2380f95cc0ca437ab4e1add3f33f8d84b7cbe828c39` | 文件头为 OpenSSL Apache-2.0；随后的 SipHash 参考实现段包含 CC0 1.0 dedication。记录两个文本范围，不推导整文件表达式。 |
| `crypto/aes/aes_core.c` | `aes_core.o` | 97 | `4bd8e0ee72ad4ffebf7ce644f3c40f9b96ea8cbc6b389a29e4c346845a3129ba` | 文件头为 Apache-2.0；内嵌 Rijndael 实现段另有 public-domain 声明和免责声明。片段归属/覆盖范围未作法律判定。 |
| `crypto/rbtree/rbtree.c` | `rbtree.o` | 700 | `4fa3b8f18834c0a867f3f26544f92c900fadde968f0252fb2f4ec81d9fa68179` | 文件头为 Apache-2.0；说明原始代码也见于 OpenBSD BSD-licensed tree，并记载作者同意修改版由 OpenSSL 按 Apache 2.0 发布。这条授权记录不能外推至其他文件。 |
| `crypto/aria/aria.c` | `aria.o` | 103 | `5aa3d641528ea0391962b50e9ddd7389df847d3b3e26e581942c46114f345092` | 源文件 SHA-256 `0b3d584f0823ce98ec4bc36460c5a0e9fa3c50ac00b987f03d835bd9aef52361`；有 OpenSSL Apache-2.0 文件头，另在第 18 行称“Public domain version is distributed above”。此文字是来源线索，不据此给整文件或归档分配许可。 |
| `crypto/chacha/chacha_enc.c` | `chacha_enc.o` | 254 | `3318d711d6e8ae79cfc963b6f6710925ec9a3d7f11739dbbfe991498fbb3c45a` | 源文件 SHA-256 `6bff8a2e69892124567ebf1ca3905918240d25eae6e1728a514aea6603c2a660`；有 OpenSSL Apache-2.0 文件头，第 10 行称其改编自 D. Bernstein 的 SUPERCOP 公有领域代码。未核定精确上游修订或复制片段范围。 |

`crypto/LPdir_unix.c` 的 SHA-256 `5b08afaef95f9fae98635c98d767c3180fb237aa70da612df8fe76dae127d895` 出现在编译输入清单的 `dependencies` 路径记录中，大小为 5,032 bytes；但它没有出现在 `libopenssl.a` 静态侧车的任何 `sourcePaths`。其源码同时写有 Apache-2.0 声明和另一组 BSD two-clause 条款。现有清单只支持将它作为编译输入/来源范围线索，不能据此声称它对应归档成员或已链接代码。

## 许可范围判断

OpenSSL 3.5.9 的 README 声明项目采用 Apache License 2.0；固定 LICENSE.txt 与上游 tag 完全匹配。该项目层声明及大部分对象源的归属支持继续把 Apache-2.0 保留为研究候选。与此同时，已映射到归档的 `siphash.c` 与 `aes_core.c` 含嵌入来源声明；`rbtree.c` 有明确的 Apache 再授权说明；`aria.c` 与 `chacha_enc.c` 也各自包含公有领域来源文字。后两条仅是文件中的来源/改编说明，不证明完整文件的许可、精确复制范围或二进制保留情况。`LPdir_unix.c` 虽显示另一授权文本，但目前没有直接归档源映射。不能只根据一个 README、单个双重标记或同一目录推导整个 archive 的 AND/OR 表达式。

## ncrypto 对象引用的 OpenSSL 头文件输入

全目标 `.o.d` 跨根清单指出两个 ncrypto 对象依赖 `deps/openssl/openssl`。本次重新读取两个实际 `.o.d` 并验证其 SHA-256 与 compile-command 记录一致：`libncrypto.a(ncrypto.o)` 对应 86 个不同 OpenSSL 头路径、86 次路径引用；`libncrypto_engine.a(engine.o)` 对应 80 个不同路径、80 次引用。合并去重后为 90 个文件、166 次引用。90/90 文件哈希同时匹配全目标跨根清单、8,760 项 compile-input inventory 和固定 Node 26.14.0 源树。

对这 90 个输入文件的首部逐行检查，71 个文件包含 OpenSSL Project Authors 版权行及字面文本 `Licensed under the Apache License 2.0`，没有文件包含 `SPDX-License-Identifier`；其余 19 个文件没有命中这两类字面行，这不表示它们没有适用条款。固定 Node 标签中的 [示例头 `asn1err.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/openssl/openssl/include/openssl/asn1err.h) 可见该 Apache 2.0 头部声明；固定树的 [`LICENSE.txt`](https://github.com/nodejs/node/blob/v26.14.0/deps/openssl/openssl/LICENSE.txt) SHA-256 为 `7d5450cb2d142651b8afa315b5f238efc805dad827d91ba367d8516bc9d49e7a`。

逐文件路径、哈希、引用次数及命中行号见 [机器可读交叉核对](android-a3-node26.14.0-ncrypto-openssl-header-input-audit-2026-12-03.json)，SHA-256 `c0287c66825885e5678fcaf86d69926c82ab7858d77e3a802491212d8426224a`。这些是编译依赖路径和文件头许可文字观察：不证明内联代码复制或最终机器码保留，不把 Apache 头文本直接转成整个 ncrypto/OpenSSL archive 的表达式，也不关闭 NOTICE 适用范围和法律复核。BOM 未变。

仍未完成的范围包括未由本次 90 条输入路径覆盖的头文件闭包及其来源、每个嵌入片段/条件编译分支的许可覆盖、生成文件的输入闭包、最终链接实际保留代码、NOTICE 适用范围和发行义务，以及法务审查。因此 `openssl` 保持 `partial-source-evidence`，whole-component SPDX expression 与 BOM 均不更新。

## 上游一手来源

- [OpenSSL 3.5.9 README](https://github.com/openssl/openssl/blob/openssl-3.5.9/README.md)
- [OpenSSL 3.5.9 LICENSE.txt](https://github.com/openssl/openssl/blob/openssl-3.5.9/LICENSE.txt)
- [SipHash source](https://github.com/openssl/openssl/blob/openssl-3.5.9/crypto/siphash/siphash.c)
- [AES core source](https://github.com/openssl/openssl/blob/openssl-3.5.9/crypto/aes/aes_core.c)
- [LPdir Unix source](https://github.com/openssl/openssl/blob/openssl-3.5.9/crypto/LPdir_unix.c)
- [Red-black tree source](https://github.com/openssl/openssl/blob/openssl-3.5.9/crypto/rbtree/rbtree.c)
- [ARIA source in fixed Node v26.14.0](https://github.com/nodejs/node/blob/v26.14.0/deps/openssl/openssl/crypto/aria/aria.c)
- [ChaCha source in fixed Node v26.14.0](https://github.com/nodejs/node/blob/v26.14.0/deps/openssl/openssl/crypto/chacha/chacha_enc.c)

本轮只读固定源码/清单并获取上述 tag 原始文件进行字节比较；未改 CycloneDX/BOM、未构建或运行测试，未访问 Keychain、手机/ADB、Host、LAN 或 UI。
