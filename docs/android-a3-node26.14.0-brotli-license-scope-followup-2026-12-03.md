# Node 26.14.0 Brotli source-license scope follow-up

Date: 2026-12-03. Scope: the `brotli` source component associated with `libbrotli.a` in the fixed Node v26.14.0 arm64/API 24 candidate. This is source-scope evidence, not legal advice or a final binary SPDX assignment.

## Inputs and checks

- Node source archive: `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz`, SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- The checked-in static-link object sidecar SHA-256 is `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`; the compile-input inventory SHA-256 is `a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e`; the static-link inventory SHA-256 is `9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b`.
- Both the static-link object sidecar and compile-input inventory contain 35 `brotli` object/source rows. Their `(objectPath, objectSha256, sourcePaths, sourceSha256)` tuples match 35/35. Every direct source path is below `deps/brotli/`; all 35 source SHA-256 values match both the corresponding Node tar member and the extracted candidate tree.
- The static-link inventory records `libbrotli.a` as 35 member entries, 34 unique names, with the duplicate name `static_init.o`; it reports all member payloads byte-matching the listed object files and 85 link-map output-section rows. This review used the committed inventory assertion and did not independently re-extract the archive.

## License observations

- The only license/readme/notice-named file found below `deps/brotli/` in the fixed source archive is `deps/brotli/LICENSE`, SHA-256 `3d180008e36922a4e8daec11c34c7af264fed5962d07924aea928c38e8663c94`. Its text is the MIT license.
- 34/35 direct source-file prologues state “Distributed under MIT license” and point to the Brotli `LICENSE`. `deps/brotli/c/common/context.c` is the exception: it begins with includes and a context lookup table and has no per-file license or copyright header in its prologue. It remains within the same vendored subtree; this observation does not independently determine the legal scope of the root license.
- The compile-input inventory's dependency list is a path union, not an object-to-header edge list. It includes Brotli subtree files and an OpenSSL `c_brotli.c` integration source; this review does not attribute that OpenSSL file to the Brotli component or claim complete header closure.

## Disposition and limits

- The evidence supports retaining `MIT` as a candidate for the mapped Brotli source scope. It does not establish a legally approved whole-archive expression, complete per-object header/generated-input attribution, final DSO retention, complete NOTICE delivery, or the binary's complete license obligations. No SPDX was assigned to CycloneDX; the package-only BOM remains 70 components, 42 dependency nodes, 0 component licenses and `composition=incomplete`.
- The A3.6 license/NOTICE and legal review, build provenance, product integration/signing and 16 KB physical-device gates remain open. No build, test, Keychain, device/ADB, Host, LAN or UI operation was performed.
