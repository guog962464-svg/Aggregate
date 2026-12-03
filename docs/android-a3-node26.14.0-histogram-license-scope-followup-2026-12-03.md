# Node 26.14.0 HdrHistogram source-scope follow-up

Date: 2026-12-03. Scope: the HdrHistogram C component associated with `libhistogram.a` in the fixed Node v26.14.0 arm64/API 24 candidate. This narrows source/object attribution; it does not choose a license option or give legal advice.

## Inputs and mapping

- Fixed Node source archive `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz`, SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- `libhistogram.a` is recorded with SHA-256 `ef36e2bc129c8e122aab03c3a8624be911fc2670251c8164e55aace48d36891b`, size 1,506 bytes, one member `hdr_histogram.o`, and three link-map output-section rows. The committed static-link inventory says the member payload equals the listed object bytes; this pass did not independently extract the archive.
- The static-link object sidecar and compile-input inventory each contain exactly one histogram row and agree on object path/hash and source path/hash. Source `deps/histogram/src/hdr_histogram.c` SHA-256 `625d32b7c803a2dfa266346285adf4df7f01095e5c0989a38de0f323f116b083` matches the Node tar member and extracted candidate file. Its object SHA-256 is `1c0a4372043adfc6677f5d0b410888046a487d07d72b7bbb0fc558ab100164de`.
- The compile row records depfile SHA-256 `f548fd5104cae0c059849dff68e0851f475ed1f9330da3a4d27a0ec45ca4db01`, 65 preprocessor dependencies and dependency-set SHA-256 `16448bac0c7af1c81b3666c743fa786b6a8da56451bfc88c59e21c5c1dbb1940`. The committed dependency table is a path union without per-object header edges, so this does not prove complete header closure.

## License observations and disposition

- `deps/histogram/LICENSE.txt` SHA-256 is `c124afa369aae960fa33f6944c82e161e482f2e998d6f07b37ae2c018f3c6c69`. It describes the code as public domain / CC0 and separately offers use under a BSD license. The direct `hdr_histogram.c` prologue says it was released to the public domain and points to CC0 1.0. This records an offered choice, not the project's legally selected option.
- Retain the existing `CC0-1.0 OR BSD-2-Clause` candidate for the mapped source. Do not treat it as an approved whole-archive expression: per-object header/source closure, the selected distribution option, final NOTICE obligations and legal review remain open. CycloneDX was not changed; A3.6 remains incomplete.
- No build, test, Keychain, device/ADB, Host, LAN or UI operation was performed.
