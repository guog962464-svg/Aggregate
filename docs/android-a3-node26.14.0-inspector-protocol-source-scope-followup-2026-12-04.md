# A3.6 Inspector Protocol 直接源码范围补核

本记录绑定固定 Node v26.14.0 arm64-v8a/API 24 候选的独立 `deps/inspector_protocol` 归档 `libcrdtp.a`。它不覆盖 `deps/v8/third_party/inspector_protocol` 的另一份源码副本，也不作最终 SPDX 或法律结论。

## 对象与直接输入

- `libcrdtp.a` SHA-256 `8c4e3fc01d03898ca60505b8afc325bc583c520a4746ac2f878ba9a1b12ba1f9`，大小 21986 字节，含 9 个 thin-archive 成员。9/9 对象和 `.o.d` 哈希匹配 static-link 与 compile-input 清单；使用 NDK r30 `llvm-ar p` 独立提取后，9/9 payload 与候选对象字节相同。静态链接对象表中 9 个唯一 member label 合计记录 83 条输出 section；底层 map SHA-256 `191743b8111c001610a8372356eaf82ddef1c2f9a529fdddd1cabcaeeef28722`。
- 9 条 `.o.d` 有 49 条本地输入路径引用、22 个唯一输入：9 个 `.cc` 和 13 个 `.h`。22/22 哈希与 compile-input inventory、固定候选树及 Node v26.14.0 源 tar 一致；所有直接输入都以相同的 Chromium Authors / BSD-style LICENSE-file 注释开头，均无 SPDX 标识。MMD 不含系统头，不能由此声称系统/生成输入闭包完整。
- 文件哈希、对象/depfile 明细、archive member 顺序和编译命令哈希见 [机器清单](android-a3-node26.14.0-inspector-protocol-source-scope-followup-2026-12-04.json)，JSON SHA-256 `ac60461fede4585f0c636100b9e2e715f7443a8628a5773a5a3241c3ecdd5435`。

## 许可来源边界

- `deps/inspector_protocol/LICENSE` SHA-256 `c3ed274b3ee226cd391aae43edd5ecccfb6e3cf39f0026d4df1200c1e9bbc097`；其文本列出源代码和二进制再分发的三项条件及免责声明。9 个 `.cc` 和 13 个 `.h` 均指向该 LICENSE。
- `README.node` SHA-256 `834d3997b658d5600c3a33e26a7fa81f9176bc416b7a262472e54af9a305ab55`，声明上游 URL `https://chromium.googlesource.com/deps/inspector_protocol/`、revision `1b1bcbbe060e8c8cd8704f00f78978c50991b307`、license `BSD` 及 `LICENSE` 文件。此处只确认随 Node 源包保存的声明；本轮没有独立验证该 revision 对应的上游 Git 对象或每个文件是否原样取自该对象。
- 因而仅保留 BSD-3-Clause 作为这 22 个直接源码/头文件的范围候选，不扩展为整个静态归档或最终 DSO 的 SPDX。

## 未闭合项

生成器和导入历史、系统/生成输入、V8 中另一份 Inspector Protocol 副本、最终 ELF 保留范围、NOTICE 适用与分发、whole-component SPDX 及法律复核仍开放；CycloneDX 未改，A3.6 不关闭。本轮只读取既有源码、构建清单和归档；未构建/测试或访问设备/ADB、Host/LAN、Keychain/Keystore、UI。
