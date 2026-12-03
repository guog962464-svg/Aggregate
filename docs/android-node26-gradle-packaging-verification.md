# Node 26.14.0 Gradle NodeProbe 打包验证

## 验证范围

在 `/private/tmp/aggregate-node26-gradle-probe-2026-12-02` 建立隔离 Gradle 工程，复制项目的 `:nodeprobe` 与 `:nodebridge` 模块。源代码基线为 `e7a20099210c9858ef67fb275a15fc2cfab4f50b`；其后 `d44d989` 只改动 Android 文档和来源清单，未改这两个模块。

临时工程使用 Gradle 9.3.1、AGP 9.1.0、compileSdk 36、minSdk 24 和 NDK `30.0.16248370`。JNI 编译头文件来自 Node 26.14.0 源码树的 `src`、`deps/v8/include` 和 `deps/uv/include`；导入 Node 26 候选 `libnode.so`，并配套 NDK r30 的 `libc++_shared.so`。临时副本移除了原 NodeBridge `assets`、Node 24 的 vendor headers 和 `libnode_cli.so`，所以产物只验证 JNI/Gradle native packaging，不代表可运行的完整 Node/npm 探针，也不携带旧版本许可证资产。

离线构建命令：

```sh
./gradlew --offline --no-daemon --console=plain :nodeprobe:assembleDebug
```

结果：`BUILD SUCCESSFUL`，56 项任务完成，耗时 14 秒。未安装或启动 APK。

## APK 与 native libraries

- APK：`nodeprobe/build/outputs/apk/debug/nodeprobe-debug.apk`
- APK SHA-256：`3826e00c0988750bddff3a184fcdfc9a9cea2e27d1a0e498453b068b23b26acf`
- 包名 `io.github.guog962464.aggregate.nodeprobe`；minSdk 24、targetSdk 36。
- 只包含 `arm64-v8a` 的 `libaggregate_node_probe.so`、`libnode.so` 和 `libc++_shared.so`。
- APK v2 **debug** 签名验证通过；这不是产品签名验证。

| APK 条目 | 大小 | SHA-256 | ELF `PT_LOAD` 对齐 |
| --- | ---: | --- | --- |
| `lib/arm64-v8a/libaggregate_node_probe.so` | 1,173,616 | `fa43825ff6151bdabb3d42d72913f2dc6ab068624d4e551ffee625b474527449` | 全部 `0x4000` |
| `lib/arm64-v8a/libnode.so` | 87,183,792 | `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5` | 全部 `0x4000` |
| `lib/arm64-v8a/libc++_shared.so` | 1,423,696 | `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f` | 全部 `0x4000` |

`libnode.so` 对 `_ZNSt6__ndk113__hash_memoryEPKvm` 有未定义引用；包内 `libc++_shared.so` 导出该符号。包内 libc++ 的 ELF Build ID `48896bc02543d915439f872cc76d2a751e62fd98` 与 NDK r30 输入文件一致。Node 26 输入 `libnode.so` 的 SHA-256 是 `5400c783147db73b59a2ed392a82d472a8ae36cedaf8f5e3c5751c72d6b692f8`；Gradle strip 后的 APK 版本与此前 package-only Node 26 APK 中的 DSO 字节一致。JNI shim 的 `DT_NEEDED` 包含 `libnode.so`，`libnode.so` 的 `DT_NEEDED` 包含 `libc++_shared.so`。

此探针设置 `useLegacyPackaging = true`，因此三个 `.so` 在 APK 内为压缩条目，安装时会提取到文件系统。Android 官方 16 KB 指南将压缩 native libraries 列为兼容方案，并说明安装时会额外复制到磁盘；本次结果只确认 ELF `PT_LOAD` 对齐，不声称这些压缩条目具有 ZIP 原位 16 KB 对齐，也不把 `zipalign -c` 的零退出码当作该项证据。[Android 16 KB page-size guide](https://developer.android.com/guide/practices/page-sizes)

## 未覆盖项

本次只证明隔离 Debug NodeProbe 的 JNI 编译与 APK 打包。没有执行动态加载、Node 启动、npm/CLI、AAB 或 Release 构建；没有运行 4 KB/16 KB 真机或模拟器测试；没有验证产品签名、运行时许可证闭包或正式发布 APK。Node 26 的完整 A3.6 许可来源核验仍按主 `android` 对话的工作继续。

本节仅描述上述打包产物 `3826e00c…`；后续 4 KB 运行记录使用不同 APK，不能反向扩大原产物的验收范围。

## 2026-12-02 4 KB device runtime smoke follow-up

This follow-up used a distinct APK from the packaging-only artifact above. APK SHA-256: `5cd58831a0f531d9681082657cd16343085aef09c0ef7b17a4dff4129673cdd2`. It contains only `assets/probe.js` (SHA-256 `0776c6ed0c697f3d6fd58f721c4d39e41cf22f63387b9367a91beca4e935c224`) and the three arm64 native libraries. The JNI shim, stripped `libnode.so`, and NDK r30 `libc++_shared.so` have SHA-256 values `fa43825ff6151bdabb3d42d72913f2dc6ab068624d4e551ffee625b474527449`, `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5`, and `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f`, respectively; every packaged `PT_LOAD` alignment is `0x4000`.

On the LGE AN10 (Android 15/API 35, `PAGE_SIZE=4096`), the package was not installed beforehand. The one-time install and launch of `ProbeActivity` used its fixed `a3-fixed` entrypoint, which called `node::Start` with `probe.js`. The app-private result was `{"version":"v26.14.0","file":"ok","network":"network-ok"}`; events recorded `ready` with Node v26.14.0, a successful HTTP request to an ephemeral `127.0.0.1` listener, file write/read, and `A3_NODE_PROBE_READY`. This confirms that this APK's Node 26 DSO and paired r30 C++ runtime loaded and executed this fixed JavaScript smoke on the 4 KB device.

The probe package was force-stopped and uninstalled after the run; its package path is absent, and the previously resumed `com.cbdn.news` activity was again foreground. No Keychain, Host identity, pairing, LAN service, npm install, npm lifecycle script, or CLI executable was used. This does not test the product Flutter/Gradle Release, a general user CLI, full npm compatibility, signal-chain behavior, formal signing, or a physical 16 KB device. The earlier packaging-only APK's “not dynamically loaded” statement applies to that distinct APK only.

## 2026-12-03 Node-API 8 addon package preparation

The isolated project was extended with the existing fixed N-API 8 fixture from `app/android/nodeprobe/fixtures/a4-boundary/addon.c`, plus the fixed `a4-boundary-probe.js`/child assets. The addon was cross-compiled against Node v26.14.0 headers with NDK r30 for Android API 24. Addon SHA-256: `d8e6b12388b61965d53542f5ad27d7cb9c824e340c83de29f148ce5f686aa221`. It is AArch64; all `PT_LOAD` segments align at `0x4000`; `DT_NEEDED` includes `libnode.so`; and the N-API imports (`napi_get_version`, `napi_create_function`, `napi_set_named_property`) are exported by the packaged Node 26 DSO.

The current candidate APK is `/private/tmp/aggregate-node26-gradle-probe-2026-12-02/nodeprobe/build/outputs/apk/debug/nodeprobe-debug.apk`, SHA-256 `017c1b7f71dede9de47ee9a70e1eab18bf534ed361369a68f663fe1f2ae72ca8`. It contains `assets/probe.js`, the fixed boundary script/child/addon assets, and the three arm64 DSOs. Offline `:nodeprobe:assembleDebug` succeeded; this incremental run merged the changed assets and packaged the APK while the CMake JNI target was up to date. APK v2 debug signature verification passed.


At package-preparation time this was only static package and symbol-closure evidence; dynamic addon loading and the expanded worker/async-runtime path were still pending. The subsequent 4 KB run is recorded below. The APK remains a temporary Debug experiment and does not add Node/N-API to the product Release or change ADR 0003. No device, emulator, Keychain, Host, LAN, or UI was accessed while preparing the package.

## 2026-12-03 Node-API addon and expanded runtime on 4 KB device

The prepared APK above (`017c1b7f71dede9de47ee9a70e1eab18bf534ed361369a68f663fe1f2ae72ca8`) was installed once on LGE-AN10, Android 15/API 35, with `getconf PAGE_SIZE=4096`. The `io.github.guog962464.aggregate.nodeprobe` package was absent before installation. The APK's v2 debug signature verified before install. This remains an isolated temporary NodeProbe APK, not the Flutter product or a Release build.

The fixed `a4-boundary` action `native-addon` completed with Node `v26.14.0`, exit code 0, and 318 ms elapsed. The N-API 8-header fixture loaded from app-private storage; its export was a function and `napi_get_version()` returned 10. This is runtime dynamic-loading evidence for this fixed addon and this APK on this 4 KB device.

The expanded fixed `a3-fixed` action then completed with exit code 0 in 421 ms. App-private result and event files recorded Node `v26.14.0`, async file write/read (`file=ok`), loopback HTTP (`network-ok`), a Worker Thread message (`worker-ok`), async crypto (32 random bytes and SHA-256), zlib deflate/inflate round-trip (30 input/restored bytes), and `A3_NODE_PROBE_READY`; Node reported OpenSSL `3.5.9`. The result JSON read back successfully. These are bounded smoke checks of the packaged runtime APIs, not a general Node compatibility suite.

Afterward the probe was force-stopped and uninstalled successfully. `dumpsys activity` showed the prior `io.github.guog962464.aggregate/.MainActivity` task 47418 resumed again; `pm path` returned no path for the probe package. No crash was reported by either probe action. No Keychain, Android Keystore, Host pairing, external LAN service, npm install/lifecycle script, or CLI executable was used. The only network check was the probe's local `127.0.0.1` HTTP request.

This closes only the fixed Node 26 Debug probe's 4 KB dynamic-loading/runtime smoke. It does not establish 16 KB device behavior, product Release integration, general Node/npm/CLI support, production signing, release provenance, or A3.6 license closure. The Android product's accepted ADR 0003 boundary remains unchanged.

## 2026-12-03 Node 26 npm and JSON5 CLI on 4 KB device

The isolated NodeProbe project was extended with the checked-in npm 12.2.2 and JSON5 2.2.3 A4 assets. The first APK omitted `libnode_cli.so`; `NodeProbeService.ensureNodeCommandAliases()` rejected it before any npm action ran. That attempt is not runtime evidence. I then compiled the existing `app/android/nodeprobe/native/node_launcher.cpp` against the Node 26.14.0 headers, the candidate `libnode.so`, and NDK r30, and rebuilt the isolated APK offline. The launcher uses `$ORIGIN` RUNPATH and has three `PT_LOAD` segments aligned to `0x4000`.

The final Debug APK is 37,332,951 bytes, SHA-256 `eff811bbd5162eca0271a1c91eb8ddedfe2297604620dde12af658730f73a53c`. `:nodeprobe:assembleDebug` succeeded; APK v2 debug-signature verification passed. It contains the arm64 JNI shim, `libnode.so`, NDK r30 `libc++_shared.so`, `libnode_cli.so`, the pinned npm assets, and JSON5 source/bin assets. Each of the four native libraries has all `PT_LOAD` alignments at `0x4000`; the native ZIP entries are compressed due to legacy packaging, so this does not claim ZIP in-place 16 KB alignment.

| APK DSO | Bytes | SHA-256 | `PT_LOAD` alignment |
| --- | ---: | --- | --- |
| `libaggregate_node_probe.so` | 1,179,368 | `454c5a37ccc4a0e70cd5156385d9f6d64ab9fa013f8d0d159e480c671a02b747` | all `0x4000` |
| `libc++_shared.so` | 1,423,696 | `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f` | all `0x4000` |
| `libnode.so` | 87,183,792 | `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5` | all `0x4000` |
| `libnode_cli.so` | 4,704 | `184bd23294e5af4b27fa16a5756ad8b7c797bc39f02734ac5f2b1c5e4d88578a` | all `0x4000` |

On LGE AN10 / Android 15 / API 35 with `PAGE_SIZE=4096`, the isolated package was absent before install. Node v26.14.0 ran npm 12.2.2 `version` successfully, then the fixed `install` action fetched `supports-color@7.2.0` and `has-flag@4.0.0` from registry.npmjs.org. npm exited 0; the app-private lock entries contained registry URLs and SHA-512 integrity values, and the installed package loaded from the workspace. That registry action uses `--ignore-scripts`. A separate offline `script-allowed` action installed the APK's prepacked `aggregate-a4-install-script-fixture@1.0.0` with its exact `--allow-scripts=file:<fixture>` entry. Its lifecycle script ran `spawnSync('node', ['--version'])`; the marker recorded Node `v26.14.0`, child status 0, and signal `null`. The JSON5 2.2.3 bin's fixed `--version` invocation exited 0, wrote `2.2.3\n`, and emitted a `ready` event with Node v26.14.0.

The probe was force-stopped and uninstalled after both runs; the package was absent afterward and Aggregate's prior `MainActivity` was restored to the foreground. The verification did not clear logcat, touch product data, access Keychain/Android Keystore, start a Host, or pair a device. This is one fixed registry install, one exact local allowlisted lifecycle fixture, and one JSON5 CLI command in a temporary Debug probe. It does not establish arbitrary package/lifecycle/CLI compatibility, product Flutter integration, Release signing, source/legal closure, or physical 16 KB runtime behavior; ADR 0003 and the A3.6/A4 release gates remain unchanged.
