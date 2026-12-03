# Node.js 26.14.0 c-ares public-domain snippet scope follow-up

Date: 2026-12-03
Scope: identify only the `ares_math.c` ranges that can be matched to code snippets on the cited Stanford page. This is source-range evidence, not a component-level SPDX or legal conclusion.

## Fixed source identity

- The Node source archive `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz` has SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- Its `deps/cares/include/ares_version.h` identifies c-ares `1.34.9`. The fixed-tree `deps/cares/src/lib/util/ares_math.c` and `deps/cares/LICENSE.md` each match the corresponding Node tar member byte for byte.
- The local `ares_math.c` SHA-256 is `fd7ef1b1d37d10ec38a9565d3b85e0a591e7e5642ec2435ef9e4dfb765bf4007`. It also matches the file at the official c-ares [`v1.34.9` tag](https://raw.githubusercontent.com/c-ares/c-ares/v1.34.9/src/lib/util/ares_math.c) byte for byte. `LICENSE.md` SHA-256 `460f5e768fda3752ca2169a95df062578a10fb126bfd65f3b9b1a1bed2f84807` likewise matches the tag's [MIT license file](https://raw.githubusercontent.com/c-ares/c-ares/v1.34.9/LICENSE.md).
- The c-ares file retains its MIT header and SPDX identifier. Its top-level comment says the file uses public-domain snippets from Stanford's [Bit Twiddling Hacks](https://graphics.stanford.edu/~seander/bithacks.html); `ares_count_bits_u8` separately points to that page's `CountBitsSetTable` section.

## Narrow source-range matches

Stanford's page says individual code snippets are public domain unless noted, while the aggregate collection and descriptions are copyrighted. The following are code-pattern matches; descriptive prose is not included in this scope.

| Node source range | Stanford page range | Match and limit |
|---|---|---|
| `ares_math.c:33-44` (`ares_round_up_pow2_u32`) | “Round up to the next highest power of 2”, lines 1222-1232 | The 32-bit decrement, successive shift/OR propagation, and increment sequence matches the published algorithm, with the input variable renamed and c-ares wrapper/comment context retained. |
| `ares_math.c:85-88, 97` (`tab32` and lookup) | “Find integer log base 2 … with multiply and lookup”, power-of-two-only form, lines 986-993 | The 32-entry table and `0x077CB531` multiply/index operation match the page's power-of-two-only snippet. The only observed c-ares caller passes `ares_round_up_pow2(list->cnt + 1)`; this is evidence of intended input shape, not a proof covering overflow or every possible execution. |
| `ares_math.c:150-159` (`ares_count_bits_u8`) | “Counting bits set by lookup table”, lines 310-318 | The `B2`/`B4`/`B6` macro recurrence and `B6(0), B6(1), B6(1), B6(2)` table initializer match the published lookup-table construction, adapted to return the count for one byte. The c-ares function itself explicitly cites this section. |

The Stanford page does not contain the c-ares `ares_round_up_pow2_u64` extension (`ares_math.c:46-58`) or the 64-bit `tab64`/`0x07EDD5E59A4E28C2` lookup (`ares_math.c:89-94, 100`). Upstream c-ares history gives these ranges a clearer repository history, but does not settle their license attribution:

| Commit | Upstream history | What it establishes, and what it does not |
|---|---|---|
| [`7dc3d98fba3ba74dce22de55d3a6a84a0fe76de9`](https://github.com/c-ares/c-ares/commit/7dc3d98fba3ba74dce22de55d3a6a84a0fe76de9) (2023-10-25) | Brad House introduced `ares_math.c` with an MIT header, the broad Stanford public-domain-snippets comment, and the 64-entry `tab64`/64-bit multiplier. | The 64-bit lookup is present in the initial c-ares file history. The commit does not name a separate source for it or explicitly say whether the broad Stanford note covers it. |
| [`d7700636b8373558c6a08eec6a9d9ad27fa9a6c4`](https://github.com/c-ares/c-ares/commit/d7700636b8373558c6a08eec6a9d9ad27fa9a6c4) (2023-12-04) | Brad House split the size-dependent round-up implementation into 32-bit and 64-bit helpers; the commit describes the change as avoiding a warning on 32-bit systems. | The 64-bit round-up helper is recorded as a c-ares upstream change from the earlier size-based implementation. This history alone does not determine whether its algorithm is a derivative of the Stanford snippet or what license applies to that derivative. |
| [`b747b3b762240159582744bb46f4c3622fff6c21`](https://github.com/c-ares/c-ares/commit/b747b3b762240159582744bb46f4c3622fff6c21) (authored 2026-03-30; committed 2026-04-12) | Kaixuan Li changed the 64-bit helper from signed to unsigned arithmetic; Brad House committed it. The commit explains this avoids implementation-defined signed right shifts and signed overflow. | This is a later correctness change to the helper, not evidence for a separate external source or a final license allocation. |

These commits identify the code's history in the MIT-marked c-ares file; they are not a legal ownership determination. The broad file comment and the algorithmic relationship to the Stanford material leave the 64-bit ranges' derivation/public-domain scope unresolved. Keep the Stanford source-range mapping limited to the three literal matches above, retain the file-level MIT evidence, and assign no separate final SPDX expression to the ranges, object, archive, or component.

## Static archive binding and boundary

The fixed Node 26.14.0 static-object sidecar (`android-a3-node26.14.0-static-link-objects.jsonl`, SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`) binds `deps/cares/src/lib/util/ares_math.c` to `libcares.a(ares_math.o)`. It records source SHA-256 `fd7ef1b1d37d10ec38a9565d3b85e0a591e7e5642ec2435ef9e4dfb765bf4007`, object SHA-256 `89288b1f6861ce033f3fcb88ad0070c1936fd509adbdc8ba056520686a655d79`, seven map output-section rows, and archive-member payload equal to the object bytes. This binds the inspected source file to an archive object; it does not establish that every section or snippet is retained in a final shared library or APK.

Keep the public-domain mapping limited to the three source ranges above. Do not convert it into a license expression for `ares_math.o`, `libcares.a`, c-ares, `libnode.so`, or an APK. The 90 other MIT-marked direct sources, the Bionic BSD-3-Clause source, the two ISC-worded/MIT-marked sources, shared headers, and applicable notices still require full scope review. The c-ares component remains unresolved in the CycloneDX/legal review; the BOM is unchanged.

No build, test, device, Host, Keychain, or BOM-generation operation was performed for this source review.
