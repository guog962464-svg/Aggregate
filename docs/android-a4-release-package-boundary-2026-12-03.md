# Android A4.7 product Release packaging boundary

**Date:** 2026-12-03 (Asia/Shanghai)
**Scope:** Offline packaging verification of the ordinary Android product Release variant.

The build started from repository HEAD `1ee58e54fb92484d6a95d04132ffb5dd27dd6569`. The worktree also contained pre-existing uncommitted changes, including the root `pubspec.lock`; none were staged in the report commit. This run does not establish clean-checkout dependency reproducibility.

## Result

`./gradlew :app:assembleRelease --offline --console=plain` completed successfully in 37 seconds. The produced artifact is `app/build/app/outputs/apk/release/app-release-unsigned.apk`, SHA-256 `26084aa285f0ed7461460793d7287373e2c43e8345eef81bb8c88729c0317496`. It reports package `io.github.guog962464.aggregate`, version `0.3.7` / code `8`, min SDK 24, target SDK 36, and compile SDK 36.

The ordinary Release dependency report contains no `nodebridge` or `libnode` entry. The APK contains seven arm64 shared libraries (`libapp.so`, `libbarhopper_v3.so`, `libdartjni.so`, `libflutter.so`, `libflutter_pty2.so`, `libimage_processing_util_jni.so`, and `libsurface_util_jni.so`); it contains no `libnode.so`, `libnode_cli.so`, `libc++_shared.so`, or NodeProbe assets. This matches the Gradle boundary: the `nodebridge` project is included only when `a3Probe=true`, and the app adds it to `debugImplementation` only.

To check the conditional boundary, the dependency report was repeated with `-Pa3Probe=true`: `debugRuntimeClasspath` contains `project :nodebridge`, while `releaseRuntimeClasspath` still has no NodeBridge/Node entry. A second `:app:assembleRelease -Pa3Probe=true --offline` build completed successfully in 10 seconds; the unsigned APK SHA-256 remained unchanged and its ZIP still contains no Node/NodeProbe files.

All seven packaged arm64 DSOs passed static ELF checks: each `PT_LOAD` alignment is `0x4000` or `0x10000`, so every value is at least 16 KB and a multiple of 16 KB. All native-library ZIP entries are stored, and `zipalign -c -P 16 4 app-release-unsigned.apk` exited 0.

## Limits

This output is deliberately unsigned. `apksigner verify` reports that it does not verify because the APK has no signature manifest; no production signing key was accessed. The artifact was not installed or run. These checks prove package contents, ZIP alignment, and ELF load alignment only. They do not prove 16 KB-device behavior, production signing, Node 26 product integration, license closure, or a publishable release. The Node 26 runtime remains a separate Debug-only experiment; product npm/CLI continues to follow [ADR 0003](decisions/0003-android-local-execution.md).

No device, emulator, Keychain, Host, LAN, or UI was accessed for this verification.
