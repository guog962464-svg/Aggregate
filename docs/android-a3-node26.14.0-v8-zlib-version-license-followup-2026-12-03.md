# Node 26.14.0 V8 zlib version and license-file follow-up

检查日期：2026-12-03。对象为 Node v26.14.0 candidate source tree 中链接到 `libv8_zlib.a` 的 V8 vendored zlib。该检查只澄清 vendored 版本元数据与 `LICENSE` 文件首行之间的差异，不构成法律审批或整个 V8 许可闭包结论。

## 固定输入与观察

Node 官方 v26.14.0 源码归档的签名/哈希验证见既有研究。本地 candidate tree 为 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0`，目标目录 `deps/v8/third_party/zlib/`：

- `README.chromium` SHA-256 `c9becd7285887ec3b93fa3c67d50bb958131473a863f0c3bc1973f45b1095a51` 将 `Version` 与 CPE 标为 `1.3.1`，记录上游 revision `51b7f2abdade71cd9bb0e7a373ef2610ec6f9daf`、`License: Zlib` 及 `License File: LICENSE`。[Node v26.14.0 固定文件](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/zlib/README.chromium)
- 同目录 `zlib.h` SHA-256 `71e0dcf4cacb6b1674550a3d9407344746d27cdce739e6e25189d0b620b005ed` 定义 `ZLIB_VERSION "1.3.1"` 与 `ZLIB_VERNUM 0x1310`。[Node v26.14.0 固定头文件](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/zlib/zlib.h)
- Node tree 中 `LICENSE` SHA-256 `e1cfcc55c325b3f78cf55df9664abaa066e2271dffe8213347d9fccdfbac8f2c`，首行写 `version 1.2.12, March 27th, 2022`。README 声明的上游 commit [51b7f2ab](https://github.com/madler/zlib/commit/51b7f2abdade71cd9bb0e7a373ef2610ec6f9daf) 的 commit 标题为 `zlib 1.3.1`，其 `zlib.h` 同样定义 1.3.1。
- Node tree `LICENSE` 与上游 commit `LICENSE` **不是字节相同**：Node tree SHA-256 为 `e1cfcc55c325b3f78cf55df9664abaa066e2271dffe8213347d9fccdfbac8f2c`；上游 commit `LICENSE` SHA-256 为 `845efc77857d485d91fb3e0b884aaa929368c717ae8186b66fe1ed2495753243`。剥离版本/版权标题和尾部作者联系方式、折叠空白后，许可正文与三项限制逐字相同。两份文件的展示格式及版本注记仍不同。[上游 LICENSE](https://github.com/madler/zlib/blob/51b7f2abdade71cd9bb0e7a373ef2610ec6f9daf/LICENSE)；[上游 zlib.h](https://github.com/madler/zlib/blob/51b7f2abdade71cd9bb0e7a373ef2610ec6f9daf/zlib.h)

## 结论与限制

该 vendored zlib 的版本身份由 Chromium 元数据、头文件宏和其声明的上游 commit 共同指向 1.3.1；Node tree 的 `LICENSE` 首行是更早的 1.2.12 版本标注。这个旧标注不改变本次观察到的 Zlib grant、免责声明和三项限制文本；但 Node vendored 文件并非声明上游 commit 的原始 LICENSE 字节。保留实际随 Node tag 分发的 `LICENSE` 文本并将 `Zlib` 保持为组件级候选，不从版本标题差异推导额外许可，也不据此宣告 notice 完整或法律批准。

这项检查不证明 `deps/v8/third_party/zlib/` 全目录逐字节等于上游 commit，不替代归档对象到源文件的逐成员构建证明，也不解决 V8 六个 archive 的生成代码 ancestry、完整 NOTICE duty 或法律复核。V8 BOM license 与 A3.6/A4.7 仍开放。

本次只读本地固定源树、向固定上游 commit 读取 `LICENSE` 与 `zlib.h`，并比较哈希/规范化许可正文；未运行 build/test，未访问 Keychain、设备/ADB、Host、LAN 或 UI。
