# Node 26.14.0 uvwasi direct libuv header scope follow-up

## Scope and inputs

- Fixed Node source archive: `node-v26.14.0.tar.xz`, SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- Compile-input inventory: [JSON](android-a3-node26.14.0-compile-input-inventory.json), SHA-256 `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`.
- Static-link object/source map: [JSONL](android-a3-node26.14.0-static-link-objects.jsonl), SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`.
- Machine-readable per-object and per-path evidence: [JSON](android-a3-node26.14.0-uvwasi-libuv-header-scope-followup-2026-12-03.json), SHA-256 `3019d80371a019fbda4af41be57db23b43a315a5c7edd6246c4bc9e8ec13a6d9`.
- Observed `libuvwasi.a` is a thin archive; SHA-256 `785bacc967713f4250b90decc4ecf0e7d4e2455efb63d9c6ca958ec1a0815b01`.

## Findings

- All 9 `libuvwasi.a` object rows match the compile-input inventory and static-link map by object SHA-256. Each saved `.o.d` SHA-256 and expected absolute object target also match its inventory row.
- NDK r30 `llvm-ar t` listed the same 9 absolute object paths in inventory order. Extracting each member with `llvm-ar p` produced bytes identical to the corresponding object, 9/9.
- The nine `-MMD` dependency rules contain 106 local path entries and 27 unique `deps/uvwasi/**` or `deps/uv/**` inputs: 21 uvwasi files and 6 libuv headers. All 27 hashes match both the compile-input inventory and the corresponding members of the fixed Node source archive.
- The six libuv headers in this direct closure are `uv.h`, `uv/errno.h`, `uv/linux.h`, `uv/threadpool.h`, `uv/unix.h`, and `uv/version.h`. Each contains the Joyent/libuv MIT copyright and permission notice. `deps/uv/LICENSE-extra` separately names `uv/tree.h` as BSD-2-Clause and `src/inet.c` as ISC; neither path appears in these nine objects' direct depfiles. The libuv archive has its own broader source scope and remains covered by the separate libuv review.
- `deps/uvwasi/LICENSE` is the MIT text (SHA-256 `3a94b84af77767e64afdf5fc31d4196810c9717ce2ac2be089f06fec4bfc0e99`). This supports retaining MIT as a uvwasi source-scope candidate; it does not decide the complete archive or Node binary expression.

## Limits

The `.o.d` files use `-MMD` and omit system headers; the separate 8,760-path `-M` inventory is the wider input record. This audit binds dependency paths and archive members, but does not establish that header code was copied into object code or retained in the final DSO, prove a clean rebuild or original build provenance, or close license/NOTICE delivery and legal review. No SPDX value or CycloneDX entry was changed; A3.6 remains open.

This was a read-only audit of the existing candidate tree and signed-off inventory inputs. No build, test, device/ADB, Host, LAN, Keychain/Keystore, or UI operation was performed.
