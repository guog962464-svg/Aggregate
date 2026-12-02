# Node v26.14.0 SIGSEGV/SIGBUS 4 KB probe preparation

Date: 2026-12-03

## Scope

This record covers offline preparation of a one-shot Android probe for the exact Node v26.14.0 static-link candidate. It does not report a device runtime result. The probe is intended to observe the candidate's `SIGSEGV`/`SIGBUS` handlers and `libsigchain` mapping around `node::Start`, then exercise one synchronous protection fault. It is isolated from the Flutter product app and does not enable local Node/npm/CLI in the product.

## Candidate identity and source mapping

- Node source archive SHA-256: `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`.
- Android signal-wrapper patch: `tool/android/patches/node-26-android-disable-wasm-signal-wrapper.patch`, SHA-256 `904cbb593f09bbfede4692ce4d5f41e8652c0691942d10f155339caf9e083024`.
- Patched `src/node.cc` SHA-256: `9ac0f85514cd219a6ed1ff0c314de59bc49255a49ab75e1a78842d6ab0346b89`.
- The committed static-link object inventory maps that source hash to `node.o` SHA-256 `03201f6506848f164ee88be615c151a24c9966139ecb2a5a8d0c59b4afcf8551`; the archive member payload equals the recorded object bytes ([inventory row 786](android-a3-node26.14.0-static-link-objects.jsonl), matching [compile row 787](android-a3-node26.14.0-compile-commands.jsonl)).
- `llvm-nm -C --defined-only libnode_base.a` returned no `TrapWebAssemblyOrContinue` symbol. This checks that named symbol only; it is not evidence that all signal handling or synchronous faults work on Android.

## Isolated APK

The temporary Gradle project was built offline with `nice -n 19 ./gradlew --offline :nodeprobe:assembleDebug`; Gradle reported `BUILD SUCCESSFUL`. The final Debug APK is `/private/tmp/aggregate-node26.14.0-sigchain-2026-12-03/nodeprobe/build/outputs/apk/debug/nodeprobe-debug.apk`, SHA-256 `06dfb2236b598e78bfd16b77b29f5b9da3f76185afe2824cffba89350d44b2f1` (33,846,163 bytes). Package id is `io.github.guog962464.aggregate.nodeprobe`, minSdk 24, targetSdk 36; APK v2 Debug signature verification passed.

| Packaged native input | SHA-256 | PT_LOAD alignment |
| --- | --- | --- |
| `libaggregate_node_probe.so` | `00a0c56908da3645a3f142d0573dc9f3c10246571f647ac790e02c727d467ae3` | all `0x4000` |
| `libnode.so` | `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5` | all `0x4000` |
| `libc++_shared.so` | `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f` | all `0x4000` |
| `a4-boundary-native-addon.node` | `6a966146a9f3d770dfe26c890ac0b13ac3104d0062ff621b8c8c90e9694eddf9` | all `0x4000` |

`zipalign -c -P 16 4` exited 0. The APK stores its native `.so` entries compressed through legacy extraction packaging, so that result is not evidence of in-place 16 KB ZIP alignment. The Node DSO hash is the same stripped candidate already used in the recorded 4 KB Node 26.14.0 smoke; this report does not claim the new signal probe ran.

## Probe and runner

The JNI shim records the `SIGSEGV` and `SIGBUS` handler addresses/flags before and after `node::Start`. The fixed N-API addon records the current handlers, module offsets, process id, and whether `/proc/self/maps` contains `libsigchain`; it then attempts one write to a `PROT_NONE` page. An app-private marker prevents repeating the deliberate fault within one installation.

Runner: `/private/tmp/aggregate-node26.14.0-sigchain-2026-12-03/verify_sigchain_once.py`, SHA-256 `3748a55a6801742ff588c758b940a710292fa8843176f2ce106018628328dfcb`. `python3 -m py_compile` passed. Without `ALLOW_DEVICE_TEST=1`, the runner refused before issuing any ADB command (exit 2). Its guarded path checks the expected single LGE device, that the probe is not installed, HONOR Launcher is foreground, and Android reports 4096-byte pages; it then installs and launches once, returns the device to Home shortly afterward, collects logs/crash artifacts, force-stops and uninstalls the probe, and leaves the product app installed. These are planned runner actions, not actions performed in this preparation.

## Result and remaining gates

No installation, launch, input event, or other ADB mutation was performed for this probe. At preparation time the device run was left pending because the same handset was reserved for the user's manual A7.6 split-screen operation; recheck device ownership before running the guarded script.

The expected measurement remains unverified: there is no result yet for handler changes, `libsigchain` presence, or the synchronous fault. This is not a 16 KB device test and does not close Node/npm compatibility, original-source build attestation, SPDX/license/NOTICE review, product integration/signing, or A3.6/A4.7 acceptance. Existing 4 KB Node startup/API results are separate evidence and do not imply this signal-chain result. No Keychain, Host, LAN, production identity, or Flutter product code was accessed or changed.
