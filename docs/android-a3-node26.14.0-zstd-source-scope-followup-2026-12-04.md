# Node v26.14.0 Zstandard source-scope review

Date: 2026-12-04 (Asia/Shanghai)
Aggregate baseline: `1bad7c1`
Scope: read-only source/tag/license provenance for Node's vendored `deps/zstd` and the 26 `libzstd.a` direct-source inputs. This is not a whole-component SPDX, NOTICE, or legal review.

## Finding

The fixed Node v26.14.0 Zstandard source snapshot corresponds byte-for-byte, for the 26 linked direct C inputs checked here, to official Meta Zstandard `v1.5.7`. The upstream tag peels to commit `f8745da6ff1ad1e7bab384bd1f9d742439278e99`; the annotated tag object is `ac66b19e6bd6b83238bf008eecc1298105298532`. The Meta release page presents `v1.5.7` as a signed GitHub release/tag at short commit `f8745da`.

The Node snapshot carries the root BSD `LICENSE` and the upstream `debug.c` that expressly permits choosing either that BSD-style license or the root GPLv2 `COPYING`. Node's fixed source tar has no `deps/zstd/COPYING`; its official updater imports `lib` and `LICENSE` from the upstream archive, not `COPYING`. This is positive evidence that the Node-maintained source set is packaged with the BSD license material and supports a BSD-3-Clause source-scope candidate. It is not an explicit Node statement that a license option was legally selected: the dual-license notice remains in `debug.c`, and omission of `COPYING` is not itself a complete legal determination. Keep final expression, NOTICE obligations, and legal approval unresolved.

## Fixed inputs and hash checks

- Node source archive: `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz`, SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- In that archive, `deps/zstd/lib/zstd.h` declares version `1.5.7` (`ZSTD_VERSION_MAJOR=1`, `MINOR=5`, `RELEASE=7`). The archive includes `deps/zstd/LICENSE`, but not `deps/zstd/COPYING`.
- Node `deps/zstd/LICENSE`: SHA-256 `7055266497633c9025b777c78eb7235af13922117480ed5c674677adc381c9d8`; 1,549 bytes. It is byte-identical to the root `LICENSE` at official upstream tag `v1.5.7`.
- Node `deps/zstd/lib/common/debug.c`: SHA-256 `7ab1ea104acf3243fc1cd4e6d2514046f1dfc1101c7c676145c8da080e8c24ca`; 1,091 bytes. It is byte-identical to the same file at official upstream tag `v1.5.7`. Its header says the file is licensed under both the root BSD-style `LICENSE` and GPLv2 `COPYING`, and that the user may select either.
- Official upstream tag `v1.5.7` root `COPYING` exists and has SHA-256 `f9c375a1be4a41f7b70301dd83c91cb89e41567478859b77eef375a52d782505` (18,091 bytes). This is an upstream alternative-license text; it is absent from the fixed Node `deps/zstd` tree.
- The fixed Node updater `tools/dep_updaters/update-zstd.sh` has SHA-256 `38caa8eb9b5097be4572a904eb87d8c50a7fa132cfaac0abfdd1077fad3ab65c`. It derives the version from `zstd.h`, obtains a version tag from the upstream release API, calls `log_and_verify_sha256sum`, then moves upstream `lib` and `LICENSE` into `deps/zstd`. The script is release-version based and queries the latest tag when run; it does not pin the upstream Git commit SHA. The exact commit association above is established for this fixed snapshot by the tag ref plus byte comparison, not by an immutable commit pin in the updater.

For the linked inputs, `docs/android-a3-node26.14.0-compile-commands.jsonl` contains 26 `libzstd.a` direct-source/object rows. All 26 source paths were checked against their recorded SHA-256 and matched byte-for-byte across the fixed Node source tar, the candidate build tree, and the official `v1.5.7` upstream tag archive. All 26 actual candidate object files matched their recorded object SHA-256 values.

The candidate archive is `out/Release/obj.target/deps/zstd/libzstd.a`, SHA-256 `7736fcc950385ab91f434c5b393740b357fa5461c13f6277d041b114ade8c813`. `llvm-ar t` returned 26 unique members in the same order as the 26 object records (after removing the candidate build root prefix). The existing `docs/android-a3-node26.14.0-static-link-inventory.json` (SHA-256 `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`) also records 26/26 member-name order parity and `allArchiveMemberPayloadsByteMatchListedObjectFiles=true`; this pass did not re-extract every archive payload.

## Boundaries

This establishes version/tag correspondence for the fixed source snapshot and its 26 direct source/object records. It does not establish a signed build attestation, final section retention in `libnode.so`, a whole-tree third-party closure, final CycloneDX expression, Node's formal legal election, or product-wide notice compliance. The upstream tag's `COPYING` is confirmed; it is not part of the Node vendored subtree. Preserve the `BSD-3-Clause` result as a source-scope candidate, with the license-election and legal-review questions open.

## First-party references

- [Meta Zstandard v1.5.7 release](https://github.com/meta/zstd/releases/tag/v1.5.7)
- [Meta Zstandard v1.5.7 source tree](https://github.com/facebook/zstd/tree/v1.5.7)
- [Upstream LICENSE](https://github.com/facebook/zstd/blob/v1.5.7/LICENSE), [COPYING](https://github.com/facebook/zstd/blob/v1.5.7/COPYING), and [`debug.c`](https://github.com/facebook/zstd/blob/v1.5.7/lib/common/debug.c)
- [Node v26.14.0 `zstd.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/zstd/lib/zstd.h) and [Zstandard updater](https://github.com/nodejs/node/blob/v26.14.0/tools/dep_updaters/update-zstd.sh)
- [Node v26.14.0 source archive](https://nodejs.org/dist/v26.14.0/node-v26.14.0.tar.xz)
