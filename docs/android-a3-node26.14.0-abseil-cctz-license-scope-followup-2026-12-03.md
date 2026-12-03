# A3.6 Abseil / cctz 来源与许可补核

基线：Aggregate `cfee1e0548b8f612bb5da2880bdba8da0d561b2b`，以 `git archive` 解出到本目录。审查限定 Node v26.14.0、Android arm64 API 24 的既有清单及候选源码包；不构建、不测试、不改共享工作树或索引。此报告不是法律意见，也不是最终 SPDX 表达式或发行许可结论。

## 固定来源

Node [V8 DEPS](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/DEPS) 的 `chromium_url` 是 `https://chromium.googlesource.com`，`third_party/abseil-cpp` 固定在 Chromium 包装仓库提交 `6d5ac0f7d3f0af5d13b78044fc31c793aa3549f8`。包内 DEPS SHA-256 `51a6d11bf330221f4581dd8e3212d123d23dc728a7a15506e37a2c6a33d635a7`。这描述依赖规则，不能单凭它证明 Node 发布包的整棵目录与该提交逐字节相同；本次未完成 Chromium commit 整树比较。

包内 [README.chromium](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/abseil-cpp/README.chromium) 指向 `https://github.com/abseil/abseil-cpp`，revision `6d8e1a5cf00d6a6b26069b0baf0dd9b855a17459`，标明 Apache-2.0、LICENSE，并记载 Chromium 构建文件改写及 patches。它是不同仓库的上游版本，不应与 DEPS 的 Chromium 提交混同。README 哈希 `cef0d52aab43b9b0395556379978196b52c10035707ca43636368aa01809f957`；[根 LICENSE](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/abseil-cpp/LICENSE) 哈希 `c79a7fea0e3cac04cd43f20e7b648e5a0ff8fa5344e644b0ee09ca1162b62747`，为 Apache 2.0 许可文本；该根声明不自动消除文件级例外。

## 110 个成员及证据限度

快照 `docs/android-a3-node26.14.0-static-link-objects.jsonl` 筛选 `archive == libabseil.a` 得 110 条、110 个不同直接源路径，均记录 archive member payload 等于对象字节，且各有正数 map output-section rows。按源目录计：strings 37、time 15、base 14、debugging 14、synchronization 14、crc 8、container 3、hash 2、profiling 2、numeric 1；time 中 10 个为 cctz `.cc`，包括 `time_zone_info.cc`。这些是归档成员对应的直接编译源，不是 110 个直接传给链接器的 object，也不是所有编译输入、所有许可证文件、或最终所有保留代码的完整范围。清单记录表明映射行，具体 section 是否有效保留和相同名字歧义应按原始 map 和字段判断，不能由计数替代原始链接审计。

对本地候选 tar.xz 流式抽取这 110 个路径逐项 SHA-256 比对清单：110/110 相符、无缺失；tar 哈希 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。此检查验证源码包与既有记录的一致性，不独立重跑编译、重验对象内容或重新核对链接 map，也不建立发布包上游签名链。既有 `compile-input-inventory.json` 来源为重跑已捕获编译命令的预处理依赖发现，包含 `tzfile.h` 哈希；仅凭汇总清单不能把该输入归到具体对象或断言其代码最终保留。后续逐对象补核已检查实际 `.o.d` 与原始 linker map，见本报告后续章节；这仍不能证明 `tzfile.h` 中受保护代码被复制进对象或最终 DSO。

## cctz 与 tzfile.h

[Node 包中 tzfile.h](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/abseil-cpp/absl/time/internal/cctz/src/tzfile.h) 第 8–9 行声称本文件处于 public domain，注明 Arthur David Olson 1996-06-05 的澄清；未命名 CC0 或其他 SPDX 许可证。文件 SHA-256 `e3c0262044c3b3abd222319f68a2b3f2beb8610fa90e5f97b89860490250e451` 与 [README 所列 Abseil revision 的同文件](https://github.com/abseil/abseil-cpp/blob/6d8e1a5cf00d6a6b26069b0baf0dd9b855a17459/absl/time/internal/cctz/src/tzfile.h) 实时下载字节一致。该单文件比对不证明全部 Abseil 源码与上游一致。

[README.zoneinfo](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/abseil-cpp/absl/time/internal/cctz/testdata/README.zoneinfo) 提供从 `eggert/tz` 克隆、提取 `tzfile.h` 的更新方法；[tz 项目现行文件](https://github.com/eggert/tz/blob/main/tzfile.h) 亦包含同一 public-domain 声明。此为来源线索及现行对照，并未确定 Node 所含文件的精确 tz 提交或逐步导入历史。cctz 中 `time_zone_info.cc` 和 `.h` 分别有 Google 版权及 Apache 2.0 头；独立的 tzfile.h 声明应单独保留，不能从整个 cctz 的 Apache 头推导覆盖或从 public domain 推导 `CC0-1.0`。文件级声明的法律效果与适用辖区、组合表达式仍待审核。

## 待闭合

1. 已用逐对象 `.o.d` 和原始 linker map 将 `tzfile.h` 依赖关联到四个 cctz 对象及其 map section；尚未证明该头中特定代码被复制进对象或保留在最终 DSO，详见下节。
2. 如需精确溯源，核对 Chromium 包装固定提交、patch 与 Node 包目录差异，并确定 `tzfile.h` 导入 tz 的精确版本和修改史。
3. 审核全部相关头文件、其他文件级声明、NOTICE 和分发义务，确定 SPDX/LicenseRef 表达式以及产品 BOM 和许可证资产，不能用单个根 LICENSE 代替闭包或标记为已完成。

检索：项目知识索引命中 A3.6 既有记录；具体判断以上述固定快照和候选包为准，未更改共享知识记录。项目历史涉及旧版 Node 的许可记录不可直接当作本版本验证。

## 2026-12-03 A3.6 cctz `tzfile.h` 逐对象依赖与链接映射补核

- 在既有 Node v26.14.0 arm64-v8a/API 24 候选构建树中，复核 `libabseil.a` 的 110 个对象：对象 SHA-256 与 `.o.d` SHA-256 均匹配静态链接和 compile-input 清单。110 个 depfile 共含 2,726 次 Abseil 源树直接路径引用、313 个唯一输入；313/313 路径哈希匹配 compile-input inventory 与候选树。
- 四个对象的 `.o.d` 直接列出 `absl/time/internal/cctz/src/tzfile.h`：`time_zone_if.o`、`time_zone_impl.o`、`time_zone_info.o`、`time_zone_lookup.o`。四个 archive member payload 均与对应对象字节相等；对原始 linker map（SHA-256 `191743b8111c001610a8372356eaf82ddef1c2f9a529fdddd1cabcaeeef28722`）重新计数后，四个唯一 member label 分别有 7、24、82、14 条输出 section 记录，共 127 条。它将直接依赖关联到有 map 记录的对象，但不能证明 `tzfile.h` 中具体代码被复制或保留在最终 DSO。
- `tzfile.h` SHA-256 仍为 `e3c0262044c3b3abd222319f68a2b3f2beb8610fa90e5f97b89860490250e451`；其文本声明 public domain，不含 CC0 或 SPDX 标识。未据此推导整组件表达式或法律结论。机器可读的 313 路径和四对象证据见 [JSON](android-a3-node26.14.0-abseil-cctz-object-dependency-followup-2026-12-03.json)，SHA-256 `937079545165ec9f3705ba49cdc99a69a38000cc68740f254ebf588be57ed4d2`。
- CycloneDX 未改。Chromium wrapper 整树/patch 精确来源、tzfile 导入历史、完整头/生成输入与 NOTICE/法律范围仍未闭合，A3.6 保持开放。本轮只读取既有构建产物并生成许可范围记录；未构建、测试或访问 Keychain/Keystore、设备/ADB、Host、LAN 或 UI。
