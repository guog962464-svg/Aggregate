# Node 26.14.0 NDK retained-member map continuity check

Date: 2026-12-04. Baseline: `302e5b175023f43dbd42d67ae35f3d9cca8caa8f`.

## Scope

This check compares the committed Node 26.14.0 static-link inventory, NDK runtime source map, and retained-runtime license-scope manifest. It verifies that their recorded hash links, candidate identity fields, archive identities, retained-member labels, and member-to-source path/hash rows agree. It is a consistency check of the recorded JSON evidence; it does not re-read the NDK archives or source tree.

| Input | SHA-256 |
| --- | --- |
| `android-a3-node26.14.0-static-link-inventory.json` | `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b` |
| `android-a3-node26.14.0-ndk-runtime-source-map.json` | `bf74143b72cc154349f4b6e1bdcf982352d508c06abdbbe5beb2dadca92ffd9b` |
| `android-a3-node26.14.0-ndk-runtime-retained-license-scope-followup.json` | `7b8884f9cbb32e7b45de51bc5dc64ba7f19482bfd198d90dd8532a49f334d9b3` |

## Result

All 15 consistency assertions passed:

- The source map points to the exact inventory hash; the retained-scope manifest points to both exact hashes.
- The overlapping Node version, ABI, API, NDK revision, APK/`libnode.so` hashes, and `source.properties` hash agree across their records.
- Both implicit NDK archive names, hashes, and member counts agree across the three records.
- `libunwind.a` has 9 archive members; all 5 linker-retained member labels match the scope manifest. Their 5 source paths and source hashes match after normalizing the recorded `libunwind/` component prefix.
- `libclang_rt.builtins-aarch64-android.a` has 287 archive members; all 55 linker-retained member labels match the scope manifest. Their 55 member/source/hash rows match after normalizing `compiler-rt/lib/builtins/`; the rows map to 16 unique source paths.
- All 5 mapped libunwind source paths and all 16 mapped compiler-rt source paths retain the recorded `Apache-2.0 WITH LLVM-exception` header observation.
- Both license dispositions remain `unresolved`; no SPDX expression is assigned and CycloneDX remains unchanged.

## Limits

This check confirms consistency among the three hash-bound records only. It does not independently extract archive members, hash current NDK files, prove original per-member compiler commands or inputs, establish section retention beyond the recorded link-map observations, or resolve how file headers interact with component-level legacy license choices and NOTICE obligations. It does not change the existing compiler-rt/libunwind unresolved disposition or close A3.6.

No source, BOM, or license assignment was changed. No build, test, device/ADB, Host/LAN, Keychain/Keystore, or UI operation was performed.

## Follow-up: installed NDK archive bytes

On the same date, at current repository commit `268da5d88ff2d629026352743cd99c802e0c3a1f`, the two recorded archive paths were resolved inside the installed NDK `30.0.16248370` and re-read with that NDK's `llvm-ar`:

| Archive | Installed archive SHA-256 | `llvm-ar t` order | Retained payload hashes |
| --- | --- | ---: | ---: |
| `libunwind.a` | `bfbe474acf75b59fd2f19f0b7210588aa662410d5d8d0996812fe50e9e0143ab` | 9/9 match | 5/5 match |
| `libclang_rt.builtins-aarch64-android.a` | `7e900bcdd0bb6f05824fd7e96c9309ee9c47c22751a1b3c98242d1f4902e4632` | 287/287 match | 55/55 match |

The installed archive hashes match the static-link inventory and source-map records. The 60 retained member payloads extracted with `llvm-ar p` match their recorded `memberSha256`; the full member sequences match the 296 source-map entries in order.

This confirms current installed NDK archive bytes and retained member payloads against the existing records. It still does not re-read the mapped LLVM source files, reproduce their original compile commands/inputs, establish a release build attestation, or resolve the component license/NOTICE expression. `ndk_compiler_rt` and `ndk_libunwind` remain unresolved; no SPDX or CycloneDX change was made.
