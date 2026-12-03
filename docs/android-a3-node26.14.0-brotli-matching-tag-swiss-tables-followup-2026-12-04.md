# Brotli `matching_tag_mask.h` and Swiss Tables source-scope review

Date: 2026-12-04
Scope: compare the fixed Node v26.14.0 Brotli input and its upstream introduction with a pre-introduction Abseil Swiss Tables implementation and its official design note. This is a code-provenance review, not a license determination.

## Fixed inputs and source identity

- The Node v26.14.0 source archive used by the project is `node-v26.14.0.tar.xz`, SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- Node's `deps/brotli/c/enc/matching_tag_mask.h` has SHA-256 `3106496cc6baa84f6dab86395002b2638ba64926de7858cd6943afd8b6c7d162`. It is byte-identical to the same file in Google Brotli `v1.2.1`, commit `db24a98aed38a16de78cc05ca15cdd8dc2a0d92d` ([pinned file](https://github.com/google/brotli/blob/db24a98aed38a16de78cc05ca15cdd8dc2a0d92d/c/enc/matching_tag_mask.h)).
- The file was introduced as a new file in Google Brotli commit [`bb809ac908a4b42772eaf4f5e9fb66ca7886a6c9`](https://github.com/google/brotli/commit/bb809ac908a4b42772eaf4f5e9fb66ca7886a6c9), authored 2024-05-08. Its commit subject explicitly says “similar to Swiss Tables” and links Abseil's design note. The commit adds 68 lines to this header; it does not identify an Abseil source file or say code was copied.
- For a versioned implementation comparison, I fetched the official `abseil/abseil-cpp` `20240116.3` tag. `git ls-remote --tags` reports tag ref `54fac219c4ef0bc379dfffb0b8098725d77ac81b`; the fetched [`raw_hash_set.h`](https://github.com/abseil/abseil-cpp/blob/20240116.3/absl/container/internal/raw_hash_set.h) has SHA-256 `eac5dc590107044d74ebddb25561389afaf2e464dc3fdd78982725e3322a91dd`. Its file prologue names Apache License 2.0. The tag's [`LICENSE`](https://github.com/abseil/abseil-cpp/blob/20240116.3/LICENSE) has SHA-256 `c79a7fea0e3cac04cd43f20e7b648e5a0ff8fa5344e644b0ee09ca1162b62747` and begins with Apache License 2.0. This tag is a comparison snapshot, not evidence that Brotli depended on this particular Abseil revision.

## What the code comparison shows

In the Brotli file, `GetMatchingTagMask` at lines 16–28 has an SSE2 path. It broadcasts the requested byte tag, iterates over up to four 16-byte chunks, loads each chunk, compares all lanes for equality, extracts the lane bits with `_mm_movemask_epi8`, and combines them into a 64-bit mask. Lines 62–64 rotate the result by `head`. Lines 29–60 provide a separate portable word-based fallback.

In the pinned Abseil snapshot, `GroupSse2Impl` at `raw_hash_set.h` lines 612–624 stores one 16-byte control group. Its `Match` method broadcasts H2, compares the 16 control bytes, and turns the equality lanes into a 16-bit `BitMask`. The official [Swiss Tables design note](https://abseil.io/about/design/swisstables#metadata-lookup) describes H2 metadata filtering and gives the equivalent `_mm_set1_epi8` → `_mm_cmpeq_epi8` → `_mm_movemask_epi8` sequence.

The comparison therefore supports an intentional algorithm/design relationship: both use a byte tag/fingerprint, SIMD byte equality, and a lane mask to narrow candidate entries. It does **not** show identical function bodies or a distinctive multi-line implementation copied from this Abseil snapshot. The Brotli routine's chunk loop, 64-bit accumulation, head rotation, and portable fallback are not present in Abseil's `GroupSse2Impl::Match`; Abseil's 16-byte control group and `BitMask` interface are not present in the Brotli routine. The shared intrinsic sequence is the same one Abseil itself presents as the Swiss Tables lookup operation, but that sequence alone does not establish source-code copying.

## Evidence classification and limits

**Confirmed**

- Brotli's introduction commit names Swiss Tables as a similarity reference.
- The fixed Brotli function and the pinned Abseil function share the same core SIMD fingerprint-match operation.
- The two functions have materially different surrounding data structures, iteration, result assembly, and fallback behavior in the inspected sources.
- The compared Abseil file and tag LICENSE carry Apache-2.0 text.

**Not established**

- Whether any implementation expression was copied or adapted from a particular Abseil revision. The reviewed sources show the common intrinsic pattern and substantial functional differences, but this is not an exhaustive code-clone search over every Abseil history/revision or other possible source.
- Whether any relationship changes the licensing scope of the Brotli file or archive. No legal conclusion or SPDX expression is assigned here.
- The provenance of the three large Brotli table arrays, the older `context.c` license-header history, or whole-component NOTICE/DSO-retention scope. Those are separate open items.

## References

1. Google Brotli [`bb809ac` introduction diff](https://github.com/google/brotli/commit/bb809ac908a4b42772eaf4f5e9fb66ca7886a6c9).
2. Google Brotli [`matching_tag_mask.h` at v1.2.1](https://github.com/google/brotli/blob/db24a98aed38a16de78cc05ca15cdd8dc2a0d92d/c/enc/matching_tag_mask.h).
3. Abseil `abseil-cpp` [`raw_hash_set.h` at 20240116.3](https://github.com/abseil/abseil-cpp/blob/20240116.3/absl/container/internal/raw_hash_set.h) and [`LICENSE`](https://github.com/abseil/abseil-cpp/blob/20240116.3/LICENSE).
4. Abseil [Swiss Tables Design Notes, Metadata Lookup](https://abseil.io/about/design/swisstables#metadata-lookup).

Method: compared the fixed Node archive member, the pinned Brotli upstream file, the original Brotli introduction diff, and the raw Abseil source at a fixed official tag. No build, test, device, ADB, emulator, Host, LAN, Keychain/Keystore, or shared repository change was made.
