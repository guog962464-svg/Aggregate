# Node 26.14.0 Android 候选：nbytes 直接源码许可范围

2026-12-04；基线 `3dc15a32a0a9fa7de9bc5f8a6450ebdfea2d5edb`。本记录只核对 arm64-v8a/API 24 候选中 `libnbytes.a` 的直接源码和现存构建证据，不修改 BOM 或清单。

## 固定来源和对象

[Node.js 官方 v26.14.0 发布页](https://nodejs.org/en/blog/release/v26.14.0)列出该版本与发行摘要；本地 `node-v26.14.0.tar.xz` 的 SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。以下比对使用这份包、现存候选构建树，以及本基线的 `android-a3-node26.14.0-static-link-objects.jsonl`、`android-a3-node26.14.0-static-link-inventory.json` 和 `android-a3-node26.14.0-compile-input-inventory.json`，不等同于重新构建或签名验证。

- `libnbytes.a` SHA-256 为 `8513c5c3fe09906b24c207ad73b329596eabe32c33b309805ba5baa6558983ef`，与 static-link inventory 一致。NDK r30 `llvm-ar t` 显示唯一成员为绝对路径结尾 `nbytes.o`；与 `.ar-file-list` 的唯一条目顺序一致（1/1），该列表 SHA-256 `ef83da224433da2582e9763511d7ade44a6a4136cc72c9de90a8424658f6b859`。该 thin archive 的 `llvm-ar p` payload 与记录的对象字节一致（1/1），对象 SHA-256 `05fdd55c3037964972bbef314dde8d5f81c3141eec2f171b36fdc485cd7d4790` 与两个对象清单一致（1/1）。thin archive 含路径，其容器哈希不能视为路径无关的构建复现证据。
- 该对象保存的 `.o.d` SHA-256 `280612b152f6759814e4e8305c904cccff3678dbdb35430e4cfd81910a217396` 与 compile-input inventory 一致（1/1）。记录命令使用 NDK r30 `aarch64-linux-android24-clang++` 和 `-MMD`；对象规则直接列出以下两个非系统输入。`-MMD` 省略系统头；清单中的 734 是另行预处理枚举的依赖计数，不是此 depfile 的直接输入数，本次未重放编译器或核验 734 项。

| 直接输入 | SHA-256 | 固定树、源包及 compile-input inventory |
| --- | --- | --- |
| `deps/nbytes/src/nbytes.cpp` | `b49555787f8fe74f5e3915485a268dded486a6afd496cf2f68f4d3c3147cb504` | 三者一致 |
| `deps/nbytes/include/nbytes.h` | `52c5253e3a3675faf8319af36066326f27dfd7ee2a9d6b5a49348007cb6ff12e` | 三者一致 |

源码比对 2/2；上述两份均从固定 tar 成员逐字节对照构建树。清单中源码路径与对象的映射亦为 `nbytes.cpp → nbytes.o`，并不因此证明最终 DSO 的每个 section 均保留。

## 许可证据及限定结论

固定包内 [`deps/nbytes/LICENSE`](https://github.com/nodejs/node/blob/v26.14.0/deps/nbytes/LICENSE) 与构建树逐字节一致，SHA-256 `782ab5b8ae1540c1a2b102fdd00990ed268d4a3a98e90ad7fe724b489d7bb0f2`，亦与 static-link inventory 一致；其标题为 MIT License，版权行是 `Copyright (c) 2024 Node.js`，条款要求在副本或实质部分保留版权和许可声明。对直接源码和头文件做 `copyright|licen[cs]e|spdx|derived|adapted|from |author|https?://` 文本检索，未发现其中额外的显式版权、SPDX 或许可标记；这不是对隐含来源和全部历史的证明。

固定包的 [`README.md`](https://github.com/nodejs/node/blob/v26.14.0/deps/nbytes/README.md) 说明 nbytes 提取了 Node.js 核心的字节处理函数；[`nbytes.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/nbytes/include/nbytes.h) 也提及来自 Node.js 内部的字节处理。结合邻近 LICENSE，可将 **MIT** 保留为这两份直接 nbytes 文件的源码范围工作候选；源码提取历史和任何继承声明未在本次逐版本追溯，不能仅凭此断言完整组件或二进制的最终 SPDX、NOTICE 或法律批准。系统头、整个预处理闭包、实际链接 section 保留、干净构建 provenance 和发行义务仍需独立核验。

本次仅静态读取和哈希核对，未运行构建、测试或设备操作。
