# Node 26.14.0 full compile-input license-marker scan

Date: 2026-12-03

## Basis and method

The scan is tied to the Node v26.14.0 source archive SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`, the candidate source tree, NDK `30.0.16248370`, and [the compile-input inventory](android-a3-node26.14.0-compile-input-inventory.json). Its SHA-256 is `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`. All 8,760 dependency paths were rehashed against the inventory and the fixed Node/NDK trees: 8,760 matched, zero missing or mismatched.

A lexical pass checked the first 40 lines of each input for public-domain, CC0, Unlicense, and ISC-style permission phrases. It found 14 public-domain/CC0/Unlicense phrase paths and four libuv ISC-style paths. The machine-readable record carries the paths, line hits, hashes, and target depfile / compile-command / static-object bindings for the findings below. This scan is bounded to those phrases and the first 40 lines; it is not a complete license review.

## Newly scoped findings

- **libuv ISC-style notices:** `deps/uv/src/idna.c` lines 1–13 is the direct source for `libuv.a(idna.o)`; `idna.h` lines 1–13 is a compiler input to `idna.o` and `getaddrinfo.o`; `queue.h` lines 1–13 is a compiler input to 32 target archive members. The previously recorded `heap-inl.h` ISC-style notice is also confirmed as input to `timer.o` and `loop.o`. The fixed [idna.c](https://github.com/nodejs/node/blob/v26.14.0/deps/uv/src/idna.c), [idna.h](https://github.com/nodejs/node/blob/v26.14.0/deps/uv/src/idna.h), [queue.h](https://github.com/nodejs/node/blob/v26.14.0/deps/uv/src/queue.h), and [heap-inl.h](https://github.com/nodejs/node/blob/v26.14.0/deps/uv/src/heap-inl.h) contain this permission and warranty wording. Node's `LICENSE-extra` explicitly identifies `tree.h` as BSD-2-Clause and the `src/inet.c` implementation as ISC; it does not list these three additional paths. This adds notice/scope evidence while leaving the existing provisional `MIT AND BSD-2-Clause AND ISC` source candidate unchanged.
- **OpenSSL source-origin notes:** the direct source `crypto/aria/aria.c` is mapped to `libopenssl.a(aria.o)` and says at line 18 that a public-domain version is distributed above; the same source carries the OpenSSL Apache-2.0 notice. The direct source `crypto/chacha/chacha_enc.c` is mapped to `libopenssl.a(chacha_enc.o)` and says at line 10 it is adapted from D. Bernstein's public-domain SUPERCOP code. These are source-origin clues; they do not assign a whole-file or archive-level license. See the pinned [ARIA source](https://github.com/nodejs/node/blob/v26.14.0/deps/openssl/openssl/crypto/aria/aria.c) and [ChaCha source](https://github.com/nodejs/node/blob/v26.14.0/deps/openssl/openssl/crypto/chacha/chacha_enc.c).
- **V8 rapidhash header:** `deps/v8/third_party/rapidhash-v8/secret.h` lines 2–31 explicitly calls the software free and unencumbered, refers to the Unlicense, and names Wang Yi. Its compile depfile binds it to `libv8_base_without_compiler.a(hash-seed.o)`. The sibling `rapidhash LICENSE` and `rapidhash.h` state BSD-2-Clause. The directory's `README.chromium` pins upstream revision `588978411df8683777429f729be5213eb1bfd5f3` and describes Chromium/V8 local modifications; byte comparison confirms the Node `rapidhash.h` and `secret.h` differ from that upstream revision. See [rapidhash-v8/Node hash scope follow-up](android-a3-node26.14.0-rapidhash-node-hash-source-scope-followup-2026-12-03.md).
- **Node hash attribution:** `src/node_hash.h` lines 12–24 describes the Node implementation as based on rapidhash V3 and wyhash, naming the respective MIT and public-domain/Unlicense attributions. The header is an input to `libnode_base.a(node_sockaddr.o)`, separate from V8's `hash-seed.o` input path. Attribution is not a copied-code or file-wide license determination; see the [path-level follow-up](android-a3-node26.14.0-rapidhash-node-hash-source-scope-followup-2026-12-03.md).

The other phrase hits correspond to already recorded c-ares, HdrHistogram, OpenSSL AES/SipHash, Abseil cctz, and V8 SipHash observations. Per-path line text and hashes for all 14 hits are retained in the JSON.

## Limits

A depfile entry establishes a compiler-input path, not the amount of inline code copied into an object or retained in the final DSO/APK. A source comment does not decide a complete license expression. No CycloneDX field or SPDX assignment changed. OpenSSL, V8, libuv notice closure, the full Node/NDK license set, legal review, formal build provenance and release-signing gates remain open.

## Evidence

- [Machine-readable marker audit](android-a3-node26.14.0-compile-input-license-marker-audit-2026-12-03.json), SHA-256 `a7337c522a094d12b76127ad91fcb86119b01da1f5fed5af30d2614fd7373534`.
- [8,760-input inventory](android-a3-node26.14.0-compile-input-inventory.json), SHA-256 `a87aa734919f3e5f047a3e03a42ff813ae0fe0252607770d166b06a0981c85e`.
- No build, tests, device/ADB, Host, LAN, Keychain/Keystore, or UI actions were performed.
