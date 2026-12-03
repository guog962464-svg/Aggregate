# Node 26.14.0 固定源码的 SPDX 候选第二人复核

从修改前的 23 项候选表出发，11 项在已核源码范围可保留候选，11 项观察到需要缩小范围或复核的混合许可来源。Node 维护导入流程与固定源码归档为 zstd 的 BSD-3-Clause 选项提供支持性证据，作为一个额外源码范围候选记录；这不是最终二进制许可选择声明。所有记录仍保留法律复核待办，BOM 保持 incomplete。

## 逐组件结论

| 组件 ID | 原候选 | 当前证据范围 | 直接源对象数 | 证据及例外 |
|---|---|---|---:|---|
| abseil | `Apache-2.0` | 部分证据；完整表达式待定 | 110 | Apache 根声明可核。cctz 的 tzfile.h 单独声明公有领域且没有给出许可证标识；不推断 CC0。 `deps/v8/third_party/abseil-cpp/LICENSE`、`deps/v8/third_party/abseil-cpp/README.chromium:4`、`deps/v8/third_party/abseil-cpp/absl/time/internal/cctz/src/tzfile.h:8-9` |
| ada | `MIT` | 部分证据；完整表达式待定 | 1 | MIT 根文本可核。ada.o 读取 ada.h，其内嵌的 tl::expected 附 CC0-1.0 dedication。 `deps/ada/LICENSE-MIT`、`deps/ada/ada.cpp:3`、`deps/ada/ada.h:1992-2007` |
| brotli | `MIT` | 可保留源码候选 | 35 | 根 MIT 文本与链接源码中的 MIT 声明一致。 `deps/brotli/LICENSE`、`deps/brotli/c/common/constants.c:1-4` |
| cares | `MIT` | MIT / BSD-3-Clause 源码线索；组件及通知范围待复核 | 91 | 91 个 archive source 均与 inventory 哈希匹配；90 个源码显式标 `SPDX-License-Identifier: MIT`，1 个 Bionic 来源 `ares_sortaddrinfo.c` 标 BSD-3-Clause。两份 ISC 风格授权文字文件（`inet_net_pton.c`、`inet_ntop.c`）也各显式标 MIT；`ares_math.c` 提及 public-domain snippets。仍需检查共享头文件及完整通知范围，不能给整个组件定最终表达式。 `deps/cares/LICENSE.md`、`deps/cares/src/lib/ares_sortaddrinfo.c:3-36`、`deps/cares/src/lib/inet_net_pton.c:2-18`、`deps/cares/src/lib/inet_ntop.c:2-17`、`deps/cares/src/lib/util/ares_math.c:24-31` |
| highway | `Apache-2.0` | 部分证据；完整表达式待定 | 7 | README 声明 Apache。abort.cc 的两个独立 SPDX 标记没有写 AND 或 OR；不得猜测连接词。 `deps/v8/third_party/highway/LICENSE`、`deps/v8/third_party/highway/README.chromium:8-9`、`deps/v8/third_party/highway/src/hwy/abort.cc:1-4`、`deps/v8/third_party/highway/src/hwy/abort.h:1-4` |
| histogram | `CC0-1.0 OR BSD-2-Clause` | 可保留源码候选 | 1 | 根文本明示另提供 BSD 二条款作为选择，直链实现亦明确指向 CC0 1.0。 `deps/histogram/LICENSE.txt`、`deps/histogram/LICENSE.txt:1-14`、`deps/histogram/src/hdr_histogram.c:1-5` |
| icu | `Unicode-3.0` | 部分证据；完整表达式待定 | 457 | 根 LICENSE 第 41 行明列 Unicode-3.0；45 行起列第三方条款。直接归档源含 double-conversion 三条 BSD 条款和 punycode 独立授权；其余 LICENSE 段落需逐项归属。 `deps/icu-small/LICENSE`、`deps/icu-small/LICENSE:41-50`、`deps/icu-small/source/i18n/double-conversion-bignum-dtoa.cpp:1-22`、`deps/icu-small/source/common/punycode.cpp:19-37` |
| inspector_protocol | `BSD-3-Clause` | 可保留源码候选 | 9 | 独立 Chromium 三条件文本与直接归档源的 BSD-style 指示相符。 `deps/inspector_protocol/LICENSE`、`deps/inspector_protocol/crdtp/cbor.cc:1-3`、`deps/inspector_protocol/LICENSE:3-15` |
| libffi | `MIT` | 可保留源码候选 | 9 | 独立 MIT 正文与 C/汇编头一致。构建工具清单与该 9 条链接记录分离。同目录 dlmalloc.c 没有列入该次编译输入，单凭目录存在不增添 CC0。 `deps/libffi/LICENSE`、`deps/libffi/src/prep_cif.c:6-23`、`deps/libffi/src/aarch64/sysv.S:3-19`、`deps/libffi/LICENSE-BUILDTOOLS:1-9` |
| llhttp | `MIT` | 可保留源码候选 | 3 | README 明确 MIT；两份许可不同的 copyright 行均保留。三个直接源归入本组件。 `deps/llhttp/LICENSE`、`deps/llhttp/LICENSE-MIT`、`deps/llhttp/README.md:482-484`、`deps/llhttp/src/api.c:1-4` |
| merve | `MIT` | 可保留源码候选 | 1 | 目录内独立许可是 MIT；合并翻译单元来自该目录，单个成员。 `deps/merve/LICENSE-MIT`、`deps/merve/merve.cpp:1-4` |
| nbytes | `MIT` | 可保留源码候选 | 1 | 目录内独立许可是 MIT，nbytes.cpp 与其头文件归入该组件。 `deps/nbytes/LICENSE`、`deps/nbytes/src/nbytes.cpp:1-4` |
| ncrypto | `MIT` | 可保留源码候选 | 2 | 仅限 ncrypto 自有源码的推断。README 说明是 Node 内部 crypto 实现，Node 根 LICENSE 49–52 行给出外部库例外。ncrypto 无独立许可，不覆盖 OpenSSL。 `LICENSE`、`deps/ncrypto/README.md:1-5`、`deps/ncrypto/ncrypto.cc:1-3`、`deps/ncrypto/engine.cc:1-3`、`LICENSE:49-52` |
| nghttp2 | `MIT` | 可保留源码候选 | 26 | 目录 COPYING 给出 MIT，归档中的 sfparse.c 同时含组件及另一作者的 MIT 文本，需要保留两份归属。 `deps/nghttp2/COPYING`、`deps/nghttp2/lib/sfparse.c:4-22`、`deps/nghttp2/lib/sfparse.c:770-790` |
| openssl | `Apache-2.0` | 部分证据；完整表达式待定 | 1097 | README 声明 Apache。siphash.c 含参考实现的 CC0，aes_core.c 标注公有领域，LPdir_unix.c 给出另一可选授权；rbtree.c 又明确记载作者同意 OpenSSL 按 Apache 分发，不能从 BSD 关键词一概推导 AND。 `deps/openssl/openssl/LICENSE.txt`、`deps/openssl/openssl/README.md:169-173`、`deps/openssl/openssl/crypto/siphash/siphash.c:10-23`、`deps/openssl/openssl/crypto/aes/aes_core.c:13-24`、`deps/openssl/openssl/crypto/LPdir_unix.c:4-24`、`deps/openssl/openssl/crypto/rbtree/rbtree.c:12-19` |
| simdjson | `Apache-2.0` | 部分证据；完整表达式待定 | 1 | 合并 .cpp 明选 Boost-1.0（SPDX BSL-1.0），还含多选许可和三条 BSD 条款。根 Apache 仅覆盖部分证据。 `deps/simdjson/LICENSE`、`deps/simdjson/simdjson.cpp:3601-3606`、`deps/simdjson/simdjson.cpp:4789-4791`、`deps/simdjson/simdjson.cpp:12817-12832` |
| simdutf | `MIT` | 部分证据；完整表达式待定 | 1 | 根声明 MIT，simdutf.o 的 .h 内嵌 PyTorch 来源并附三条 BSD 条款；.cpp 有 Fuchsia Apache 来源说明。 `deps/v8/third_party/simdutf/LICENSE`、`deps/v8/third_party/simdutf/README.chromium:7-8`、`deps/v8/third_party/simdutf/simdutf.h:802-837`、`deps/v8/third_party/simdutf/simdutf.cpp:13153` |
| sqlite | `blessing` | 部分证据；完整表达式待定 | 1 | 合并文件和独立 .h 可见 blessing。内嵌 printf.c 在自身头部仅声明公有领域，未给出 SPDX ID 或 blessing。证据支持 blessing 文件/段落候选；该观察不构成附加限制或另一个许可证 ID。 `deps/sqlite/sqlite3.c`、`deps/sqlite/sqlite3.h`、`deps/sqlite/sqlite3.c:31-40`、`deps/sqlite/sqlite3.h:1-10`、`deps/sqlite/sqlite3.c:32727-32732` |
| uv | `MIT AND BSD-2-Clause AND ISC` | 可保留源码候选 | 36 | 根许可、LICENSE-extra 的 tree.h/inet.c 明确对应，编译输入 tree.h、直接源 inet.c 及另外的 ISC 风格输入可核。 `deps/uv/LICENSE`、`deps/uv/LICENSE-extra`、`deps/uv/LICENSE-extra:27-36`、`deps/uv/include/uv/tree.h:1-19`、`deps/uv/src/inet.c:1-17`、`deps/uv/src/heap-inl.h:1-12` |
| uvwasi | `MIT` | 可保留源码候选 | 9 | 目录 MIT 文本和 9 条该目录源码映射对应，外部 libuv 的独立归属另计。 `deps/uvwasi/LICENSE`、`deps/uvwasi/src/clocks.c:1-5` |
| v8_zlib | `Zlib` | 部分证据；完整表达式待定 | 17 | README 与 Zlib 文本可核。Node 固定 V8 `DEPS` 将 `third_party/zlib` 固定到 Chromium zlib 子仓库提交 `980253c1cc835c893c57b5cfc10c5b942e10bc46`，所核四个导入文件与该修订逐字节匹配；但两个实际链接源文件仍指向 Chromium 父仓库根 `LICENSE`，该子仓库 pin 不固定父仓库 `LICENSE`。不要把 README 的 Zlib 归到全组件；17 个成员的许可/通知范围仍未闭合。详见 [V8 zlib pinned DEPS follow-up](#2026-12-03-v8-zlib-pinned-deps-revision-follow-up)。 `deps/v8/DEPS:49,534-535`、`deps/v8/third_party/zlib/LICENSE`、`README.chromium:10-11`、`cpu_features.c:1-6`、`google/compression_utils_portable.cc:1-6` |
| zlib | `Zlib` | 部分证据；完整表达式待定 | 19 | 同样存在直接编入的 Chromium BSD-style adler32_simd.c；单列的 NDK cpufeatures 另行审查。 `deps/zlib/LICENSE`、`deps/zlib/README.chromium:10-11`、`deps/zlib/adler32_simd.c:1-6` |
| zstd | `BSD-3-Clause` | Node 导入材料支持 BSD 源码范围候选；法律复核未完成 | 26 | 固定 Node 源码归档只保留 BSD `LICENSE`；维护脚本在校验上游归档后，仅复制 `lib` 与 `LICENSE`，不复制 GPL `COPYING`。26 个 `libzstd.a` 对象/源码记录哈希匹配，含明确允许选择 BSD 或 GPLv2 的 `debug.c`。这支持将 BSD 记为 Node 维护源码树的范围候选，但不证明最终二进制的许可选择，也不是最终组件 SPDX 或法律批准。 |

## 2026-12-03 zstd BSD source-candidate evidence follow-up

- 固定 Node v26.14.0 源归档 SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622` 的成员列表包含 `deps/zstd/LICENSE` 与 `tools/dep_updaters/update-zstd.sh`，不包含 `deps/zstd/COPYING`。本地解包树与归档哈希记录一致；BSD license 文件 SHA-256 为 `7055266497633c9025b777c78eb7235af13922117480ed5c674677adc381c9d8`，`debug.c` 为 `7ab1ea104acf3243fc1cd4e6d2514046f1dfc1101c7c676145c8da080e8c24ca`，Node updater 为 `38caa8eb9b5097be4572a904eb87d8c50a7fa132cfaac0abfdd1077fad3ab65c`。
- Node updater 从上游版本化 tarball 下载后调用 SHA-256 校验，删除现有 vendored zstd 树，再移入上游 `lib`、`LICENSE`、GN/GYP 文件；脚本没有移入 `COPYING`。`debug.c` 自身说明可在 BSD root LICENSE 与 GPLv2 COPYING 之间选择；`zstd.gyp` 把 `lib/common/debug.c` 纳入 `libzstd.a`。静态链接 inventory 中 26 个 `libzstd.a` 成员对应 26 个唯一 zstd 源文件，源 SHA 全部匹配记录，其中 `debug.o` 对应上述 `debug.c`。
- 因此，本审计将 `BSD-3-Clause` 记为 Node v26.14.0 vendored zstd 的源码范围候选，替代原表“实际发行选择未知”的描述；这是基于 Node 导入流程与固定源码归档内容的证据判断，不是 Node 对最终二进制许可选择的明文声明。GPL 选项没有被认定为已选；本项不代表法律批准或整个 Node DSO/产品包的完整 SPDX。未修改 CycloneDX，BOM、NOTICE 交付与 A3.6 法律门槛继续开放。

## 2026-12-03 c-ares direct-source license scope follow-up

- 固定 Node v26.14.0 源码的静态链接 inventory 列出 `libcares.a` 91 个 archive member，对应 91 个唯一直接源码路径。本轮在固定源码树重算 91/91 SHA-256，均与 inventory 记录一致。
- 90 个源文件显式标为 MIT：87 个包含 MIT License 头部文本，另有 3 个文件通过 SPDX MIT 标记；其中 `inet_net_pton.c` 与 `inet_ntop.c` 的 grant 文本采用 ISC 风格措辞，但各自 SPDX 标为 MIT。唯一直接 BSD 标记是 `ares_sortaddrinfo.c`，注明源自 Android Bionic 并含 BSD-3-Clause 正文。`ares_math.c` 自身标 MIT，同时说明使用 public-domain snippets；该注释没有标出具体 snippet 边界或独立 SPDX identifier。
- 代表输入哈希：`deps/cares/LICENSE.md` `460f5e768fda3752ca2169a95df062578a10fb126bfd65f3b9b1a1bed2f84807`；`ares_sortaddrinfo.c` `92dc5f95fde4f47e387541a83eef426c48642dd4014226496c354bdfadd396ee`；`inet_net_pton.c` `6ca38e3f4c1dd7446c23c72344181697dcce54300a2b5b752eb7856b0a8e0b8c`；`inet_ntop.c` `a7627bdf345bba7fa320a54e4fc4c6480b30cf9cf2f47396790d18bb341da538`；`ares_math.c` `fd7ef1b1d37d10ec38a9565d3b85e0a591e7e5642ec2435ef9e4dfb765bf4007`。
- 这比原候选表的三条例外路径提供更完整的直接 archive-source 计数，但不覆盖编译器包含的共享头文件、完整 notice 文件集合，也不作 MIT/BSD/public-domain 的最终组件级法律表达式判断。`cares` 与 package-only CycloneDX 的 license 闭包保持 unresolved；未修改 BOM。

## 输入和核对方法

- `/private/tmp/aggregate-a8-macos-test-rerun-9487a6c/docs/android-a3-node26.14.0-license-research.md` SHA-256 `9c97a910c4b85b57312b54ce14ebabad498f681f47cbe65d49ee54fde53e1617`
- `/private/tmp/aggregate-a8-macos-test-rerun-9487a6c/docs/android-a3-node26.14.0-static-link-inventory.json` SHA-256 `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`
- `/private/tmp/aggregate-a8-macos-test-rerun-9487a6c/docs/android-a3-node26.14.0-static-link-objects.jsonl` SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`
- `/private/tmp/aggregate-a8-macos-test-rerun-9487a6c/docs/android-a3-node26.14.0-compile-input-inventory.json` SHA-256 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`
- `/private/tmp/aggregate-a8-macos-test-rerun-9487a6c/docs/android-a3-node26.14.0-uv-license-scope-followup.json` SHA-256 `f153403819dbd248fb0360e71556ca235570fb08ca3e0215602aa629fa460bd8`
- `/private/tmp/aggregate-a8-macos-test-rerun-9487a6c/docs/android-a3-node26.14.0-ncrypto-license-scope-followup.json` SHA-256 `65071eb8e096d8d8ad6fad25b89175f177f69083618a7fc1bcba10d43f955a16`
- 固定源归档 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz` SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。全部 72 个选定源码、许可证与元数据路径也直接对照 tar 成员字节，均与本地源码树相同。
- 对照修改前静态清单的 38 个许可证证据行均匹配；23 项的 1960 条直接对象记录的源文件 SHA-256 全部匹配。检查各组件同根的已记录预处理输入及直接源码（共 3474 个按组件计数的不同路径）；单个头文件是否被该组件对象读取以 .o.d 再核。
- 每个对象的源码路径、哈希和 archive member 绑定，关键证据行、整文件 SHA-256 及适用的 .o.d 哈希详见同目录 audit.json。Python 标准库扫描 SHA-256、完整直接源码及同根预处理输入的授权文字，并人工核对上下文、许可授予和选择分支。可原地用 `PYTHONDONTWRITEBYTECODE=1 python3 scan.py` 和 `PYTHONDONTWRITEBYTECODE=1 python3 audit.py` 重跑。
- 对应 BOM 时应按修改前 sourceComponents[].id 对接到源码组件。多个组件可能进入同一 archive；不按 archive 名一对一复制表达式。Node 根 MIT 只及自有代码，V8、NDK cpufeatures、compiler-rt、libunwind 仍待解决；libc++_shared.so 是另一个 runtime。未读取或验证正在编辑的 CycloneDX，以其当前文件和统计为未知。
- 组件候选仅限列明源码，第三方来源文字、预处理输入及机器码之间不建立权利判定或发货选择。未核全部跨根依赖、生成过程、对象中具体代码存留、许可证随包交付或 NOTICE。对公有领域单独说明，未将该说明折算为 SPDX ID。未作法律结论。

## 2026-12-03 V8 zlib pinned DEPS revision follow-up

- **Supersedes：**此前[许可研究记录](android-a3-node26.14.0-license-research.md)中把 Node 固定源码的 Chromium zlib 导入版本记为“未固定”的说法。固定 Node v26.14.0 源归档 SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；其中 `deps/v8/DEPS` SHA-256 `51a6d11bf330221f4581dd8e3212d123d23dc728a7a15506e37a2c6a33d635a7`，第 534–535 行将 `third_party/zlib` 固定到 Chromium 子仓库提交 `980253c1cc835c893c57b5cfc10c5b942e10bc46`（[固定 Node DEPS](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/DEPS#L534-L535)）。
- 在 Node 源码树与该归档成员之间逐字节比较，以下五个固定路径全部相同：`deps/v8/DEPS`；`deps/v8/third_party/zlib/README.chromium` SHA-256 `c9becd7285887ec3b93fa3c67d50bb958131473a863f0c3bc1973f45b1095a51`；`LICENSE` SHA-256 `e1cfcc55c325b3f78cf55df9664abaa066e2271dffe8213347d9fccdfbac8f2c`；`cpu_features.c` SHA-256 `c1504072e83f8187aaaf73430ffb2464384b17e544eb2e243f4c3029d555fca7`；`google/compression_utils_portable.cc` SHA-256 `5213dd083af3d7099251413e0fe8988ffe998b0dbee68722899910c480aea933`。后四个文件还与 Chromium 官方 Gitiles 固定提交中的对应字节逐一相同（[README.chromium](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46/README.chromium)、[LICENSE](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46/LICENSE)、[cpu_features.c](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46/cpu_features.c)、[compression_utils_portable.cc](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/980253c1cc835c893c57b5cfc10c5b942e10bc46/google/compression_utils_portable.cc)）。
- 静态对象侧车第 3593 行把 `cpu_features.c` 绑定到 `libv8_zlib.a(cpu_features.o)`，对象 SHA-256 `fd14b4e5de5f58675c97cd02c4039bc42ac5f7cef66e30c6b0d5e68743f6f699`，输出段标签 9 行；第 3607 行把 `google/compression_utils_portable.cc` 绑定到 `libv8_zlib.a(compression_utils_portable.o)`，对象 SHA-256 `7ced7000a41f6ef8ca718e12a2b2c279088f794c98f208af711b736bfc96c696`，输出段标签 11 行。两条记录均标记 archive payload 与对象字节相同。两份源码头都指向 Chromium 根仓库 BSD-style `LICENSE`；`README.chromium` 则声明 zlib 1.3.1、`Zlib`，并说明 `google/` 为 Chromium additions。
- 结论仅更正为“Chromium `third_party/zlib` 子仓库 revision 已固定，并对所列文件完成字节对应”。该 pin 不固定 Chromium 父仓库根 `LICENSE` 的版本，也不证明 17 个 archive members 的完整许可表达式、最终选择或通知适用范围。`v8_zlib` whole-archive 仍 unresolved；CycloneDX 未修改，未作法律结论。
