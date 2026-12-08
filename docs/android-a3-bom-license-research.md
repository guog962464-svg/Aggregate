# A3 NodeProbe Release BOM license mapping

> **当前制品状态（2026-11-24）：**精确 notice-updated APK/AAB BOM 现有 68/70 library rows 带 `licenses` 字段；`libnode.so` 使用由静态链接 inventory 推导的 provisional SPDX 表达式，JNI bridge 与 aggregate V8 两行仍未解析。该候选依赖未在本 checkout 独立重读的 linker map；两个自定义 `LicenseRef` 在当前 SPDX-expression 表示中没有逐 token 关联到 CycloneDX 1.6 license text 对象的字段，且尚无法律审查。详见本文末尾的本日复核。

> **CycloneDX 1.6 schema nuance：**独立 license 对象支持 `text` 附件；但 `licenseChoice` 要么是多个 license 对象列表，要么是单个 SPDX expression。expression 结构没有把其中每个 `LicenseRef` token 映射到文本对象的字段，因此当前 BOM 仍不能直接表示该逐项关联。见 [CycloneDX 1.6 JSON schema/reference](https://cyclonedx.org/docs/1.6/json/) 的 `licenseChoice` 与 `license.text` 定义。

## Candidate identity and baseline coverage

This mapping is locked to the unsigned, arm64-v8a NodeProbe Release candidate built from Node.js `24.22.3` / mobile `24.22.3-0`, upstream Node commit `e63cab040c09d43ceef8cb35508c40044614e906`, mobile source tree `f693fe78e1540052404756a6c83c1b12e4c01315` (source archive SHA-256 `6df67207ad3c607269e09622d170e9b1e3ed58e9c3b5e399f6cc5855f835028b`), recipe commit `d4aedf536d035bf4eeab7a7a6e18b73d154d0ea5`, and Android NDK r28c `28.2.13676358`. The official [Node.js v24.22.3 archive](https://nodejs.org/download/archive/v24.22.3) and [upstream commit](https://github.com/nodejs/node/commit/e63cab040c09d43ceef8cb35508c40044614e906) identify the source base; the candidate tree/archive hashes identify the mobile build input.

| Baseline artifact (before candidate license mapping/refresh) | Artifact SHA-256 | Baseline BOM SHA-256 before candidate mapping |
|---|---|---|
| APK | `73194712af04098a6ae34e9b9cf4696c363e9e97a048fd0c5b5cc7bb2d9209fd` | `919c2a8b2bd2bcb2d74401de84f7528c24e641b531ede71188b786cb9c2b6b8a` |
| AAB | `3f98f1cc9ddc376ada3752648a10640c4d2cc24e757ee5ef722333cc161671cf` | `d77b5040f8ef52477fab20a9edb956c196caf3538928d2482bfa3adc11deca56` |

The pre-refresh baseline BOMs each had 95 components: 70 libraries and 25 license/notice files. The two Maven libraries already have machine-readable `Apache-2.0`, so Gradle runtime license-field coverage is **2/2**:

- `pkg:maven/org.jetbrains/annotations@13.0` — Maven POM names “The Apache Software License, Version 2.0”; POM SHA-256 `965aeb2bedff369819bdde1bf7a0b3b89b8247dd69c88b86375d76163bb8c397` ([Maven Central POM](https://repo.maven.apache.org/maven2/org/jetbrains/annotations/13.0/annotations-13.0.pom)).
- `pkg:maven/org.jetbrains.kotlin/kotlin-stdlib@2.4.0` — POM names `Apache-2.0`; POM SHA-256 `8194ff79a9ee24a7fa3f74a6b179c04a1859de8b987a4f0983056e59451721de` ([Maven Central POM](https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/kotlin-stdlib/2.4.0/kotlin-stdlib-2.4.0.pom); [published module metadata](https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/kotlin-stdlib/2.4.0/kotlin-stdlib-2.4.0.module), SHA-256 `c24a47dcbd9295d776f443be41d77ac245309601ed053711dee2b0254be02db6`).

Before the candidate mapping, 68 library rows had no CycloneDX `licenses` field; these were 26 `node-static-source` components, 39 `node-static-archive` components, and 3 packaged binary libraries. Source-file hashes below were rechecked against the candidate source tree and NDK r28c package. The dated [static-link inventory](android-a3-node-static-link-inventory-2026-11-19.json), then-current SHA-256 `733b13ac5e88a33cf5d90f79dea687f140ba2f7aafff6b8819ba8e8e0c8c4a69`, records archive names, hashes, source-component IDs, and the license mapping as it existed before the 2026-11-20 refresh; the BOM archive components carry the exact versions and SHA-keyed refs. Each archive’s `aggregate:source-component-ref` maps it to the source ID below. `N/A (revision-pinned)` and “no independent version” are the BOM’s values, not inferred versions. The AAB has the same component/version identities; archive paths use `base/` prefixes. The baseline BOM files were `/private/tmp/aggregate-nodeprobe-release-24.22.3-2026-11-19/nodeprobe-release.apk.cdx.json` and `nodeprobe-release.aab.cdx.json`.

## Source-component mapping

“Candidate” means the exact source license text supports the SPDX expression shown for metadata consideration; it is not legal approval. Expressions use identifiers from the [SPDX License List](https://spdx.org/licenses/). Node source links point to the official upstream base commit; listed SHA-256 values are from the exact candidate source snapshot. Static archive rows inherit their source ID’s result unless the exact linker-map evidence records an archive-specific license candidate and notice set; the latter takes precedence for that archive only.

| BOM source ID; component/version; static archive rows | Candidate expression / status | Primary license evidence in candidate (source URL, file, SHA-256) |
|---|---|---|
| `abseil` — Abseil C++, `N/A (revision-pinned)`; tree `0c238961d286add66f17451a3a2bd6a322d52616`; 1 archive | Candidate `Apache-2.0` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/third_party/abseil-cpp/LICENSE), `deps/v8/third_party/abseil-cpp/LICENSE`, SHA-256 `c79a7fea0e3cac04cd43f20e7b648e5a0ff8fa5344e644b0ee09ca1162b62747` |
| `ada` — Ada URL parser, `4.0.0`; tree `d49a2b1df300c3e56a26d49423613774e3c6f28e`; 1 archive | Candidate `MIT` | [LICENSE-MIT](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/ada/LICENSE-MIT), `deps/ada/LICENSE-MIT`, SHA-256 `af0d7d2cef91fc243cf4ad98570b03d1f26f5e0227cad0f5f4a7376e2feb3160` |
| `brotli` — Brotli, `1.2.1`; tree `5021321458e49c8500b65381af67f0c6a6601281`; 1 archive | Candidate `MIT` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/brotli/LICENSE), `deps/brotli/LICENSE`, SHA-256 `3d180008e36922a4e8daec11c34c7af264fed5962d07924aea928c38e8663c94` |
| `cares` — c-ares, `1.34.9`; tree `3358c1f6905466c2c596e7a9df91a2f83396dfc8`; 1 archive | Candidate `MIT` | [LICENSE.md](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/cares/LICENSE.md), `deps/cares/LICENSE.md`, SHA-256 `460f5e768fda3752ca2169a95df062578a10fb126bfd65f3b9b1a1bed2f84807` |
| `highway` — Highway, `N/A (revision-pinned)`; tree `8ff0c677454219b9e10b43d46f08f09e11466ce9`; 1 archive | Candidate `Apache-2.0`; source-version provenance remains flagged in the inventory | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/third_party/highway/LICENSE), `deps/v8/third_party/highway/LICENSE`, SHA-256 `43070e2d4e532684de521b885f385d0841030efa2b1a20bafb76133a5e1379c1` |
| `histogram` — HdrHistogram C, `0.11.10`; tree `b7afc8aead4398054f67ea5b7b7596f864ab26e7`; 1 archive | Candidate `BSD-2-Clause OR CC0-1.0`; the file explicitly offers both the public-domain/CC0 route and BSD-2-Clause | [LICENSE.txt](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/histogram/LICENSE.txt), `deps/histogram/LICENSE.txt`, SHA-256 `c124afa369aae960fa33f6944c82e161e482f2e998d6f07b37ae2c018f3c6c69`; SPDX identifiers: [CC0-1.0](https://spdx.org/licenses/CC0-1.0.html), [BSD-2-Clause](https://spdx.org/licenses/BSD-2-Clause.html) |
| `icu` — ICU4C lite, `78.3`; tree `cfffb3ac9c0d833c72cc4709e7bf5aadc6e34d3e`; 3 archives | Candidate `Unicode-3.0` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/icu-small/LICENSE), `deps/icu-small/LICENSE`, SHA-256 `e55522d81edc687a341a4411e0776e54ca654e90147f354a90458aaced4116af`; identifier: [Unicode-3.0](https://spdx.org/licenses/Unicode-3.0.html) |
| `inspector_protocol` — Chromium Inspector Protocol / CRDTP, `0 (revision 1b1bcbbe060e8c8cd8704f00f78978c50991b307)`; tree `524fdbd1adf8e20eaa1e466b40692d06748725b4`; 1 archive | Candidate `BSD-3-Clause` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/inspector_protocol/LICENSE), `deps/inspector_protocol/LICENSE`, SHA-256 `c3ed274b3ee226cd391aae43edd5ecccfb6e3cf39f0026d4df1200c1e9bbc097` |
| `llhttp` — llhttp, `9.4.4`; tree `e737e476f64059eb88fff336691c46ad1122644a`; 1 archive | Candidate `MIT`; both source license files identify MIT | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/llhttp/LICENSE), SHA-256 `628168d68bb5a8a17e0bbefb3bd74e326e1edc20583d76f52f457c82c921867d`; [LICENSE-MIT](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/llhttp/LICENSE-MIT), SHA-256 `ebca854e0134cd256d673627c20499f42577eb74bacf08b9f25b626a73c91277` |
| `merve` — merve, `1.2.2`; tree `af794e5328bcdea40f030f58ade509fdd513b9c8`; 1 archive | Candidate `MIT` | [LICENSE-MIT](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/merve/LICENSE-MIT), `deps/merve/LICENSE-MIT`, SHA-256 `cd7b1dbf8003a68f06d4fc84afa797d6e7a5d5d64b2ccd381485f711620dd60a` |
| `nbytes` — Node.js nbytes, `0.1.4`; tree `82170c253b09d68d5fc2da7e0fc192a424777ee8`; 1 archive | Candidate `MIT` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/nbytes/LICENSE), `deps/nbytes/LICENSE`, SHA-256 `782ab5b8ae1540c1a2b102fdd00990ed268d4a3a98e90ad7fe724b489d7bb0f2` |
| `ncrypto` — Node.js ncrypto internal implementation, `Node.js 24.22.3 (no independent version)`; tree `1061c6dd919700cbf86444f0f8930e4b3ed2cfe8`; 2 archives | Candidate `MIT`, based on the pinned README identifying Node-maintained internal crypto implementation and the Node project license scope for non-external Node code; source/archive mapping remains subject to legal review. | [README.md](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/ncrypto/README.md), `deps/ncrypto/README.md`, SHA-256 `eac7f233d33572e73765164256a7c92c207099722d59bd32c0e5e3a82b0ce292`; candidate root [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/LICENSE), SHA-256 `c373dabed995013e091b1908996a69a1647ef19d400e6c1fd4b7fb06d8bc0f66` |
| `ndk_compiler_rt` — Android NDK compiler-rt builtins, `28.2.13676358 / Clang 19.0.1`; 1 archive | Candidate `NCSA OR MIT`. The r28c NOTICE explicitly says compiler-rt is dual licensed under the University of Illinois “BSD-Like” license and MIT, and allows the user to choose either. | [NDK r28c release](https://github.com/android/ndk/releases/tag/r28c), installed package `toolchains/llvm/prebuilt/darwin-x86_64/NOTICE` lines 520–524, SHA-256 `f96f763beb66a7ba7a667647fc64c0226ace875e590c831fdd9579ec1c1d91e1`; SPDX identifiers: [NCSA](https://spdx.org/licenses/NCSA.html) and [MIT](https://spdx.org/licenses/MIT.html); [LLVM Developer Policy](https://github.com/llvm/llvm-project/blob/main/llvm/docs/DeveloperPolicy.md) |
| `ndk_cpufeatures` — Android NDK cpufeatures, `28.2.13676358`; 1 archive | Candidate `Apache-2.0` | [NDK r28c release](https://github.com/android/ndk/releases/tag/r28c), installed package `sources/android/cpufeatures/NOTICE`, SHA-256 `c870d52f42a8f93023b99a85fe68d02637d6b04e5f35bbcd7f98759adb4e4d49` |
| `ndk_libunwind` — Android NDK libunwind, `28.2.13676358 / Clang 19.0.1`; 1 archive | Candidate `Apache-2.0 WITH LLVM-exception` from the NDK LLVM notice | [NDK r28c release](https://github.com/android/ndk/releases/tag/r28c), installed package `toolchains/llvm/prebuilt/darwin-x86_64/NOTICE`, SHA-256 `f96f763beb66a7ba7a667647fc64c0226ace875e590c831fdd9579ec1c1d91e1`; [SPDX exception](https://spdx.org/licenses/LLVM-exception.html) |
| `nghttp2` — nghttp2, `1.70.0`; tree `b9d015e062976a207ff158c2a9d97c01c64e9258`; 1 archive | Candidate `MIT` | [COPYING](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/nghttp2/COPYING), `deps/nghttp2/COPYING`, SHA-256 `6b94f3abc1aabd0c72a7c7d92a77f79dda7c8a0cb3df839a97890b4116a2de2a` |
| `node` — Node.js, `24.22.3`; tree `f693fe78e1540052404756a6c83c1b12e4c01315`; 1 archive | Candidate `MIT` for the Node.js source component; do not project this single ID onto the full `libnode.so` binary below | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/LICENSE), candidate source `LICENSE`, SHA-256 `c373dabed995013e091b1908996a69a1647ef19d400e6c1fd4b7fb06d8bc0f66` |
| `openssl` — OpenSSL, `3.5.9`; tree `1694e6b5ebfb0950a9a0a0d29e5c0ccd6aec4f30`; 1 archive | Candidate `Apache-2.0` | [LICENSE.txt](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/openssl/openssl/LICENSE.txt), `deps/openssl/openssl/LICENSE.txt`, SHA-256 `7d5450cb2d142651b8afa315b5f238efc805dad827d91ba367d8516bc9d49e7a`. The APK/AAB carry the Node composite license asset; this OpenSSL text is not a separate BOM license field. |
| `simdjson` — simdjson, `4.6.11`; tree `02fc73ee2a43d8db6f02ece6393bac460233b499`; 1 archive | Candidate `Apache-2.0` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/simdjson/LICENSE), `deps/simdjson/LICENSE`, SHA-256 `5fa8894e890bd77958f93b165433e0fb0dffa5bc982bfb147e4748e95bad24e5` |
| `simdutf` — simdutf, `6.4.0`; tree `4a053a9be6eed36081160f88c7d8fe5dde2bbc78`; 1 archive | Candidate `MIT` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/third_party/simdutf/LICENSE), `deps/v8/third_party/simdutf/LICENSE`, SHA-256 `fc8dbc04e03ad4efc08a647ffe7f995b811a95bc04c0e85a56d5277c6593fa5f` |
| `sqlite` — SQLite, `3.54.1`; tree `039440245b628001127b5b033cd832105ecf71f7`; 1 archive | **Candidate named-text license; no SPDX expression.** Record the source's public-domain dedication verbatim in the CycloneDX 1.6 named-license form; do not label it `CC0-1.0`. Legal review remains pending. | [sqlite3.c](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/sqlite/sqlite3.c), SHA-256 `0c657666d819f261cc4007526ad57e1669de9949df7a8ea847aa284a2bf0ee52`; [sqlite3.h](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/sqlite/sqlite3.h), SHA-256 `d6c84557261893439b341d2e6c35187ae3ea24fbfd843ad94616f72d89242b8c`; text excerpt SHA-256 `ad89cf5f9a0ca133418eae187ae954f2805fd3261aa00716642ed93fc7f3892d` |
| `uv` — libuv, `1.52.1`; tree `9dc5849dfaa983291527f7368e94f4e4b9407bd7`; 1 archive | Candidate composite `MIT AND BSD-2-Clause AND ISC`; upstream license file assigns BSD-2-Clause and ISC to named included portions | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/uv/LICENSE), SHA-256 `16de0c32b265cb7d46a6d3bd614f259dd4d693a5e26b3407b04aae8d73041f0c`; [LICENSE-extra](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/uv/LICENSE-extra), SHA-256 `262c44bd2cdba037e6d2a82fba15f5800d292bc993a6f5d6b6ea487744d02836` |
| `uvwasi` — uvwasi, `0.0.23`; tree `24ad8a22a754a4dcef673b5c543808ccca28da67`; 1 archive | Candidate `MIT` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/uvwasi/LICENSE), `deps/uvwasi/LICENSE`, SHA-256 `3a94b84af77767e64afdf5fc31d4196810c9717ce2ac2be089f06fec4bfc0e99` |
| `v8` — V8, `13.6.17`; tree `f291e09f79e4b197c356477fcdb800a22d24d038`; 8 archives | **Unresolved as one expression for this aggregate component.** V8’s main license is BSD-3-Clause, but `LICENSE` limits its scope to non-external parts and this source group carries additional license texts. Preserve source notices or split component scopes before assigning one expression. | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE), SHA-256 `6ab33af8774a0f396ee3aeeb761e3229057682d6f9fa7f572e390c2cb3a6e509`; [LICENSE.fdlibm](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE.fdlibm), `e7115e18444dae09d17f361ddc365fb1d342640fe500796209c63f7c80dfae10`; [LICENSE.strongtalk](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE.strongtalk), `6a585a9f466654abc8fc0829d56b1bc987e3a073d31faa03bba37d33640a23cd`; [LICENSE.v8](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE.v8), `4af93c12062c58058378de2397dc1c92bbff9ddfb1d583a01c84127557ce97ca` |
| `zlib` — Node zlib fork, `1.3.2.1-motley`; tree `355618cc1589b1fa6d1660bd99ddbcc7bc59fae5`; 4 archives | Candidate `Zlib` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/zlib/LICENSE), `deps/zlib/LICENSE`, SHA-256 `e32ff4e00d9d94930537635291da39e7e612703334bf6fde8c7f1686fe8a45a2`; identifier: [Zlib](https://spdx.org/licenses/Zlib.html) |
| `zstd` — Zstandard, `1.5.7`; tree `1b72d05ed53f5e535178f4ea21dcc764f3a5e3c2`; 1 archive | Candidate `BSD-3-Clause` | [LICENSE](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/zstd/LICENSE), `deps/zstd/LICENSE`, SHA-256 `7055266497633c9025b777c78eb7235af13922117480ed5c674677adc381c9d8` |

## Packaged binary library rows

| BOM component | Candidate / status | Exact binary and source evidence |
|---|---|---|
| Aggregate NodeProbe JNI bridge (APK `lib/arm64-v8a/libaggregate_node_probe.so`; AAB `base/lib/arm64-v8a/libaggregate_node_probe.so`) | **No defensible SPDX expression found.** No repository-level product license statement covers this component; do not infer from its dependencies. | Binary SHA-256 `98a9351dfc6020299f10c6e80027ae0bfeceaa4e41fcce531ca7d9a43e2e6654`; source `app/android/nodebridge/src/main/cpp/node_probe.cpp`, SHA-256 `986ef089614486768f59b39d37c21dc0c19ddf77f266e1541d3645d2927796f3` (no license header). |
| Android NDK libc++ shared runtime `28.2.13676358` | Candidate `NCSA OR MIT`. The r28c NOTICE explicitly says libc++ is dual licensed under the University of Illinois “BSD-Like” license and MIT, and allows the user to choose either. The included University of Illinois/NCSA text matches SPDX `NCSA`; LLVM separately documents the same choice for compiler-rt and libc++. | Binary SHA-256 `cd61762848882a16c8244c964a6f396c0caa0b440588a210ce9cc4ab0e6d9f0c`; [NDK r28c release](https://github.com/android/ndk/releases/tag/r28c), installed package `toolchains/llvm/prebuilt/darwin-x86_64/NOTICE` lines 832–882, SHA-256 `f96f763beb66a7ba7a667647fc64c0226ace875e590c831fdd9579ec1c1d91e1`; SPDX identifiers: [NCSA](https://spdx.org/licenses/NCSA.html) and [MIT](https://spdx.org/licenses/MIT.html); [LLVM Developer Policy](https://github.com/llvm/llvm-project/blob/main/llvm/docs/DeveloperPolicy.md). |
| Node.js mobile runtime `24.22.3` (`libnode.so`) | **Unresolved as a single expression.** This binary contains Node core plus statically linked source groups with multiple licenses; Node core’s `MIT` alone would understate the binary’s modeled scope. | Binary SHA-256 `51a9366831b157e4e6056d54f487903a04286f8ec89a4b6c2405ac4cbaa2c418`; Node root `LICENSE` SHA-256 `c373dabed995013e091b1908996a69a1647ef19d400e6c1fd4b7fb06d8bc0f66`, plus the source groups above. |

## Unresolved boundaries

- The refreshed BOMs have license fields for **66/70** library rows: 62 SPDX-expression candidates, 2 CycloneDX named-text candidates for SQLite (source and archive), and 2 existing Maven Apache-2.0 declarations. **4/70** remain unresolved: the aggregate V8 source component, `libv8_libbase.a`, the composite `libnode.so`, and the JNI bridge.
- The 2026-11-20 linker-map audit narrows the V8 archive scopes and maps Node-maintained ncrypto source plus its two archives as MIT candidates. The aggregate V8 source and `libv8_libbase.a` stay unresolved because their retained scope includes separately licensed/custom-notice material.
- The static archive rows describe build inputs, and archive-specific candidates apply only to the recorded archive/map scope. The Highway archive contributed no retained linker-map sections. The BOM still records `compositions.aggregate=incomplete` and does not establish complete platform/native closure. This report proposes metadata candidates only and makes no legal-approval claim.
- This note covers only the exact 2026-11-19 Node 24.22.3/r28c candidate above; earlier 24.22.1 or r27d BOMs have different identities and are not covered.

## Candidate license metadata in regenerated BOMs

The evidence-backed expressions above are emitted by `tool/android/generate_nodeprobe_sbom.py` for source components and their linked archives. Archive entries inherit a source candidate unless the static-link inventory supplies a narrower archive-specific candidate and license evidence; package hashes are checked for those license assets. The SQLite source component and `libsqlite.a` carry a named CycloneDX license with the exact source dedication text, without a fabricated SPDX identifier. The generator binds the three native `.so` rows to exact APK/AAB paths and SHA-256 values; it emits `NCSA OR MIT` for `libc++_shared.so` only after matching the packaged NDK NOTICE path and hash. Source components, archives, and native libraries carry explicit candidate or unresolved status properties. All candidate metadata remains pending legal review.

The NDK review was corrected before generation: the exact r28c NOTICE identifies both compiler-rt (lines 520–524) and libc++ (lines 832–882) as dual licensed under the University of Illinois/NCSA license or MIT. The NCSA mapping uses SPDX identifier `NCSA`, corroborated by the [LLVM Developer Policy](https://github.com/llvm/llvm-project/blob/main/llvm/docs/DeveloperPolicy.md) and [SPDX NCSA entry](https://spdx.org/licenses/NCSA.html). NDK libunwind remains `Apache-2.0 WITH LLVM-exception`.

| BOM | BOM SHA-256 | Components | Libraries with `licenses` | Candidate license entries | Unresolved |
|---|---|---:|---:|---:|---:|
| APK (refreshed candidate) | `bdda0a64b991b2884524e40f93f29ae514db35045e8dc393cf61dcfebfc56c71` | 96 | 66/70 | 62 SPDX expressions + 2 named-text entries; 2 Maven declarations | 4 |
| AAB (refreshed candidate) | `dd4add58b6d30d887f0092f7a1f03d73bee8756531e95a980efdc1def994d8aa` | 96 | 66/70 | 62 SPDX expressions + 2 named-text entries; 2 Maven declarations | 4 |

The four unresolved library rows are V8, `libv8_libbase.a`, the composite `libnode.so`, and the JNI bridge. The two Maven components retain their existing Apache-2.0 declarations. APK and AAB each have 45 dependency nodes and 40 edges; all references resolve. Both regenerated BOMs pass the official CycloneDX 1.6, SPDX, and JSF Draft 7 schemas with format checking and zero schema errors. `compositions.aggregate` remains `incomplete`; this mapping is not legal approval, a complete platform SBOM, or a release qualification.

## 2026-11-19: source-scope review before linker-map audit

- **ncrypto (then unresolved):** The [pinned README](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/ncrypto/README.md) describes an extraction of Node's internal crypto implementation for use by other projects. At the time of this review, no linker-map-scoped source classification had been recorded. The 2026-11-20 section below updates this candidate using the pinned README, Node license scope, and the exact retained archives; legal review remains pending.
- **SQLite:** The pinned [amalgamation](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/sqlite/sqlite3.c) contains the author's copyright disclaimer and public-domain blessing. [SQLite's copyright statement](https://www.sqlite.org/copyright.html) says delivered code and documentation are public domain and distinguishes build scripts that may have other licenses. This does not establish `CC0-1.0`. SPDX permits document-defined `LicenseRef` syntax, but the CycloneDX specification maintainer notes that CycloneDX 1.6 and earlier do not provide a native way to bind a custom expression reference to its license text; CycloneDX 1.6 does support a named license with optional text. The inventory therefore records the exact source dedication as a named-text candidate, not a standard SPDX identifier or legal conclusion. See the [CycloneDX 1.6 license model](https://cyclonedx.org/docs/1.6/json/) and [maintainer discussion of custom LicenseRef text](https://github.com/CycloneDX/specification/discussions/713).
- **V8 (then unresolved):** The pinned [V8 license](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE) limits its main grant to portions other than externally maintained libraries, lists independently licensed material including Strongtalk and the Wasm API, and points to subdirectory licenses. Its [fdlibm notice](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE.fdlibm) carries a separate preservation condition. The 2026-11-20 linker-map section below narrows several archive candidates but keeps the aggregate expression and mixed-scope `libv8_libbase.a` unresolved.
- **Composite binary and bridge:** The [Node composite license](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/LICENSE) contains multiple component notices; its initial grant is insufficient to establish a complete expression for the linked `libnode.so`. The inventory's incomplete composition and unresolved source scopes also prevent a complete expression. The app-owned `app/android/nodebridge/src/main/cpp/node_probe.cpp` has no license header in the checked source (SHA-256 `986ef089614486768f59b39d37c21dc0c19ddf77f266e1541d3645d2927796f3`); an owner-provided grant or applicable project license is still needed for the JNI bridge. Neither result is a legal determination.


## 2026-11-20: linker-map-scoped archive candidates and refreshed artifacts

- **ncrypto:** The pinned README identifies this as Node's internal crypto implementation, and the Node project license applies to Node-maintained parts that are not externally maintained libraries. The inventory records a source-level `MIT` candidate with the README and root LICENSE hashes; `libncrypto.a` and `libncrypto_engine.a` inherit it through their exact source-component references. This is a metadata candidate, not legal approval.
- **V8 archive scope:** The linker map (`libnode.map`, 96,109,187 bytes; SHA-256 `7ce78f56a23d5b827e8573f3c5990b0809ad948d6c69dcc5116369f731ac06dc`) maps retained archive objects. `libv8_base_without_compiler.a` retains 636 objects (627 V8 and 9 Inspector Protocol/CRDTP); V8, CRDTP, and Strongtalk notices support a BSD-3-Clause candidate. `libv8_compiler.a` (164 retained objects), `libv8_libplatform.a` (13), and `libv8_snapshot.a` (3) resolve to V8-owned source and carry BSD-3-Clause candidates. Both initializer archives have zero retained sections (`libv8_initializers.a`: 0/294 members; `libv8_initializers_slow.a`: 0/2) and are recorded as V8 BSD-3-Clause build inputs.
- **Remaining mixed scope:** `libv8_zlib.a` retains 10 objects under `deps/v8/third_party/zlib`; the candidate package now includes that exact `LICENSE` (SHA-256 `e1cfcc55c325b3f78cf55df9664abaa066e2271dffe8213347d9fccdfbac8f2c`) and the generator verifies the packaged path/hash. `libv8_libbase.a` retains 39 objects, including fdlibm-derived `deps/v8/src/base/ieee754.o`; its custom Sun notice prevents assigning the archive a single supported expression. The aggregate V8 source component also remains unresolved because it spans multiple license scopes. This reduces unresolved library rows from 14 to 4 without treating the linker map as legal approval.
- **Candidate artifacts and BOMs:** The refreshed unsigned APK is SHA-256 `46948e43a2a892ed1b806b30e38996bf42dcb8a6266f5f2a493086c0a8c46bfb` (35,337,962 bytes); the unsigned AAB is `413d3c343b26214051f47c7ff6225ad7e5a2e312f08711c3680265e39f4d0ad4` (73,260,252 bytes). Their BOM hashes are listed above. Each BOM has 96 components, 70 libraries, 66/70 library license fields (62 SPDX-expression candidates, 2 named-text candidates, 2 existing Maven Apache-2.0 entries), four unresolved libraries, 45 dependency nodes and 40 edges. References resolve; CycloneDX 1.6, SPDX, and JSF Draft 7 schema checks passed with zero errors; composition remains incomplete. The native library hashes did not change in this license-asset-only rebuild. The local smoke APK was signed with the Android debug key for verification only; its SHA-256 is `f16497c63370c0c191a76a507931e392464d252dc12d6cc112e8aeb20473093d`, not a product signature.
- **4 KB foreground smoke:** On LGE AN10 / Android 15 / API 35 / arm64 / 4 KB, the isolated foreground ProbeActivity returned `exit=0`, `elapsedMs=522`, Node `v24.22.3`, mobile `24.22.3-0`, `file=ok`, and `network=network-ok`. The isolated package was uninstalled and the original test application restored. This does not establish 16 KB hardware behavior.
- **Open gates:** Four license rows remain unresolved; all candidate mappings need legal review; Android system-library build/version and full symbol/API closure remain unpinned; the candidate is locally built rather than an upstream-maintained Android release; artifacts are unsigned except the debug-key smoke copy; product signing and a 16 KB physical-device run remain outstanding. This is not a production SBOM or release qualification.


## 2026-11-24 `libnode.so` 复合许可表达式候选与 BOM 更新

- **候选表达式：**基于精确 Node/mobile 候选 inventory，将 36 个有保留对象的静态归档中的 11 种候选表达式按累积许可关系合并。表达式包含 V8 fdlibm 与 SQLite 两个自定义 `LicenseRef`；它是元数据候选，不是权利判断。原始 96 MB linker map 当前无法在 checkout 中独立重解析，因此保留该来源限制。语法检查按 [SPDX 2.3.1 Annex D](https://spdx.github.io/spdx-spec/v2.3.1/SPDX-license-expressions/) 解析括号、`WITH`、`AND`/`OR` 优先级和 LicenseRef 形式；校验器不核验标识符是否存在于 SPDX 列表，也不作法律判断。
- **生成器：**`tool/android/generate_nodeprobe_sbom.py` 的平铺正则拒绝括号表达式，现改为小型 SPDX 表达式语法解析器；自定义二进制许可证据可绑定到 inventory 记录的精确 `candidate.linkMapSha256`，而 `libc++_shared.so` 仍要求匹配包内 NDK NOTICE。4 项 Python 单元检查通过，覆盖复合表达式、DocumentRef、AND/OR 优先级、括号和非法语法。
- **候选 BOM 更新：**从此前通过 CycloneDX 1.6 schema 的 98 组件 APK/AAB BOM 基线出发，仅修改 `Node.js mobile runtime` 这一组件的 `licenses` 与对应 evidence/status 属性；结构差异检查确认每份 BOM 只有该组件变化。更新后的 APK BOM SHA-256 为 `059e93c247d3554f5f345ef1ff56cd2f85e39d9bebb480f2cb9ab7c2fb4919d7`，AAB 为 `f6adb76bac6b8f38d9a9b0a2cc14ebbcb0911cdc7195655c972ffc29faaf2d3f`。两者各有 98 个组件、70 个库、68 个 license 字段（64 个 SPDX expression、2 个 named-text 条目）、45 个 dependency nodes、40 条边；引用闭合，CycloneDX 1.6 官方 Draft 7 schema 校验通过，`compositions.aggregate` 仍为 `incomplete`。
- **生成范围说明：**精确 unsigned APK/AAB 位于既有 detached worktree，hash 与上方候选一致。原始外置 Gradle runtime manifest（SHA-256 `f0db6ec50c581fe5551946728b48a43741d306ac66c93ee37ac34385ffed4411`）不在当前目录；因此不能声称本轮从 APK/AAB 完整重新生成了 98 组件 BOM。使用当前 generator 和精确 archive/inventory 在临时目录生成的 archive-only BOM 为 96 个组件，确认新表达式、binary hash 与 static-link mapping 校验路径可运行；最终记录的 98 组件 BOM 是对已校验基线作单组件更新后重新计算并通过 schema/引用检查。
- **仍未解决：**JNI bridge 没有可确认的项目许可，aggregate V8 source 仍有混合许可范围；`libnode.so` 的两个 LicenseRef 在当前 SPDX-expression 表示中没有逐 token 关联 CycloneDX 1.6 文本对象的字段，候选 map 未独立重放。所有候选需要法律审查；移动运行时缺少同步当前 Node 安全线的维护方发行，平台库版本闭包、正式签名与 16 KB 实机加载/运行仍开放。A3.6 不关闭。

## 2026-11-24 JNI bridge 与 aggregate V8 来源复核

本节仅复核上文 Node.js `24.22.3` / mobile `24.22.3-0`、arm64-v8a 候选。候选记录为 Node 上游基准 commit `e63cab040c09d43ceef8cb35508c40044614e906`、移动端 source tree `f693fe78e1540052404756a6c83c1b12e4c01315`、source archive SHA-256 `6df67207ad3c607269e09622d170e9b1e3ed58e9c3b5e399f6cc5855f835028b`、recipe commit `d4aedf536d035bf4eeab7a7a6e18b73d154d0ea5`、NDK r28c `28.2.13676358`。Node commit 可在 [Node.js 官方仓库](https://github.com/nodejs/node/commit/e63cab040c09d43ceef8cb35508c40044614e906)核验；inventory 记录的移动端 source commit `93d89692fe87ca2ed7895285a2d38f6a1bd3b3a4` 的[公开 fogtape commit URL](https://github.com/fogtape/nodejs-mobile/commit/93d89692fe87ca2ed7895285a2d38f6a1bd3b3a4)在本次查询返回 404。因此上述 mobile tree、source archive 和 recipe 标识仅保留为候选 inventory 声明，不能视作已独立确认的公开上游 provenance；Node 上游文件的匹配也不证明 mobile overlay 未修改这些文件。

### Aggregate V8 source

Node 基准 commit 中的 V8 version macros 为 `13.6.233.17`；候选 inventory 记录 `deps/v8` tree `f291e09f79e4b197c356477fcdb800a22d24d038`。本次从该 Node commit 的官方 raw source 重新计算 SHA-256，以下均与候选 inventory 及记录的打包 notice 哈希相同：[`deps/v8/include/v8-version.h`](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/include/v8-version.h) `7a945b923eec649417fc366a50b1439af006869ca764f37d1d07be15eed47802`；[`deps/v8/LICENSE`](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE) `6ab33af8774a0f396ee3aeeb761e3229057682d6f9fa7f572e390c2cb3a6e509`；[`LICENSE.fdlibm`](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE.fdlibm) `e7115e18444dae09d17f361ddc365fb1d342640fe500796209c63f7c80dfae10`；[`LICENSE.strongtalk`](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE.strongtalk) `6a585a9f466654abc8fc0829d56b1bc987e3a073d31faa03bba37d33640a23cd`；[`LICENSE.v8`](https://github.com/nodejs/node/blob/e63cab040c09d43ceef8cb35508c40044614e906/deps/v8/LICENSE.v8) `4af93c12062c58058378de2397dc1c92bbff9ddfb1d583a01c84127557ce97ca`。

这些文件确认的是 Node 上游基准中的版本和 notice 内容。V8 主 `LICENSE` 明确排除 externally maintained libraries，候选树另含带独立 notice 的 fdlibm 衍生代码、Strongtalk、V8 API 代码、third-party 目录及源码头文件 notice；它们不能仅凭 V8 主 `LICENSE` 合并成一个有证据支持的 aggregate 表达式。候选 inventory 记录的 linker map 为 96,109,187 字节、SHA-256 `7ce78f56a23d5b827e8573f3c5990b0809ad948d6c69dcc5116369f731ac06dc`，但已保存的 candidate tree 中没有原始 map、对应 archive 或 object files，无法独立重放 retained-object/source 归属。既有 2026-11-24 [linker-map evidence boundary](android-a3-license-source-followup-2026-11-20.md#result-and-limitations)也记录了该缺口。故 aggregate V8 仍为 **unresolved**；此处不从候选 map 摘要或 notice 文件推测完整表达式。

### JNI bridge

当前 `app/android/nodebridge/src/main/cpp/node_probe.cpp` SHA-256 为 `986ef089614486768f59b39d37c21dc0c19ddf77f266e1541d3645d2927796f3`，没有源码许可声明；`CMakeLists.txt` SHA-256 为 `750631470b5fd32785238285041e4f37bcb9394de19b9406d03c76b73d7fe388`，将 `aggregate_node_probe` 定义为由 `node_probe.cpp` 构建的 shared library，并将 Node 作为导入的 shared library 链接。候选 APK 内 `lib/arm64-v8a/libaggregate_node_probe.so` SHA-256 `98a9351dfc6020299f10c6e80027ae0bfeceaa4e41fcce531ca7d9a43e2e6654`；该二进制与 `libnode.so` 分列，Node 与依赖 notice 不构成 bridge 源码许可证据。当前 checkout 的 tracked license-file 搜索只找到 V8 相关 notice 资产与 `packages/mcp_dart/LICENSE`，未找到仓库根、`app/` 或 `app/android/nodebridge/` 的通用产品许可文件。源码路径不能确认作者、权利人、私人协议或权利人意图；上述查询也不覆盖 checkout 外的协议。保持 JNI bridge **unresolved**，不从依赖许可、CMake 链接关系或文件所在目录推断其许可。

**范围与处置：**本次只验证了 Node 官方基准 commit 下的 V8 版本/license 文件哈希、当前 bridge 源码与构建文件哈希，以及候选包中的 bridge/runtime 二进制哈希；未能公开确认 mobile source commit，未取得原始 linker map，也未作权属或法律判断。两行仍无可写入 BOM 的许可表达式；候选 BOM、inventory、依赖与产品代码均未修改。

### 2026-12-08 A4 真机包的 Node 26 链接证据关联

针对已在 LGE-AN10 运行的 npm 场景隔离 APK（SHA-256 c56075a277b44e506a5016823bc40d958445724594d3300b5cf14d1e65f4df29）生成 CycloneDX 清单。旧 A3 候选 APK 为 2395fa325a06dc390f1b75deef45f1a7d0698e041f7ecf895bf58afccefe7bb7。两包的 arm64 libnode.so 字节相同，SHA-256 c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5。

显式加 --reuse-node26-static-link-by-library-hash 才能将旧清单的链接证据关联到这个 APK 内唯一的 lib/arm64-v8a/libnode.so，输出记录 exact-libnode-only 和证据来源 APK 哈希。默认仍拒绝 APK 哈希不一致。其他 APK 内容及单独分发的 libc++_shared.so 不继承旧候选的许可或来源判断。

命令为 python3 tool/android/generate_nodeprobe_sbom.py APK OUTPUT --artifact-version a4-node26-current-android-4k --static-link-inventory docs/android-a3-node26.14.0-static-link-inventory.json --reuse-node26-static-link-by-library-hash。本次临时输出 /private/tmp/aggregate-a4-node26-current-repack.cdx.json，SHA-256 132c1cf05f3002a354ea00b9841933341bec028becac799039fe2d50c6e8bbab。共 389 个组件、358 条已解析 npm 依赖边、28 个静态来源组件及 39 条 libnode 链接归档边。三份新打包许可原文均作为文件组件列出且哈希匹配实际 APK。生成器测试 22/22；实际 APK 的默认严格模式拒绝旧候选哈希。

清单继续标为 incomplete。它未提供此 APK 的完整 Gradle 运行时图、其他编译部件的完整发行许可，或正式构建证明。

### 2026-12-08 Node 26 真机 APK 的 Gradle 运行时图

A4 npm 运行器以 build-only 重建了 APK，SHA-256 与 LGE-AN10 已验工件一致（c56075a277b44e506a5016823bc40d958445724594d3300b5cf14d1e65f4df29）。以相同 Node 26 输入、arm64 和隔离属性，在 app/android 用 Gradle --offline 加载 tool/android/export_gradle_runtime.init.gradle，调用 :app:exportAggregateRuntimeGraph，并用 -PaggregateGraphOutput 指定输出。导出器记录对应 Debug APK 哈希，以及 debugRuntimeClasspath 的节点、依赖、约束和外部 AAR/JAR 文件哈希。由 CycloneDX 生成器读取时再次验证 APK 哈希。

图包含 104 个 Maven 组件、7 个 Gradle 项目、376 条运行时依赖边和 96 条解析约束。约束只保留在图记录，不作为 CycloneDX 的运行时依赖边。当前的 500 组件 BOM 校验了唯一组件引用及依赖边引用，并保持 incomplete。组件记录按实际解析结果生成；AAR/JAR 哈希指向 DEX 合并或裁剪前的输入，不证明其全部内容已进入 APK，也不声明许可结论。

- /private/tmp/aggregate-a4-gradle-runtime-1208.json SHA-256 403f30f1e5aca4801491b9f960924137e3038bf28dce7107a265c34a1b9aa2c4
- /private/tmp/aggregate-a4-node26-with-gradle-1208.cdx.json SHA-256 084c687f801cc188ae57ea98a433eba8ede51e59764619ed1b211b08083e3c52

生成器测试 24/24 通过。正式构建来源证明、逐组件发行许可与系统原生库版本仍待验收。

### 2026-12-08 A4 Gradle 组件的 POM 许可声明

针对已验 APK c56075a277b44e506a5016823bc40d958445724594d3300b5cf14d1e65f4df29，离线导出 debugRuntimeClasspath 时随 104 个 Maven 坐标记录 POM SHA-256、直接声明和父坐标。Gradle artifact query 返回 1 个 POM，其余 103 个来自同 group/artifact/version 下唯一的缓存 POM，并在字段中注明不同来源。未找到或出现多个缓存 POM 时有独立状态，也不会用相邻版本代替。CycloneDX 只在 aggregate:pom-license-evidence 保存这些资料，原样保留声明词句。

94 个 POM 有直接声明，另 10 个无直接声明。其中两项是 Flutter engine/embedding，其余八项指向五个父 POM（AutoValue、两个 Guava 版本、Animal Sniffer、Hamcrest）。离线核对这五个父 POM，只记录字面声明：两个 Guava 父 POM 分别列 Apache 2.0，Animal Sniffer 列 MIT，Hamcrest 列 New BSD License，AutoValue 的直接父 POM 也未列许可。没有自动套用父许可。

直接声明中 4 项写 Android Software Development Kit License（play-services-base、play-services-basement、play-services-tasks、odml:image），6 项写 ML Kit Terms of Service（play-services-mlkit-barcode-scanning 及五个 com.google.mlkit 组件）。这些为指定版本 POM 的声明，适用条款、分发权利和实际 NOTICE 仍需核对。

- 外部解析图 /private/tmp/aggregate-a4-gradle-pom-evidence-1208.json SHA-256 54b06a04e7aae3db45713e8bb77f0df02f1d63e3825afab75d9109bfd426fadf。
- 500 组件 BOM /private/tmp/aggregate-a4-node26-with-pom-1208.cdx.json SHA-256 4f9db41a1b834c96c4aa3e9ed0388a96888d586d48ea8214596e521ad63a5358。104 项证据均可读，composition 仍为 incomplete，生成器 25/25 测试通过。

### 2026-12-08 区分 Gradle 查询与缓存中的 POM 证据

基于 `8a63790`，针对同一已验 APK 的离线导出，在 104 个 Maven 坐标中记录到 1 个 `resolved` 和 103 个 `artifact-unresolved`。临时诊断只检查异常类型及离线缓存未命中特征，103 项均为 Gradle `ArtifactResolveException` 且提示离线模式下查询所需制品未缓存。同坐标唯一缓存文件仍可供查阅，尚未绑定到实际解析的仓库。组件或制品查询没有返回所需条目时分别记录；明确的 Gradle 依赖验证失败会单独记录并停止该坐标的缓存回退。导出保留结果类别，不导出原始异常消息。

POM 读取只接受 Maven `project` 根及标准或空命名空间，忽略其他命名空间中的同名元素。无直接 `name` 或 `url` 的 10 项单独标记；其余 94 项声明内容、104 项 POM 哈希及父坐标与上轮一致。CycloneDX 保留查询结果和来源，不据此填充 `licenses`。组件仍为 500，composition 仍为 `incomplete`。

离线 Gradle 导出与 26 个生成器单测通过。一次性 XML 检查用临时脚本运行当时的解析代码片段，覆盖前缀 Maven 命名空间、忽略外来命名空间声明、仅有注释的许可条目以及拒绝错误根。Gradle 图 `/private/tmp/aggregate-a4-gradle-pom-query-1208.json` SHA-256 `99a202a86aa3a61fb0328877c04a5de37ab68fab958156b1b6fe0e004e214403`；CycloneDX `/private/tmp/aggregate-a4-node26-pom-query-1208.cdx.json` SHA-256 `9e8523daf0e1920e729588af3a178a660e434590feb2de03d2d8277ec5761c40`。发行许可、完整 NOTICE 与构建来源证明仍待复核。

后续用同一提交输入和配置在线查询一次（移除 `--offline`），Gradle 退出 0，104/104 均通过 `MavenPomArtifact` 查询取得。104 个 POM 的哈希、声明和父坐标与离线记录相同，APK 哈希、运行时图和已解析 AAR/JAR 哈希也一致。在线成果 `/private/tmp/aggregate-a4-gradle-pom-online-1208.json` SHA-256 `a7dd3f5708939b4f3bd6d7594317a5b4e41243ad77349af6f45e93611b126b0d`，对应 `/private/tmp/aggregate-a4-node26-pom-online-1208.cdx.json` SHA-256 `812b970e44f0a43a1634ae691a2a02eda9f4da13341eb6435ece06cbd9e0f141`。本次可直接引用同配置下 Gradle 查询返回的 POM 原文。查询与运行时制品解析分别执行，尚无逐个组件的仓库源证明。

### 2026-12-08 Node 26 隔离 Release 的 SBOM 与实际交付分包

从 `16043ab` 以相同的四个隔离构建参数重建 Release APK，输出 SHA-256 与 LGE-AN10 真机使用的 `d4c0d77d8a8bc0950300d8454f77ca1cc66678547e0646e718ba15c527217f40` 一致。运行 `tool/android/export_gradle_runtime.init.gradle` 的 `:app:exportAggregateRuntimeGraph`，显式令 `aggregateGraphConfiguration=releaseRuntimeClasspath`。得到 95 个 Gradle 节点（89 Maven、6 个工程）、347 条运行时边与另外 96 条约束边。离线有 3 项仅能读取同坐标缓存；同配置联网查询返回全部 89 个 POM，原文字节、声明和制品哈希均与离线记录一致。

用该 APK 与 Release 图生成 SBOM，Node 静态链接复用仍显式选 `--reuse-node26-static-link-by-library-hash`，只对同哈希的 `libnode.so` 继承链接清单。产物有 483 个组件及 294 条依赖记录，引用均可解，使用官方 [CycloneDX 1.6 JSON 格式](https://cyclonedx.org/docs/1.6/json/) 的 Draft 7 架构和格式检查为零错误；`compositions.aggregate` 仍为 `incomplete`。Gradle 部分描述解析输入，不推定每个类均被打入或保留。设备后来安装的 npm 包不属于发布容器内容。

`app/tool/verify_android_release_payload.py` 现比较 AAB 的 `base/root/` 与 APK 根目录中对应的 Java 资源，并可用 `--report` 生成各容器及逐文件 SHA-256 的 JSON。APK、AAB 和设备 Bundletool 选出的四个 split 合集共 1,793 个文件逐字节一致，其中 77 个为新增覆盖的 Java 资源，包括 `META-INF/NOTICE.md` 和 AndroidX Annotation 的 `LICENSE.txt`。Android manifest、资源表、`res/` 与签名元数据独立于此载荷比较。原生 ELF 及每个可安装 APK 的 16 KiB ZIP 对齐检查通过。同一报告重复生成字节一致，相关比对与 ELF 检查单测 10/10 通过。本轮没有新设备操作。

以下产物位于 `/private/tmp/aggregate-a4-node-release.1QAF7Q/`：

| 文件 | SHA-256 |
| --- | --- |
| `release-gradle-runtime-online.json` | `40001910577256a6ee1a9efcdd18e4da8c3a2693eef71c5e6a76cb9ea64afb4c` |
| `node-release-final.apk-online.cdx.json` | `35897a3da3af9d9912ee7f30494e598a16f27d333030d8a498ace29950509815` |
| `release-base-payload.json` | `9ff9ed6c8db3eab90aefcce5fbedf5aa8f96efe7a5ed58e5a2693a11bb6c4d54` |

该记录将 License/NOTICE 文件是否随交付可验证地绑定到本次产物。完整法律义务、构建证明、正式签名、16 KiB 实体运行仍未验收。

### 2026-12-08 当前隔离 Release 组件证据

以 A4 已通过 LGE-AN10 分包验收的产物为目标，重新导出 `releaseRuntimeClasspath`，并绑定独立 APK SHA-256 `5e81bcca9a988a75390e866c2d14283d006d5cea63fd6ba1050d388a99ae6e8c`。除 APK 哈希外，95 个 Gradle 节点、347 条运行边、96 条约束边及制品/POM 证据与上一份在线导出一致。导出使用同一隔离构建属性、arm64 和 `:app:exportAggregateRuntimeGraph`。

生成器通过 `--reuse-node26-static-link-by-library-hash` 复用同哈希 libnode 的链接证据，输出 483 个组件和 294 条依赖记录，引用全部可解析，composition 仍为 incomplete。AAB 与分包的载荷证据见 A4 `67eec35` 与 `8555962`。此处 SBOM 绑定独立 APK，法律、平台依赖闭包和正式构建来源仍待核。

产物位于 `/private/tmp/aggregate-current-aab.iQETpy/`。Gradle 图 `gradle-online.json` SHA-256 `9c5353688153a445b000230fd333208abfe8376fd906afa8e3c9a264dd03da7e`。CycloneDX `current-release.cdx.json` SHA-256 `cf773711dbd0804abaa4828f96aeb6214738afb846eb344b5c863753a973e793`。

Gradle POM 查询的校验失败分类现遍历普通 cause、Gradle 多 cause 和 suppressed 异常，并用对象身份阻止循环。只要查询结果包含依赖校验失败，就保留 verification-failed 状态，不使用缓存 POM。一次性 Groovy 检查使用 Gradle 9.3.1 实际异常类和导出器中的同一分类闭包，覆盖第二个 cause、suppressed、普通失败及循环。重新在线导出当前隔离 Release，图、POM 证据和 APK 哈希与上一份逐字节一致。

### 2026-12-08 隔离 Release 缺少直接声明的 Maven 坐标

当前 Gradle 导出的 89 个 Maven POM 中，85 个有直接名称或 URL 声明，另 4 个已解析但无此声明。按精确坐标核对本机缓存：`auto-value-annotations:1.6.3` 的父 `auto-value-parent:1.6.3` 无直接声明（SHA-256 `e59df5732b4cb34d5727181446f9ded9ce4425131a0a1062519eea196de4d8a1`），其父 `com.google.auto:auto-parent:7` 声明 Apache 2.0（`a46426fccb5d32705ad9cbbc996f786bd048cc8cbdd21db046500169f15a4356`）。`listenablefuture:1.0` 的父 `guava-parent:26.0-android` 声明 Apache 2.0（`f8698ab46ca996ce889c1afc8ca4f25eb8ac6b034dc898d4583742360016cc04`）。这是缓存父模型的原文线索，未确认仓库来源或最终许可范围。

两项 Flutter Release POM 均无父坐标；对应 JAR SHA-256 均与导出一致，按文件名检查未见 LICENSE、NOTICE 或 COPYING。arm64 JAR 中的 `libflutter.so` 与 Gradle merged native intermediate 一致（SHA-256 `44f30b3530fe8f806fb71b1bd79124ae7537d10b66e13c3af2b6250223cf9931`）。使用 NDK r28.2 和 r30 的 `llvm-strip --strip-unneeded` 分别重放，结果均与 Gradle stripped intermediate 和 APK 内 DSO 一致（`30aafee9297a7cd3547449efdc72dd0e55d177d82a54c85f473919e20f2a760b`），前后 Build ID 均为 `098e04d6daaf320c80f3f9de5e686dab7165ba8a`。此证据追踪原生库进入包的变换，Flutter 引擎源及第三方 NOTICE 范围、embedding 字节码归属仍待审。四项原始坐标和第一层父模型记录位于 `/private/tmp/aggregate-current-aab.iQETpy/maven-no-direct-license-evidence.json`。CycloneDX 仍保留 incomplete。

Flutter 引擎修订 `cf636b1dfb818dd6a3ff16e390e93b1a036969c8` 同时出现在隔离 Release Maven 坐标、Flutter SDK 的 engine stamp 和本地 Git commit。该 SDK 缓存的 `sky_engine/LICENSE` SHA-256 为 `3c0040023a5789bf56d6bf41fd44f08b21758523d41f128fb7dd6beb398d1191`。按 Flutter `LicenseCollector` 的 80 横线分隔与包名/正文规则，逐块对照当前 APK 的 `assets/flutter_assets/NOTICES.Z`，1593/1593 个 sky_engine 条目在解压后均有相同正文并保留原条目的包名集合。压缩资产 SHA-256 为 `ba864b87884fb78f8e621db71e7271ff01e69f5b54daacf6206a0c61341a6b8b`，解压后为 `5f5e45f83d50748ac1cbb10f53980d65c738d6ecc1281f6bf850ffedc36aca63`。该核对覆盖固定 SDK 缓存 NOTICE 的随包交付，尚未逐项判断引擎或 embedding 的实际编译输入及对应发行义务。

Flutter embedding 的类归属补核：先将 `flutter_embedding_release` JAR 哈希与当前 Release 图核对，再从真实 APK 提取唯一的 `classes.dex`，其字节与 `minifyReleaseWithR8` 留存产物一致（SHA-256 `f951f75c6b6e497322457b08acc8f1c99236160bd88af4f8fa521b73c2f34508`）。用 Build Tools 36.0.0 `dexdump` 的类定义与该构建对应的 R8 mapping（`d3a415de5515ad6501918bbbc803e732daaa6cb85cf05bfdc028094d281c97ef`）对照 JAR 的 448 个 class 文件：203 个有对应 DEX 类定义，14 个映射到 R8 removed 标记，231 个未找到独立 DEX 类定义。逐类记录 `/private/tmp/aggregate-current-aab.iQETpy/flutter-embedding-class-evidence.json`，SHA-256 `f3a41ff46d8e1f5ab7bff4c742eb58cf7ac798867f31a66f4361082068d4bf96`。未找到类定义的条目仍可能内联或合并到其他类；本轮没有方法级闭包或法律结论。

### 2026-12-08 当前隔离 Release 的源码绑定证据

当前 APK 和 AAB 的 `META-INF/version-control-info.textproto`（AAB 的 `base/root/` 下）均只报告 `NO_SUPPORTED_VCS_FOUND`，无法从该字段提取提交。根据本轮构建记录，以 `33c9427f1d125446ec56d79b7422e26c50748186` 为产品构建基线，回读 Git tree `b59cc80d3497d5eb2b36426d5423c4c9d4691fbc` 和提交版锁文件 SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`。重新计算 APK、AAB 和四个分包的哈希，均与原载荷报告一致。从提交读取的恢复脚本与 APK、AAB 和 base split 中的资产逐字节一致，SHA-256 `a6fe56329f84020c3f36e19900304a7a6e040bf33f6c1c37a68e36c2f80652fb`。

本地证据文件 `/private/tmp/aggregate-current-aab.iQETpy/current-build-evidence.json` SHA-256 为 `a52b0ebe029736c127f61c812aa7e814ff0854f8685202c995b71fe7ffcd3043`，记录上述绑定及当时使用的 Node 输入清单哈希。它绑定本地记录和抽查资产，完整构建输入、可验证的发行方构建证明仍待完成。

### 2026-12-08 当前隔离 Release 的系统库候选

对已验 APK（SHA-256 `5e81bcca9a988a75390e866c2d14283d006d5cea63fd6ba1050d388a99ae6e8c`）的 10 个 arm64 ELF 读取 `DT_NEEDED`。42 条直接依赖中有 2 条指向 APK 内的库，其余 40 条对应 8 个不同的系统库名。LGE-AN10 现场页大小为 4096 字节，在检查的系统、系统扩展、厂商、产品和 APEX 库目录中，这 8 个名称均找到一项 `/system/lib64` 候选。只读获取候选 ELF，逐项核对设备和宿主 SHA-256，并记录 Build ID 与各自直接依赖。报告 `/private/tmp/aggregate-current-aab.iQETpy/platform-native-candidates.json` SHA-256 `0bbdc949a304f43a38a83e4b9380d33c5a7986a9696306b134508f47e942cdfd`。这是特定设备镜像的系统文件证据；进程链接器实际选址、间接和动态加载依赖及系统库发行授权仍开放。

继续在相同设备指纹上只读遍历这 8 个名称。从 system、system_ext、product、vendor、odm 与 APEX 的 arm64 库目录收集同名路径；仅在路径唯一时读取 ELF 并向下追踪，读到多路径或缺失则停止该支。共检查 307 个库名，294 个有唯一路径并记录了 2974 条直接依赖，10 个存在多路径且 realpath 去重后仍不同，3 个未找到（`libicu.so`、`libandroidicu.so`、`libnativehelper.so`）。递归搜索发现 `libc.so` 有两个候选，补足上一轮浅层搜索的范围。报告 `/private/tmp/aggregate-current-aab.iQETpy/platform-native-static-traversal.json` SHA-256 `b5acd6333321328eafc67e08d40f41ccb7b89fcd7fb9966dceb3594151ea6948`。未解析链接器命名空间或运行时加载，不能用于确定进程实际加载集合。

### 2026-12-08 · 独立 Worker Release 的 SBOM 与源码证据

将 Release 运行时图绑定至 `a481612` 构建且后来在 LGE-AN10 实装的隔离 APK `9de2d0aa667099fbdd755230102982ea38011b70aae0a7f24c9b67346c27e3a2`。先用 `cmp` 核对 Gradle 输出 APK 与验收留存件。用原四个隔离构建属性、固定 Node 26 输入和 arm64，在线运行 `./gradlew -I ../../tool/android/export_gradle_runtime.init.gradle :app:exportAggregateRuntimeGraph -Ptarget-platform=android-arm64 -PaggregateGraphConfiguration=releaseRuntimeClasspath -PaggregateGraphOutput=<output>`。95 个节点、347 条运行依赖和 96 条约束，以及解析制品、POM 原文声明、哈希和来源，与上一份在线图同值；只有绑定的 APK 哈希不同。

对当前 APK 用 `generate_nodeprobe_sbom.py`、`--gradle-runtime-manifest` 和显式 `--reuse-node26-static-link-by-library-hash` 生成清单。复用只涵盖字节一致的 libnode.so；其余 APK 证据按当前产物读取。CycloneDX 1.6 Draft 7 schema 与格式校验通过，483 个组件、294 条依赖记录、引用可解析且组件引用唯一。仍标 `incomplete`。当前发布容器内有 40 条未随包分发的设备平台库依赖。运行后从 registry 安装的包不属于此容器清单。

另将构建基线 `a481612a2adb81b9a317867fb12260cfba48d039`、Git tree `9613b5218189befd16f9ac0039a0937267b7c77b`、提交版 workspace lock、Node 输入清单、容器及四片分包哈希绑定到一个本地证据 JSON。对照提交读取的 npm 安装脚本与独立加载器，均与 APK、AAB 和 base split 的资产逐字节相同。随包三份 Node/NDK 许可与 NOTICE 文件同样跨三种载荷一致。

产物目录 `/private/tmp/aggregate-a4-release-uid-final.tBYi8L`：Gradle 图 `release-gradle-runtime.json` SHA-256 `88a023b330fb2fbbbc7ef9feafe527d776ae706252712e9f60f1093f629d116b`，BOM `current-release.cdx.json` SHA-256 `9f90485108cc448bb24fec80e503013a8be8c80d22696624ae142ae95e59061f`，源码与容器记录 `release-source-evidence.json` SHA-256 `92139027cc2e73f3faeed5651cae051b14746fcc9f2ede0dfb8c0b57c3ecce28`。本轮无新构建或设备操作。许可证结论、完整构建来源证明、实际平台链接闭包、正式签名和 16 KiB 实机仍开放。

### 2026-12-08 · 普通包名 Node Release 候选的 SBOM

对 `d0b67f1` 的未签名普通包名候选 APK（SHA-256 `2d929a3031bb619ba2bef9a66cd8d8ae1cdbca1eeaf3dc8435cb0cc0aaee72e9`）重新生成 APK 专属清单。校验留存 APK 与 Flutter 构建输出逐字节相同。在 `431ba2b` 用固定 Node 26 输入、普通候选和严格隔离构建属性及对应 Dart define，运行 `:app:exportAggregateRuntimeGraph` 导出 arm64 `releaseRuntimeClasspath`。除绑定的 APK 哈希外，导出与前述隔离 Release 的 Gradle 图完全一致，包括 95 个组件、347 条运行依赖、96 条约束以及原始 POM 证据。

使用 `generate_nodeprobe_sbom.py` 和 `--gradle-runtime-manifest` 读取当前 APK，并通过 `--reuse-node26-static-link-by-library-hash` 仅复用相同 `libnode.so` 的静态链接证据。CycloneDX 1.6 Draft 7 格式校验、组件引用唯一性和依赖引用检查通过。清单含 483 个组件、294 条依赖记录，包含 39 条直接 `libnode.so` 静态归档边及 40 条未随包分发的系统库依赖。

证据目录 `/private/tmp/aggregate-node-product-assets.TE0my5`。Gradle 图 `product-gradle-runtime.json` SHA-256 `f8d155e4ca5aa8725ae84334c7a6e071a8b98e4fa26bfe996d08902e13b19762`。BOM `product-release.cdx.json` SHA-256 `dbf97f737784289c7e034744d60c0c6aa3ca5c24d5d55418d2d8d8681ba8d132`。组成状态仍为 `incomplete`。运行后从 registry 安装的包在此容器清单范围外。实际平台链接闭包、许可证与 NOTICE 审查、正式签名及 16 KiB 真机保持开放。本轮使用留存 APK，无新构建或设备操作。

### 2026-12-08 · 普通包名 AAB 的容器清单

对 `d0b67f1` 的留存未签名 AAB（SHA-256 `703cff9d8a589a5543109a6beecb80ddb4c3ae26302cc0e49da71472faa0b3c3`）运行 `generate_nodeprobe_sbom.py AAB OUTPUT --artifact-version a4-node26-product-android-bundle --node-version 26.14.0`。输出 `/private/tmp/aggregate-node-product-assets.TE0my5/product-bundle.cdx.json` 的 SHA-256 为 `995eba135afaa3971a6fcf57047450ff83f9b6b92b9144fc7fde411f638ad1c2`。CycloneDX 1.6 Draft 7 格式、组件引用唯一性和依赖引用检查通过，共 317 个组件和 158 条依赖记录，组成状态为 `incomplete`。

按归一化容器路径逐项比对 SHA-256，AAB、同一候选 APK 及已完成 4 KiB 更新验收的四片分包共用同样的 10 个原生库。AAB 清单仅描述直接读取的容器内容。生成器拒绝将 APK 绑定的 Gradle 图与静态链接清单直接用于 AAB，10 个原生库的跨容器比对此处单独存证。正式签名、许可证和 NOTICE 审查、运行时系统依赖与 16 KiB 真机仍开放。本轮未重新构建或操作设备。

### 2026-12-08 · AAB 绑定同一 libnode 的静态链接证据

生成器现支持显式为 AAB 启用 `--reuse-node26-static-link-by-library-hash`。仅当所有模块中恰有一份 `libnode.so`、位于 `base/lib/<ABI>/libnode.so` 且 SHA-256 与固定清单匹配时，才给出 `exact-libnode-only`。缺少开关、哈希不同、路径错误、多个模块含同名库均拒绝。APK 绑定的 Gradle 图仍独立校验 APK 哈希。随包许可和 NOTICE 沿用既有内容验证。

27 项定向 Python 测试通过。对上一节同一个普通候选 AAB 加入静态链接证据后，`/private/tmp/aggregate-node-product-assets.TE0my5/product-bundle-static.cdx.json` 的 SHA-256 为 `f0495b8b8f99f3a0a2dda6b3421b7d3db8069de31700d5d35897ecc61639c472`，含 385 个组件、198 条依赖记录及 39 条 libnode 直接静态归档边。CycloneDX 1.6 格式与引用检查通过，状态仍为 `incomplete`。本轮未构建或操作真机。

### 2026-12-08 · 普通候选的十个原生库打包来源

以 `d0b67f1` 留存普通候选 APK（SHA-256 `2d929a3031bb619ba2bef9a66cd8d8ae1cdbca1eeaf3dc8435cb0cc0aaee72e9`）为终点，将 10 个 arm64 库分别与留存的 `mergeReleaseNativeLibs` 和 `stripReleaseDebugSymbols` 输出比较。包内 10/10 与 stripped 输出逐字节相同，merged 输出有 5 项已经相同。分别使用本机 NDK 28.2.13676358 和 30.0.16248370 的 `llvm-strip --strip-unneeded` 重放，每套工具均从 merged 输入复现 10/10 的包内字节。两套结果都匹配，因此单凭输出哈希无法区分原构建选择的 strip 工具。

向上逐项核对 merged 输入，`libflutter.so` 来自固定引擎 JAR，`libbarhopper_v3.so` 来自 `com.google.mlkit:barcode-scanning:17.3.0` AAR，相机的两个 JNI 库来自 `androidx.camera:camera-core:1.6.1` AAR。每份 Maven 容器的 SHA-256 与 APK 绑定的 Gradle 图一致。其余六项分别匹配固定 Node 26 输入中的两库，以及本地 JNI/AOT/native assets 中间产物中的四库。逐库哈希、容器内成员名及两个 strip 工具的 SHA-256 记录在 `/private/tmp/aggregate-node-product-assets.TE0my5/product-native-strip-replay.json`，报告 SHA-256 `daa8b91c6caece448eadde5b2f23ee3c57eedda229a54818d4c16d21bd3d98e1`。

本轮复现打包变换，读取留存 Java/Android 构建产物，无新编译和设备操作。AAR/JAR 和本地中间件的上游完整源码及编译证据、法律许可与 NOTICE 范围、系统依赖闭包仍开放。

### 2026-12-08 · 相机和扫码原生库的通知交付证据

用普通候选绑定的 Gradle 图核对两个本机 AAR 的 SHA-256，读取其许可声明与通知。CameraX `androidx.camera:camera-core:1.6.1` 的 POM 分别声明 Apache 2.0 与 BSD-3-Clause，AAR 含 10,175 字节的 `META-INF/androidx/camera/camera-core/LICENSE.txt`。整包 APK、AAB 和设备 base-master 分片均包含与该 AAR 成员逐字节相同的文件。POM 没有说明如何将声明分别对应到两个原生库。

ML Kit `com.google.mlkit:barcode-scanning:17.3.0` 的 POM 指向 ML Kit Terms of Service，AAR 另含 `third_party_licenses.json`（98 个索引名）和 `third_party_licenses.txt`。按文件内容核对，两个文件均没有以完整原样出现在 APK、AAB 或四片分包中。按索引取原文区间并去掉首尾空白，98 项中 23 项的文本可在普通 APK 解压后的 Flutter `NOTICES.Z` 中找到。该文本命中未核对归属；其余未命中也可能有其他排版或交付来源。应继续核定 ML Kit 的分发条款及完整通知交付，现有材料不支持将整个扫码库标为某个 SPDX 表达式。

报告 `/private/tmp/aggregate-node-product-assets.TE0my5/product-aar-notice-evidence.json` 记录各容器哈希、原始声明、通知文件哈希及逐容器比较，SHA-256 `277d7b40c9df08b1792e38a11002e9e30f3f91e7488854e4998785dced49bed6`。本轮仅读留存制品，未改包、构建或操作设备。

### 2026-12-08 · Release 随包交付 ML Kit 通知

Release 变体直接从其解析到的 `com.google.mlkit:barcode-scanning` AAR 提取两份原始通知，放入 `assets/third-party-notices/ml-kit-barcode-scanning/`。Gradle 将提取任务接入 Release 资源合并，缺文件或文件为空时报错。使用同一解析依赖可避免手工副本与运行时版本脱节。

使用严格隔离的普通 Node 候选配置执行 `flutter build apk` 和 `flutter build appbundle`（`--release --no-pub --target-platform android-arm64 --dart-define=A4_REQUIRE_ISOLATED_NPM=true`）。两次构建退出 0。APK 和 AAB 中两份通知均与 SHA-256 已固定的 17.3.0 AAR 内条目逐字节一致。与上一候选比较，DEX、原生库、资产和 Java 资源范围内既有 1786 个条目逐字节未变。APK 的 `zipalign -c -P 16 4` 和 10 个 arm64 ELF 静态对齐通过，AAB 通过 Bundletool 校验且声明 `PAGE_ALIGNMENT_16K`。

新制品位于 `/private/tmp/aggregate-a3-mlkit-notices.1bxk5b23`，未签名 APK SHA-256 `663528d889916f0bd56f2b2cb64f3f742d1091bb99701fbc4d74769544e695ff`、AAB SHA-256 `89ebc2f3a66de3042d5e275dcfe143797b1cc588207786c1f6d13c45ae84e089`。本轮验证原始通知交付，仍需审查 [ML Kit 分发适用条款](https://developers.google.com/ml-kit/terms) 与其他依赖的许可和 NOTICE。新制品尚未做分包安装或真机验证。

### 2026-12-08 · 含扫码通知的候选 SBOM

生成器现将 APK 或 AAB base 模块的 `assets/third-party-notices/` 文件路径与 SHA-256 写入 CycloneDX 容器元数据。遇到重复 ZIP 条目时拒绝生成，以免同一份证据有多个实际内容。此属性记录容器内的原始通知，不为依赖赋予许可证表达式。

对 `ea48766` 构建且后续完成 4 KiB 分包安装的普通候选重新导出 Gradle 图，并生成 APK/AAB 清单。Gradle 图含 95 个组件和 347 条运行边，除 APK 绑定哈希外与上一版图一致。APK 清单为 483 个组件及 294 条依赖记录，AAB 为 385 个组件及 198 条依赖记录，两者均复用经 libnode 哈希核对的 39 条静态链接边。APK 图仍独立绑定 APK。两份通知的路径和摘要均与 AAR 证据、分包对照一致。29 项 Python 定向测试、两份清单的 CycloneDX 1.6 格式与引用检查均通过，组成仍为 `incomplete`。

证据位于 `/private/tmp/aggregate-a3-mlkit-notices.1bxk5b23/`。SHA-256 分别为 `product-apk.cdx.json` 的 `45cc8924f5007129b0036eb04ee0ae002523bade979e507be49abea796e153be`、`product-aab.cdx.json` 的 `ed1dd269df492d067020c41d7a43184fd028ae1169387ed5281c814f74d27bfb`、`gradle-runtime.json` 的 `af55da054d2188903f8d4a27af9d648752ee8409c20febe48a350ba2eff66583`。本轮无新构建或设备操作。

### 2026-12-08 · 独立 CLI Worker 的运行时加载路径

以封存的已安装 CLI 夹具经 RuntimePort 在 LGE-AN10（4 KiB）启动独立 Node Worker。夹具从 `process.report.getReport().sharedObjects` 只输出七个关注库，禁用环境和网络字段，应用安装目录归一为 `apk:`。观测到 `libnode.so`、`libc++_shared.so` 和 `libaggregate_node_probe.so` 从应用安装目录加载。Bionic `libc.so`、`libdl.so`、`libm.so` 实际报告路径位于 `/apex/com.android.runtime/lib64/bionic/`，`liblog.so` 位于 `/system/lib64/`。此前目录搜索发现的同名系统路径不能据此视作 Worker 实际路径。

对留存测试 APK 的三个库用 `llvm-readelf -d` 再查 `DT_NEEDED`，去重后的六个名称均出现在这一 Worker 快照中。只读核对了四个设备文件的 SHA-256。当前普通候选的 `libnode.so` 和 `libc++_shared.so` 与测试件同字节，桥接库哈希不同。观察限这一隔离 Debug Worker 和所选库，未证明普通 Release 的实际路径、完整源码许可证、延迟加载与整个应用进程闭包。

`--run-device --scenario isolated-cli` 退出 0，完成标记和崩溃审计通过，定向 Dart 分析通过，测试包清理并回桌面。隔离 APK SHA-256 `473aa2cf1d7686107fe70f1a38d0771ccf4f3aa7f0d2626144c595f0e5149de8`。日志和报告位于 `/private/tmp/aggregate-a3-node-runtime-libs.5FsPJW/`，`native-loader-observation.json` SHA-256 `7699836f2e32296ef18d36d931f50e3a0991a399f7c962b9ead59845fa24e95b`。

### 2026-12-08 · 普通 Release 候选的 Worker 加载路径

在同一台 4 KiB LGE-AN10 上安装此前由 AAB 生成的四个测试签名 split，逐个回读校验哈希。独立 instrumentation APK 使用同一测试证书，定向启动普通包名下非 debuggable 的私有 `NodeIsolatedCliService`，以只读描述符传入固定脚本。应用 UID 11389、Worker UID 99040，Worker PID 1673，Node 版本 26.14.0，脚本退出码 23。Instrumentation 返回成功，前后 crash buffer 未出现新的精确匹配目标进程记录，两个测试包均已移除且桌面恢复。

Release 候选三个 APK 库的直接 `DT_NEEDED` 共六个名称，全部出现在这次快照；桥接库自身也在快照中。与 Debug 相比，Release 桥接库字节不同。两次报告的三个 Bionic APEX 路径与一个 system liblog 路径一致，四个设备文件 SHA-256 再次回读一致。范围限这一台设备单个 Worker 启动后的七个关注对象；延迟加载、其他进程、完整系统依赖和许可证闭包、正式签名及 16 KiB 实机仍未验证。

证据位于 `/private/tmp/aggregate-a3-product-loader.eyGN5g/`。候选 APK SHA-256 `f76b0173fd8409480443a2cca7b36f2190e83bf0188cf88dd4ff9759c3f05bd4`，instrumentation APK SHA-256 `76f89602bebfc0c9dc2d8147a81f86076033796e80922b2c583a1cc5fe294e58`。`product-native-loader-observation.json` SHA-256 `f2fed380784014b8dd11a950382dc807275e706f2c26d7698f1b92e15a9cdbea`，包含 AAB、分包对照、探针源码与日志摘要。

同机只读取回以上四份观测路径对应的文件，校验 SHA-256 后用 NDK r30 `llvm-readelf -d` 枚举 8 条直接依赖。此前全设备目录遍历因 HWASan 同名文件将 `libc.so` 标为多路径并停止，现可针对已观测的 Bionic 文件记录其 `ld-android.so` 和 `libdl.so` 两条边。其余三份文件的摘要和依赖与旧遍历一致。四份文件声明但未纳入七库运行时观测的名称有两个：`ld-android.so` 和平台 `libc++.so`。这两项是静态声明，尚未确认在该 Worker 中的实际路径；平台 `libc++.so` 与包内 `libc++_shared.so` 是不同依赖。报告 `/private/tmp/aggregate-a3-product-loader.eyGN5g/product-selected-platform-needed.json`，SHA-256 `a387eb3a9cd5f01bbe1c136524368aa3cda9b10abe6c4157914bb0c4c35f3bb5`。此次仅设备文件读取和宿主解析，无应用安装或运行。

将同证书测试探针白名单增加 `ld-android.so` 和平台 `libc++.so`，复用四个原测试签名 split，在同一 4 KiB 真机重新运行。分包回读一致；应用 UID 11391、Worker UID 99041，Node 26.14.0、脚本退出 23，runner 退出 0。原七项均再次出现。额外报告了 system、ART APEX、Conscrypt APEX 和 VNDK v31 APEX 的四个 `libc++.so` 路径；前 3 个文件回读摘要相同，VNDK 文件摘要不同。该进程快照无法确定 `liblog.so` 的重定位具体绑定哪一份。未报告 `ld-android.so` 路径，它仍只有静态声明证据；也不据此判断动态链接器未参与。前后 crash buffer 未见新增匹配目标进程记录，两测试包均已卸载，恢复桌面。

证据目录 `/private/tmp/aggregate-loader-extended.7wzTEK/`。探针 APK SHA-256 `d8a9fd29686642caaa2251681b30bb000d86833b0390e1d2d808ecba719648dc`，`loadercheck.log` SHA-256 `411425a2a51eb3b648d9b40758f121ada46347f4e09fe30a14e20ac69f4c253a`。四个文件摘要在同目录 `platform-libcxx-digests.txt`。

同一测试签名四片增加 Worker 自读 `/proc/self/maps` 的对照，仅输出白名单路径。4 KiB 真机上四份平台 `libc++.so` 均与 Node report 对应，另外直接观测到 `/apex/com.android.runtime/bin/linker64`。回读字节与设备 SHA-256 一致（`af7354445d28020b0d28b1b396117dcfaa0b556f2fb4a47cd304d4288a7bd139`），NDK r30 读取 ELF 的 SONAME 为 `ld-android.so`、Build ID 为 `a42657f0b647e1e113ac4e6f606a1ac3`，无 `DT_NEEDED`。设备另有同 SONAME 的 `/system/lib64/ld-android.so`，SHA-256 `5a1993124254d58d9adc0078064e4bb5a818b57d3ec224f96c39ebc8072dabb5`，未出现在该快照的过滤结果中。该证据将已映射链接器路径与 SONAME 对上，未逐重定位跟踪命名空间对每条依赖的绑定。

Worker UID 99042，与应用 UID 11393 不同；Node 26.14.0、脚本退出 23，runner 退出 0，无新增匹配目标进程的 crash-buffer 记录。两测试包已卸载，回到桌面。证据目录 `/private/tmp/aggregate-loader-maps.IQhIQP/`，探针 APK SHA-256 `0d99c4addb9abcc73c78c23952ac722e8b29f35b5f511d4ba9a9787803b9306a`，日志 SHA-256 `2295a1855363b5389edb2ad612f365286c2aff3d2732fcf7dbc52bf1cb9f9116`。

### 2026-12-08 · 将 Worker 观测报告绑定到 APK SBOM

生成器新增 `--runtime-loader-evidence`。校验报告指向当前 APK 的完整 SHA-256，并逐项验证三个唯一 arm64 Worker 库的内容摘要后，在 CycloneDX 容器元数据记录报告 SHA-256 和单次启动观测范围。此选项拒绝 AAB、不同 APK 或库摘要不一致的输入。平台文件仍作为外部观测证据；没有将它们加入 APK 组件、推导许可证或改变 `incomplete` 状态。

对当前普通 Release APK 同时传入 Node 26.14.0 静态链接清单、APK 对应 Gradle 运行时清单及 `product-native-loader-observation.json`，生成 483 个组件和 294 条依赖记录。30 项生成器单测通过。输出 `/private/tmp/aggregate-loader-maps.IQhIQP/product-apk-loader.cdx.json`，SHA-256 `900ce950c8949f7e11beecab51418ac98aa3f8a91ef22335fa9256eab8d8fb6f`。生成过程没有重新运行设备。

### 2026-12-09 · 新普通 Release 候选的 APK/AAB SBOM

对 `e4aadbc` 构建的普通候选重新导出 `releaseRuntimeClasspath`。旧导出器只找 `app-release.apk`，但 AGP 为未签名候选实际生成 `app-release-unsigned.apk`。修正后读取 AGP 的 `output-metadata.json`，仅接受所选变体唯一的无过滤 APK，并校验同目录的文件名。使用相同 Node 输入、Release 参数及 Dart 隔离定义离线重跑成功，APK 绑定哈希与 `bc7376f` 验收件一致。图含 95 个组件、347 条运行依赖和 96 条约束，清单 SHA-256 `62a5472b2ccdb750ad23316d4d5354e8ef8fa9354c74f65f9369e5b565d30807`。

`/private/tmp/aggregate-release-label-refresh.fSdhDu/` 内的 `product-apk.cdx.json` 为 483 个组件、294 条依赖记录，SHA-256 `cdd3182b218fbc04162d1fdb9e1faafa7332e3883d59f5652df596de6614c92f`；`product-aab.cdx.json` 为 385 个组件、198 条依赖记录，SHA-256 `02fff88a414e5a38b03d0f339d7368107d82dac79ebd11fb0a197128ab3b0ae5`。两份清单均按 libnode 内容哈希复用静态链接证据，只有 APK 带本轮 Gradle 图。30 项生成器单测、容器哈希及依赖引用核对通过，组成仍为 `incomplete`。旧 APK 专属 Worker 加载报告未绑到新容器；本轮没有运行设备。

### 2026-12-09 · CLI 诊断修复候选的清单与差异对照

为 `fc29fa2` 的普通候选重新导出离线 Gradle 图及 APK/AAB SBOM。与 `e4aadbc` 候选相比，Gradle 图仅改变绑定的 APK SHA-256，95 个节点、347 条运行依赖和 96 条约束均相同。APK/AAB/分包对照的 1788 项中，唯一内容变化是包内 `assets/a4-isolated-cli-loader.js`，两份扫码通知逐项摘要保持一致。比较范围限分包对照工具所列的 base 内容，不外推到 APK 清单、Android 资源与签名元数据。

`/private/tmp/aggregate-release-cli-diagnostic.E6Hr0K/` 中 `gradle-runtime.json` SHA-256 `0113402c6069775eff6ea1f3e8e1f9abd11607a5b0ec3aa3a54b18b0baf9bafb`；`product-apk.cdx.json` 483 个组件、294 条依赖记录，SHA-256 `0320d94a9019d552a496ec13b82909ed549dc043080836c589409e7b5d39e365`；`product-aab.cdx.json` 385 个组件、198 条依赖记录，SHA-256 `9467e50d40ca21b2658e197fa743cc691afcb550b5fc5758e0a79d68388fab5a`。本地 CycloneDX 1.6 schema、两份容器哈希、依赖引用和通知摘要校验通过，组成仍为 `incomplete`，APK 专属 Gradle 图仅进入 APK 清单。真机运行后安装的 `json5@2.2.3` 不属 APK/AAB 容器载荷；此次无设备操作。

### 2026-12-09 · Host 认证提示修复候选 SBOM

为 c5f4b71 普通未签名 Release 候选重新导出 Gradle 图及 APK/AAB 清单。Gradle 图相对 fc29fa2 仅改变 APK SHA-256，95 个节点、347 条运行边和 96 条约束相同。原静态链接证据通过 libnode.so 完全同哈希复用，APK 专属 Gradle 图只用于 APK；两份扫码通知与前一候选字节一致。

证据 /private/tmp/aggregate-release-host-auth.BAIG9S/。APK SBOM 为 483 个组件、294 条依赖记录，SHA-256 863e1da58c8c42c7e85f014ba9f38ec8fea1bc17bb7ac1b94155b261ee6d7e06；AAB SBOM 为 385 个组件、198 条依赖记录，SHA-256 e73a7b56cab215445c0f68e6e8d22f43324de455462d77d7bb5a3606f6da14fd。CycloneDX 1.6 schema、本轮容器哈希、依赖引用和通知字节核对通过，组成仍为 incomplete，平台库完整来源和法律复核继续开放。

### 2026-12-09 · Host 自动重连候选 SBOM

为 8e743cc 普通未签名候选重新导出 `releaseRuntimeClasspath`。使用原构建的 Node 输入、Gradle 开关与 Dart 定义，执行 `./gradlew --offline -I ../../tool/android/export_gradle_runtime.init.gradle :app:exportAggregateRuntimeGraph`，并传 `-PaggregateGraphConfiguration=releaseRuntimeClasspath`、`-Ptarget-platform=android-arm64` 和输出路径。初次缺少目标平台参数，图多列了 armeabi-v7a 与 x86_64 的 Flutter 引擎解析输入。补用实际构建参数重导后，95 个节点、347 条运行依赖、96 条约束与前一批 arm64 候选一致，APK 绑定摘要为本轮制品。

证据目录 `/private/tmp/aggregate-host-autostart-product.1Y6F3k/`。`gradle-runtime-arm64.json` SHA-256 为 `f17138fdf962a77af786b033a5c6222b27dc02c5cf91df81970cb7e8cb0d15e1`。APK 清单 483 个组件、294 条依赖记录，SHA-256 `bf8bfe4bb306a9b5883dcf92d2ee4b4dba7a2a66981be1cda12db2f8e7f1d0e3`；AAB 清单 385 个组件、198 条依赖记录，SHA-256 `9324bd8c75248124412c7facaf46cfc5d9dbd7770b1961661138358cf1c4fadf`。两者的 39 条 Node 归档边均限定于同哈希 libnode.so，Gradle 图只用于 APK，旧候选的动态加载报告未复用。30 项生成器测试、CycloneDX 1.6 schema、引用、制品摘要和包内扫码通知哈希均通过。组成仍为 `incomplete`，完整平台库来源、构建证明和发行许可待复核。

### 2026-12-09 · Gradle 图与 APK 的 Flutter ABI 一致性

导出器在写报告前对照两组 ABI：解析到的 Flutter 引擎制品，以及留存 APK 中实际含有 `lib/<ABI>/libflutter.so` 的目录。同一份 8e743cc arm64 APK 上，沿用上一节 Gradle 命令，仅移除 `-Ptarget-platform=android-arm64`，解析得到 arm64-v8a、armeabi-v7a、x86_64，APK 仅有 arm64-v8a，任务退出 1 且未生成报告。恢复目标参数后退出 0，报告与上节 `gradle-runtime-arm64.json` 逐字节一致。两次运行日志见同目录 `abi-guard-missing-target.log` 和 `abi-guard-arm64.log`。

此检查确认当前解析参数与 APK 中的 Flutter 引擎 ABI 一致；Gradle 图仍表示解析输入，不能证明各 AAR/JAR 的代码保留情况。未重建或安装制品。

### 2026-12-09 · 终端授权诊断候选 SBOM

为 4423f35 新候选在原构建目录用相同 Node 和 arm64 参数重新导出 `releaseRuntimeClasspath`。通过 Flutter ABI 门禁，图仍为 95 个组件、347 条运行依赖和 96 条约束，只有绑定的 APK 摘要改变。与 8e743cc 的 1788 项 base-module 载荷比较中，唯一改变的条目是 `lib/arm64-v8a/libapp.so`。重新读取两份新制品的包内证据；39 条静态链接边继续限定在同哈希的 libnode.so，旧加载观测未移绑。

证据目录 `/private/tmp/aggregate-terminal-denied.AdQykr/`。Gradle 图 `gradle-runtime-arm64.json` SHA-256 `e0945430943c7095401060b845c86b1b299715aa18a285da5ea6ae1c5e776eec`。APK SBOM `product-apk.cdx.json`（483 组件、294 条依赖记录）SHA-256 `604709ee538236ea951dfb137bda3216adcdb998434c95d7b2a0517cdddc2d67`；AAB SBOM `product-aab.cdx.json`（385 组件、198 条依赖记录）SHA-256 `26658633349658a1b079ebc06b23f8554e530c0df35471de0d3435129881af62`。Gradle 图只用于 APK。CycloneDX 1.6 schema、引用、容器和通知摘要验证通过，30 项生成器测试通过，组成仍为 `incomplete`。

### 2026-12-09 · 运行恢复提示候选 SBOM

为 `ba6f047` 构建的普通包名候选重新导出 arm64 `releaseRuntimeClasspath`，包含 95 个组件、347 条运行依赖及 96 条约束，其 APK 摘要与 98904b9 的制品记录一致。仅 APK 清单使用此图。APK 和 AAB 各自读取包内依赖与通知；39 条静态链接边的复用仅绑定字节相同的 `libnode.so`，未移绑旧候选的动态加载观测。

证据目录为 `/private/tmp/aggregate-a7-recovery-release.mNtQey`。Gradle 图 SHA-256 `d1e32e22a860517589a1f9585800ea7800fbef9c800425cf196010cbc9c0341c`。APK 清单为 483 个组件、294 条依赖记录，SHA-256 `96a96ea37d3bd4bb858ddeca6ecf224702f9da49f9a24a10c0d625f4d211cc5b`；AAB 为 385 个组件、198 条依赖记录，SHA-256 `7a9a9ba9bd3ccea01c20e6dc8bf42fb2196521a8e46701ac31a6edda64ff1ffd`。两份清单通过本地 CycloneDX 1.6 schema、引用、容器哈希和包内通知摘要核对，组成仍标记 `incomplete`。平台来源与发行许可仍开放。

### 2026-12-09 · 认证与权限提示候选 SBOM

d65f00c 归档的 24425ac 产物，与 98904b9 的 ba6f047 产物逐项比较 1788 个载荷路径，只变更 `lib/arm64-v8a/libapp.so`。在与实际构建一致的 arm64、固定 Node 26、严格隔离配置下重新导出绑定新 APK 的 Gradle 图，95 个组件、347 条运行时边、96 条约束，图 SHA-256 `df7c92d464c48b637772dd20f6c3526182f086e61ca0c7c22a7de266b533cad9`。

证据目录 `/private/tmp/aggregate-a7-inline-recovery-release.e0eTKE`。APK 清单 483 组件／294 条依赖记录，SHA-256 `61d83604fdd9f15f30e4387e4dc695fe77bd61751b4b460d7f542235526396f5`；AAB 清单 385 组件／198 条依赖记录，SHA-256 `933c6dabd6527d1905f292544f60c375f26841a4e3fd53a554dabcd2538f9381`。两份均通过 CycloneDX 1.6 schema、依赖引用、制品哈希及包内 9 种通知摘要核对。39 条 Node 静态链接边按完全相同的库字节复用，Gradle 图只绑定 APK，旧 Loader 观察不移绑。状态保持 `incomplete`，完整平台来源及发行许可仍待闭合。本轮未重建或操作设备。

### 2026-12-09 · flutter_pty2 Android 原生库来源与通知

此前 strip replay 已证明留存 APK 的 `libflutter_pty2.so` 与 Flutter Native Assets 中间产物之间的字节关系。本轮补齐中间产物之前的源码与许可证据。pub.dev 发布的 `flutter_pty2 3.0.0` 归档 SHA-256 `9802f793109fe7241cc172780571d501e50db6b247624a6b7c4df889bb9cbfe6`，与根锁文件一致；缓存中的 171 个归档文件全部逐字节匹配。现有 Flutter hook 的 Clang 日志为 NDK r30、arm64、API 24、Android 16 KiB 对齐，实际命令有 8 个 C 编译输入，其中包括 vendored `dart_api_dl.c`。Hook 输出和 Flutter/Gradle 原生输入的摘要同为 `b4970be0fb8a1a010d544309d63594291ddf0415df4d5d2098710a85ba1fe87e`；当前 24425ac 候选 APK/AAB 内库与 Gradle strip 输出同为 `12d8190b660a1d974a29597d62cdaaf1e2585a4701a6aaa5f903cd766ae0d076`。动态符号表含 `Dart_InitializeApiDL`。Hook 输出依赖还枚举了 Windows 文件，未将它们当作 Android 编译输入。[官方包归档](https://pub.dev/api/archives/flutter_pty2-3.0.0.tar.gz) · [插件上游](https://github.com/SoFluffyOS/flutter_pty2)。

归档根 `LICENSE` 为 MIT，SHA-256 `6d21e3f32d71cd7e4a7bd126fb293ab1eeae94b0021830abb55f8daa73525951`。7 个 vendored Dart FFI 文件带 BSD 风格文件头，6 个与 Dart SDK 2.17.0 对应路径逐字节一致，其余 `dart_api.h` 只存在一处参数注释差异。多个公开 SDK 标签共享部分文件字节，因此不据此断言唯一导入提交。候选 APK/AAB 的 `NOTICES.Z` 均含插件 MIT 文本，Dart SDK 三条款 BSD 文本也存在，列在 `dart` 和 `frontend_server_client` 分组，未标成插件内 vendored FFI 的专属条目。此证据支持记录两组来源及许可文本，发行归属与完整通知复核仍待完成。[Dart SDK 2.17.0 FFI 源目录](https://github.com/dart-lang/sdk/tree/2.17.0/runtime/include) · [Dart SDK 2.16.0 LICENSE](https://github.com/dart-lang/sdk/blob/2.16.0/LICENSE)。

逐文件及容器证据 `/private/tmp/aggregate-flutter-pty-license.mgp6OZ/evidence.json` SHA-256 `29abfa4f34656d513a579ffd4c4cc3c0136243f0a8f92c05109158bb6731cf4c`。本轮验证留存构建日志及产物并对照发布源，未重建、未操作设备、未更改 SBOM 的 `incomplete` 状态。

### 2026-12-09 · libdartjni Android 编译输入与通知

发布方为 Dart。锁定 `jni 1.2.1` 的 pub.dev 归档 SHA-256 `19764f78f6b9e0d40f6395b04649d1046eb57f5ccf05afce50cc63e5a82777b0` 与根锁文件一致，181 个归档常规文件与现有缓存相同。与输出对应的 CMake 和 Ninja 记录使用 NDK r28.2.13676358、arm64，实际编入 `dartjni.c`、`third_party/global_jni_env.c`、`include/dart_api_dl.c`。Ninja 保存的依赖记录标记有效，列出 11 个包内输入及实际 NDK 的 `jni.h`。该头文件与 AOSP Android 12 和 13 的所测标签逐字节一致；Android 14 和 15 所测标签有一处属性差异。不能据此推定 NDK 采用了某个唯一提交。[Dart jni 1.2.1 发布页](https://pub.dev/packages/jni/versions/1.2.1) · [AOSP JNI 头文件](https://android.googlesource.com/platform/libnativehelper/+/android-13.0.0_r1/include_jni/jni.h)。

CMake 输出与 Gradle merged 输入摘要均为 `7ffd7c10a4a25d31164f0d02d1fd8fd1601521d7555bfcc061e0431308e7cfe3`；用对应 NDK 的 `llvm-strip --strip-unneeded` 复放后，与当前 24425ac 候选 APK/AAB 内库同为 `e2239544df1147f0b8ec4a3a78eb69b88888b28bb4e6117e8fdcebb46a4e7334`。

`jni` 根 LICENSE 是 BSD-3-Clause，解压后的 APK/AAB `NOTICES.Z` 均在 `jni` 分组保留该文本。实际编译的 `global_jni_env.c`、其包含的同名头文件及 NDK `jni.h` 都带 Android Open Source Project 的 Apache-2.0 文件头，生成件也声明来源是 Android NDK JNI 头。两份制品均含通用 Apache-2.0 条款文本，但本轮未在 `jni` 分组识别出对应条款。平台相关生成件的专属归属和完整发行通知仍需复核。[Apache 2.0 原文](https://www.apache.org/licenses/LICENSE-2.0)。

逐输入与通知证据 `/private/tmp/aggregate-dartjni-license.ZzKVXp/evidence.json` SHA-256 `673166250e7b547ee22d9145159535e6ad7013e657a5d92ea91ff7c66ea9b9cc`。只读取现有编译记录及制品，并在临时目录复放 strip；未重建应用、未操作设备或改变 SBOM 状态。

### 2026-12-09 · Android libapp.so AOT 复放与输入核对

在 24425ac 普通候选的 Flutter 构建缓存中定位与 Gradle merged 原生输入相同的 `arm64-v8a/app.so`，其 SHA-256 为 `ce37c2d1bb179ee052d6972a809ba78edc2bd20b74f31771f6820d26c75fb816`。同目录核算 `app.dill` SHA-256 `85a39269eb0971417c0ffb1c16ea20d30776bb3601cb71afb153930aa5fa54bd`。使用留存 Flutter 引擎 `cf636b1dfb818dd6a3ff16e390e93b1a036969c8` 的 Android arm64 Release `gen_snapshot --deterministic --snapshot_kind=app-aot-elf --elf=<临时目录>/app.so app.dill` 复放，输出与缓存逐字节相同。第一次使用不同输出文件名，产物摘要不同，比较保留在证据中。用 NDK r28.2 的 `llvm-strip --strip-unneeded` 复放 Gradle 阶段，输出与候选 APK/AAB 内 `libapp.so` 同为 `23abd187522826031c0ce657568c0861ba32ebeeff190719de8609ac76ab61a0`。

对 KernelSnapshot stamp 列出的 1,730 个不同输入核对 Flutter 文件缓存。标准 MD5 有 222 项与记录不同；使用当前 Flutter SDK 自身的 FileStore 分块哈希重算，1,730 项全部匹配。164 个仓库跟踪输入另与 Git `24425ac` 的 blob 逐项匹配，其余为 2 个仓库内生成输入和 1,564 个仓库外输入。此为留存 Kernel 到最终包内 ELF 的可复放证据，前端 Kernel 编译未复放，亦未推导树裁剪后的完整许可归属。

证据 `/private/tmp/aggregate-aot-source.G5MtfI/evidence.json` SHA-256 `b546d57cdf8ed4265ef1ebadd1d14794b93d35d7301af04db5330f9213ee3ba4`。同目录保存首次输出、同名复放输出、strip 结果与文件缓存重算结果。本轮未打包应用或操作设备。

### 2026-12-09 · Android Dart Kernel 前端隔离复放

沿用 24425ac 候选的工作目录、已核对的源码与依赖、Flutter 3.47.8 / Dart 3.13.7、Release 平台 Kernel 和留存插件注册文件，使用 Flutter SDK 自带 `dartaotruntime` 直接调用 `frontend_server_aot.dart.snapshot`。按 Flutter 工具源码重建 Android AOT/TFA 参数、产品模式定义及 `A4_REQUIRE_ISOLATED_NPM=true`，编译 `package:aggregate/main.dart`。输出 Kernel 和 depfile 均位于临时目录。

前端退出码 0，编译错误数 0。复放 `app.dill` 与缓存逐字节相同，SHA-256 为 `85a39269eb0971417c0ffb1c16ea20d30776bb3601cb71afb153930aa5fa54bd`。去掉 depfile 的输出目标后，输入清单逐字节相同。前后检查的 9 份缓存和工具文件 SHA-256 均未变化。连同上一节的 AOT 与 strip 复放，此结果把留存的前端输入连接到该候选的 APK/AAB 内 `libapp.so`。完整 SDK 上游来源、树裁剪后的许可归属和整体 SBOM 仍待复核。

实参、日志、输入摘要及复放输出见 `/private/tmp/aggregate-kernel-replay.pfxo9x/`，其中 `evidence.json` SHA-256 为 `8ec3987f5ca8bd0d384f06087696db141782e1a13b9265e077c50298f9f40ce3`。本轮只运行前端编译，未打包或操作设备。

### 2026-12-09 · 普通候选 Flutter embedding 的 DEX 与固定源码索引

24425ac 候选 APK 的 `classes.dex` 与 AAB 的 `base/dex/classes.dex`、留存 R8 中间产物逐字节相同，SHA-256 为 `6cd04935291c987a42b9f0696416e8ad92f01c246e32ad98ff5ff5ffb1766705`。使用这批产物对应的 R8 mapping 和 Android Build Tools 36.0.0 的 `dexdump`，重新核对 Gradle 图绑定的 embedding JAR。448 项中 203 项有独立 DEX 类定义，14 项带 R8 removed 标记，231 项无独立类定义。旧隔离候选的计数一致，但其 DEX 与 mapping 摘要不同。

在引擎修订 `cf636b1dfb818dd6a3ff16e390e93b1a036969c8` 的 Android Java 源目录按顶层类路径定位，203 个有定义条目均找到对应源码路径及 Git blob，包括嵌套类所归属的顶层文件。证据是路径和名称对应，仍缺上游构建输入清单及编译复放，无法确定内联或合并后的方法级归属。完整引擎编译依赖、发行通知归属和 SBOM 仍开放。

逐类记录 `/private/tmp/aggregate-embedding-source.bkHn15/evidence.json` SHA-256 `689c8c2334159aa9055b576f8d1564386cda3c952b8332f9f2ae7ecdebe20373`。仅分析留存制品与固定 Git tree，无构建或设备操作。

### 2026-12-09 · 普通候选 Flutter embedding 源码许可头与包内通知

上一节的 203 个独立 DEX 类定义对应 97 个不同 Java 源文件。逐一从固定引擎 Git blob 读取文件头，97 个均声明 Flutter Authors 版权并引用 BSD-style LICENSE。固定引擎根 LICENSE 的 SHA-256 为 `89519eca6f7b9529b35bdddd623a58c3af06a88c458dbd6531ddb4675acf75a9`。两份候选制品的 Flutter `NOTICES.Z` 解压后摘要相同，包含该 LICENSE 全文。全文匹配块的实际分组标签不含 `flutter_embedding_release` 或对应 Maven 坐标。

这补足了所核对 Java 源文件的一手许可头和正文随包证据。上游实际编译输入、方法级归属、专属发行通知归属与完整 SBOM 仍待复核。复跑脚本与逐文件证据位于 `/private/tmp/aggregate-embedding-notice.B60U2B/`，其中 `evidence.json` SHA-256 为 `22188fb13c2653d08d1f110b2405a0c416c2179e9e5a4bcfdc6e635f3c89984e`。本轮仅核对固定源码与留存制品。

### 2026-12-09 · 普通候选 Node JNI 桥接库编译与链接复放

以 24425ac 候选留存的 Release Ninja 命令与有效依赖记录为依据，在临时目录使用原 NDK r30 编译、链接并 strip `libaggregate_node_probe.so`。单个翻译单元的 1002 项记录输入包括 2 个仓库文件（与基线 Git blob 一致）、65 个 Node 源码树文件和 935 个 NDK 文件。链接的共享 `libnode.so` 与候选 APK 成员同字节。实验仅改写输出位置，并增加链接映射输出。

未 strip 的复放产物与留存中间产物逐字节一致（SHA-256 `7f9cb09e2eb2f6d25109f8f255035b30a00e0d7a85cbb28a6fa302250a9ed519`）。strip 后与 APK 和 AAB 内成员逐字节一致（SHA-256 `0f331e2d8f12342dfb704bccc5b6bb0309833375be2af3640e0d54fbf079a1b8`）。复放 link map 中的不同静态归档成员数为 libc++ 28、libc++abi 17、libunwind 4、compiler-rt builtins 10。这些库的成员证据属于桥接库本身。逐成员源码及许可归属、桥接源码发行授权及整体 SBOM 仍待复核。

复跑脚本、实际输入摘要、命令与 map 位于 `/private/tmp/aggregate-node-bridge-source.53PIsm/`。证据 JSON SHA-256 为 `8166afef190a1ea8c2181c1fffbff835db1420eda50d16be4c1c914deb9ec84c`。未重新打包或使用设备。

### 2026-12-09 · Node JNI 桥接库保留的 NDK 静态归档成员

从 24425ac 候选逐字节复放的桥接库 link map 提取 59 个带输出段的不同归档成员。用实际 NDK r30 归档的 `llvm-ar t/p` 核对成员唯一性并逐个记录 SHA-256。编译器来源修订为 Android LLVM `9f872551d3c681d06fd303b36f16ed5c274735eb`。

- libunwind 4 个、compiler-rt builtins 10 个。实际归档和成员 SHA-256 均与已有 NDK source map 一致，重新获取的固定源文件 SHA-256 也全部匹配。5 个 outline atomics 变体沿用固定构建规则至 `aarch64/lse.S` 的生成映射。
- libc++ 28 个、libc++abi 17 个。每个成员均在对应固定 `src` 子树找到唯一同名源码，且路径均见于固定 `src/CMakeLists.txt`。原始 NDK 逐对象编译命令缺失，此路径映射仍待逐对象复放验证。

59 个成员对应源码的文件头均声明 `Apache-2.0 WITH LLVM-exception`。已记录四个固定项目 LICENSE 文本的摘要，其中 libc++、libc++abi 和 libunwind 文本也保留 legacy 条款。逐成员完整贡献历史、间接头文件归属、实际发行许可选择及通知范围仍待核定，SBOM 保持 incomplete。

复跑脚本和 59 项记录见 `/private/tmp/aggregate-bridge-ndk-members.NNMMuc/`。证据 JSON SHA-256 为 `9348b85d86ec403f8927e5df9e0cb891403181c5443a6b22dd27dc80b7dce183`。本轮仅读取固定来源、留存归档与链接映射。

### 2026-12-09 · NDK 静态成员的对象级源码路径

从上一节四个 NDK 归档重新提取 59 个已链接成员，归档及对象摘要均与逐成员记录相同。使用同版 NDK 的 `llvm-dwarfdump` 读取编译单元。28 个 libc++ 和 17 个 libc++abi 成员的 DWARF 均记录与固定源码路径一致的后缀，producer 字段均含 Android LLVM 修订 `9f872551d3c681d06fd303b36f16ed5c274735eb`。这 45 项源码路径得到对象内元数据支持。

其余 14 个 libunwind 和 compiler-rt 对象未读到 DWARF 编译单元，7 项保留匹配的 ELF FILE 符号，其余 7 项没有 FILE 符号，继续沿用上一节固定源码及生成规则映射。原始逐对象命令、完整编译输入和发行许可仍未验证，SBOM 保持 incomplete。

逐对象字段和复跑脚本位于 `/private/tmp/aggregate-ndk-object-metadata.aEFGUI/`，证据 SHA-256 `7dfc8b6935b349593fc4b5a239b15d68dd60dad387e8b07a3985889dffb00739`。本轮未构建或操作设备。

### 2026-12-09 · Flutter 与 NDK 上游公开构建记录

对 24425ac 普通候选，重新从官方 Flutter Maven 端点获取固定版本 `1.0.0-cf636b1dfb818dd6a3ff16e390e93b1a036969c8` 的两个 JAR。SHA-256 均与候选 Gradle 图一致，arm64 JAR 的原始 `libflutter.so` 也与留存 strip 输入一致（`44f30b3530fe8f806fb71b1bd79124ae7537d10b66e13c3af2b6250223cf9931`）。

| JAR | SHA-256 |
| --- | --- |
| [arm64_v8a_release](https://storage.googleapis.com/download.flutter.io/io/flutter/arm64_v8a_release/1.0.0-cf636b1dfb818dd6a3ff16e390e93b1a036969c8/arm64_v8a_release-1.0.0-cf636b1dfb818dd6a3ff16e390e93b1a036969c8.jar) | `73d657de7c0e10bc081824b574e70927c4e94108fc0d2a1736fbad0ddd1f64cc` |
| [flutter_embedding_release](https://storage.googleapis.com/download.flutter.io/io/flutter/flutter_embedding_release/1.0.0-cf636b1dfb818dd6a3ff16e390e93b1a036969c8/flutter_embedding_release-1.0.0-cf636b1dfb818dd6a3ff16e390e93b1a036969c8.jar) | `c73a7da193d6e2090dba0f11c1d822b8d5655e7cc4f40b6135d93a047472dd8d` |

固定 builder 定义给出 arm64 Release GN 参数、Ninja 目标和归档路径，其 JSON SHA-256 为 `8c873638e8238827fe4d158c4a1d4dd67cb9d427976f3ab82245969d25703055`。对 Buildbucket `buildbucket.v2.Builds/SearchBuilds` 查询 project `flutter`、bucket `prod`、builder `Linux linux_android_aot_engine` 的创建时间 `2026-10-22T00:00:00Z` 至 `2026-10-24T00:00:00Z`，返回 45 条 master 合并队列构建，未出现固定修订，结果无续页。按体积报告文档拼接的该修订 arm64 Release URL 返回 404。查询范围仅限该 builder 和时间窗，未取得与两份 JAR 摘要绑定的实际构建日志或签名证明。[固定 builder 定义](https://github.com/flutter/flutter/blob/cf636b1dfb818dd6a3ff16e390e93b1a036969c8/engine/src/flutter/ci/builders/linux_android_aot_engine.json) · [LUCI builder](https://ci.chromium.org/ui/p/flutter/builders/prod/Linux%20linux_android_aot_engine)

NDK r30 的公开发布页提供 `30.0.16248370` 下载包及 SHA-1。本机 Darwin 工具链自带 `manifest_16134705.xml`（SHA-256 `b9311b6363728fefa936407d3d3070a9bb51a4a8b8535326ed326cd1cd42f092`）和 `aosp_manifest_16134705.xml`（`3101de9d6af821ad2fc47a811f272573fe829f939f8229179f1d96f3c9111b82`）。两份各固定 25 个项目，并一致指向 LLVM 修订 `9f872551d3c681d06fd303b36f16ed5c274735eb` 及构建脚本修订 `9e20ac0b949feedcfe3da791189310f6ebcbc7a8`。固定官方说明给出按构建号 manifest 重建的流程，完整同步说明仍指向内部初始化。Android CI 的通用 build ID 页面返回 404，带 `/linux/latest` 的请求仅取得公开页面外壳，未取到对应构建日志。未重下载 r30 安装包，未复放工具链，未取得候选归档逐对象原始命令或其摘要的签名证明。[r30 发布页](https://github.com/android/ndk/releases/tag/r30) · [固定工具链重建说明](https://android.googlesource.com/toolchain/llvm_android/+/9e20ac0b949feedcfe3da791189310f6ebcbc7a8/BUILD.md)

留存查询与下载位于 `/private/tmp/aggregate-upstream-build-record.bAkYCp/`。时间范围查询原始回执 `flutter-october.response` SHA-256 为 `41ce9b0e64b6034aea7acd5094e85be84fbbc1730351fbc92488c103019c5503`，`r30.response` 为 `4c6002a8f7cf145c789929c06269d392406159ce71c673ea18e17cc1f00d8082`。完整上游构建证明、发行许可和 SBOM 仍未完成。
