# Node 26.14.0 Node zlib source and license scope follow-up

Date: 2026-12-03. Scope: Node `deps/zlib` used by the recorded Android candidate static link, not V8's separate `deps/v8/third_party/zlib`. This is source evidence, not a whole-component SPDX assignment, notice completion, legal approval, build provenance, or product release validation.

## Fixed inputs and provenance

The source archive `node-v26.14.0.tar.xz` was recomputed as SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`. The existing [static object inventory](android-a3-node26.14.0-static-link-objects.jsonl) SHA-256 is `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`. Its rows report object hashes and archive-member payload parity; this follow-up independently rehashed source bytes and compared archive members, but did not repeat object extraction or a build.

The fixed `deps/zlib/README.chromium` (SHA-256 `18f3b809738eb94ac818546ca8a67563691697aecaa77f052610264dee8ba5b7`) identifies upstream madler/zlib 1.3.2 revision [`09a1572aa624e5ddb6c075dc013880de70b1b9b9`](https://github.com/madler/zlib/commit/09a1572aa624e5ddb6c075dc013880de70b1b9b9), but explicitly describes Chromium SIMD additions and local patches; that revision is the upstream zlib revision, not the Chromium import commit. Its `LICENSE` SHA-256 is `e32ff4e00d9d94930537635291da39e7e612703334bf6fde8c7f1686fe8a45a2`; the [upstream license at that revision](https://github.com/madler/zlib/blob/09a1572aa624e5ddb6c075dc013880de70b1b9b9/LICENSE) supports a zlib source-root candidate, not a single license for every addition.

Node's fixed [`tools/dep_updaters/update-zlib.sh`](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-zlib.sh), SHA-256 `7dca432c1c2a3f6da0d2ef35cafc8c67cbfeb9b7cbbc5ff1e941eef826024618`, fetches Chromium's zlib repository, archives its fetched HEAD, preserves Node's `zlib.gyp` and Windows definition, and comments out the `chromeconf.h` include in `zconf.h`. The script establishes the updater mechanism, not independently the exact execution history of this release. Fixed `src/zlib_version.h` (SHA-256 `c180f1282b3611f56cd0f1971a0a58c2edbed11eaaa0d41bd65f0191af240d3f`) says `1.3.2.1-motley-9f9f52c`; [Chromium Gitiles resolves that prefix](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/9f9f52c60a14e8e772fb561029ae0a121fef7609) to full commit `9f9f52c60a14e8e772fb561029ae0a121fef7609`. All 19 Node zlib direct-source files below match that commit byte-for-byte as well as the fixed Node tar, strong evidence for their source identity; this does not establish every header or the entire vendoring history.

The fixed README, zlib LICENSE, two SIMD C files and updater also match their [Node v26.14.0 tagged files](https://github.com/nodejs/node/tree/v26.14.0/deps/zlib) byte-for-byte. The fixed `patches/README` describes Chromium's build, SIMD, and uninitialized-check patches and notes that small modifications need not have a patch file; its list is not proof of which patch hunks apply to this build.

## Actual direct-source mapping

Recomputed all 20 inventory rows for `libzlib*.a`: 19 `deps/zlib` source hashes match the inventory and fixed tar member; all 19 match the above Chromium commit. One `deps/android/cpu-features.c` row matches the working source and recorded SHA but is absent from the Node release tar, and is separately treated by [the NDK cpufeatures follow-up](android-a3-node26.14.0-cpufeatures-license-conflict-followup.json). Its `libzlib.a` placement does not make it Node zlib source. Hashes below are SHA-256 source bytes; archive row/object binding and payload parity are recorded by the inventory.

| Archive | Object | Source path | Source SHA-256 | Fixed tar / Chromium commit |
| --- | --- | --- | --- | --- |
| `libzlib.a` | `adler32.o` | `deps/zlib/adler32.c` | `e47831f9eaffc530e2f6f9720266d94e74eed9fe5c2082473d3afb9cf8880c13` | match / match |
| `libzlib.a` | `compress.o` | `deps/zlib/compress.c` | `5495bc53cd675dc10d9ab07e851e7b21324d43f6b513e759bd2bbd6698b539ab` | match / match |
| `libzlib.a` | `cpu_features.o` | `deps/zlib/cpu_features.c` | `7e80a4d297e5eb6e83b8a9c384ecb7b572ccfe63acdd70fd8bc703ce714d3d21` | match / match |
| `libzlib.a` | `crc32.o` | `deps/zlib/crc32.c` | `ca8594f9f859dcc1264ef0e26b052d09f8db2b5b9e16b3a58c687d2878ded901` | match / match |
| `libzlib.a` | `deflate.o` | `deps/zlib/deflate.c` | `6f5ee49848c58ee670fa8077c1cf4803ec63c6d9d4ec0b89e7cf84d4ddc9c72d` | match / match |
| `libzlib.a` | `gzclose.o` | `deps/zlib/gzclose.c` | `35ea6e991a63095f797d8c4cc25817fac7a7155c2ba7dcdbbf648f7871c7ea40` | match / match |
| `libzlib.a` | `gzlib.o` | `deps/zlib/gzlib.c` | `a968a4337aa5743adf00c4088b4e93ada3dba897e2a321f643fe81286b718f82` | match / match |
| `libzlib.a` | `gzread.o` | `deps/zlib/gzread.c` | `713edfd883f4230199ddb2b0f5dc90adb7fc96348e228fc38c249e4b4a797c5e` | match / match |
| `libzlib.a` | `gzwrite.o` | `deps/zlib/gzwrite.c` | `2ce783294c688330c716bfe106f43167d3dae5be84994176bc304d205d4f5b04` | match / match |
| `libzlib.a` | `infback.o` | `deps/zlib/infback.c` | `f4c9a2c547e6038b2bcdb1c0c7d979eb7450aa1fa6518107203c3284939ef5fe` | match / match |
| `libzlib.a` | `inffast.o` | `deps/zlib/inffast.c` | `ce49de35d2d5c609e3a731db9ff93fa2e131558126f75f87454940c43c06c7d4` | match / match |
| `libzlib.a` | `inftrees.o` | `deps/zlib/inftrees.c` | `64fc6aeea744510253a22f8b0611fcefa970458224a41a1649f5e0db340af8fe` | match / match |
| `libzlib.a` | `trees.o` | `deps/zlib/trees.c` | `13eb6702d12ba96cb43c30d45ce7bde9c522b060d39938986f995606f3e69d8d` | match / match |
| `libzlib.a` | `uncompr.o` | `deps/zlib/uncompr.c` | `953f5381650838d507b01499790bd64524433ea6ea29ea9325bf542af10cfe7d` | match / match |
| `libzlib.a` | `zutil.o` | `deps/zlib/zutil.c` | `04303a4d607958905f0c036aeca43d14218d01752e6c444fdbeb94983912ec38` | match / match |
| `libzlib.a` | `cpu-features.o` | `deps/android/cpu-features.c` | `1b8a88eb7d3a5437d17e12475539398d3e1c5eef13d85941679841254af0a8f5` | absent / not applicable |
| `libzlib_adler32_simd.a` | `adler32_simd.o` | `deps/zlib/adler32_simd.c` | `885047cd158f16a9c386fd1f3f4251ec8e463be22960d60fe2df46c49e61bfbc` | match / match |
| `libzlib_arm_crc32.a` | `crc32_simd.o` | `deps/zlib/crc32_simd.c` | `b15894ba217a111236b481f551c985e9375a4bb8dd8db4d2e74e055b1631ace3` | match / match |
| `libzlib_data_chunk_simd.a` | `inffast_chunk.o` | `deps/zlib/contrib/optimizations/inffast_chunk.c` | `f89882677fdcccc2e4048dc60f6789c79208675d37fd2b04d2055b2d0911bc6f` | match / match |
| `libzlib_data_chunk_simd.a` | `inflate.o` | `deps/zlib/contrib/optimizations/inflate.c` | `f47ff3fedab199d4bf59a018808dcaa1b206ce0d6dea06f09f217d375d713366` | match / match |

## License evidence and remaining boundary

Both fixed [`adler32_simd.c`](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/9f9f52c60a14e8e772fb561029ae0a121fef7609/adler32_simd.c) and [`crc32_simd.c`](https://chromium.googlesource.com/chromium/src/third_party/zlib/+/9f9f52c60a14e8e772fb561029ae0a121fef7609/crc32_simd.c) attribute copyright to Chromium Authors and refer to a BSD-style license in the Chromium source repository LICENSE. Their fixed hashes are respectively `885047cd158f16a9c386fd1f3f4251ec8e463be22960d60fe2df46c49e61bfbc` and `b15894ba217a111236b481f551c985e9375a4bb8dd8db4d2e74e055b1631ace3`. They are direct source rows for distinct retained SIMD archives; this is stronger than merely finding an unused file. Node `zlib.gyp` selects relevant targets and imports sources from Chromium `BUILD.gn`; actual object rows are configuration-specific evidence. `inffast_chunk.c` also names Chromium Authors alongside Mark Adler and points to the zlib header notice; avoid assuming that all contributions share either notice solely from the directory name.

The current [Chromium parent repository LICENSE](https://chromium.googlesource.com/chromium/src/+/main/LICENSE) is a three-condition BSD-style text (Gitiles blob `2249a28657f86c645f8978b75babc1bd52aca318`). Its current identity does not establish which parent-repository LICENSE revision accompanied the separate zlib subrepository commit. The exact applicable notice bundle and complete linked header/generated-input coverage remain unverified. Full-component SPDX expression, attribution/NOTICE completeness, legal review, package BOM completion and the A3.6 release gate remain open. This investigation did not run builds or tests or access devices, Host, Keychain or UI.
