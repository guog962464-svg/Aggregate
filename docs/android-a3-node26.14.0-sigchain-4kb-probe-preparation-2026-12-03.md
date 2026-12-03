# Node v26.14.0 SIGSEGV/SIGBUS 4 KB probe: preparation and result

Date: 2026-12-03

## Scope

This record covers offline preparation and one controlled run of an isolated, one-shot Android probe for the exact Node v26.14.0 static-link candidate. The run measured `SIGSEGV`/`SIGBUS` handlers and `libsigchain` around `node::Start`, then exercised one synchronous protection fault on an LGE AN10 with 4 KB pages. It is isolated from the Flutter product app and does not enable local Node/npm/CLI in the product.

## Candidate identity and source mapping

- Node source archive SHA-256: `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- Android signal-wrapper patch: `tool/android/patches/node-26-android-disable-wasm-signal-wrapper.patch`, SHA-256 `904cbb593f09bbfede4692ce4d5f41e8652c0691942d10f155339caf9e083024`.
- Patched `src/node.cc` SHA-256: `9ac0f85514cd219a6ed1ff0c314de59bc49255a49ab75e1a78842d6ab0346b89`.
- The committed static-link object inventory maps that source hash to `node.o` SHA-256 `03201f6506848f164ee88be615c151a24c9966139ecb2a5a8d0c59b4afcf8551`; the archive member payload equals the recorded object bytes ([inventory row 786](android-a3-node26.14.0-static-link-objects.jsonl), matching [compile row 787](android-a3-node26.14.0-compile-commands.jsonl)).
- `llvm-nm -C --defined-only libnode_base.a` returned no `TrapWebAssemblyOrContinue` symbol. This checks that named symbol only; it is not evidence that all signal handling or synchronous faults work on Android.

## Isolated APK

The temporary Gradle project was built offline with `nice -n 19 ./gradlew --offline :nodeprobe:assembleDebug`; Gradle reported `BUILD SUCCESSFUL`. The initial Debug APK (`06dfb2236b598e78bfd16b77b29f5b9da3f76185afe2824cffba89350d44b2f1`) and first revised APK (`752aa4ec6a33d23cb429bec07198965839e0333e1c91b3ea6d0aaefa6efdfbd4`) were never installed or launched. The final APK at `/private/tmp/aggregate-node26.14.0-sigchain-2026-12-03/nodeprobe/build/outputs/apk/debug/nodeprobe-debug.apk` is SHA-256 `75d5440d2990bf8e7df215782a9d934325e5dbeff681a9bb8820ec49e13615a5` (33,846,163 bytes). Package id is `io.github.guog962464.aggregate.nodeprobe`, minSdk 24, targetSdk 36; APK v2 Debug signature verification passed. This final APK was installed and launched once for the 4 KB measurement below.

| Packaged native input | SHA-256 | PT_LOAD alignment |
| --- | --- | --- |
| `libaggregate_node_probe.so` | `00a0c56908da3645a3f142d0573dc9f3c10246571f647ac790e02c727d467ae3` | all `0x4000` |
| `libnode.so` | `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5` | all `0x4000` |
| `libc++_shared.so` | `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f` | all `0x4000` |
| `assets/a4-boundary-native-addon.node` | `c55325850c4cbd9c220c621f04d7dd008723210d67d6316a7328361c690dd9ac` | all `0x4000` |

`zipalign -c -P 16 4 <APK>` exited 0. The APK stores its native `.so` entries compressed through legacy extraction packaging, so that result is not evidence of in-place 16 KB ZIP alignment. The Node DSO hash is the same stripped candidate already used in the recorded 4 KB Node 26.14.0 smoke.

## Probe and runner

The JNI shim records the `SIGSEGV` and `SIGBUS` handler addresses/flags before and after `node::Start`. The fixed N-API addon records the current handlers, module offsets, process id, and whether `/proc/self/maps` contains `libsigchain`; it then attempts one write to a `PROT_NONE` page. The corrected addon records `sync-fault-armed` only after `mmap` and `mprotect(PROT_NONE)` succeed, and includes the process id and exact target address in that record. An app-private marker prevents repeating the deliberate fault within one installation.

The reproducible addon source and NDK build helper are [android_node26_sigchain_probe_addon.c](../app/tool/android_node26_sigchain_probe_addon.c) and [prepare_android_node26_sigchain_addon.sh](../app/tool/prepare_android_node26_sigchain_addon.sh). The helper uses the pinned Node 26.14.0 headers and candidate `libnode.so` with NDK r30. The C source SHA-256 is `55da8f245cec462f9c8691210219a0774a0549f757365cf370bce5526331683c`; the helper SHA-256 is `bb25da99e8f6d5d063f1ac718069239d4a22a2c65bf537c98211fc51a783e9b5`. The packaged addon asset SHA-256 is `c55325850c4cbd9c220c621f04d7dd008723210d67d6316a7328361c690dd9ac`. If either the pre-fault snapshot or armed-address record cannot be persisted, the addon skips the deliberate write instead of risking an unrecorded crash.

The guarded runner is [run_android_node26_sigchain_probe.py](../app/tool/run_android_node26_sigchain_probe.py), SHA-256 `08994c315423a0d0ebc2de37ba8568a6e45c97cd5cfa48c23ba40f70360f307b`. `PASS` requires a successful fault-arm record, a complete pre-fault signal snapshot, and crash evidence for the same package and process with `SIGSEGV`/`SEGV_ACCERR` at the exact armed address. A setup `skipped-*` event or missing matching crash evidence is `INCONCLUSIVE`; a different fatal signal or a `PROT_NONE` write that returns is `FAIL`. Exit codes are 0/1/2 for PASS/FAIL-or-error/INCONCLUSIVE-or-not-run. The final offline classifier and cleanup suite passed 9/9; Python compilation, builder `bash -n`, and documentation `git diff --check` passed. A fake-ADB refusal check confirmed the runner returns 2 without invoking ADB when `ALLOW_DEVICE_TEST` is absent.

After guarded preflight, the runner pins commands to the expected serial, captures the probe's files and structured crash facts, and attempts `force-stop` and `uninstall` independently. The current revision also polls for delayed debuggerd crash evidence, recognizes the Android 15 epoch/tombstone format, and confirms package absence with `pm list packages`. It does not send HOME or other input events; cleanup failures are reported. A guarded device rerun after these parser/cleanup fixes was performed once on 2026-12-04 and returned `PASS`; details follow.

## Result and remaining gates

The first guarded run used device `AEMN022427001360` (LGE AN10/HNLGE, Android 15/API 35, arm64, `PAGE_SIZE=4096`), with HONOR Launcher in the foreground and the probe package absent at preflight. It installed and launched the final APK once. PID 6042 reported `libsigchainMapped=1`; the shim's pre-`node::Start` and addon's Node-running SIGSEGV handler were both `0x7661a4db14` with flags `402655236`, and both SIGBUS observations were `0x763a0da878` with flags `4`. The addon armed a `SIGSEGV`/`SEGV_ACCERR` write at `0x765f23f000`. A later read-only Android 15 crash-buffer capture matched the same package and PID, signal 11, `SEGV_ACCERR`, and that exact address. This supports a PASS for observing the intended controlled synchronous 4 KB protection fault in this isolated candidate; it does not establish general Node/npm compatibility or non-crashing workload behavior.

The first runner invocation itself ended `ERROR` with measurement `INCONCLUSIVE`: its early crash-buffer sample did not yet include process-identifying evidence, and its package-path cleanup check treated the expected absent-package response as an error even though force-stop and uninstall succeeded. The subsequent read-only capture and package-list check were classified separately in `/private/tmp/aggregate-node26.14.0-sigchain-2026-12-03/device-run-final/posthoc-classification.json`, which binds the classification to the original `summary.json` SHA-256 `0add596dcca7a9fdea96d8d18b0893b6591e9e03a162fd8aa05db17dd3ef49a4`; raw crash logs were not retained. No second installation or launch followed this first attempt before its post-hoc classification. Read-only post-check found the exact package absent and HONOR Launcher foreground; no HOME or touch input was sent.

On 2026-12-04, the fixed runner was invoked once with `ALLOW_DEVICE_TEST=1`, the same final APK SHA-256 `75d5440d2990bf8e7df215782a9d934325e5dbeff681a9bb8820ec49e13615a5`, and `--timeout-seconds 30`. On the LGE AN10/HNLGE running Android 15/API 35 with `PAGE_SIZE=4096`, it returned exit code 0 and `PASS`. PID 16925 recorded `libsigchainMapped=1`; the SIGSEGV address/flags remained `0x7661a4db14`/`402655236` and SIGBUS remained `0x763a0da878`/`4` between the JNI-before-Node and Node-running snapshots. The addon armed `SIGSEGV`/`SEGV_ACCERR` at `0x765f23f000`, and the crash buffer matched that package process, PID, signal, code, and address. The runner's cleanup force-stopped and uninstalled the probe successfully, reported the package absent, and read HONOR Launcher as the post-run foreground; it sent no input event. The summary is `/private/tmp/aggregate-node26.14.0-sigchain-2026-12-04/final-run/summary.json`, SHA-256 `12efd60a17c723921cdaafd25a961aa0294f14fb27a971588d3ccf2191d0c087`.

Neither run used a 16 KB device. The 2026-12-04 PASS confirms one controlled fault observation in this isolated candidate and validates the current runner's result classification/cleanup; it does not establish general Node/npm compatibility, all signal-handler behavior, or non-crashing workload behavior. Node/npm compatibility, original-source build attestation, SPDX/license/NOTICE review, product integration/signing, and A3.6/A4.7 acceptance remain open. The APK's native `.so` entries use DEFLATE compression (ZIP method 8); `zipalign -c -P 16 4` exited 0 but does not establish in-place ZIP alignment for these compressed entries. No Keychain, Host, LAN, production identity, Android Keystore, or Flutter product code was accessed or changed.
