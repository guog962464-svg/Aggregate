# Node 26.14.0 cross-root SPDX header intersection

This follow-up intersects the 429 distinct vendor-root paths from the [full-target depfile scan](android-a3-node26.14.0-full-target-depfile-cross-root-audit-2026-12-03.md) with the existing SPDX marker observations over the 8,760 compile inputs.

## Findings

- Fifteen cross-root header paths contain literal SPDX marker lines, and all 15 SHA-256 values match the cross-root report, compile-input inventory and fixed source tree.
- Five headers under `deps/cares/include` carry MIT marker lines in Node core object's compile depfiles.
- Four V8 object depfiles reference eleven Highway headers; ten of those headers contain SPDX markers. Seven show an Apache-2.0 marker; three show both Apache-2.0 and BSD-3-Clause marker lines: [`arm_neon-inl.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/highway/src/hwy/ops/arm_neon-inl.h), [`generic_ops-inl.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/highway/src/hwy/ops/generic_ops-inl.h), and [`set_macros-inl.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/v8/third_party/highway/src/hwy/ops/set_macros-inl.h). The [c-ares `ares.h`](https://github.com/nodejs/node/blob/v26.14.0/deps/cares/include/ares.h) is one of the headers with a MIT marker.
- Machine-readable paths, marker lines, source hashes and consuming-to-vendor component edges are in [the intersection JSON](android-a3-node26.14.0-cross-root-spdx-header-intersection-2026-12-03.json), SHA-256 `8d4f753a8bff1fc916cd8da0b5e0ca5218bfee036b0040921002bbdd3bb0323a`.

## Limits

These are literal header markers on compile-input paths. Multiple marker lines are not interpreted as AND/OR and do not establish an expression for an object or archive. A depfile does not prove inline-code copying or final DSO retention. Highway/c-ares full source scope, NOTICE applicability, legal review and the A3.6 release gates remain open; the CycloneDX BOM was not changed.
