# A3.6 c-ares archive-linked header source and license scope follow-up

## Scope and result

This follow-up checks the source-tree header closure for the 91 direct source objects assigned to `libcares.a`. It does not assign a final SPDX expression to c-ares or infer which code survives in `libnode.so`.

- Fixed Node v26.14.0 source tar SHA-256: `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`. Compile-input inventory SHA-256: `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`.
- The 91 c-ares object rows each resolve to one saved `.o.d` sidecar. All 91 raw sidecar hashes match their inventory `depfileSha256`, each main rule targets its expected object and includes the recorded source path; each recorded command line uses `-MMD`.
- Parsing the main target prerequisites yields 131 unique `deps/cares/**` paths. This path set exactly matches the `source/deps/cares/**` subset of the compile-input inventory. All 131 current file hashes match that inventory and each fixed tar member byte-for-byte. The check is limited to c-ares-root inputs in these sidecars; `-MMD` omits system headers.
- Forty of the 131 paths are `.h` headers. All 40 carry an explicit MIT license marker or MIT grant text; the scoped marker scan found no BSD-2-Clause/3-Clause, Apache-2.0, ISC, or public-domain marker in those headers.
- The existing full-target cross-root audit records five Node→c-ares header paths; all five are within these 40 checked headers and match the same source hashes. See [cross-root audit](android-a3-node26.14.0-full-target-depfile-cross-root-audit-2026-12-03.md), JSON SHA-256 `3e21f320d7ea2fbb09cfd7ab5ff782b75c0730f3f062a28321cf4e9a7861884a`.

## Header hashes

| Fixed Node source path | SHA-256 |
| --- | --- |
| `deps/cares/config/android/ares_config.h` | `ce368fc3254351487f80e5c29f668edc459e9e1fd64bb3245f0a3c04798f7632` |
| `deps/cares/include/ares.h` | `25a857a3ee9c683b6d1243df37704602cbc3a049808aa1d61a84594472433544` |
| `deps/cares/include/ares_build.h` | `20946d8795e823916b27eedd88e8b8c4e73ae2997d0483685f8b405a34c2bbf0` |
| `deps/cares/include/ares_dns.h` | `608b695de7b23dce0af356ca0cc3ea6f626a2d630de7444ead6e013c9b23aea2` |
| `deps/cares/include/ares_dns_record.h` | `cc41de979a7aa4c976edf831b7f3ff3481c56486f597adff730af498ffa0a51e` |
| `deps/cares/include/ares_nameser.h` | `cbfd9edb0bad63cf7ec9d763f20b72417a266e0c70c00991bf3d975bf187c2c3` |
| `deps/cares/include/ares_version.h` | `730d52c204f13529c679310293ae1e292a99df4300b643df44ab30063831b5f4` |
| `deps/cares/src/lib/ares_android.h` | `c622834cada8103f52705394fd1f0cc51fe67e5a15f45be59a1e5776b87805e0` |
| `deps/cares/src/lib/ares_conn.h` | `4b91edde0053879d1765559216754a3103669b726bb3009621da50f5bc64a347` |
| `deps/cares/src/lib/ares_data.h` | `15b51b1c82ee45ed12f0c99550e09fa0f768f6d8412bfc8233fce591ad93355f` |
| `deps/cares/src/lib/ares_getenv.h` | `251baafd98f1975a65cbcc1330b0dcc1ce1ffa7f03bcfd4dd8d03761082326cb` |
| `deps/cares/src/lib/ares_inet_net_pton.h` | `25a5aed5faf3a25a6b325eae1dad74dc0175ebdc3aee5d3d3c978388fa9d528b` |
| `deps/cares/src/lib/ares_ipv6.h` | `726f2ae3ff09e9e9ef5235b7aa04cadb6b4b023e53b4d891dc26c30bc3ec3bae` |
| `deps/cares/src/lib/ares_private.h` | `dc5caaf49fb42dc475691730e05e5b8afc995a20d8d0f421e1ee74ff2ed0976d` |
| `deps/cares/src/lib/ares_setup.h` | `d432a4f473926192bb8e2bad7c0851966b4140551a1e14ef1605a28724e53934` |
| `deps/cares/src/lib/ares_socket.h` | `68ca4b29f2c47924b06111733abdaf4f21e19c9340afaff6f78bf540aefb9a62` |
| `deps/cares/src/lib/dsa/ares_htable.h` | `a3f6d69c594b159e7e740efd4facd7ba67a6ebb48f01ebb69df7e52aa0252f51` |
| `deps/cares/src/lib/dsa/ares_slist.h` | `ee61785aa0cb707777dcabb3f7af7fa09d6be3b1a4510f47de63fb57ac331eda` |
| `deps/cares/src/lib/event/ares_event.h` | `6c70ddf817ace064eef6549a896a6c49be1623b42d305cb33a64d7fa2e79334d` |
| `deps/cares/src/lib/event/ares_event_win32.h` | `08f7967e177c66b73be1d675457b5fb00efaa0c73577661a589e6ef1dad8f167` |
| `deps/cares/src/lib/include/ares_array.h` | `4d1a76d2dff6f3e2d2bca4a82d68d0f7e75b0ae2520576874c4f1f8a51f9fc20` |
| `deps/cares/src/lib/include/ares_buf.h` | `0dfdca2a5de50378130e387935ebc9715a8682c17b3a6f5cb4df82fbc8efc0bf` |
| `deps/cares/src/lib/include/ares_htable_asvp.h` | `a9fabf07c00b1f8749541067672d57cc65a758e98b36cae40e6271f8c1beb21c` |
| `deps/cares/src/lib/include/ares_htable_dict.h` | `53499f2335826d193af20be6ba90fb150c3ebd08fe7204c467919477bff0e714` |
| `deps/cares/src/lib/include/ares_htable_strvp.h` | `ba6765821b90945deef8eab4cd16df98513397fda51e7566954daa6bc15cd2b7` |
| `deps/cares/src/lib/include/ares_htable_szvp.h` | `b79753548a6114d24f0a293aeb98d0332824fca255768660bca8440f3ad742c7` |
| `deps/cares/src/lib/include/ares_htable_vpstr.h` | `b96a1be89eaa84520ab6b4cf196bb53ee14e1cb8ab4f389196da00afab95e8f4` |
| `deps/cares/src/lib/include/ares_htable_vpvp.h` | `e3f738730a41773c6bf1715c9be4ec2178cacee8807b08fb16f39d49e92422e9` |
| `deps/cares/src/lib/include/ares_llist.h` | `02c6778b56096d6676ee8adb48a2d13122d33df7ad38ff14dd904455ae8ed4ca` |
| `deps/cares/src/lib/include/ares_mem.h` | `d2a7dde5cb7c92607b9617a7a4c06008698b9a4d139cf2147acce7d38bf12785` |
| `deps/cares/src/lib/include/ares_str.h` | `341e2b8038f99b650f0e5b5ea2153a305c23526093c8005e2927aad7830a8afe` |
| `deps/cares/src/lib/record/ares_dns_multistring.h` | `9d03295ed2f4c79c7b96e6f171f883a9ca0493472ce278861317e4814547455e` |
| `deps/cares/src/lib/record/ares_dns_private.h` | `32562acfdb15bdc2e1970aa820318f7a2884f80ea43688bf585c0237bf3d3a82` |
| `deps/cares/src/lib/str/ares_strsplit.h` | `4c0893e63265c8f816327c7886aa14e41ee17893fa7f94d7c81f5824e6e1da18` |
| `deps/cares/src/lib/util/ares_iface_ips.h` | `740a5fd945fff2cb144a50be0a48270ae9dda6e77f24e5fb169f905d1ef6525c` |
| `deps/cares/src/lib/util/ares_math.h` | `d713f895b0d235b218580a37116a04cb795d6da72def9d095d4252de245af897` |
| `deps/cares/src/lib/util/ares_rand.h` | `8cf964b951669a0cb8956814b02a2bba5673c39f327bbfcb44ed90112908e8fe` |
| `deps/cares/src/lib/util/ares_threads.h` | `40221fc17d068f0afb4a76cae3b0aebaa00f436cf79e16b988bbed0842938bad` |
| `deps/cares/src/lib/util/ares_time.h` | `297d37833950f98a611c3fbbe02d614adb7464afaa0e95ad54da7d682f5c441c` |
| `deps/cares/src/lib/util/ares_uri.h` | `a93c415252943e6c7bf8e99deef24588e21604dd78d516ff8b7412c365f38960` |

## License and acceptance boundary

The existing direct-source audit found 90 MIT-marked source files and one BSD-3-Clause-marked `ares_sortaddrinfo.c`; separate work also leaves a small `ares_math.c` algorithm-origin question unresolved. This follow-up narrows the compile-time header evidence to MIT-marked headers but does not determine whether and how the direct source exceptions combine in a distributed archive, settle provenance of every code fragment, inventory all system-header notices, prove final binary retention, or establish legal approval. Therefore c-ares remains whole-component unresolved and no CycloneDX/BOM license field changes.

References: [candidate scope audit](android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.md), [compile-input inventory](android-a3-node26.14.0-compile-input-inventory.json), [static-link object inventory](android-a3-node26.14.0-static-link-objects.jsonl), and [license research](android-a3-node26.14.0-license-research.md).

## Method and limits

Read-only inspection of the fixed extracted Node source tree and saved compiler `.o.d` sidecars. Sidecar bytes were checked against the per-object inventory hash; main-rule prerequisites were tokenized and normalized relative to the build directory, then their path set, extracted-tree hashes, and tar member bytes were compared with the compile-input inventory and fixed source archive. Header classification searched only for the explicit MIT markers/grant phrase and the listed exception markers; it is not a legal review. No build, test, device/ADB, Host/LAN, Keychain/Keystore, or UI action was performed.
