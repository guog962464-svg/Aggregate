# Node 26.14.0 / NDK r30 compiler-rt source and license scope

**Research date:** 2026-12-02

> **Conclusion:** Primary sources narrow which compiler-rt source files contributed retained archive members to this Node candidate, and they confirm that NDK r30's `NOTICE.toolchain` repeats the pinned compiler-rt license text. They do not resolve the coexisting source-file SPDX headers and component-level license statements into one applicable expression for the candidate. Keep `ndk_compiler_rt` **unresolved**. This is a source-evidence note, not a legal conclusion.

## Candidate and object-to-source evidence

The candidate is Node 26.14.0, `arm64-v8a`, Android API 24, using NDK `30.0.16248370`. The recorded `libclang_rt.builtins-aarch64-android.a` SHA-256 is `7e900bcdd0bb6f05824fd7e96c9309ee9c47c22751a1b3c98242d1f4902e4632`; the archive has 287 members. The candidate link-map evidence marks 55 member labels with output sections in `libnode.so`; the candidate records are in the [static-link inventory](android-a3-node26.14.0-static-link-inventory.json) and [static object/source rows](android-a3-node26.14.0-static-link-objects.jsonl). The repository's [retained-runtime scope manifest](android-a3-node26.14.0-ndk-runtime-retained-license-scope-followup.json) maps those 55 labels to 16 unique source paths. Its [NDK runtime source map](android-a3-node26.14.0-ndk-runtime-source-map.json) binds the mapping to the candidate archive hash and records the installed Clang version string's Android LLVM project commit `9f872551d3c681d06fd303b36f16ed5c274735eb`.

The mapping basis is 15 exact source-basename associations and 40 CMake-generated outline-atomic variants. In the pinned [`compiler-rt/lib/builtins/CMakeLists.txt`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/CMakeLists.txt), the AArch64 source list includes the generic builtins and AArch64-specific files; the outline-atomic loop creates each helper by symlinking or copying `aarch64/lse.S`, applies per-helper compile definitions, and appends it to the AArch64 sources (lines 570–628). The same file registers the static `clang_rt.builtins` runtime from the selected architecture sources (lines 922–929).

All 16 mapped files below were re-fetched from the pinned Android LLVM tree. Their bytes match the source-map SHA-256 values (16/16), and each source's first 60 lines contain `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception`. The member counts are from the retained-scope manifest; it records the exact member labels for each source.

| Retained member labels | Pinned source file |
| ---: | --- |
| 40 | [`aarch64/lse.S`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/aarch64/lse.S) |
| 1 | [`aarch64/fp_mode.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/aarch64/fp_mode.c) |
| 1 | [`addtf3.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/addtf3.c) |
| 1 | [`clear_cache.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/clear_cache.c) |
| 1 | [`clzti2.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/clzti2.c) |
| 1 | [`comparetf2.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/comparetf2.c) |
| 1 | [`cpu_model/aarch64.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/cpu_model/aarch64.c) |
| 1 | [`fixtfdi.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/fixtfdi.c) |
| 1 | [`fixunstfdi.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/fixunstfdi.c) |
| 1 | [`floatsitf.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/floatsitf.c) |
| 1 | [`floattidf.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/floattidf.c) |
| 1 | [`floatunditf.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/floatunditf.c) |
| 1 | [`subtf3.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/subtf3.c) |
| 1 | [`udivmodti4.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/udivmodti4.c) |
| 1 | [`udivti3.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/udivti3.c) |
| 1 | [`umodti3.c`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/lib/builtins/umodti3.c) |

This narrows the source-header observation to the 16 paths mapped to the 55 retained member labels. It does not extend that observation to every one of the archive's 287 members, their included headers, or all source and build inputs.

## Official license text

The immutable NDK r30 source-tree snapshot [`92537cd408ece74f1a3d0fe608932c14221e796e`](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/) contains [`NOTICE.toolchain`](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/NOTICE.toolchain), 777,125 bytes with SHA-256 `6b8633011d874b75629180e60de13ebfd546a10e56dc7d0380a35f6609f30617`. At lines 2366–2369 it says the `compiler_rt` library is dual licensed under the University of Illinois “BSD-Like” license and MIT, and that a user may choose either. The verified file contains one `compiler_rt` occurrence and no literal `libunwind` occurrence; that absence does not establish any license conclusion for libunwind.

At the same pinned Android LLVM commit as the source map, [`compiler-rt/LICENSE.TXT`](https://android.googlesource.com/toolchain/llvm-project/+/9f872551d3c681d06fd303b36f16ed5c274735eb/compiler-rt/LICENSE.TXT) is 16,708 bytes, SHA-256 `1a8f1058753f1ba890de984e48f0242a3a5c29a6a8f2ed9fd813f36985387e8d`. It is at the `compiler-rt` component root, not under `lib/builtins`. Its opening says the LLVM Project is under Apache License 2.0 with LLVM Exceptions (lines 1–3). Under “Legacy LLVM License,” lines 240–245 separately say the compiler_rt library is dual licensed under the University of Illinois “BSD-Like” and MIT licenses, with user choice. The NDK notice and pinned component license therefore corroborate the same component-level dual-license passage; they are not two independent object-level mappings.

The NDK release's [LLVM version table](https://android.googlesource.com/platform/ndk/+/mirror-goog-main-ndk/docs/LLVM.md#L32) maps NDK r30 to `clang-r574158`. The immutable NDK r30 [`clang_source_info.md`](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/toolchains/llvm/prebuilt/linux-x86_64/clang_source_info.md) records upstream base revision `2d287f51eff2a5fbf84458a33f7fb2493cf67965` and an Android `llvm_android` patch list. That list includes the official [AArch64 compiler-rt patch changing `__arm_sme_save` from x18 to x16](https://android.googlesource.com/toolchain/llvm_android/+/9e20ac0b949feedcfe3da791189310f6ebcbc7a8/patches/cherry/149f91bad66972ad8bf0add5c79bf74055f6905a.patch). `sme-abi.S` is not one of the 16 source paths mapped to the current candidate's 55 retained member labels. The candidate source-map commit value comes from the installed compiler's recorded version string; the official NDK `clang_source_info.md` instead provides the base revision and patch list. These are useful source and package identities, not per-archive build attestation, and they do not change the license-header observation for the mapped retained paths.

## Current LLVM project policy cross-check (2026-12-04)

The official [LLVM Developer Policy](https://llvm.org/docs/DeveloperPolicy.html#legacy-license-structure), read on 2026-12-04 and marked as last updated 2026-12-03, adds project-level context: the relicensing scope includes runtime libraries; contributions before 2024-06-01 were required to carry both the new Apache-2.0 WITH LLVM-exception terms and the legacy terms, while later contributions use the new terms; and runtime components including `compiler_rt` are also licensed under UIUC/NCSA and MIT terms, with users able to choose either. The policy separately says it does not provide legal advice and points readers to legal counsel.

This confirms the published project-level runtime-license choice, but the live policy is not an immutable NDK r30 artifact and does not map that choice to each retained source revision, compiled object, or the exact NDK archive bytes. Nor does it record which license option was selected for this candidate's distribution or settle whether an automatic-linking attribution exception applies to this specific build and package. Keep the component disposition **unresolved** and do not infer a final SPDX or NOTICE requirement from this policy page alone.

## What the evidence does and does not settle

- **Settled at source-evidence level:** the candidate archive identity, retained member count, source-path mapping basis, 16 pinned source hashes, and those source files' SPDX header text are recorded. The exact component-level dual-license wording appears in both pinned `compiler-rt/LICENSE.TXT` and NDK r30 `NOTICE.toolchain`.
- **Not settled:** neither `NOTICE.toolchain` nor `LICENSE.TXT` maps its wording to this archive hash or to individual retained object members. The [source-map record](android-a3-node26.14.0-ndk-runtime-source-map.json) says the packaged NDK has no per-member compile commands or source-object manifest and that the source associations are reconstructed from archive member labels and pinned CMake rules. CMake source selection and matching source hashes do not prove the original object bytes, flags, generated inputs, sysroot, or patch application for each member.
- The file-header expression and the component-level texts coexist in the pinned primary sources. Those files do not explain how their scopes combine for this candidate or establish which notices must accompany a binary distribution. The existing 26.14.0 report also records the package-only APK as containing no license/notice assets; this note does not assess distribution readiness.

Accordingly, do not assign an SPDX expression or treat the source mapping as legal approval. The `ndk_compiler_rt` component remains **unresolved**, and the larger A3.6 license/notice gate remains open.

## Retrieval and verification

`retrieval_feedback`: partly adopted the current Aggregate source-map, retained-object, and license-research records, plus the 2026-12-01 Aggregate daily note at `2026-12-01/aggregate/01a1c4f2-53d2-7c80-889d-ea988fc30461__daily-task.md`. Rechecked the candidate manifests, official NDK r30 and pinned Android LLVM Gitiles bytes, and the official LLVM Developer Policy page as accessed 2026-12-04 (the page reports a 2026-12-03 update). The policy corroborates the runtime-library choice but is mutable and does not map terms to this archive's retained objects; the prior unresolved per-candidate scope result remains valid.

The verified bytes were: NDK r30 `NOTICE.toolchain` SHA-256 `6b8633011d874b75629180e60de13ebfd546a10e56dc7d0380a35f6609f30617`; NDK r30 `clang_source_info.md` SHA-256 `22a60039318372c44c09b6bbb5aa5acb770a006ed3a2efaa372434e5ba4be0b2`; pinned `compiler-rt/LICENSE.TXT` SHA-256 `1a8f1058753f1ba890de984e48f0242a3a5c29a6a8f2ed9fd813f36985387e8d`; pinned builtins CMake SHA-256 `2fbd97e15c98b2b00356d5bd50f2f66329fc47b0d23e4156a103ff00efe69726`; and the 16 mapped source hashes. No build, test, device/ADB, Keychain/password, Host/LAN, or UI operation was performed.
