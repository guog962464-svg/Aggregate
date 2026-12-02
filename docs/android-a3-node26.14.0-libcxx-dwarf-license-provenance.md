# A3.6 libc++_shared.so DWARF and license evidence

> Checked 2026-12-02. Static-only follow-up for the Node 26.14.0 arm64/API 24 candidate. The `libc++_shared.so` BOM row remains **unresolved**.

## Local artifact and recorded package hash

The NDK root `source.properties` identifies `Pkg.Revision = 30.0.16248370` (SHA-256 `e73b7dc557cea2da9212c09ee1795434957d62e63b7550eef69fd1887a355d94`). The arm64 sysroot input at `toolchains/llvm/prebuilt/darwin-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so` is 9,485,032 bytes, SHA-256 `7466ed097631a564ed6bff0b47768caa76bf03270d2047b5a65c03f497b824df`.

NDK `llvm-readobj --sections` confirms `.debug_info`, `.debug_line`, and `.symtab`. The inspected `llvm-dwarfdump` is LLVM 21.0.0, SHA-256 `52d9d4889403476f59904b2c349fcb8d0e4dc246ba47049b6169ce5949a944bd`. All 175 CU `DW_AT_producer` values identify Android Clang 21.0.0 and LLVM commit `9f872551d3c681d06fd303b36f16ed5c274735eb`; this is embedded build metadata, not a signature or build attestation.

The existing [strip replay record](android-a3-node26.14.0-libcxx-strip-replay.json) records `llvm-strip --strip-unneeded` (tool SHA-256 `c0aaf0350bf35742bf978d78a16fc10c195cdaa57e09148904164d30a8e33fa0`) producing 1,423,696 bytes with SHA-256 `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f`. That output hash is the package-only runtime hash recorded by the existing replay and BOM evidence; this note does not bind a BOM input hash. This follow-up rehashed the installed input and tools; it did not rerun strip.

## DWARF source-name mapping

The CU-root `DW_AT_name` and `DW_AT_comp_dir` values were streamed from `llvm-dwarfdump --debug-info`; parsing stopped at each CU's first child DIE, so child `DW_AT_decl_file` values were not counted as CU source names. Every CU has `DW_AT_comp_dir = out/lib/device-libcxx-aarch64-ndk-cxx`. Each source name starts `out/llvm-project/`; removing that generated prefix maps it to a component-relative path in the pinned official source tree.

| DWARF path class | CU rows | Unique source names | Pinned source files found and hashed |
|---|---:|---:|---:|
| `libcxx/src/` | 108 | 54 | 54/54 |
| `libcxxabi/src/` | 67 | 18 | 18/18 |
| **Total** | **175** | **72** | **72/72** |

The official [Android LLVM source commit](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/) was obtainable through only the exact `libcxx` and `libcxxabi` component archives: [`libcxx.tar.gz`](https://android.googlesource.com/toolchain/llvm-project/+archive/9f872551d3c681d06fd303b36f16ed5c274735eb/libcxx.tar.gz), 8,521,061 bytes, SHA-256 `4a354973e01c5a97bd0bf4b5349f98195fa5279b64002eb59e6969528c516b23`; and [`libcxxabi.tar.gz`](https://android.googlesource.com/toolchain/llvm-project/+archive/9f872551d3c681d06fd303b36f16ed5c274735eb/libcxxabi.tar.gz), 806,615 bytes, SHA-256 `d856216272607d993c7909d1789a78fea4769a585b5e72be03d933dfe3527250`. The 72 mapped source files all exist in those archives, and each file's leading license header carries `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception`. Example pinned-source SHA-256 values: [`libcxx/src/vector.cpp`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/libcxx/src/vector.cpp) `87b2758e8fc5f967156cc42e81a72235fcb93126e9a0f6d62162878fda927629`; [`libcxx/src/ryu/d2s.cpp`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/libcxx/src/ryu/d2s.cpp) `9dd8a9344dbb140a43840e0494496ae116d4f6e69a8ad63f2e79fead689bc7a2`; [`libcxxabi/src/cxa_exception.cpp`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/libcxxabi/src/cxa_exception.cpp) `2f10876834983a623ab7f00d988ab644fb354a1d112bcad05272f44386be2f35`.

### Complete per-CU source inventory

The table preserves every unique CU-root DW_AT_name verbatim and maps it to its pinned repository path. For each row, the source SHA-256 was computed from that exact file member in the corresponding fixed-commit Gitiles archive; the archive member bytes matched the extracted file bytes. The leading 12 KiB of each source file was inspected for SPDX markers; each row records the exact marker value found. These are source-header observations, not license conclusions for the shared object.

### libcxx (54 unique CU-root source paths)

| CU-root `DW_AT_name` | Pinned source path | CU rows | SHA-256 of pinned source bytes | Leading SPDX header observed |
|---|---|---:|---|---|
| `out/llvm-project/libcxx/src/algorithm.cpp` | `libcxx/src/algorithm.cpp` | 1 | `25f1a668e2dd910b546b868988f92b272fa41ab30fb884ab07b445a76dcefa20` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/any.cpp` | `libcxx/src/any.cpp` | 1 | `9eefbcc35f6a89f1c774aa0f2764c2fea6e8f3de6dcf6fa4f2c53e93f1bf474d` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/atomic.cpp` | `libcxx/src/atomic.cpp` | 1 | `13f0d72dfab9efca36f61104474c1b422cd147ba30db8e85cecb30576a381f2f` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/barrier.cpp` | `libcxx/src/barrier.cpp` | 1 | `f627c04b8dbdb3eb2bdb927cfbf5c97c2a1cd80dfea5315aabd74c7f3f328ce2` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/bind.cpp` | `libcxx/src/bind.cpp` | 1 | `caba738eeaa4d08d5db0372bea32133b1c02b307b7f9578b6b7ffa860b6a08f2` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/call_once.cpp` | `libcxx/src/call_once.cpp` | 2 | `a2995ba082d1c7f117acc9016a1d42e5ec21d379da1074b9c77edccc71221823` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/charconv.cpp` | `libcxx/src/charconv.cpp` | 1 | `347b5c9eaa719e28554cb911be699afd2ff6dc40d5d0c12eaee9522e830a82d1` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/chrono.cpp` | `libcxx/src/chrono.cpp` | 1 | `cd19429b65fbefed0e6e5290ce80312f310f5ae0e650d2db4c0ec15225e91003` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/condition_variable.cpp` | `libcxx/src/condition_variable.cpp` | 5 | `765fdec5df25d56701314548cb075afc153c11ff0e71ad9f8a679a54b70c3bd8` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/condition_variable_destructor.cpp` | `libcxx/src/condition_variable_destructor.cpp` | 3 | `4c579e99ab9ff84829da34c85813e43d372786094afed27955dc0ab150bdcf65` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/error_category.cpp` | `libcxx/src/error_category.cpp` | 1 | `236d878ed42578f1599dae12d0b7b5f44acc146f9f5af2b92f29c5b54008193a` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/exception.cpp` | `libcxx/src/exception.cpp` | 2 | `e41a2b2d0ee0c8a88b082c81f9df2743bb96ac21081dce017f6eba37393646e2` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/expected.cpp` | `libcxx/src/expected.cpp` | 1 | `dc228b460c618785340e674e93858e1030a02a65693fe8b325871e558e16dd9c` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/filesystem/directory_entry.cpp` | `libcxx/src/filesystem/directory_entry.cpp` | 1 | `31d078ca4c1aa52cb2b7e62697db01658cd2d8273985930f898bfb71608f7194` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/filesystem/directory_iterator.cpp` | `libcxx/src/filesystem/directory_iterator.cpp` | 2 | `bd3b2ab0963e1956a053b5079b4674038f9132e8a0d1152b3dbc54316e3547bb` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/filesystem/filesystem_clock.cpp` | `libcxx/src/filesystem/filesystem_clock.cpp` | 1 | `9a090df701bc09c4478a2d7fba50de2207866c8f82c4697d8f5192a93cb1602a` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/filesystem/filesystem_error.cpp` | `libcxx/src/filesystem/filesystem_error.cpp` | 2 | `3e33692dbdba317553144222703db6e701138bd9d0148bc421ecf27bcd524381` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/filesystem/int128_builtins.cpp` | `libcxx/src/filesystem/int128_builtins.cpp` | 1 | `2fa7207d96aae2975ac36c68d9c6c745f35cb0178e4d248cc0c0e9fff2bd86bf` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/filesystem/operations.cpp` | `libcxx/src/filesystem/operations.cpp` | 1 | `c2ff243df7206f32aaffed77ed18e1b5a0cf96ecb641bfe65dd935adea52b6e8` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/filesystem/path.cpp` | `libcxx/src/filesystem/path.cpp` | 3 | `e6f13a0b5a2925da2a720d0017927a7989cb3ed2f8a1a7a2796fc8c8560a4131` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/fstream.cpp` | `libcxx/src/fstream.cpp` | 1 | `a11eda3d54d0ac6a53c622b1164e1ff1b5369c9aa786bd54e6762082022259fb` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/functional.cpp` | `libcxx/src/functional.cpp` | 4 | `2b283558da7d4e2e32db8fb3fef9e0c20ad259182cc72561cf318f9d6557b5d8` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/future.cpp` | `libcxx/src/future.cpp` | 2 | `67ed09a7a89fb5f9581607380ac8f892481e323c0288c0a8662eac493867c494` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/hash.cpp` | `libcxx/src/hash.cpp` | 1 | `b78cbe40954f6054fe728e07f9c2dead23b1f261964a8c0822bac77b77bb585c` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/ios.cpp` | `libcxx/src/ios.cpp` | 4 | `1c26a8fe9e565af612953459c6f0f3e4a2a9abde47f76ab5eecff470812c1dfe` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/ios.instantiations.cpp` | `libcxx/src/ios.instantiations.cpp` | 3 | `056091dc3a95f5e6a978fb7c0f4f41dce9affe9d84de16597cc90a008a73f597` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/iostream.cpp` | `libcxx/src/iostream.cpp` | 1 | `407e529051d4fa1edd445db2b139438fb51ab84ae0253d028fcdeb8e43d037c7` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/locale.cpp` | `libcxx/src/locale.cpp` | 6 | `ef6bea99007ece8cfce31415f754458840e0cf88682357a871eb3ab484cfb074` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/memory.cpp` | `libcxx/src/memory.cpp` | 5 | `0651cc87e5122dedf070b116e7cd921d68d3cf9e1642c89a3bfc0477cece8283` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/memory_resource.cpp` | `libcxx/src/memory_resource.cpp` | 1 | `7a34a07030e9227e6b3e71716aec6a73952235c45125e3aa8089fe92ed9fdf2f` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/mutex.cpp` | `libcxx/src/mutex.cpp` | 5 | `2f48421e5ebb304d38733ba1d65631f28c61df170a802b8165c37be2f57f3fad` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/mutex_destructor.cpp` | `libcxx/src/mutex_destructor.cpp` | 4 | `33be4d7e44eef4c14af20cb4a04c78f4b8ec0d77f326b94b01592c5555a306c8` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/new_handler.cpp` | `libcxx/src/new_handler.cpp` | 1 | `0b17697b569d4a4cc9b3c2f97ef69fdf8d6cac72de9871489456c5d9235b1bbf` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/new_helpers.cpp` | `libcxx/src/new_helpers.cpp` | 1 | `82b6b57506edc48dcbb13eaa5bf533e680167f983a2a2cf85064c003cb8cdb38` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/optional.cpp` | `libcxx/src/optional.cpp` | 1 | `da3ad46f4a741bbb95511c4bac88e14fde08e459801093f9470747e6f3fc34d6` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/ostream.cpp` | `libcxx/src/ostream.cpp` | 1 | `d6d55652b11b601b2b499679a517aa648a4927d37ac80ac219345fbda5bd7420` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/print.cpp` | `libcxx/src/print.cpp` | 1 | `c0f246d480da3409cd3256123c9b499f5881840ea140cb70c1ec5992a1b513c3` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/random.cpp` | `libcxx/src/random.cpp` | 1 | `243bbee46c2e8129613ab7c8c451ba4810d179ce161106a780b8e319ef15861e` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/random_shuffle.cpp` | `libcxx/src/random_shuffle.cpp` | 1 | `c05f288b5234ff6b9db0983f87648acbeaa46a00eb064739068b851ade7f13e9` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/regex.cpp` | `libcxx/src/regex.cpp` | 1 | `756e18bae5e37bc7385fb79240e2d4eb8597694f911e6760b3b321ce2a9c3bd0` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/ryu/d2fixed.cpp` | `libcxx/src/ryu/d2fixed.cpp` | 2 | `2cce59c494dd4ab78c80438a7a417f277cd5ab407a034ced39535b7a9b19b494` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/ryu/d2s.cpp` | `libcxx/src/ryu/d2s.cpp` | 1 | `9dd8a9344dbb140a43840e0494496ae116d4f6e69a8ad63f2e79fead689bc7a2` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/ryu/f2s.cpp` | `libcxx/src/ryu/f2s.cpp` | 2 | `427dc841a9bc603d1336d992d1275e33ad7b82c465f8bef2d69c96c6b944bca3` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/shared_mutex.cpp` | `libcxx/src/shared_mutex.cpp` | 1 | `aed355371e37deb408d6d59195670b2b7c8368ae2af54192e8d77e470e66b4a4` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/stdexcept.cpp` | `libcxx/src/stdexcept.cpp` | 8 | `1ebd64bc015d00799f6373d9b1a47a57e95143a06bbd7e488c7c866d970e4872` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/string.cpp` | `libcxx/src/string.cpp` | 1 | `c3005540d04e444f7f3fe8baab65e8d0ce1bca89794b6387f414c3f90e0a1c55` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/strstream.cpp` | `libcxx/src/strstream.cpp` | 1 | `ef1f0e29848addb728eb51d3866124929c6f445efb6f2bac723cff25ddd8385a` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/system_error.cpp` | `libcxx/src/system_error.cpp` | 7 | `82b3bf2367d76f7a5fde7824b53289fd55115794fd01ad1976a02247e50187e2` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/thread.cpp` | `libcxx/src/thread.cpp` | 3 | `ab34d55a55cb348dcc5c1c2cf85421178cf72378cd93263d79f6ef130efb632b` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/typeinfo.cpp` | `libcxx/src/typeinfo.cpp` | 1 | `484f7fe899ac0c9101b0b9cc2d320030a4f72aa3ced68131071858722bdfd6c6` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/valarray.cpp` | `libcxx/src/valarray.cpp` | 1 | `f525bff94558b7ae0f7fd31bd101219e4485b12e8dbf5a79a3ddcda9d4ec35af` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/variant.cpp` | `libcxx/src/variant.cpp` | 1 | `1409f5559f84668a585b0cedb83d854dc3802dfeb03eefb184bf6f0735e19c90` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/vector.cpp` | `libcxx/src/vector.cpp` | 1 | `87b2758e8fc5f967156cc42e81a72235fcb93126e9a0f6d62162878fda927629` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxx/src/verbose_abort.cpp` | `libcxx/src/verbose_abort.cpp` | 1 | `498ddb2d90967295140d7b1126d67bb70df6ac7820de7ca5ee5ef4d2325f9773` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |

### libcxxabi (18 unique CU-root source paths)

| CU-root `DW_AT_name` | Pinned source path | CU rows | SHA-256 of pinned source bytes | Leading SPDX header observed |
|---|---|---:|---|---|
| `out/llvm-project/libcxxabi/src/abort_message.cpp` | `libcxxabi/src/abort_message.cpp` | 1 | `93b1415fedb1c74486e888446c17b0a65bb93f26d74fc2f6329734e94e735ee7` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_aux_runtime.cpp` | `libcxxabi/src/cxa_aux_runtime.cpp` | 1 | `05fb65ba6f3c4f559b994a6f98709ee14075756fd354ebed66d728c926c44c8f` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_default_handlers.cpp` | `libcxxabi/src/cxa_default_handlers.cpp` | 1 | `ada97c5adba6b8a798c2ac4585284cb1c870f9fa49f49d0aed87678f56423894` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_demangle.cpp` | `libcxxabi/src/cxa_demangle.cpp` | 1 | `2693c9d841b50fa60a5d92b265d59faa32e675de7c947b6c0e6f3ed62551188f` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_exception.cpp` | `libcxxabi/src/cxa_exception.cpp` | 15 | `2f10876834983a623ab7f00d988ab644fb354a1d112bcad05272f44386be2f35` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_exception_storage.cpp` | `libcxxabi/src/cxa_exception_storage.cpp` | 7 | `7de17cefbedbf94d7282fe3cde0e23e592b90c1d5e50db5d63009d7cfc877721` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_guard.cpp` | `libcxxabi/src/cxa_guard.cpp` | 1 | `97dbc2a48acb2233301bd7c11717cda173b23c73e7da64eb1710332c3b19f54d` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_handlers.cpp` | `libcxxabi/src/cxa_handlers.cpp` | 5 | `86e73cfc5bf2216166e4984549507bbe3a0e9643690a5425fff1fbfd483b7f3f` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_personality.cpp` | `libcxxabi/src/cxa_personality.cpp` | 1 | `034b11551af56efbdc0fdd70c1eaf393cac5df3412f6499255e2eb4b7a13eaea` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_thread_atexit.cpp` | `libcxxabi/src/cxa_thread_atexit.cpp` | 1 | `4bd45f3f5027b7d4d682fa1a6c8430298cf988b829f3a38b190618fca4c07fb1` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_vector.cpp` | `libcxxabi/src/cxa_vector.cpp` | 1 | `c34ef4c79f84ff6c859270399324e2b2252275f73b8014ed471ce698c3714f07` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/cxa_virtual.cpp` | `libcxxabi/src/cxa_virtual.cpp` | 1 | `0862e2a61238ea37d8aea2d5ebb21664df4217b3658f5a81c61813b6ed673949` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/fallback_malloc.cpp` | `libcxxabi/src/fallback_malloc.cpp` | 12 | `eebf8d5a54c058a1d12caba4ca78dd85bb8eb0880bdd4ab91fbb2b675dbcf942` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/private_typeinfo.cpp` | `libcxxabi/src/private_typeinfo.cpp` | 1 | `25cad568b55d0d3e82354ebc9c27f5f80d8d737cfdea9ffadf1f843a877d899c` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/stdlib_exception.cpp` | `libcxxabi/src/stdlib_exception.cpp` | 6 | `d609597f8f536fec59f7afa2dbd352c69a9b50ce8aaf85082fd1fbad08c79a25` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/stdlib_new_delete.cpp` | `libcxxabi/src/stdlib_new_delete.cpp` | 1 | `26c044d933c9813f67fc715fc074ee83d8086e1b912bcdf843683bf9ec2a765e` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/stdlib_stdexcept.cpp` | `libcxxabi/src/stdlib_stdexcept.cpp` | 8 | `8539fc8929cd9a166a74fe04ef81472e7a6d507f4422f991963867fbda1f256a` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |
| `out/llvm-project/libcxxabi/src/stdlib_typeinfo.cpp` | `libcxxabi/src/stdlib_typeinfo.cpp` | 3 | `5d0b584b9341eb49ea5e640a475dc690d44b0770712222e2667185b1e814367f` | `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` |

## License text and unresolved scope

The pinned [`libcxx/LICENSE.TXT`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/libcxx/LICENSE.TXT), SHA-256 `539dd7aed86e8a4f12cbdd0e6c50c189c7d74847e4fecc64ce2c6ee3a01da38b`, and [`libcxxabi/LICENSE.TXT`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/libcxxabi/LICENSE.TXT), SHA-256 `e2b35be49f7284a45b7baca8fc7b3ab7440e7902392b2528a457816b5bb2a15c`, each start with the LLVM Apache-2.0-with-LLVM-exceptions notice and later contain a legacy statement that the respective library is dual licensed under the University of Illinois “BSD-Like” license and MIT (line 240). The NDK `NOTICE.toolchain` repeats the libc++ and libc++abi dual-license statements at lines 2664 and 2976; its local copy is 777,125 bytes, SHA-256 `6b8633011d874b75629180e60de13ebfd546a10e56dc7d0380a35f6609f30617`, and byte-matches the [official NDK r30 notice](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/refs/heads/androidx-main/NOTICE.toolchain). The installed toolchain `NOTICE` is a separate 130,424-byte file, SHA-256 `f96f763beb66a7ba7a667647fc64c0226ace875e590c831fdd9579ec1c1d91e1`, and also includes the libc++ and libc++abi dual-license statements at lines 832 and 1144.

The mapped translation-unit headers therefore state Apache-2.0 WITH LLVM-exception while both pinned component license files and the NDK notices also state legacy NCSA/MIT dual licensing. This evidence does not resolve how those declarations apply to this exact shared object. No SPDX expression or legal conclusion is assigned; the existing libc++ row and BOM status stay unresolved.

## Reproduction commands and limits

```sh
NDK=/Users/guo/Library/Android/sdk/ndk/30.0.16248370
PREBUILT="$NDK/toolchains/llvm/prebuilt/darwin-x86_64"
SO="$PREBUILT/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so"
"$PREBUILT/bin/llvm-dwarfdump" --debug-info "$SO"
"$PREBUILT/bin/llvm-readobj" --sections "$SO"
shasum -a 256 "$SO" "$PREBUILT/bin/llvm-dwarfdump" "$PREBUILT/bin/llvm-strip" "$NDK/source.properties" "$NDK/NOTICE.toolchain"
```

The official source archives were fetched only for the two exact LLVM components above; no NDK archive was downloaded. DWARF source names establish debug-record path identifiers only. They do not alone prove object-level source-byte coverage, compiled-source byte identity, a build attestation tying these pinned sources to the installed or packaged binary, complete license closure, or a legal expression. No build, tests, runtime execution, device/ADB, Keychain/password, Host/LAN, or UI work was performed.
