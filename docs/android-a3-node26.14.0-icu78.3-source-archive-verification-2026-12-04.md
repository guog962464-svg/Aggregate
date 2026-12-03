# Node 26.14.0 ICU 78.3 source archive identity verification

Date: 2026-12-04

## Fixed references and archive hash

Node v26.14.0's [`tools/icu/current_ver.dep`](https://github.com/nodejs/node/blob/v26.14.0/tools/icu/current_ver.dep) specifies the official ICU4C `release-78.3/icu4c-78.3-sources.tgz` URL and SHA-256 `3a2e7a47604ba702f345878308e6fefeca612ee895cf4a5f222e7955fabfe0c0`. The upstream [ICU 78.3 release](https://github.com/unicode-org/icu/releases/tag/release-78.3) identifies that tag.

On 2026-12-04, the release asset was fetched from that fixed URL. The HTTP response was 200 with `Content-Length: 27977255`; the downloaded file was exactly 27,977,255 bytes and its recomputed SHA-256 was `3a2e7a47604ba702f345878308e6fefeca612ee895cf4a5f222e7955fabfe0c0`, matching Node's pinned value. Local artifact: `/private/tmp/aggregate-icu78.3-sources-2026-12-04.tgz`.

## Direct-source comparison

The existing Node 26.14.0 static-link object inventory contains 457 `sourceComponentId=icu` source records. For the 456 vendored source files under `deps/icu-small/`, the comparison mapped each path suffix below `deps/icu-small/` to the corresponding `icu/` path in the official source archive and compared file bytes. All 456/456 files matched byte-for-byte; their fixed-tree hashes also matched the existing compile/source inventory. This confirms the direct vendored source files correspond to the pinned upstream ICU 78.3 source archive at the file level.

The remaining record is generated `out/Release/obj/gen/icusmdt78_dat.c`, SHA-256 `139a222388fd4e0057a25090232db886eca4e2bccbacfdf96af231588fdcf9da`; it is not an input file in the official source archive. The existing generated-source map records its generation chain through ICU data trimming and `genccode`, but this archive comparison does not independently reconstruct the reduced data payload or its full source-data provenance.

## Scope limits

- This verifies the archive identity and direct source-file correspondence. It does not verify Node's patch history as a clean upstream import, generated ICU data inputs, all system/header inputs, final DSO retention, the release build, NOTICE completeness, an SPDX expression, or a legal conclusion.
- The previously recorded ICU license candidate and unresolved whole-component/NOTICE status remain unchanged. CycloneDX was not modified.
- No build, test, device, ADB, emulator, Host, LAN, Keychain/Keystore, or UI operation occurred.
