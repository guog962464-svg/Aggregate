# Node 26.14.0 merve and nbytes compile-input scope follow-up

Date: 2026-12-03

## Scope

This read-only check independently ties the merve and nbytes static archive members to the fixed Node 26.14.0 source archive, then checks the compiler dependency records for their source and header inputs. It clarifies the earlier MIT source-candidate rows; it does not assign an archive, shared-library, APK, or legal SPDX expression.

## Fixed inputs

- Node source archive: /private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz, SHA-256 41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622.
- Static-link object sidecar: android-a3-node26.14.0-static-link-objects.jsonl, SHA-256 26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d.
- Compile-input inventory: android-a3-node26.14.0-compile-input-inventory.json, SHA-256 a87aa734919f3e5f0475a3e03a42ff813ae0fe0252607770d166b06a0981c85e.
- Static-link inventory: android-a3-node26.14.0-static-link-inventory.json, SHA-256 9e10a13fdd7cf54d8cb8c899aaaa01c4be31e68e2d25a83c1f9f0efada93461b.
- Candidate-scope audit JSON: android-a3-node26.14.0-license-candidate-scope-audit-2026-12-03.json, SHA-256 a8a615c609550c8d8b97f9ffce53e104a9f1b7ff0686c7b5df5b100f87a16534.

The extracted candidate tree is the recorded 2026-12-01 build tree, not a clean rebuild. For each thin archive, NDK r30 llvm-ar listed its one absolute-path member; llvm-ar pP printed that exact member payload. Payload bytes matched the recorded object file.

## merve

- libmerve.a SHA-256 is 10540ed95cfa4175d33402e5764bd02cfd4091103b33bf2b10cbf664a5fb74c0. Its only member is merve.o; the extracted payload and object both hash to c3d246c90693e45076b2a3cde1824c8feee208596871458e9fa063999dc08c46. The static-link inventory records 39 linker-map output-section rows for this member.
- deps/merve/merve.cpp hashes to d6aa8a639c60824ea52c0e0fabc6c0f9633f8cc14a7cf1ff92f5e171590a760d, and deps/merve/LICENSE-MIT hashes to cd7b1dbf8003a68f06d4fc84afa797d6e7a5d5d64b2ccd381485f711620dd60a. Both files match their exact members in the fixed Node tar. The generated merve.h also matches the tar at SHA-256 572c2ac6d81aac760f659b945756e7b3d02d1010e38f9ee7425e0830f8ce19bb.
- The recorded merve object depfile hash, 6812c1c5e4e1af8c0c7e817cbf18d58d5dd246289e9d47c14d896c789ff159b8, matches the compile-input inventory. Its command defines MERVE_USE_SIMDUTF=1 and its dependency rule includes merve.cpp, merve.h, and deps/v8/third_party/simdutf/simdutf.h. merve.cpp calls simdutf::convert_utf32_to_utf8 and simdutf::find.
- The included simdutf.h matches the fixed Node tar at SHA-256 0ace8c5b81085678b586e12ca6a99a6ea65a707f007a1121ee54356ff1991359. Its embedded include/simdutf/internal/isadetection.h section, lines 802–846 of the amalgamated header, carries a three-condition BSD notice and disclaimer. This is a real compiler-input and source-attribution edge; it means the MIT candidate for merve.cpp must not be presented as a complete license conclusion for all code participating in the built object. The header's presence alone does not determine the final expression or whether every embedded implementation block is retained in the object.

## nbytes

- libnbytes.a SHA-256 is 8513c5c3fe09906b24c207ad73b329596eabe32c33b309805ba5baa6558983ef. Its only member is nbytes.o; the extracted payload and object both hash to 05fdd55c3037964972bbef314dde8d5f81c3141eec2f171b36fdc485cd7d4790. The static-link inventory records 3 linker-map output-section rows for this member.
- deps/nbytes/src/nbytes.cpp hashes to b49555787f8fe74e5f3915485a268dded486a6afd496cf2f68f4d3c3147cb504, deps/nbytes/include/nbytes.h hashes to 52c5253e3a3675faf8319af36066326f27dfd7ee2a9d6b5a49348007cb6ff12e, and deps/nbytes/LICENSE hashes to 782ab5b8ae1540c1a2b102fdd00990ed268d4a3a98e90ad7fe724b489d7bb0f2. All match their exact fixed-tar members. The recorded object depfile hash, 280612b152f6759814e4e8305c904cccff3678dbdb35430e4cfd81910a217396, matches the compile-input inventory; its Node-tree dependencies are nbytes.cpp and nbytes.h.
- This supports keeping MIT as a source-scope candidate for the nbytes files. This report does not independently enumerate the full preprocessor/system-header closure or determine the legal expression for the final linked binary.

## Cross-component dependency scan

Across all 1,960 object rows in the 23 source-root candidates listed by the candidate-scope audit, every recorded depfile matched exactly one file by its compile-input inventory SHA-256 and contained its expected object target. Cross-root dependencies among those candidate roots were ada (1 object) to simdutf.h; merve (1) to simdutf.h; ncrypto (2 objects) to 90 OpenSSL header paths; OpenSSL (3 objects) to 5 Brotli, 2 zlib, and 2 zstd header paths; and uvwasi (8 of 9 objects) to 6 libuv header paths. The other 18 candidate roots had no dependency path under another candidate root in their recorded depfiles.

For Ada, the ada.o depfile hash is ec9116fbb6d3d36dfbfaeb91dabd777241f91ab554277910615575fa3cd32de7, matching the compile-input inventory. The command defines ADA_USE_SIMDUTF=1; its dependency list includes ada.cpp, ada.h, and simdutf.h; and ada.cpp calls simdutf conversion APIs. The one member extracted from libada.a byte-matches ada.o. This confirms a compile-input edge in addition to the declared ada.gyp target dependency. simdutf.h has the same embedded BSD three-condition notice documented above.

This is a targeted path-root scan of recorded Node dependency files. It is not a full system/generated-header closure, source-copy analysis, license choice, or legal conclusion; Ada, simdutf, ncrypto, OpenSSL, Brotli, zlib, zstd, uvwasi, and libuv retain their separately documented scope boundaries.

## Result and limits

Keep MIT as a candidate for merve's own files and for the nbytes source scope, while recording the simdutf header edge separately. Preserve the BSD notice carried in the simdutf input as part of the broader Node runtime attribution review. Do not combine these observations into a final expression for libmerve.a, libnbytes.a, libnode.so, or the APK; NOTICE completeness, exact retained source scope, and legal review remain open. The CycloneDX BOM is unchanged and A3.6 remains open.

No product source, generated bundle, or BOM was changed. The candidate build tree and archives were read-only; no device, ADB, Host, LAN, Keychain, or UI was accessed. No build or test was run.
