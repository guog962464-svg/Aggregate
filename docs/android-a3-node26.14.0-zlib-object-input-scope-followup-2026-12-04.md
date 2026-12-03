# Node 26.14.0 Android candidate: Node zlib object and direct input scope

2026-12-04; isolated baseline `98e02368e0dfa8ba63c57ecc33eb687ef4815baa`. Scope is the four Node `deps/zlib` archives in the recorded arm64-v8a/API 24 candidate, not V8's separate vendored zlib. The [earlier source-scope report](android-a3-node26.14.0-zlib-source-license-scope-followup-2026-12-03.md) establishes 19 source identities and upstream revision evidence; this report supplements direct inputs and does not repeat that history. The [official Node release](https://nodejs.org/en/blog/release/v26.14.0) archive locally hashes to `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.

## Archive and input verification

Compared [static-link inventory](android-a3-node26.14.0-static-link-inventory.json), [object rows](android-a3-node26.14.0-static-link-objects.jsonl), [compile-input inventory](android-a3-node26.14.0-compile-input-inventory.json), current candidate tree, fixed tar, NDK r30 `llvm-ar t/p` and `.ar-file-list`. All four archive and four file-list hashes match inventory; all 20 ordered member names match both inventory and file lists. All 20 object hashes match both inventories, all 20 saved `.o.d` hashes match compile inventory, and all 20 `llvm-ar p` payloads match object bytes. Member extraction used the full path reported by `llvm-ar t` because these are thin archives; container bytes encode paths and are not evidence of reproducible container bytes.

| Archive | SHA-256 | file-list SHA-256 | Members |
| --- | --- | --- | ---: |
| `libzlib.a` | `9a3b120c0ec818424be005ccfbbc70147d6667221a0e979ad48d75e7f802302b` | `66d44c5b2f7841c80c6fb6cee32abfe4011b549b6472dacdedcd4d2b0404e558` | 16 |
| `libzlib_adler32_simd.a` | `106ed9bac20f43b4b0ca51cf1d1ba3b8267e40dd3d7d56683912e67a2e42f6c7` | `f8e0496d83be0f0b25931bd374ef560557c1ae6f923f8d2cd9dcbc970435c968` | 1 |
| `libzlib_arm_crc32.a` | `a3b1bfbfe5f0f7a7a0898b5309aba67057234ec875331cdb5b98d560b26c24c7` | `defc01bf66ba72d0a4f50e2aac181f895bf93d5c5d0860b8428ad3fa9e80c673` | 1 |
| `libzlib_data_chunk_simd.a` | `491b6f223f91b61f78d1642929500229509828396cdbf9e5a4416f5bf5b66401` | `655c0b571df7505aa8e4929b30febbbd51cec779a6a60a69e7a7c9797dd45d72` | 2 |

Parsed each saved object rule rather than its later `-MP` phony targets; commands record `-MMD`. The 20 rules contain 40 unique direct paths: 20 C files and 20 headers. All 40/40 paths and hashes match the compile inventory and candidate tree. The 38/38 `deps/zlib` paths are byte-identical to corresponding fixed Node tar entries; `deps/android/cpu-features.c` and `.h` are both absent from the Node tar, but match the inventory and tree. They are separately tracked as NDK cpufeatures; absence from the Node tar is expected and does not establish provenance or settle its existing Apache/BSD scope issue.

The direct inputs below are observed non-system dependencies, not the larger preprocessor `-M` enumeration. `-MMD` omits system headers and does not enumerate build metadata, compiler implicit inputs or generator history. The candidate's [Node zlib GYP configuration](https://github.com/nodejs/node/blob/v26.14.0/deps/zlib/zlib.gyp) and Chromium `BUILD.gn` source references inform target selection, but neither is claimed to be a `.o.d` input. Inventory members and link-map labels do not prove final DSO section retention or a clean release build.

## Object rules

The last column is the count of direct rule paths, not a preprocessor closure count. Full path/hashes are provided below, and source path plus object and `.o.d` hashes identify each rule.

| Archive | Member | Source | Object SHA-256 | `.o.d` SHA-256 | Inputs |
| --- | --- | --- | --- | --- | ---: |
| `libzlib.a` | `adler32.o` | `deps/zlib/adler32.c` | `c848888775f0cbc95d1a796961395d69896584315db1246611d06fb92210a63c` | `2677a92b54bfd121326ce968d024b804a67bd1ad14deff4460112e8cc53ada53` | 6 |
| `libzlib.a` | `compress.o` | `deps/zlib/compress.c` | `8f12220bf522473a5ec96c7a7af1bd3aa4edc21ce99cbcbec280f054aa7ed139` | `ae4504027e67607195abaf60271c6f83320a847be261375d32d54f8d7829380a` | 3 |
| `libzlib.a` | `cpu_features.o` | `deps/zlib/cpu_features.c` | `5dc96006779e5ad312331da5bedc90e9d6a528d87a7fc8456b50155a0ea69dce` | `e40e3c55be3de6eb785e4a2cfc97e81252915dc7dba2e5186132ffd99d6c0f5c` | 6 |
| `libzlib.a` | `crc32.o` | `deps/zlib/crc32.c` | `26ffa97369f3e2277dfe5a7baef0889e3898c37e0193c114f7aa61f0b7393fb2` | `d990a8aae4018a8a763b6464d1f7aabdf26437d43fc6a15f2e6dd692cdfe9fd0` | 8 |
| `libzlib.a` | `deflate.o` | `deps/zlib/deflate.c` | `ee8f67c25973e30cb91db16c3fdc8765bd5dc4b5b43cfcb76270d906c20484e8` | `e5f5e76e5c32fdb401b17592dbdc2feb6e03db2d50e47b257748684338401e33` | 9 |
| `libzlib.a` | `gzclose.o` | `deps/zlib/gzclose.c` | `b65d911ec03b0627ef92a3104a798a7e69b422d038cf469e80dacd425c069178` | `f3ec0d51a71131a3379f3bcf5094d23ed1210c90e9c81355de66d0f040d92e5a` | 4 |
| `libzlib.a` | `gzlib.o` | `deps/zlib/gzlib.c` | `ead92816931fcbe418d5ad690d4b2cfdaea5bb3e64b51a1078fd8637e5b749f6` | `ac240cdda1e599125754ab7f11c0d8503c89fe62b09b49e6b49667633f51cd04` | 4 |
| `libzlib.a` | `gzread.o` | `deps/zlib/gzread.c` | `70440415510babc8a267acad58939080dbd30038b06d64f033b4462b309c901e` | `9617f4177a0e77f986859dc78dee1b2a9fa300f5636290f7e91a655e73d9f41d` | 4 |
| `libzlib.a` | `gzwrite.o` | `deps/zlib/gzwrite.c` | `543d6d70a9e7b66c74e5cf74cf907708ba778b832dd4dc64fc41a8a0fe42305e` | `209f033dce2b09a17fe55d466cceed7f2c6087ab7c70f45293fbf455f68dd5fe` | 4 |
| `libzlib.a` | `infback.o` | `deps/zlib/infback.c` | `8810c95c16d9a5a56803a61a947e03bf7b80eefe1dc558ff2a44518ad314ea46` | `393e3a389982dcde1a3639d38e8af4b2481e6f08106ddd9b47b33ca9db7abe89` | 7 |
| `libzlib.a` | `inffast.o` | `deps/zlib/inffast.c` | `b21214d38652f53669daf28c2a4595b3b9ed5ddb35e11dfe778fc0af278d1294` | `c80f0b8cae3cd0d03e7e4f4c63ac16677cb9332430f3663df51225884e976d0a` | 7 |
| `libzlib.a` | `inftrees.o` | `deps/zlib/inftrees.c` | `913e3f88e1d1f58cfc1459f4cb814c8035f079afeefe4872d84018d620eb2820` | `0337614c35b296a7d7b18288345377c87492305bf39800158042b40616c57567` | 7 |
| `libzlib.a` | `trees.o` | `deps/zlib/trees.c` | `0565999355ef11bfd27d2b6f428c1ea35fef0f4aa28d9285f06a6e5ec34ff685` | `8f5a34c4553f49140a038c6f62c7496843152b36a46c24ad5251acf2dcfe1345` | 6 |
| `libzlib.a` | `uncompr.o` | `deps/zlib/uncompr.c` | `757edf960660681c61be0bcf9697bc3eeda5f7d3dbadd392522e4965806414f5` | `f96b6add6ea538d8bd70c9a014695d38eb91f50471b8954d75a443d240807cb3` | 3 |
| `libzlib.a` | `zutil.o` | `deps/zlib/zutil.c` | `346157adcc85dca06b23ea12ac7d2f31ed84ebfb803609b3cb83549ba40b1331` | `fb886bcaae7d08a2094da831661c2684e62fed6233aa2ad7e17ca901528a6f53` | 5 |
| `libzlib.a` | `cpu-features.o` | `deps/android/cpu-features.c` | `ca2545635dcb9ef29c9eb647873060017f5d2f4c15fade44973959c6be22997b` | `7ca0bb0594813feb22a5393fcdda83f98412698f0c9b53c01edc9b220cd28fb0` | 2 |
| `libzlib_adler32_simd.a` | `adler32_simd.o` | `deps/zlib/adler32_simd.c` | `2a18cba508b2be912cb0da462be4f87f23bf800bee8811b38770a837df7a5954` | `390183651ff55d2a3423319763c39516081241e3ca89cb3956e6874b0c8bb307` | 5 |
| `libzlib_arm_crc32.a` | `crc32_simd.o` | `deps/zlib/crc32_simd.c` | `0738a115fee695e6cc9c912ad0d975d5f1d2080d24b446270326b86b7a8fc01c` | `dc199438a3469a459ea9de0ca2e0ecd5c6a927a36bcf11944f4969e1fd2eaf0b` | 6 |
| `libzlib_data_chunk_simd.a` | `inffast_chunk.o` | `deps/zlib/contrib/optimizations/inffast_chunk.c` | `fbe3803f5b257f2178d2fbf5cb09d107a5b2c3c78eb115876150983391591e39` | `de237fbfd753ee011e0e2dd7e7862b93950d377852fcf525293c3490e61a4790` | 9 |
| `libzlib_data_chunk_simd.a` | `inflate.o` | `deps/zlib/contrib/optimizations/inflate.c` | `f016c5102ffe19d84d5cac41086f3c318cd42824650051f5c59a6783591bf72e` | `27e4f7cf2e0f0d154e56053f46bc021c34b29c389d0bc0c4c887719839fac8ba` | 10 |

## Object-to-input mapping

Paths are relative to the candidate Node source root; each list is the parsed object rule, including its direct source.

- `libzlib.a(adler32.o)`: `deps/zlib/adler32.c`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/cpu_features.h`, `deps/zlib/adler32_simd.h`
- `libzlib.a(compress.o)`: `deps/zlib/compress.c`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`
- `libzlib.a(cpu_features.o)`: `deps/zlib/cpu_features.c`, `deps/zlib/cpu_features.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/zutil.h`, `deps/android/cpu-features.h`
- `libzlib.a(crc32.o)`: `deps/zlib/crc32.c`, `deps/zlib/deflate.h`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/cpu_features.h`, `deps/zlib/crc32_simd.h`, `deps/zlib/crc32.h`
- `libzlib.a(deflate.o)`: `deps/zlib/deflate.c`, `deps/zlib/deflate.h`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/cpu_features.h`, `deps/zlib/slide_hash_simd.h`, `deps/zlib/compare256.h`, `deps/zlib/contrib/optimizations/insert_string.h`
- `libzlib.a(gzclose.o)`: `deps/zlib/gzclose.c`, `deps/zlib/gzguts.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`
- `libzlib.a(gzlib.o)`: `deps/zlib/gzlib.c`, `deps/zlib/gzguts.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`
- `libzlib.a(gzread.o)`: `deps/zlib/gzread.c`, `deps/zlib/gzguts.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`
- `libzlib.a(gzwrite.o)`: `deps/zlib/gzwrite.c`, `deps/zlib/gzguts.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`
- `libzlib.a(infback.o)`: `deps/zlib/infback.c`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/inftrees.h`, `deps/zlib/inflate.h`, `deps/zlib/inffast.h`
- `libzlib.a(inffast.o)`: `deps/zlib/inffast.c`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/inftrees.h`, `deps/zlib/inflate.h`, `deps/zlib/inffast.h`
- `libzlib.a(inftrees.o)`: `deps/zlib/inftrees.c`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/inftrees.h`, `deps/zlib/inflate.h`, `deps/zlib/inffixed.h`
- `libzlib.a(trees.o)`: `deps/zlib/trees.c`, `deps/zlib/deflate.h`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/trees.h`
- `libzlib.a(uncompr.o)`: `deps/zlib/uncompr.c`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`
- `libzlib.a(zutil.o)`: `deps/zlib/zutil.c`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/gzguts.h`
- `libzlib.a(cpu-features.o)`: `deps/android/cpu-features.c`, `deps/android/cpu-features.h`
- `libzlib_adler32_simd.a(adler32_simd.o)`: `deps/zlib/adler32_simd.c`, `deps/zlib/adler32_simd.h`, `deps/zlib/zconf.h`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`
- `libzlib_arm_crc32.a(crc32_simd.o)`: `deps/zlib/crc32_simd.c`, `deps/zlib/crc32_simd.h`, `deps/zlib/zconf.h`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/deflate.h`
- `libzlib_data_chunk_simd.a(inffast_chunk.o)`: `deps/zlib/contrib/optimizations/inffast_chunk.c`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/inftrees.h`, `deps/zlib/inflate.h`, `deps/zlib/contrib/optimizations/inffast_chunk.h`, `deps/zlib/inffast.h`, `deps/zlib/contrib/optimizations/chunkcopy.h`
- `libzlib_data_chunk_simd.a(inflate.o)`: `deps/zlib/contrib/optimizations/inflate.c`, `deps/zlib/zutil.h`, `deps/zlib/zlib.h`, `deps/zlib/zconf.h`, `deps/zlib/inftrees.h`, `deps/zlib/inflate.h`, `deps/zlib/contrib/optimizations/inffast_chunk.h`, `deps/zlib/inffast.h`, `deps/zlib/contrib/optimizations/chunkcopy.h`, `deps/zlib/inffixed.h`

## License and attribution observations

The fixed [`zlib.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/zlib/zlib.h) carries the zlib notice, and many files refer to it. The fixed [`LICENSE`](https://github.com/nodejs/node/blob/v26.14.0/deps/zlib/LICENSE) and the prior source report support the zlib source-root candidate, not a single expression for all four archives. Full-text marker search used `copyright|licen[cs]e|spdx|public domain|derived|adapted`; missing markers do not determine licensing.

The directly included `adler32_simd.h`, `crc32_simd.h`, `cpu_features.h`, `compare256.h`, `slide_hash_simd.h` and `contrib/optimizations/insert_string.h`, together with `cpu_features.c`, `adler32_simd.c` and `crc32_simd.c`, name Chromium Authors and point to the Chromium repository BSD-style LICENSE. `deflate.o` actually records three of these headers (`slide_hash_simd.h`, `compare256.h`, `insert_string.h`) in its rule. The prior report maps the zlib subrepository revision to [Chromium parent LICENSE](https://chromium.googlesource.com/chromium/src/+/1bcd4b4778dbc8ee5aef2af4681d862fb0346e70/LICENSE); it only established file-scope identity at that parent for named files, so extending that exact historical provenance to all these headers remains unverified. The BSD text includes source and binary notice conditions; the correct distributed notice set remains open.

`contrib/optimizations/chunkcopy.h` credits ARM and Chromium and points to Chromium BSD; `inffast_chunk.c` and `.h` combine named contributors and refer to `zlib.h`. Both `inffast_chunk.o` and `inflate.o` list these headers. Their mixed source treatment remains unresolved; no combined expression is assigned. `crc32.h`, `inffixed.h`, and `trees.h` yielded no searched markers; the absence does not establish their origin or license. The separate Android `cpu-features.c/.h` show BSD-style source and binary notice language; the existing cpufeatures Apache/BSD conflict and packaging scope remain unresolved, without reinterpreting that evidence here.

## Distinct input evidence

Every hash below was compared to the inventory and candidate tree. `tar` means byte comparison to the fixed Node tar; `absent` is the NDK-sourced Android pair. Marker summaries are observations, not legal conclusions.

| Direct input | SHA-256 | Fixed tar | Marker observation |
| --- | --- | --- | --- |
| `deps/android/cpu-features.c` | `1b8a88eb7d3a5437d17e12475539398d3e1c5eef13d85941679841254af0a8f5` | absent | Android BSD-style |
| `deps/android/cpu-features.h` | `f4989fabece7ea538e3c1272dca47f8a9a4423a87c79a1344a2611e884cb7319` | absent | Android BSD-style |
| `deps/zlib/adler32.c` | `e47831f9eaffc530e2f6f9720266d94e74eed9fe5c2082473d3afb9cf8880c13` | match | zlib notice / attribution |
| `deps/zlib/adler32_simd.c` | `885047cd158f16a9c386fd1f3f4251ec8e463be22960d60fe2df46c49e61bfbc` | match | Chromium BSD-style |
| `deps/zlib/adler32_simd.h` | `8c1362d66be00e4ee75a303b8b67a36b128786666386d090ebd2cac8cbacd9ea` | match | Chromium BSD-style |
| `deps/zlib/compare256.h` | `735b89db2f0978a781c71f82fbe1564cc4ac2bf1fc4b7c05b22a29b3882e253d` | match | Chromium BSD-style |
| `deps/zlib/compress.c` | `5495bc53cd675dc10d9ab07e851e7b21324d43f6b513e759bd2bbd6698b539ab` | match | zlib notice / attribution |
| `deps/zlib/contrib/optimizations/chunkcopy.h` | `f43452bb0710645d1360f552a49359d322326fc7b2fbc607b1574fa203cce65e` | match | Chromium BSD-style |
| `deps/zlib/contrib/optimizations/inffast_chunk.c` | `f89882677fdcccc2e4048dc60f6789c79208675d37fd2b04d2055b2d0911bc6f` | match | zlib notice / attribution |
| `deps/zlib/contrib/optimizations/inffast_chunk.h` | `670f8d05461dbad596e81355f6e218deb8d9e2e6595259465cfb8d2fad6a2315` | match | zlib notice / attribution |
| `deps/zlib/contrib/optimizations/inflate.c` | `f47ff3fedab199d4bf59a018808dcaa1b206ce0d6dea06f09f217d375d713366` | match | zlib notice / attribution |
| `deps/zlib/contrib/optimizations/insert_string.h` | `ff03fe98a4dcaa22022a44340f8fe62f4820c64cd1f326bd710fa5d37f8a2897` | match | Chromium BSD-style |
| `deps/zlib/cpu_features.c` | `7e80a4d297e5eb6e83b8a9c384ecb7b572ccfe63acdd70fd8bc703ce714d3d21` | match | Chromium BSD-style |
| `deps/zlib/cpu_features.h` | `48f5b148756771ed44f3ed27a843e16a119ad71efbdf18af96bf53e58374db0a` | match | Chromium BSD-style |
| `deps/zlib/crc32.c` | `ca8594f9f859dcc1264ef0e26b052d09f8db2b5b9e16b3a58c687d2878ded901` | match | zlib notice / attribution |
| `deps/zlib/crc32.h` | `9a2223575183ac2ee8a247f20bf3ac066e8bd0140369556bdbdffc777435749e` | match | none found |
| `deps/zlib/crc32_simd.c` | `b15894ba217a111236b481f551c985e9375a4bb8dd8db4d2e74e055b1631ace3` | match | Chromium BSD-style |
| `deps/zlib/crc32_simd.h` | `80688abed37fbff1b49079050954749f0a694b5b9998abdbf59019f65401208a` | match | Chromium BSD-style |
| `deps/zlib/deflate.c` | `6f5ee49848c58ee670fa8077c1cf4803ec63c6d9d4ec0b89e7cf84d4ddc9c72d` | match | zlib notice / attribution |
| `deps/zlib/deflate.h` | `21e554884c697b9b7bb2c979c1c9e499487e0817756be01d3a0b4eb18545029f` | match | zlib notice / attribution |
| `deps/zlib/gzclose.c` | `35ea6e991a63095f797d8c4cc25817fac7a7155c2ba7dcdbbf648f7871c7ea40` | match | zlib notice / attribution |
| `deps/zlib/gzguts.h` | `a8b9589da5bab397a98685eb5cbc97a414aafec61d557f11453e1ac6d5364f2a` | match | zlib notice / attribution |
| `deps/zlib/gzlib.c` | `a968a4337aa5743adf00c4088b4e93ada3dba897e2a321f643fe81286b718f82` | match | zlib notice / attribution |
| `deps/zlib/gzread.c` | `713edfd883f4230199ddb2b0f5dc90adb7fc96348e228fc38c249e4b4a797c5e` | match | zlib notice / attribution |
| `deps/zlib/gzwrite.c` | `2ce783294c688330c716bfe106f43167d3dae5be84994176bc304d205d4f5b04` | match | zlib notice / attribution |
| `deps/zlib/infback.c` | `f4c9a2c547e6038b2bcdb1c0c7d979eb7450aa1fa6518107203c3284939ef5fe` | match | zlib notice / attribution |
| `deps/zlib/inffast.c` | `ce49de35d2d5c609e3a731db9ff93fa2e131558126f75f87454940c43c06c7d4` | match | zlib notice / attribution |
| `deps/zlib/inffast.h` | `8fd2fe697f951e8508b98e8e4017faa0027e47e340cc62b9e4ae1a672af5cd04` | match | zlib notice / attribution |
| `deps/zlib/inffixed.h` | `fd7c4b1dbdacb283421d0675744aaecda44e840e183b5131448bac94564f6adb` | match | none found |
| `deps/zlib/inflate.h` | `e6a43bd0e24ab2cf5fa1dca630859e9a2f6a721f033f75faf179f5c0299e4fe2` | match | zlib notice / attribution |
| `deps/zlib/inftrees.c` | `64fc6aeea744510253a22f8b0611fcefa970458224a41a1649f5e0db340af8fe` | match | zlib notice / attribution |
| `deps/zlib/inftrees.h` | `0b60ee1386f860ececdd442cb869a4b8a0920cb1003b7fca853cdb6a91cf390e` | match | zlib notice / attribution |
| `deps/zlib/slide_hash_simd.h` | `0524fd845c79ac31bf7e23436e68aa9eb20d21a849088f4ec3250d460214284c` | match | Chromium BSD-style |
| `deps/zlib/trees.c` | `13eb6702d12ba96cb43c30d45ce7bde9c522b060d39938986f995606f3e69d8d` | match | zlib notice / attribution |
| `deps/zlib/trees.h` | `bb0a9d3ca88ee00c81adb7c636e73b97085f6ef1b52d6d58edbe2b6dc3adeb4d` | match | none found |
| `deps/zlib/uncompr.c` | `953f5381650838d507b01499790bd64524433ea6ea29ea9325bf542af10cfe7d` | match | zlib notice / attribution |
| `deps/zlib/zconf.h` | `5ad08c16565403aa7823d165050c5bfac211b8748717eec8a2bb8bc6efd56981` | match | zlib notice / attribution |
| `deps/zlib/zlib.h` | `0ff41598d145693759a8322bb90bc4f2c57dcdcb3635fdf5b2195bf13df15b54` | match | copyright / other marker |
| `deps/zlib/zutil.c` | `04303a4d607958905f0c036aeca43d14218d01752e6c444fdbeb94983912ec38` | match | zlib notice / attribution |
| `deps/zlib/zutil.h` | `84fa29c4a8097324a3b747e077507ba6f8de86cd593bf198219478858baf16f4` | match | zlib notice / attribution |

No builds, tests, devices, Host, LAN, Keychain or UI were used. Complete license and NOTICE attribution, system inputs, conditional code interpretation, actual retained DSO sections, clean-build provenance, final SPDX and legal review remain open; the BOM and release gates are unchanged.
