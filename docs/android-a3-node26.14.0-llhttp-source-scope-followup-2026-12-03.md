# A3.6 llhttp 直接源码范围补核

基线为固定 Node v26.14.0 arm64-v8a/API 24 候选构建和源码 tar。本记录只覆盖 `libllhttp.a` 的链接对象、四条直接编译输入和随树附带的 MIT 文本，不是最终 SPDX 或法律意见。

## 对象与直接输入

- `libllhttp.a` SHA-256 `33b335033704e0991f2ee7e6b02e05f013ddec0583bb8a785810781805903321`，含 `llhttp.o`、`api.o`、`http.o` 三个成员。3/3 对象与 `.o.d` SHA 匹配静态链接和 compile-input 清单；3/3 thin-archive payload 与对象字节相同。原始 linker map（SHA-256 `191743b8111c001610a8372356eaf82ddef1c2f9a529fdddd1cabcaeeef28722`）对三个唯一 member label 记录 10 条输出 section。
- 三个 depfile 合计有 6 条 `deps/llhttp/**` 路径引用、4 个唯一输入（3 个 C 源和 `llhttp.h`）。4/4 哈希匹配 compile-input inventory、候选树和 Node v26.14.0 固定源 tar。4 个输入都没有 MIT 文件头或 SPDX 标识；现有证据将这三个源文件映射到归档对象，但不补齐其生成历史。

## MIT 文本和许可资产

- `deps/llhttp/README.md` 的 LICENSE 段明确称软件按 MIT 授权。随树存在 `LICENSE`、`LICENSE-MIT` 与 README 内嵌文本；三个文本从 MIT grant 正文开始经空白规范化后相同。文件标题/版权行格式不同：`LICENSE` 使用 `MIT License` 与 `Copyright © 2018 Fedor Indutny`；另两处使用说明式标题和 `Copyright Fedor Indutny, 2018.`。完整文件 SHA-256 保存在机器清单。
- 因此 MIT 保留为源码范围候选，但来源文件头均未声明许可证；生成器/导入历史、两份许可资产及 README 文本的交付关系、whole-archive/DSO 表达式和 notice 义务仍需确认。没有把 README 的声明扩写成最终二进制 SPDX。

## 待闭合

完整生成/上游来源、系统及生成输入、NOTICE 适用与打包、whole-component SPDX、最终 DSO 保留范围和法律复核仍开放；CycloneDX 未改，A3.6 不关闭。逐对象/逐输入 JSON 见 [机器清单](android-a3-node26.14.0-llhttp-source-scope-followup-2026-12-03.json)，SHA-256 `a347ef91da67646184a627ab1c3b8806221c6227b5a94c4682db9dcb010827ad`。本轮只读取既有构建与源码产物；未构建、测试或操作设备/ADB、Host/LAN、Keychain/Keystore、UI。
