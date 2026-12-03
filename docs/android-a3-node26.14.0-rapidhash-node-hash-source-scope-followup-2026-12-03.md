# 2026-12-03 Node v26.14.0 rapidhash-v8 与 Node hash 来源范围

## 固定输入

本核查针对固定 Node v26.14.0 源码包 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。所用对象映射侧车 `android-a3-node26.14.0-static-link-objects.jsonl` SHA-256 为 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`；编译输入清单 `android-a3-node26.14.0-compile-input-inventory.json` SHA-256 为 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`；文件级文字扫描 JSON SHA-256 为 `a7337c522a094d12b76127ad91fcb86119b01da1f5fed5af30d2614fd7373534`。

## V8 vendored rapidhash-v8

固定 Node 树中的 `deps/v8/third_party/rapidhash-v8/README.chromium`（SHA-256 `55fdfa94991eded67597c73be1fc1757ff64c9d6839d4312aead6468c92fe732`）记录上游 URL、revision `588978411df8683777429f729be5213eb1bfd5f3`、包级 License `BSD 2-clause`，并说明该目录是从 Chromium 拷贝并含本地改动。Chromium 129.0.6668.70 的同名 README 也列出这一 revision 和 BSD 2-clause，并记录移除其他许可文件以及后续局部改动；这属于供应商元数据，不等于对 Node 包内每个文件作了法律判定。

从固定上游 revision 读取的原始文件与 Node 树逐文件比较如下：

| 路径 | Node 固定树 SHA-256 | pinned upstream 原始文件 SHA-256 | 对比 |
| --- | --- | --- | --- |
| `deps/v8/third_party/rapidhash-v8/rapidhash.h` | `cf8b281fa181f326f5a9e54ef771676b5c33a15cd409b14f84748abd573334a4` | `f57de5bf8eb6f0b86be9a6b3ea0893b56fd9a27709a903d21b235dbc8dc3b8b5` | 字节不同；Node 文件头仍有 BSD-2-Clause 文本。 |
| `deps/v8/third_party/rapidhash-v8/secret.h` | `105f18fae2b46a2b0747c6618f782d30a3938f8031ba59c9d802c6bba59b8291` | `ca01ff9b0aa0ea8f741f3802ec10df5440bca13ff53f5d754366fb50d66dde74` | 字节不同；Node 文件含 public-domain / Unlicense 声明和 Wang Yi 署名。 |
| `deps/v8/third_party/rapidhash-v8/LICENSE` | `db672df7faf793fbe28b8074fdd10822363e1525816b45c9627754885de842b0` | `b8e376aed40d481f1a001c20883918c18dae72ba307c8abe4188189deca52316` | 去除 Node 文件末尾多出的一个换行后字节相同；文本为 BSD-2-Clause。 |

文件级扫描记录将 `secret.h` 绑定到 `deps/v8/src/numbers/hash-seed.cc`：`libv8_base_without_compiler.a(hash-seed.o)` 侧车序号 261，对象 SHA-256 `b4754d909e0bd153ff0ea4a670fe86856f64208229ce72dbd25d24821a75562e`，源 SHA-256 `816b6dd7729d9dd07bb691f756e3c2b53851f656a6a80d09db044766a4f2e30d`；对应 depfile SHA-256 `1f93596d8d97da397b862bab0806195cbd2e2f32989a07a288d66a5e7f56066c`，清单标记其与 compile-command 对应。固定 `secret.h` 第 37 行直接包含 `rapidhash.h`，所以该被扫描的源文件也引入这份本地头。静态侧车还标记 archive member payload 与对象字节相同，并记录该成员有 8 条链接 map 输出段记录。

因此当前固定树同时存在 BSD-2-Clause 目录/实现头许可文字和 `secret.h` 内的 Unlicense/public-domain 来源文字。上游 README 的包级 BSD 标签以及本地 `secret.h` 的内嵌文字都应保留为各自范围的证据；本报告不将其合并成 `AND`、`OR` 或 whole-component SPDX，也不判断 NOTICE 的最终适用范围。

## Node 自有 hash 实现的独立输入路径

`src/node_hash.h` SHA-256 为 `4a65e0400ba78c8cbae0f0025263f930f58691e7e38973a744779d897c2a2dc8`。其注释将 Node 实现描述为基于 rapidhash V3 和 wyhash，分别归属 Nicolas De Carli（MIT）与 Wang Yi（public domain / The Unlicense）；注释本身不能确定逐段复制范围或整文件表达式。

该头文件是另一个对象的编译输入：`src/node_sockaddr.cc` → `libnode_base.a(node_sockaddr.o)`，侧车序号 80，对象 SHA-256 `02eac5d79c8b5c528d89f71938b78677bf0eb4b4da7b6c5e23222eec0250209d`，源 SHA-256 `a798d7d6bc77b448adade53af85b4d523fdd1c754a838dded7361cf5c0301cea`；对应 depfile SHA-256 `00279e05b30bf9a79c33980b55f8065ffedc2b62533127da946e443506678070`，清单标记其与 compile-command 对应。它是 `src/` 下的 Node 实现路径，不应与 `deps/v8/third_party/rapidhash-v8` 目录内的 V8 vendored 文件混成一条归档许可结论。

### Node hash 文件的版本历史

按 GitHub Node 仓库的 tag 范围文件历史查询（`path=src/node_hash.h&sha=v26.14.0`），返回的文件引入提交为 `56b941af4ab3b500c1960b575da406e6bc5f8848`，父提交为 `d4cec263c47664eb135b7c087d012313aabda7e0`。该提交新增 `src/node_hash.h`，同一提交也将头文件加入 `node.gyp` 并改动三个消费者；提交信息将变更描述为 QUIC hash 改进，并通过 trailer 指向 Node PR #62620。该提交中的 `src/node_hash.h` 原始字节 SHA-256、`v26.14.0` 标签下原始文件 SHA-256 和固定 Node 源包成员 SHA-256 均为 `4a65e0400ba78c8cbae0f0025263f930f58691e7e38973a744779d897c2a2dc8`。PR 分支提交 `4d06ebbac81bcc3669105ceee699581cf46da848` 中对应新增文件 patch 与该 tag 范围提交的新增文件 patch 文本 SHA-256 同为 `6d5f2989d2f366594bb322038d5821049a32e2bb1130afc9c8238ee76230d8fa`。

Node 引入提交内的注释把实现描述为基于 rapidhash V3，并注明复用了 rapidhash 的读取策略和 secret 常数，且称核心混合函数与 wyhash 的 `wymum/wymix` 相同；这为 Node hash 的上游来源链增加了版本历史证据。该说明和 patch 身份不判定哪些表达式/常数构成受保护代码，也不证明完整依赖、Node 历史构建输入、NOTICE 适用范围或最终组件 SPDX。GitHub PR 的状态不作为本报告结论。

## 未决范围

本次核实了固定源文件内容、供应商 README 记载、直接编译输入和对象侧车关系。没有做源码片段复制判定、预处理后许可归属、最终 `libnode.so` 代码保留、NOTICE 适用范围或法律结论；没有修改 CycloneDX/BOM。V8 与 Node hash 相关组件表达式保持未决。

## 一手来源

- [Chromium 129.0.6668.70 rapidhash README.chromium](https://chromium.googlesource.com/chromium/src/+/129.0.6668.70/third_party/rapidhash/README.chromium)
- [rapidhash.h at pinned upstream revision](https://github.com/Nicoshev/rapidhash/blob/588978411df8683777429f729be5213eb1bfd5f3/rapidhash.h)
- [secret.h at pinned upstream revision](https://github.com/Nicoshev/rapidhash/blob/588978411df8683777429f729be5213eb1bfd5f3/secret.h)
- [LICENSE at pinned upstream revision](https://github.com/Nicoshev/rapidhash/blob/588978411df8683777429f729be5213eb1bfd5f3/LICENSE)
- [Node v26.14.0 node_hash.h](https://github.com/nodejs/node/blob/v26.14.0/src/node_hash.h)
- [Node tag-scoped source introduction commit `56b941a`](https://github.com/nodejs/node/commit/56b941af4ab3b500c1960b575da406e6bc5f8848)
- [Node PR #62620 branch commit `4d06eb`](https://github.com/nodejs/node/commit/4d06ebbac81bcc3669105ceee699581cf46da848)
- [Node tag-scoped history API query](https://api.github.com/repos/nodejs/node/commits?path=src%2Fnode_hash.h&sha=v26.14.0&per_page=10)
- [Node PR #62620](https://github.com/nodejs/node/pull/62620) (the commit trailer reference; this report does not infer PR merge status)

本轮只读固定源码/清单，读取 pinned upstream 原始文件，并核对 GitHub tag 范围文件历史、引入提交与 PR patch 元数据；未构建、测试或访问设备、ADB、Host、LAN、Keychain/Keystore 或 UI。
