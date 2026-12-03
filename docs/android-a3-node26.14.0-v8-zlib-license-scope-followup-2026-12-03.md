# Node 26.14.0 V8 zlib 许可来源补核

2026-12-03；仓库基线 `6bc91f71ee94bc373007996a8846c6f06cd6bd2b`。仅审阅固定 Android arm64 API 24 候选的 V8 vendored zlib 直接源及映射；不宣称整个组件、最终二进制 SPDX/NOTICE 闭包或法律批准。

## 来源与许可范围

Node [v26.14.0 官方源码包](https://nodejs.org/dist/v26.14.0/node-v26.14.0.tar.xz) SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`，本次重新计算；此前签名验证记录见 [release signature](android-a3-node26.14.0-release-signature-verification.json)，本次未重验签名。[V8 DEPS:534-535](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/DEPS#L534-L535) 固定 Chromium zlib **子仓库** `980253c1cc835c893c57b5cfc10c5b942e10bc46`；DEPS SHA-256 `51a6d11bf330221f4581dd8e3212d123d23dc728a7a15506e37a2c6a33d635a7`。包内 [README.chromium](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/zlib/README.chromium) SHA-256 `c9becd7285887ec3b93fa3c67d50bb958131473a863f0c3bc1973f45b1095a51`，标明 Zlib、1.3.1、原始 zlib revision `51b7f2abdade71cd9bb0e7a373ef2610ec6f9daf`，说明 `google/` 为 Chromium 自有补充和存在优化/修改；此 revision 与 Chromium 子仓库 pin 不同。[LICENSE](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/zlib/LICENSE) SHA-256 `e1cfcc55c325b3f78cf55df9664abaa066e2271dffe8213347d9fccdfbac8f2c` 首行标 1.2.12；[zlib.h](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/zlib/zlib.h) 定义 1.3.1。版本文字差异和与上游 LICENSE 比较见 [既有复核](android-a3-node26.14.0-v8-zlib-version-license-followup-2026-12-03.md)。15 个直接 zlib `.c` 文件的文件头均指向 `zlib.h` 的版权许可；`trees.c` 还注明 `detect_data_type()` 由 Cosmin Truta freely provided。文件头和 zlib 文本支持针对这些直接源码的 `Zlib` 工作候选，但未穷尽内嵌片段及全部头文件，不将此候选直接用于两个 Chromium 文件或完整归档。

[cpu_features.c](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46/cpu_features.c) 和 [google/compression_utils_portable.cc](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46/google/compression_utils_portable.cc) 开头均指向 Chromium **父仓库**的 BSD-style LICENSE。此前认为该子仓库 pin 本身不直接标出父根版本；现在可更窄地定位来源：[子仓库提交元数据](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46) 的 `GitOrigin-RevId` 是 Chromium 父仓库提交 `316a6c0430502d68ab136bfbc8a1e7e341b55bf8`，提交说明及 `Cr-Commit-Position` 一致；[父提交](https://chromium.googlesource.com/chromium/src/+/316a6c0430502d68ab136bfbc8a1e7e341b55bf8) 同步了同一变更。该父提交下两个对应文件的字节 SHA 分别与 Node tar 一致，父提交的 [根 LICENSE](https://chromium.googlesource.com/chromium/src/+/316a6c0430502d68ab136bfbc8a1e7e341b55bf8/LICENSE) SHA-256 `368cca1106be99d39ecd32a38d8305585d802a475effb66380b91ffc9bcf709b`，为三条款 BSD 文本。对这两个文件，`BSD-3-Clause` 是以这条来源链为依据的文件范围候选；不是将父仓库其他源码或完整 archive 判为该许可，也没有确认所有历史贡献或最终 notice。源码 pin 对应的是该快照父版本，不单凭此断言两文件原始创作时的历史根版本。

不要把 V8 的 `cpu_features.c` 与 NDK 的 `deps/android/cpu-features.c` 混同：后者在独立 `libzlib.a(cpu-features.o)`，源 SHA `1b8a88eb7d3a5437d17e12475539398d3e1c5eef13d85941679841254af0a8f5`，归 `ndk_cpufeatures`，已有单独许可与 NOTICE 未闭合记录；Node `deps/zlib/cpu_features.c` 又是另一条 `libzlib.a` 路径。相同 basename 或功能不能互换归属。

## 归档、对象和链接段

[static object rows](android-a3-node26.14.0-static-link-objects.jsonl) SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`；[inventory](android-a3-node26.14.0-static-link-inventory.json) SHA-256 `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`；固定薄归档 `libv8_zlib.a` SHA-256 `544d5eb6984bf52f8aa1d479fa9d2c2e53288e724dbb553135ec004600966ebd`，NDK `llvm-ar t` 列出 17 条独立对象路径，顺序与表中 inventory 一致。逐项 `llvm-ar p` 输出与各工作树对象字节相同；17 个对象哈希均匹配侧车，各直接源码 SHA 与侧车、固定 Node tar 成员、固定 Chromium zlib 子仓库对应文件全部匹配。薄归档引用外部文件，`ar p` 的读取依赖当前路径存在，归档哈希本身不包含对象 payload。17 个原始 depfile 哈希均与 [compile input inventory](android-a3-node26.14.0-compile-input-inventory.json) 中对应项一致。

固定 link map SHA-256 `191743b8111c001610a8372356eaf82ddef1c2f9a529fdddd1cabcaeeef28722`；重新解析 map 中 `libv8_zlib.a(path):(.section)` 行，17 个 member 标签共 208 行，各标签均有行，符合 inventory。输出段标签表示该次链接 map 记录了相应输入段；它不证明对象每个函数、整个源码或所有条件分支均保留，也不直接证明许可证或通知闭包。“10 个 retained objects”来自 [2026-11-20 旧报告](android-a3-license-source-followup-2026-11-20.md) 的 Node **24.22.3 / NDK r28c** 候选，不是本 Node 26.14.0 的计数。

下表 SHA 均为源码 SHA-256；全路径为 `deps/v8/third_party/zlib/` 加表中 source。对象 SHA、完整路径及 map 段行数以可复验侧车为准：

| member | source | source SHA-256 | map 段行 |
| --- | --- | --- | ---: |
| `adler32.o` | `adler32.c` | `e47831f9eaffc530e2f6f9720266d94e74eed9fe5c2082473d3afb9cf8880c13` | 6 |
| `compress.o` | `compress.c` | `6df7d075f084e8834cf7e188ab889e5390e80c744d11d2c0a7638d5bfd9e59db` | 5 |
| `cpu_features.o` | `cpu_features.c` | `c1504072e83f8187aaaf73430ffb2464384b17e544eb2e243f4c3029d555fca7` | 9 |
| `crc32.o` | `crc32.c` | `95d5b6dcb855ef71d84688c16c3238ae7d2a37f01c1c5a842907d707da9a846f` | 16 |
| `deflate.o` | `deflate.c` | `eb2eb5e88cb13f81b64bc3c6caa3e8da88f2d550ca9e9a9031de16a58440aa8e` | 28 |
| `gzclose.o` | `gzclose.c` | `35ea6e991a63095f797d8c4cc25817fac7a7155c2ba7dcdbbf648f7871c7ea40` | 3 |
| `gzlib.o` | `gzlib.c` | `059266b27178381f6b5c47b735504f4d828fd8bfaac8ba42077bc591e5513891` | 19 |
| `gzread.o` | `gzread.c` | `cc288dc27252399323e97c30a50803f5ec70757ea17be10306a13636093c7512` | 15 |
| `gzwrite.o` | `gzwrite.c` | `469b1e58932ea11bdda2a153f6655f7b3c13254240fae157181b49ed1bc93b47` | 15 |
| `infback.o` | `infback.c` | `dd28b080126b37ff08bea5cffd53a3d0703b32272d78b0f57f0f516ead2c29ce` | 8 |
| `inffast.o` | `inffast.c` | `c43c280cf9539223886ca00cc81c80ba25ebe5f58d5bc8d13fc457d403addb6e` | 3 |
| `inflate.o` | `inflate.c` | `69ea904d353e41a7f764f21f06c6fdab78da95c90d217f62c2f9810405658061` | 25 |
| `inftrees.o` | `inftrees.c` | `5d4f335221d2dc76f17abd2577d92c2d7baf68fa6d7f23373b360830493d1563` | 8 |
| `trees.o` | `trees.c` | `05319a5f007d33fbc3b5a5dc17c2913e0ac06dd354acdea9d58ea5765e18444e` | 25 |
| `uncompr.o` | `uncompr.c` | `04dca5e31b3b8a17d1806426f66f0c539f4184d657e149d40be07070c6227b52` | 4 |
| `zutil.o` | `zutil.c` | `8ced40d8c88588811edd2bdb35b7439983d5e1f8e9e32b8a3b244731f3c317b7` | 8 |
| `compression_utils_portable.o` | `google/compression_utils_portable.cc` | `5213dd083af3d7099251413e0fe8988ffe998b0dbee68722899910c480aea933` | 11 |

## 复验方法及边界

```sh
T=/private/tmp/aggregate-node-26.14.0-static-2026-12-01
N="$T/node-v26.14.0"
AR=/Users/guo/Library/Android/sdk/ndk/30.0.16248370/toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-ar
A="$N/out/Release/obj.target/tools/v8_gypfiles/libv8_zlib.a"
shasum -a 256 "$T/node-v26.14.0.tar.xz" "$T/libnode-26.14.0.link.map" "$A" docs/android-a3-node26.14.0-static-link-objects.jsonl
"$AR" t "$A"
# 逐个用表中的 source、inventory 中 objectPath 验证，以下为一个示例：
P=deps/v8/third_party/zlib/cpu_features.c
O="$N/out/Release/obj.target/v8_zlib/deps/v8/third_party/zlib/cpu_features.o"
tar -xOf "$T/node-v26.14.0.tar.xz" "node-v26.14.0/$P" | shasum -a 256
shasum -a 256 "$N/$P" "$O"
"$AR" p "$A" "$O" | shasum -a 256
curl -fsSL 'https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46/cpu_features.c?format=TEXT' | base64 -D | shasum -a 256
curl -fsSL 'https://chromium.googlesource.com/chromium/src/+/316a6c0430502d68ab136bfbc8a1e7e341b55bf8/LICENSE?format=TEXT' | base64 -D | shasum -a 256
```

上述 map 段计数按包含 `libv8_zlib.a(` 且匹配 `):(.section)` 的输入行分 member 统计，并非数全部文本匹配或只计 `.text`；依赖源和编译命令可从 inventory 与 `*.o.d` 检查。头文件（包括 `contrib/optimizations/insert_string.h` 等）及条件编译分支、工具链与生成输入的完整许可来源未逐一闭合；depfile 不能证明机器码中的每项保留。父提交 LICENSE 的字节和两份源码匹配缩小了原先父版本未知的缺口，但不等于对全部修改、引用片段或 notice 义务完成审计。实际最终 SPDX 表达式、是否需 LicenseRef、选择及 NOTICE 对应、产品分发内容均待核。BOM 未修改。

检索反馈：查询当前 Aggregate 知识记录 A3.6、V8 zlib、980253c1；部分采用 `2026-12-02/aggregate/01a23471-2a73-7c83-9658-182ffb789911__android-apk-bom-verification.md` 中固定子仓库和不外推许可的结论，新增子仓库 GitOrigin 父提交证据以缩小此前父版本不明的范围；其完整范围未闭合结论仍有效。本次未构建、测试、提交、推送或访问设备/ADB/Host/Keychain；未修改共享工作树及知识索引。
