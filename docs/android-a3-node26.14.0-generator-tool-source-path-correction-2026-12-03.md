# Node 26.14.0 host generator source-path correction

## Finding

The v1 `generator-tool-source-map.json` populated each host object's `sourcePath` and `sourceSha256` from the first sorted dependency emitted by `clang -M`. That entry may be a forced or ordinary header, so the field did not reliably identify the translation unit compiled into the object.

The v2 map derives `sourcePath/sourceSha256` from the single source-file operand in the recorded compiler command. It preserves the previous v1 value in `firstPreprocessorDependencyPath/firstPreprocessorDependencySha256`.

## Revalidation and effect

- Revalidated 2,172/2,172 recorded host-object, dependency-sidecar, and compiler-command hashes against the observed build tree before refreshing paths.
- Corrected 2,116 source attributions; 56 already matched the compiler source operand.
- The v2 map has 2,172 unique compile-source paths: 1,668 under `source/` and 504 under `build/`. All 2,172 path/hash pairs occur in the recorded 6,456-file dependency inventory.
- Kept all 13 host archive records and 2,153 member mappings byte-for-byte unchanged. The prior first dependency path/hash is preserved for every host object.
- Updated the 2,172-row host-object comparison manifest's `sourcePath/sourceSha256` only. All remaining per-object comparison fields match the prior manifest, including object hashes, executable-section and relocation comparisons, and section classifications.
- Updated the full-build evidence JSON to bind the corrected map. No host object or archive was rebuilt or changed.

## Artifact hashes

| Artifact | SHA-256 |
| --- | --- |
| v1 source map, superseded for `sourcePath` semantics | `3476218c8323961b08cc3473346f29189155f310077f40375a3162c49187b7af` |
| v2 source map | `762c147e36641f2e850b24ef61ed8dc4396701859c3c4b5dd1ccfa8dbad3a815` |
| host-object comparison JSONL | `54911feac3b68a5e01091a25e4819d3c2c0e1c7a3dbff244ea917629c281dd9c` |
| full-build evidence JSON | `1e46aaf83161351879895eae13c5f01f5e2130557daabb26765d9cedad57fdf1` |

Machine-readable counts, semantics and artifact hashes are in [the structured evidence](android-a3-node26.14.0-generator-tool-source-path-correction-2026-12-03.json).

## Limits

This supersedes only the interpretation of v1 `sourcePath/sourceSha256`; it does not invalidate the unchanged object, depfile, compiler-command, archive-member, or byte-comparison evidence. The correction is a metadata/source-attribution repair, not a clean host-generator rebuild or an original Linux release build attestation. It makes no SPDX, license applicability, NOTICE completeness, or legal conclusion. Python runtime/import closure, NDK implicit archive command provenance, upstream build attestation, product integration/signing, and physical 16 KB runtime remain open; A3.6/A4.7 are not complete.

No build, Keychain, phone/ADB, Host, LAN, or UI operation was performed for this correction.
