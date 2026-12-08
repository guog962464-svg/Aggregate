# A5/A7 targeted automation acceptance (2026-12-03)

## Results

- **Pairing, WSS, authorization, setup and runtime RPC:** 15 test files, 125/125 tests passed with `flutter test --no-pub` from `app/`:
  - `android_host_pairing_client_test.dart`
  - `android_host_socket_connector_test.dart`
  - `android_host_discovery_test.dart`
  - `android_host_setup_wss_e2e_test.dart`
  - `android_runtime_port_test.dart`
  - `host_pairing_authority_test.dart`
  - `host_setup_rpc_dispatcher_test.dart`
  - `host_runtime_rpc_dispatcher_test.dart`
  - `host_setup_coordinator_test.dart`
  - `host_tls_identity_test.dart`
  - `host_wss_transport_test.dart`
  - `host_rpc_protocol_test.dart`
  - `connection_setup_dialog_test.dart`
  - `connection_setup_runtime_test.dart`
  - `connection_setup_target_test.dart`
- **Saved Host panel:** `android_host_settings_panel_test.dart`, 5/5 tests passed. This includes a real `AndroidRuntimeStore` backed by a temporary directory and Widget hydration; all network and identity providers are fakes.
- **A7 recovery mapping:** the `invalid token, offline Host, and unavailable Node show recovery` Widget case passed, 1/1. `connection_diagnostic_test.dart` passed, 1/1.
- **A7 short-pane layout:** `android_workspace_short_pane_test.dart`, 3/3 passed at commit `0dbc6828348537d241821c21cefd9e6ef6a6a173`; `dart analyze test/android_workspace_short_pane_test.dart` reported no issues. It covers the CLI empty action scrolling into view, the HTTP-only empty action scrolling into view and dispatching `mcpHttp`, and the 1653px HTTP-only pane showing only the beginning of the empty-state message from offset zero. Every case simulates a 24dp top `viewPadding`, 64dp AppBar and 80dp NavigationBar at DPR 2.976. The 24dp value approximates an Android status bar; the actual MagicOS Flutter inset was not read from the device, so this remains a Widget simulation, not a device-equivalent viewport. The taller-pane case does not assert that the full message or button fits.
- Total across the serial reruns: 135 tests passed. The preceding 132-test set was rerun from commit `d22bd04`; none of those test files changed in `2570662` or `0dbc682`, which add only A7 short-pane test/documentation changes.
- **Static analysis:** `dart analyze` on the same 18 A5/A7 test files and 13 Android/Host runtime, WSS, pairing, RPC and settings-panel implementation files reported `No issues found!` in both runs.

The parallel launch of the last three Widget checks initially raced over Flutter's shared `build/native_assets` manifest and two commands exited before test discovery. Running those checks serially succeeded without cleaning or modifying the generated build directory. During the later short-pane refinement, an initial assertion that the whole HTTP-only message fit inside the 1653px viewport failed; the test was narrowed to the observed condition that the message starts entering the viewport. The final three-case file passes, and neither its test nor the screenshots claim that the full message/button fits at that height.

The two archived 1312×1417 crops show different scroll positions: the empty-state frame has the workspace title/search area scrolled out and filter chips partly clipped, while the restored frame shows the title, search field and filters. This supports the inference that the empty-state capture was already scrolled; it does not establish what action changed the offset. Do not attribute the screenshot difference to divider resize alone.

## Verification boundary

The tests exercise Dart protocol, authorization, persistence, setup, reconnect and error-state behavior with fixture identities, in-memory state, temporary files, a sandbox setup port, and local loopback WSS. They do not invoke macOS Keychain or a physical Android Keystore. The offline/invalid-token/Node-missing Widget case injects `RunEvent.failed` from a fake runtime; the saved Host connection tests do not connect to a production Host.

These results strengthen local A5/A7 regression coverage. They do not satisfy A5.4/A5.5 production Host pairing and business RPC acceptance, or A7.6's device content-scroll confirmation and production Host error walkthrough/screenshots. The current broad regression below excludes dedicated accessibility/semantics/contrast files and explicitly named accessibility, semantics, contrast, and touch-target cases embedded in other files.

An exploratory unrestricted run used an incomplete file filter and included `accessibility_test.dart`, `workspace_search_semantics_test.dart`, and `macos_dynamic_backdrop_text_contrast_test.dart`, outside the user's requested test scope. It executed 397 cases: 396 passed and the macOS glass-button contrast assertion measured 4.002652 against its 4.5 threshold. This exploratory run is excluded from Android acceptance. No source or test was changed in response to that macOS result.

No emulator, device/ADB, Keychain, production Host, or LAN service was used for these runs.

## 2026-12-03 A7.6 HTTP and WSS error-fixture coverage

| Evidence | What the fixture verifies | Boundary |
| --- | --- | --- |
| `mac_runtime_test.dart:821-856` — `HTTP auth failures give safe repair steps` | A loopback HTTP server returns 401 and 403 during `addConnection`/`refreshConnection`; the runtime reports unavailable with authentication/permission diagnostics and does not expose the test token. A 200 response with a non-MCP body is reported as protocol-incompatible. | Connection setup/refresh over HTTP; not an already-connected Host WSS `run.invoke`. |
| `android_http_runtime_test.dart:481-505` | A loopback HTTP 401 makes `testConnectionSetup` non-saveable, gives an authentication diagnostic, and redacts the token; the enclosing test confirms no connection/credential record is persisted. | Android HTTP setup probe; not production Host or post-connection WSS invocation. |
| `connection_setup_runtime_test.dart:164-187` | A Mac HTTP draft probe sends its temporary Bearer token, reports 401 as authentication failure, redacts the token, and does not persist a failed draft. | Draft setup probe only; not a saved connection's later RPC. |
| `capability_run_page_test.dart:511-553` — `invalid token, offline Host, and unavailable Node show recovery` | A fake runtime emits `authenticationRequired`, `connectionFailed`, or `executableMissing`; the Widget verifies recovery text and no framework exception. | Direct event injection tests UI wording; it does not establish how a real HTTP/WSS/Host error is mapped into those events. |

The current runtime paths preserve the distinction between a request known not to have been dispatched and a call whose result may be unknown. `AndroidRuntimePort` reports an unconnected Host before `run.invoke` as `connectionFailed`; after dispatch, a missing response or transport interruption can be `outcomeUnknown`. Its MCP `result.isError` path is `protocolError`. Mac `MacRuntime._runMcp` likewise maps `result.isError` to `protocolError`, while timeout or an exception from `callTool` becomes `outcomeUnknown`; connection diagnostics may be refreshed separately. These paths do not make the Widget's directly injected `authenticationRequired` event proof of real call-time 401 handling.

Therefore the existing fixtures should be counted as HTTP setup/refresh authentication evidence and recovery-copy coverage. They do not close A7.6's production WSS `run.invoke` error walkthrough, real Host offline/Node-unavailable end-to-end scenarios, or required device screenshots. Post-dispatch failures must retain the unknown-result safety boundary unless an explicit response proves otherwise.

## 2026-12-03 loopback WSS RuntimePort failure fixture

- **Baseline:** isolated worktree at `f97de151f622b68c735a965f61262d1504a213da`; the committed root `pubspec.lock` SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` after `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile`.
- **Coverage:** `../app/test/android_host_setup_wss_e2e_test.dart` now routes local paired WSS traffic through the production `HostRuntimeRpcDispatcher`, `AndroidHostManager`, and `AndroidRuntimePort`. New cases verify that a denied external-write grant returns `permissionDenied` without invoking the Host runtime; a Node-unavailable `run.event` from a deterministic fake runtime arrives as `executableMissing`; and an actual loopback WSS disconnect is rejected by the Android preflight before `run.invoke` reaches the Host runtime.
- **Result:** `nice -n 19 flutter test --no-pub test/android_host_setup_wss_e2e_test.dart --reporter expanded` passed 7/7. `dart format --set-exit-if-changed test/android_host_setup_wss_e2e_test.dart`, `dart analyze test/android_host_setup_wss_e2e_test.dart`, and `git diff --check` passed.
- **Boundary:** the fixture uses test TLS material, a fake Android identity/signature, temporary files, and an in-memory fake Host runtime. It does not execute `Process.start`, a real Node CLI, macOS Keychain, Android Keystore, a production Mac Host, or a physical device, and it produces no device screenshots. Grant denial is not an invalid-token test. Production Host invalid-token/offline/Node-unavailable walkthroughs and screenshots remain open; A5.4/A5.5 and A7.6 are not closed.

## 2026-12-03 A7.6 loopback expired-session response

- **Coverage:** the Android/Host WSS fixture now advances a synthetic Host clock beyond the session idle timeout and checks that the expired-session RPC error reaches `AndroidRuntimePort` as an authentication-recovery failure without invoking the Host runtime. The fixture exposed that authentication ran before the Host decoded the signed RPC request ID, so the Host returned an uncorrelated error and Android waited for timeout. `HostRpcCodec.correlationIdForUnauthenticatedPayload` now extracts only a bounded, validated JSON-RPC ID for error correlation; request decoding, authentication, authorization, and dispatch remain in their existing order. The Android manager also retains explicit authentication/protocol/outcome-unknown status when the corresponding socket closes, while still scheduling reconnect.
- **Result:** from `app/`, `nice -n 19 flutter test --no-pub test/android_host_setup_wss_e2e_test.dart test/host_rpc_protocol_test.dart test/host_wss_transport_test.dart test/android_runtime_port_test.dart --reporter expanded` passed 44/44. `host_rpc_protocol_test.dart` also checks that correlation extraction rejects duplicate IDs, invalid ID syntax and unsupported JSON-RPC versions. `dart analyze` on the four test files and three changed implementation files reported no issues; `dart format --set-exit-if-changed` and `git diff --check` passed. Dependency restoration with `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` succeeded; root `pubspec.lock` remained SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`.
- **Boundary:** this is a synthetic idle-expiration case over loopback TLS/WSS with the fixture identity/signature and in-memory Host runtime. It does not test a malformed/invalid device token, production Host, Android Keystore, macOS Keychain, real Node, device UI or screenshots. A7.6 production invalid-token/offline/Node-unavailable matrix and A5.4/A5.5 business flows remain open.

## 2026-12-03 A7.6 invalid WSS signature and concurrent close

- **Coverage:** the loopback fixture now corrupts the Android test signer's RPC signature after pairing. The Host returns the additive `authenticationRequired` RPC error (`-32016`) and closes the socket; Android maps it to `AndroidHostStatus.authenticationInvalid` and `RuntimeErrorCode.authenticationRequired`, with no Host runtime invocation. A grant-denial response remains `unauthorized` (`-32002`) and maps to `permissionDenied`.
- **Concurrent close:** two pending Host RPCs against an expired session verify that at least one correlated `expiredSession` response reaches the client and that the other pending `transportClosed` result does not downgrade the stored authentication diagnostic. The manager's existing `onDone` and no-open-session paths use the same status-preservation rule. The parallel runtime invocation safety rule is unchanged: an unanswered side-effect request after dispatch remains `outcomeUnknown`. The e2e file also retains its separate abrupt TCP drop test for automatic reconnect scheduling; the concurrent expiry case disables retries so it can assert the retained status deterministically.
- **Result:** from `app/`, `nice -n 19 flutter test --no-pub test/android_host_setup_wss_e2e_test.dart test/host_rpc_protocol_test.dart test/host_wss_transport_test.dart test/android_runtime_port_test.dart --reporter expanded` passed 45/45. `dart analyze` on four implementation and four test files reported no issues; `dart format --set-exit-if-changed` and `git diff --check` passed. The committed root lock SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`.
- **Boundary:** the invalid signature is synthetic test material over local TLS/WSS, not a production token or production Host. No real Android Keystore/macOS Keychain, Node CLI, phone UI or screenshot is exercised. A7.6 production invalid-token/offline/Node-unavailable walkthroughs and screenshots, plus A5.4/A5.5 production business flows, remain open.

## 2026-12-03 A7.6 expired-session automatic reconnect

- **Coverage:** the loopback TLS/WSS fixture pairs a fake Android identity, advances the Host idle clock beyond the session timeout, and observes the correlated `expiredSession` error plus `authenticationInvalid` status. The session closes, the manager automatically reconnects, and a subsequent `host.hello` succeeds. The test uses `host.status` for the failed request and does not replay it; it does not claim an at-most-once assertion for a side-effecting `run.invoke`.
- **Command/result:** from `app/`, `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` succeeded without changing the committed root lock (`7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`). The four A7 WSS/protocol/RuntimePort files passed 46/46 with `nice -n 19 flutter test --no-pub test/android_host_setup_wss_e2e_test.dart test/host_rpc_protocol_test.dart test/host_wss_transport_test.dart test/android_runtime_port_test.dart --reporter expanded`; `dart analyze test/android_host_setup_wss_e2e_test.dart` reported no issues, format and `git diff --check` passed.
- **Boundary:** this directly observes automatic reconnect after synthetic WSS session expiry in a local TLS fixture. It is not a production Host/token, Android Keystore, macOS Keychain, device UI, or screenshot test. A7.6 production invalid-token/offline/Node-unavailable matrix and A5.4/A5.5 business flows remain open.

## 2026-12-03 committed-checkout non-accessibility regression

- **Baseline:** detached worktree `/private/tmp/aggregate-current-flutter-regression-2026-12-03` at commit `ce3a07a9f557e021f17661fb0f8c8ae2d756a428`. Dependency restoration with `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` succeeded; the root `pubspec.lock` SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The main worktree's uncommitted changes were not included.
- **Historical scope/result:** at `ce3a07a`, 67 file targets reported 390 passing tests after excluding the three files below. This count is not accepted as a strict no-accessibility run: a later audit found that it still selected named contrast, semantics, and touch-target cases embedded in other files. The original run did not include `integration_test/`.
- **Command:** `rg --files test -g '*_test.dart' | rg -v '(^|/)(accessibility_test|workspace_search_semantics_test|macos_dynamic_backdrop_text_contrast_test)\.dart$' | nice -n 19 xargs flutter test --no-pub --reporter expanded --concurrency=2`.
- **Static analysis:** at `f2db0098371025f15e06f28b22205d9f1e5835a9`, a separate detached worktree restored dependencies with the same committed lock SHA and `nice -n 19 dart analyze lib` returned `No issues found!`. Analysis covered production Dart under `app/lib`, not test files or native Android packaging.
- This is Flutter test-runner evidence for the committed checkout, not Android Release, production Host, or device acceptance. No emulator, device/ADB, Keychain/Keystore, Host, or LAN service was accessed. A5.4/A5.5 production flows and A7.6 device/production-Host gates remain open.

## 2026-12-03 current HEAD regression with accessibility cases excluded

- **Baseline:** detached worktree at `6d97fa2ec73623f084d98cdffd651cd1574ccefe` (`/private/tmp/aggregate-nonaccess-current-6d97fa2-2026-12-03`). `PUB_HOSTED_URL=https://pub.dev flutter pub get --enforce-lockfile` succeeded; committed root `pubspec.lock` remained SHA-256 `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`. The worktree was clean after dependency restore and test execution.
- **Scope/result:** 382/382 Flutter unit/Widget tests passed across 67 `app/test` file targets at concurrency 2. The three dedicated files `accessibility_test.dart`, `workspace_search_semantics_test.dart`, and `macos_dynamic_backdrop_text_contrast_test.dart` were excluded. A test-name filter also excluded 11 embedded cases covering accessible/AA contrast, semantics state or reading order, semantic hit targets, and the 40dp activity action target. `integration_test/` was not run.
- **Command:** from `app/`, the file list excluded those three dedicated files, then `flutter test --no-pub --reporter compact --concurrency=2 --name='^(?!.*(?:mobile themes keep body text at accessible contrast|Android run page handles long bilingual schemas, large text, themes, and window sizes|glass action semantics follows its keyboard focus state|null callback keeps disabled framework semantics|button sizes preserve their target heights and selected semantics|Android mini-player controls have 48 dp semantic hit targets|macOS foreground colors retain AA contrast during theme interpolation|glass text gets a one-pixel contrasting halo only when needed|glass scene halo changes only at the measured contrast window|command K focuses accessible workspace search from run|failed activity reopens its capability without invoking it)).*$'`.
- Earlier broad attempts in this session selected some of those embedded accessibility cases; their 393/391 counts are not acceptance results. The 382-case run above is the only broad result counted for the user's no-accessibility scope.
- No macOS Keychain, Android Keystore, device/ADB, emulator, Host, or LAN service was accessed. This remains Flutter unit/Widget evidence only; A5.4/A5.5 production flows, A7.6 real split interaction/production Host errors, A3.6 release gates, formal signing, and 16 KB hardware runtime remain open.

## 2026-12-03 WSS failure identity-read ordering

- Re-ran `flutter test --no-pub test/android_host_pairing_client_test.dart --plain-name 'does not load device identity until WSS is established'`: 1/1 passed. The case injects `hostUnavailable` and `tlsPinMismatch` through the fake connector, exercises both `requestPairing` and `authenticate`, and asserts the fake identity load count remains zero and no socket is handed off.
- This verifies the pairing-client ordering at the fake connector seam. `android_host_socket_connector_test.dart` separately covers certificate pin mismatch with a local TLS fixture; the combined case does not claim a production Host or Keychain run. A5.4 remains open for production Host pairing and identity lifecycle acceptance.
- No macOS Keychain, Android Keystore, device/ADB, Host, LAN, or UI was accessed.

## 2026-12-03 A7 short-pane system-inset recalibration

- A read-only LGE-AN10 `dumpsys activity activities` snapshot reported the Android `statusBars` frame as `[0,0][1312,141]`; display-cutout frame height was also 141px. At DPR 2.976 this is about 47.38dp. This is an OS-reported frame, not a direct Flutter `MediaQuery.fromView` measurement.
- Updated `android_workspace_short_pane_test.dart` to set `FakeViewPadding.top` to the reported 141 physical pixels instead of the earlier 24dp approximation. The existing 1312×1417 CLI and HTTP-only cases still scroll their actions into view and tap the expected connection kind. The 1653px case starts at offset zero and asserts that the HTTP-only message intersects the viewport while its lower edge remains outside.
- `nice -n 19 flutter test --no-pub test/android_workspace_short_pane_test.dart`: 3/3 passed. `dart format` reported 0 changed; `dart analyze test/android_workspace_short_pane_test.dart` reported no issues. No product code changed.
- This is a Widget viewport simulation calibrated to an Android OS frame. The Flutter app's actual `MediaQuery` inset remains unread, and this does not establish a stable real split, device content-area gesture, or A7.6 production Host error matrix. The device state was observed read-only on the full-screen Host invitation/offline page; no input was sent.

## 2026-12-04 current-checkout offline A7 recheck

- **Baseline:** isolated detached worktree at `0ff72e5c1a69a72a3cf96ff2c5aad50d07a01b65`. `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` succeeded; the committed workspace `pubspec.lock` SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`.
- **Saved offline Host panel:** `nice -n 19 flutter test --no-pub test/android_host_settings_panel_test.dart --plain-name 'renders a saved offline Host without attempting to connect' --reporter expanded` passed 1/1. The Widget uses its fake manager to render the saved offline state and verifies that rendering does not call connect.
- **Offline WSS preflight:** `nice -n 19 flutter test --no-pub test/android_host_setup_wss_e2e_test.dart --plain-name 'offline Host is rejected before remote run.invoke dispatch' --reporter expanded` passed 1/1. This exercises the Android RuntimePort and Host dispatcher with the in-process loopback TLS/WSS fixture; after transport shutdown the request fails as offline before the fake Host runtime receives `run.invoke`.
- **Boundary:** these are current-checkout Flutter Widget/fixture results, not a production Host session, installed-product UI, Android Keystore, macOS Keychain, physical split gesture, or device screenshot. The production WSS invalid-token/offline/Node-unavailable walkthrough and screenshots remain open; A5.4/A5.5 production business flows remain open. No device/ADB, emulator, Host, LAN service, Keychain or Keystore was used for these runs.

## 2026-12-04 WSS expiry recovery review on current main

- Read-only review of current main confirms `_failRemoteRun` maps `authenticationInvalid`/`-32016` to `RuntimeErrorCode.authenticationRequired`; the loopback fixture test `invalid WSS device signature maps to authentication recovery` checks that code, the recovery message, retained Host status, and that the Host runtime was not invoked.
- `AndroidHostManager` keeps sticky `authenticationInvalid`, `versionIncompatible`, and `outcomeUnknown` diagnoses when a socket closes, including a concurrent `transportClosed` result. The fixture test `concurrent expired-session calls retain authentication status on close` checks the retained authentication status after concurrent read-only `host.status` calls. Its requests are not side effects; the separate `android_runtime_port_test.dart` case `expired Host session after invoke keeps outcome unknown` checks that a post-invoke session failure remains `outcomeUnknown`.
- Automatic reconnect is directly observed by the separate loopback test `expired WSS session reconnects for a subsequent RPC`, which waits for the manager to return online and then completes `host.hello`. This review reused those existing sources and recorded test results; it did not rerun them.
- **Boundary:** this resolves the reviewed source/fixture coverage concerns for the current checkout only. It does not cover a production Host, real expired credentials, the complete A7.6 device matrix, or production screenshots; those gates remain open.

## 2026-12-04 A7 expired-session invocation uncertainty

- **Baseline/dependencies:** isolated worktree at `ef8b9e552c4fc081000ceec7dd56633cc88d5463`. Offline dependency resolution with `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` succeeded; the workspace-root `pubspec.lock` SHA-256 stayed `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87`.
- **Coverage:** a loopback TLS/WSS fixture first expires a read-only `host.status` request and observes `authenticationInvalid`; a later remote `run.invoke` receives no response within a test-only 2-second RPC timeout. `AndroidRuntimePort` reports `RunState.outcomeUnknown` / `RuntimeErrorCode.outcomeUnknown`, the manager status becomes `outcomeUnknown`, and the fixture Node runtime invocation count remains zero. This checks that a dispatched but unacknowledged side effect is not represented as an ordinary authentication failure.
- **Command/result:** from `app/`, `nice -n 19 flutter test --no-pub test/android_host_setup_wss_e2e_test.dart --plain-name 'expired WSS session keeps an unacknowledged run outcome unknown' --reporter expanded` passed 1/1; the full file passed 12/12. `flutter analyze --no-pub test/android_host_setup_wss_e2e_test.dart` reported no issues; `dart format` made no changes and `git diff --check` passed.
- **Boundary:** the shortened timeout, identity, Host and Node runtime are local fixtures. This is not a production WSS/credential test, does not prove real external side effects, and does not add a production UI screenshot. A7.6 production Host invalid-token/offline/Node-unavailable walkthroughs and A5.4/A5.5 business flows remain open. No phone/ADB, emulator, Keychain, Keystore, production Host or LAN service was used.

## 2026-12-04 Android Host panel real-store hydration Widget

- **Baseline/dependencies:** detached worktree at `b6ce5c19f2132decf23a58f5dea9cd313a69ad4b`. `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile` succeeded; the workspace-root `pubspec.lock` SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` before and after dependency resolution.
- **Command/result:** from `app/`, `nice -n 19 flutter test --no-pub --reporter expanded test/android_host_settings_panel_test.dart --plain-name 'hydrates a saved Host from the real runtime store'` passed 1/1. Then the full `nice -n 19 flutter test --no-pub --reporter expanded test/android_host_settings_panel_test.dart` passed 5/5 on the same committed-lock baseline; the full file includes that hydration case, plus fake-manager offline/reconnect-error, invitation/pairing-state, and identity-rotation-confirmation cases. The real-store case writes a Host record to a temporary directory through `AndroidRuntimeStore`, calls `AndroidHostManager.load()`, and verifies that the settings panel renders the saved offline Host.
- **Boundary:** only the hydration case uses the real Dart store and manager; the other four cases use `_FakeHostManager`. This is host-side Widget coverage. It does not exercise Android `filesDir`/`AndroidRuntimePort`, an installed APK, Android Keystore, production pairing, or a network connection. It verifies current committed-lock Widget behavior only; A5.4/A5.5 production Host acceptance remains open. The detached worktrees were removed; the shared worktree and its user-owned lockfile edit were not changed.

## 2026-12-04 ordinary Android package credential-cleanup startup warning

- **Device observation:** a first launch of ordinary Debug package `io.github.guog962464.aggregate`, built from commit `c131fcf`, displayed `连接凭证清理失败，请检查设备安全存储。` on the empty workspace screen. The package was absent before this installation and was removed afterward. The attempt stopped at that screen: no setup form, credentials, connection test, saved connection, Host, or pairing action was used. The screenshot is `/private/tmp/aggregate-a76-ui-before.png`.
- **Source path:** `AndroidRuntimeStore.loadConnections()` returns an empty list when the connections file is absent. `AndroidRuntimePort._load()` treats that as valid and calls `SecureAndroidCredentialStore.removeOrphans`, which first awaits `FlutterSecureStorage.readAll()` before entering its per-key delete loop. Any exception is caught and rendered as the warning. The store is configured with `AndroidOptions(resetOnError: false)`.
- This establishes that ordinary-app startup attempted secure-store enumeration and that the UI reports its failure; it does not identify the native exception, prove that a credential existed, or establish that a credential was erased. If `readAll()` failed, the app's own orphan-delete loop was not entered. This APK contained no NodeProbe/A3/A4 assets, so the observation does not implicate the A4 Debug bridge. No retry or second launch was performed. No macOS Keychain was accessed.
- **Follow-up boundary:** preserve the warning as an A5 startup issue. Diagnose it only with an authorized, controlled Android secure-storage trace; do not interpret this as evidence that pairing or production Host behavior was exercised. A5.4/A5.5 remain open.

## 2026-12-04 A7 short-pane simulated IME inset coverage

- On integrated commit `62a97db`, the workspace-root `pubspec.lock` SHA-256 remained `7f704955c1899793bc2f3bc5a5a71c6d27b8756e19b62e61f650a43e0bf05e87` before and after `PUB_HOSTED_URL=https://pub.dev flutter pub get --offline --enforce-lockfile`.
- `nice -n 19 flutter test --no-pub --reporter expanded test/android_workspace_short_pane_test.dart` passed 5/5. The new `short pane HTTP setup with simulated IME insets` case models a 180dp `viewInsets`, scrolls form content into view, and checks that the test/save controls remain reachable above the simulated inset with a fake runtime.
- **Boundary:** this is Flutter Widget coverage, not a system keyboard or physical split-pane result. The planned device IME follow-up stopped after the ordinary-package startup warning above; no form was opened and no data was entered or saved. A7.6 system-IME and production Host matrix acceptance remain open.


## 2026-12-08 MCP 调用期间认证和权限失败

离线回环用例先通过实际 MacRuntime 连接带临时凭据的 HTTP MCP 服务，再由 AndroidRuntimePort 经配对 WSS 查询真实工具名称和 schema 并成功调用。随后测试服务分别在 tools/call 返回 401 和 403。手机端收到 outcomeUnknown，提示检查执行端状态，并分别提示更新凭据或检查账号权限。服务端总计只收到两次工具调用，没有自动重试。错误事件不包含测试 Token 或服务端响应正文。

实现依据当前锁定 mcp_dart 2.4.3 的传输错误格式识别 HTTP 状态。该错误格式是依赖版本的实现细节，升级依赖时需重新验证。识别失败时保留通用的结果待确认提示。调用已经派发，不能根据认证提示判断是否产生副作用，也不能自动重跑。

运行 android_host_setup_wss_e2e_test.dart、mac_runtime_test.dart、host_runtime_rpc_dispatcher_test.dart、capability_run_page_test.dart 共 57/57 通过，定向静态分析通过。证书、身份、HTTP 服务、授权和凭据均为本机临时测试数据；没有连接生产 Host 或操作手机。A5.5 与 A7.6 的生产 Host 错误矩阵和实机截图仍未完成。历史 NodeProbe SIGABRT 与真机取消进程验证仍待处理。

## 2026-12-08 Android 本机 HTTP MCP 诊断按实际状态区分

新增本机回环服务用例。HTTP 500 的响应正文同时含 401、403 和合成凭据，旧实现误报认证失败。修正后 Android 设置诊断仅按当前 MCP 传输错误的状态前缀区分真正的 401 与 403，500 保留通用连接错误。诊断不回显响应正文，缺失本地凭据仍按明确的本地错误处理。Android HTTP 与 Host WSS 两份定向 Flutter 测试共 23/23，相关 Dart 静态分析通过。

这是 Android 本机 HTTP MCP 设置回归，未连接生产 Host 或操作设备。当前 MCP 依赖在测试控制台仍可能记录初始化异常正文，应用层诊断通过并不证明日志已脱敏。A7.6 生产错误矩阵保持开放。

在同一真实 HTTP 回环夹具捕获 MCP SDK 日志，确认旧初始化日志会回显三个状态的响应正文和合成 Token。修正 workspace 使用的 `mcp_dart` 初始化日志，只保留失败事件和异常类型，原异常仍交给现有诊断逻辑。复验确认 500、401、403 的 Android 提示依旧区分，三次初始化失败日志均未包含合成 Token 或正文片段。Android HTTP、Host WSS 和 MacRuntime 三份定向测试 41/41，静态分析通过。本轮覆盖初始化日志，未跑生产 Host、设备或其他协议日志路径。

### 4 KiB Android 真机复验

为受保护的隔离 runner 新增 `http-status` 场景。使用不带 NodeBridge 的 `.integration` Debug 包，手机内回环服务返回 500、401、403 三类响应，正文均故意含合成 Token 与误导状态文本。测试从真实 RuntimePort 验证三类设置提示、禁止保存失败草稿、没有保留连接，以及三次 SDK 初始化日志均无合成 Token 或正文。

在 LGE-AN10 执行 `ALLOW_DEVICE_TEST=1 python3 -u app/tool/run_android_a4_user_package_test.py --run-device --scenario http-status`，现场 PAGE_SIZE=4096，runner 退出 0。APK SHA-256 `024b00e7f5b15391b1da615bfa3bf1fe4164ed9d0a47fa2e4e97614a89988692`。业务用例与 tearDown 计数 2/2，完成标记和标记窗口崩溃审计均通过。隔离包已清理，user 0 无普通或隔离 Aggregate 包，桌面恢复。日志 `/private/tmp/aggregate-a7-http-device.nPWawR/runner.log` SHA-256 `695e1eef0f55ab380567cc537dc8b1d13fc169b030410b878c0e4a92f342479c`。59 项 Python runner 测试和 Dart 定向分析通过。本轮未连接生产 Host，也未验证生产 WSS 错误矩阵。

同一 `http-status` 真机场景进一步改为通过产品 `ConnectionSetupDialog` 输入连接信息和测试。LGE-AN10 现场 4 KiB，实际回环 500、401、403 对应诊断分别显示，保存控件均为 disabled 且无回调，点击不会保存，列表仍为空。日志继续验证无合成 Token 或正文。runner 退出 0，完成标记和崩溃审计通过，测试包已卸载，设备恢复桌面。Dart 定向分析通过。日志及 APK 哈希见 `/private/tmp/aggregate-a7-http-ui.fbyckp/runner.log`。这次覆盖 Android 设置页的本机 HTTP 反馈，生产 Host WSS、真实密钥及分屏输入法未验。

### 跨设备 WSS 测试的安装预检

Mac Host fixture runner 的 Android 端改用已验证的隔离安装流程。命令需显式设置 `ALLOW_DEVICE_TEST=1`，在启动夹具前检查设备和普通包状态，在安装前重新检查设备与实际 APK SHA-256。通过预检的 `.integration` APK 由 Flutter 使用预构建二进制运行，沿用标记窗口崩溃审计和清理检查。ADB reverse 使用 `--no-rebind`，只清理由本轮成功绑定的端口。失败诊断遮蔽临时夹具密钥原文及 Base64 形式。Android 夹具新增主机显式断开后调用获 `connectionFailed` 和离线提示的断言。

60 项 Python runner 测试和 Android 集成测试的 Dart 分析通过。使用同一 Android 测试入口生成 build-only APK，未注入会话参数；隔离包名、Debug、无 instrumentation、签名和 7 个 arm64 ELF 静态对齐预检通过，SHA-256 `3ba4290658fa26f97ca9a2b97199741f60eefff8939df4fa270692a2d0bdcd52`。本轮未启动 Mac fixture 或操作手机；新增跨机诊断断言须用配对夹具实测，生产 Host 矩阵仍开放。

### 2026-12-09 · Android Host 身份轮换的独立真机入口

新增受保护的 `host-identity` 场景，固定构建无 NodeBridge 的 `.integration` 包，运行前检查设备、APK 身份与哈希。用例只有显式 Dart 开关才执行轮换；通过公共 AndroidHostDeviceIdentity 接口检查同一安装重复读到同一 ID/公钥，轮换更换两者、重新读取仍为新身份，轮换前后返回的签名字节长度都符合通道约定。

在 LGE-AN10 4 KiB 执行 `ALLOW_DEVICE_TEST=1 python3 -u app/tool/run_android_a4_user_package_test.py --run-device --scenario host-identity`，APK SHA-256 `919a5fb12e066e6747d9a5d00529b5b7d7504c2b922aa06310208b0791ab151d`，业务用例及 tearDown 通过，退出 0，完成标记和标记窗口崩溃审计均通过。隔离包已移除、桌面恢复。55 项 Python runner 测试与定向 Dart 分析通过。日志 `/private/tmp/aggregate-a5-host-identity.w2xy8J/final-runner.log`。本次没有访问 Mac Keychain 或启动 Host；签名由 Android 返回，未由生产 Mac 验签、未轮换日常包的设备身份。

同一 `host-identity` 场景进一步只输出测试公钥和固定挑战的 DER 签名。4 KiB 真机 APK SHA-256 `6d107d3fdb4dc768976aec7ce4006641bff87c78b58934095dde6685c40618bc`，runner、标记窗口崩溃审计和清理均通过。宿主运行 `swift app/tool/verify_android_host_identity_fixture.swift < runner.log`，CryptoKit 通过轮换前后各自的公钥验签，并拒绝交叉公钥与篡改消息；空输入和调换签名的输入分别复验为失败。Dart 定向分析通过。日志目录 `/private/tmp/aggregate-a5-host-signature.gurNY6/`，`runner.log` SHA-256 `666148ef1dc91040277f42b67e67d35bd99d970db9a65d0c515d60c5f454c2dc`。未导出私钥，未启动生产 Host 或访问 Mac Keychain；验签经宿主 CryptoKit 独立执行，生产 MethodChannel 与配对流程仍需验收。

### 2026-12-09 · 普通 Release 候选的无效配对邀请

用 `bc7376f` 记录的普通包名测试签名四片，在 LGE-AN10 4 KiB 真机安装并逐片回读哈希。通过产品「设置 → Mac Host」手动输入合成无效邀请并点请求配对，页面显示「二维码内容无效或不受支持，请从 Mac Host 设置重新生成」，已保存的 Mac 列表仍为空，未进入 Mac 批准界面。完成标记 `A5_RELEASE_INVALID_INVITATION_PASS`，退出 0，测试包与临时 UI XML 清理并恢复桌面。

扫码拒绝回退本轮未通过验收：临时包的 CAMERA 已报 `granted=false` 及 `USER_FIXED`，点击扫描后权限控制器仍进入前台。runner 因前台离开测试包而退出，未对权限界面发送输入并已卸载测试包。事件日志确认是权限控制器启动；没有据此推断用户实际可见的弹窗内容。保留 `/private/tmp/aggregate-a5-release-scan-fallback.uKN5ae/` 的扫码中止日志与无效邀请成功截图/XML。实际摄取二维码及生产配对仍待验收。

### 2026-12-09 · 无窗口 Mac 夹具与 Android 真机 WSS

在 `fcdecba` 加本次夹具改动的工作树运行 `ALLOW_DEVICE_TEST=1 PYTHONDONTWRITEBYTECODE=1 python3 -u app/tool/run_android_host_setup_e2e.py --headless --device AEMN022427001360`，退出 0。Mac 端使用回环 Flutter tester 和独立 CryptoKit 签名验证工具，沿用临时 HOME、测试 TLS 证书、内存配对记录及临时 MacRuntime 数据。Android 端沿用隔离 APK 预检、标记窗口崩溃审计和卸载检查。在 LGE-AN10（4 KiB）通过 Android Keystore 配对、授权后的 WSS 业务调用、断开后的离线诊断及重连。业务覆盖普通 CLI、PTY、stdio/HTTP MCP，Node/npm/mpv 和音乐服务使用夹具，真实音乐登录与播放仍待验。执行结束后 user 0 无 Aggregate 包，ADB reverse 列表为空，HONOR Launcher 在前台。

隔离 Debug APK SHA-256 `546ec1097b54dc18857cfc353d5ddf2743581c3b186afa4e35965be2a91391b0`。日志 `/private/tmp/aggregate-a5-headless.iEAFKk/runner.log`，SHA-256 `0ba77e80976cfc45df6c15c2d0da09682989cc79e441330dfb1347c44efeb032`。55 项 Python runner 测试和两份 Dart 夹具定向分析通过。无窗口入口仅支持回环，本次未验证生产 Mac 身份、原生 MethodChannel 验签、生产 WSS 错误矩阵或 16 KiB 实机。

同一命令在 `f1b1dd1` 加本次 runner 输出改动后再次退出 0。成功日志现直接记录经校验的 APK、安装前页大小、标记窗口崩溃审计和包清理结果。APK SHA-256 `6476768cf64bca46b0b6957e7e5d4bf2cc5f001d633c18b67695a0376fd0e981`，与构建文件回读一致。日志 `/private/tmp/aggregate-a5-headless-evidence.jTvGN3/runner.log`，SHA-256 `6a67f33037f84e2acbeb6303e6a543af64a833f20fa4fac041129ab62f7666d0`。实测为 4096 bytes/page，标记窗口审计通过，user 0 无 Aggregate 包，ADB reverse 列表为空，HONOR Launcher 在前台。55 项 runner 测试再次通过。

### 2026-12-09 · 在线 WSS 的 Mac CLI 程序缺失

隔离 Mac 夹具使用临时可执行文件转发正常 CLI 调用。Android 先验证正常输出，断线重连后调用夹具专用参数移除该文件，再通过同一在线 WSS 调用同一功能，断言真实 MacRuntime 的失败返回 `executableMissing`、`spawn` 和“无法启动程序”文案，且 Host 连接仍在线。这里缺失的是测试 CLI 入口，覆盖的是 RuntimePort 事件，生产 Node 缺失和渲染截图仍待验。

以 `d7926ba` 加本次测试改动运行上述 `--headless` 命令。首轮在身份轮换后的配对阶段报 `pairingRejected`（尚未执行新增断言），退出 1，标记窗口审计通过，日志 `/private/tmp/aggregate-a7-host-spawn.9KGWZB/runner.log`。相同源码重跑退出 0，4 KiB、完成标记、审计和清理均通过，APK SHA-256 `1cc6ad4d5dc4f2cbb637c23f78d881dd19bd9b737d248ad071b164a257c6391b`。日志 `/private/tmp/aggregate-a7-host-spawn.PPlePp/runner.log` SHA-256 `12dd7d3940874b4e701506196ceb5b837bd86019b085ed4b96021b3d438fb1ee`。两份 Dart 测试文件定向分析通过。首轮失败原因未确认。

### 2026-12-09 · 配对批准前的认证轮询

宿主回归稳定重现了首轮拒绝的一条可达路径。设备已提交有效签名请求，Mac 尚未批准时，公开挑战接口此前返回 `notPaired`，WSS 映射为 Android 的 `pairingRejected`，使只重试 `approvalRequired` 的配对流程提前终止。修复后在有效待批准记录存在时返回 `approvalRequired`；批准前不发挑战。原始真机日志未保留 RPC 数字码，无法确认历史失败必由此触发。

修复前定向用例按预期失败，修复后 pairing authority、Host WSS transport 和 Android WSS 三份测试 26/26，定向分析通过。以 `e186801` 加本次修改运行同一无窗口隔离命令，4 KiB 真机配对、轮换后配对和业务流程通过，标记窗口崩溃审计及清理通过。APK SHA-256 `c3a070518dce689a14f8384e387f4a1b02a2022f1b2b6fda59037085f743be79`。日志 `/private/tmp/aggregate-a5-pending.0t0bC2/runner.log` SHA-256 `ff5503850a2bf6ac2925f539ec390faaa456ef05769678d8b730edbd056ec786`。待批准分支由宿主定向测试直接覆盖，真机日志未记录是否命中该时间窗，生产身份和生产 Host 验收仍开放。

### 2026-12-09 · Host 撤销后断开和拒绝运行

回环 Mac 夹具撤销该轮批准的 Android 测试身份。Android 断开活动 WSS，重连被拒且状态为认证失效。已缓存功能在派发前返回 authenticationRequired。首轮实际重连触发同步状态流重入，第二轮暴露已失效认证被归为普通连接失败。修复以异步广播派发状态变化并保留即时状态读回，同时在调用前按已知认证状态选择错误码。两轮失败证据分别留存在 /private/tmp/aggregate-a5-revoke.hEpEKe/runner.log 和 /private/tmp/aggregate-a5-revoke.TKj1Ns/runner.log。

以 102739e 加本次改动运行同一无窗口真机命令，LGE-AN10 4 KiB 通过，标记窗口审计与包清理通过。APK SHA-256 efa82dd57d4853075fd57a27a892dd7a79c83b14b1b1c17c06b8df703739eb45。日志 /private/tmp/aggregate-a5-revoke.Z3H3qH/runner.log，SHA-256 f0d191f74ba0dbd588cd90fcb944f4369fcb0e68ad9fc3933ec6b90a6c1d8216。64 项定向 Flutter 测试及分析通过。此轮未覆盖撤销瞬间仍在运行的任务及资源清理，也未使用生产 Host 或正式签名。

### 2026-12-09 · 撤销活动 Mac PTY

Android 通过产品 RuntimePort 经 WSS 打开 Mac PTY，等待终端输出就绪。Mac 夹具读取独立的进程 PID 文件，先验证该 PID 仍存活，再调用同一真实 Host 撤销入口，并在响应 Android 前有界等待该 PID 消失。Android 随后验证断开、重连拒绝和调用前认证拦截；期间客户端没有发送 terminal.close。由此覆盖撤销时活跃 PTY 的进程释放，普通长时 run.invoke 作业、其他子进程及生产 Host 仍待单独验收。

以 db3f931 加本次测试改动执行上述无窗口真机命令，LGE-AN10 4 KiB 通过，标记窗口崩溃审计及隔离清理通过。APK SHA-256 b0f3bfafa2a1543133f2b6eb89bd8d0250ee135ccee2c7b12adfaa7deed64b86。日志 /private/tmp/aggregate-a5-revoke-pty.r2mUNa/runner.log，SHA-256 049b6ca0c70cb77d392b22f04b099aafc635ff099280ccf3bf180404d33cdfc3。55 项 Python runner 测试及两份 Dart 集成测试定向分析通过。

### 2026-12-09 · 撤销在途 Mac CLI 作业

Android 经真实 RuntimePort/WSS 启动一个长时 run.invoke CLI 和一个独立远程 PTY。Mac 夹具在撤销前确认两个不同的 PID 均存活，通过真实 Host 入口撤销该设备后，在响应前等待两个 PID 都退出。Android 端没有请求取消或关闭，并断言 CLI 终态为已确认取消或结果未知，错误码与终态一致。日志仅保留整轮通过，未单独打印具体命中的终态。该夹具使用固定无副作用的 CLI 作业，未验证任意子进程树或外部副作用回滚。

在 5ac3739 加本次测试改动运行上述无窗口真机命令，LGE-AN10 4 KiB 通过，标记窗口审计、隔离包及 reverse 清理通过。APK SHA-256 d426106ab0a4e81fc2f847227d4f998be3644e7cff42bb734cf7fab4675bc13c。日志 /private/tmp/aggregate-a5-revoke-run.ftdWZM/runner.log，SHA-256 9e4b0aecc9f0fccd54d716d1837656ecf56c723d99f4cc1262169000ee57d619。两份 Dart 集成测试定向分析通过。生产 Host 与正式签名仍需独立验收。

### 2026-12-09 · 真机重复 CLI 请求

Android 用真实 Keystore 签名的同一 WSS 会话发送两个 operationId 与载荷相同的 run.invoke，两次返回同一运行编号；用该 operationId 改变参数再发，Host 返回 -32003。Mac 夹具通过 CLI 写入的文件独立核对，只有原始操作的一条执行记录。该轮按顺序发送，未验证会话重连、Host 重启或并发重发。

以 b950833 加本次改动运行上述无窗口真机命令，LGE-AN10 4 KiB 通过，标记窗口审计和隔离清理通过。APK SHA-256 e335027594a829723a4e66cd4584f476c892bb9063b8ff6d5aade86bba6cf6d1。日志 /private/tmp/aggregate-a5-idempotency.zCOVGk/runner.log，SHA-256 0f8767f5e26bd89b53ab8acb0aedcbbb4f41f7390bf2c754bde81290a1887863。Host RPC 定向测试 35/35 和 Dart 定向分析通过。首轮比较了两个反序列化 RunId 对象的身份，失败记录在 /private/tmp/aggregate-a5-idempotency.sqmr5J/runner.log；复验改为比较其值。生产 WSS 仍待验。

同一验证进一步覆盖突然断开后的重连。Android 先在原 WSS 会话调用并重发，然后由回环代理切断活跃连接。Android 确认离线并自动重连，再使用原 operationId 和载荷重发；三次响应的运行编号相同，改参数仍得到 -32003，Mac 执行日志仍只有一条。以 956cc02 加本次测试改动运行同一命令，4 KiB 真机、标记窗口审计与隔离清理通过，Dart 定向分析通过。APK SHA-256 7f15fe84bd3da1adfcbf27796871346926943a983c4fa7b765e6579853f1c841。日志 /private/tmp/aggregate-a5-idempotency-reconnect.2ynam2/runner.log，SHA-256 7b5d6e58d81f7f4ffc54926fa475f955d1f2c0bef876278cd39dc70f911f487b。此轮复用同一 Host 进程中的已完成结果，首个回执在断开前已收到；首回执丢失、Host 重启、并发重发和生产网络仍待独立验收。

### 2026-12-09 · Mac Host 拒绝越权 CLI 请求

4 KiB Android 真机通过 Keystore 签名发送 run.invoke，使用有效、可见的 CLI 功能 ID，但把外部写入声明成 read。Mac 回环 Host 返回 -32002；同一功能用正确权限仍能调用。Mac 进程级执行日志检查同时确认三条禁止路径没有执行：Android 未确认、Host 对连接未授予写入权，以及客户端声明权限不匹配。实际执行日志仍只有允许的原始幂等操作一条。

以 a53064a 加本次测试改动运行上述无窗口真机命令，退出 0，标记窗口崩溃审计及隔离清理通过。APK SHA-256 c0a62d19130b13557fd02548d2de6352b82d283394d3c91d8df30bb1f76f5cc5。日志 /private/tmp/aggregate-a5-host-permission.zcmnCM/runner.log，SHA-256 d76f90ef60c86502ca34577fe2a9738344a51b1b238535109abd2182fcecb0ee。两份 Dart 集成测试定向分析通过。范围限测试身份与回环 Host。

### 2026-12-09 · 无窗口 Wi-Fi 直连 WSS

在 8e4ec50 加本次 runner 改动执行 `ALLOW_DEVICE_TEST=1 PYTHONDONTWRITEBYTECODE=1 python3 -u app/tool/run_android_host_setup_e2e.py --headless --host-address 192.168.8.4 --device AEMN022427001360`，退出 0。LGE-AN10 现场为 4 KiB，路由从 192.168.8.7 经 wlan0 直达 Mac en0。代理只接受预检得出的手机源地址并转发到回环测试 Host，测试控制端口仍只经 ADB reverse。运行中独立观察 Wi-Fi 代理监听 TCP 55887，ADB reverse 只有控制端口 TCP 55888，WSS 未经过 USB 转发。通过真实 Android Keystore 配对、业务调用、断线重连、幂等和拒绝越权及撤销清理。结束后测试包和 reverse 均已清理，桌面恢复。

APK SHA-256 642d9335a078fa1476bc8453bfb5c20f8985000e981111b943f977e9b90d7fc7。日志 /private/tmp/aggregate-a5-headless-wifi.jh07bK/runner.log，SHA-256 dd23d92e9cd4693c022ec3240fae6bca791c6bfe47e8e083c3baf37f73306e12。标记窗口崩溃审计、55 项 Python runner 测试及 Dart 定向分析通过。使用固定测试证书、独立 CryptoKit 和无窗口夹具；Bonjour/NSD、生产 Host、音乐账户和 16 KiB 真机仍待验。

### 2026-12-09 · 原生 Android NSD 发现与 Wi-Fi 重连

在 3aaca21 加本次改动，沿用无窗口 Wi-Fi 命令并增加 `--discover`，退出 0。测试 Mac 使用系统 dns-sd 在 en0 发布 _aggregate-host._tcp 与 Host ID，将服务指向同一 Wi-Fi WSS 代理。初始配对仍用邀请；断线后 Android 通过产品 MethodChannel 与系统 NsdManager 解析目标地址，必须匹配预期 WSS 端点后才交给 HostManager 重连。测试禁用保存地址回退，完成重发与其余业务断言。ADB reverse 仍仅转发控制端口，结束后广播进程退出、隔离包和 reverse 清理。

APK SHA-256 c13232bad81731d7bcae5c3c2f38aaac289ce5abdceb3b1d10ff43c55d9d3c90。4 KiB、标记窗口崩溃审计及清理通过。日志 /private/tmp/aggregate-a5-nsd.GD5GFU/runner.log，SHA-256 de67c42d3ab3d079a4c4dddb63b0e72bb1dd00ad63177d11d48eb723898c3e86。55 项 Python 测试和 Dart 定向分析通过。此轮验收 Android 原生 NSD 和发现后的业务重连。Mac 生产 Bonjour MethodChannel、正式签名及 16 KiB 实机仍待独立验证。

### 2026-12-09 · Wi-Fi WSS 失败的 Android 结果页

LGE-AN10 4 KiB 隔离 Debug 包挂载产品 CapabilityRunPage，通过输入参数、点击运行和确认执行两次触发真实 RuntimePort。主动断线时，深色页面显示网络与活动记录恢复说明；重新连接后，移除 Mac 夹具 CLI 入口，浅色页面显示检查 CLI 安装和刷新能力列表的说明。两次都断言恢复提示进入可视区。截图为 Flutter 真机表面，1312×2848：[Host 离线](screenshots/android-a7.6/a7-wss-host-offline-dark.png) SHA-256 15f1950e8c97cc3e7bd907fc1b7c6f1dd2624a24916725fae07888d3077d1535，[CLI 缺失](screenshots/android-a7.6/a7-wss-executable-missing-light.png) SHA-256 16d760db0e5844297127b6bc905918dae6d9e9c8ac17fba5d75cab05deba1f4f。

在 a1d5437 加本次修改，沿用无窗口 Wi-Fi 命令，增加 `--screenshots`，设置 `FLUTTER_TEST_OUTPUTS_DIR` 为本轮目录。runner 退出 0，APK SHA-256 2acea4d553fe96ea6888e0898dddeaeaa4ce1984ddb470e590f225362941a6de。日志 /private/tmp/aggregate-a7-wss-result.ETfA7v/runner.log，SHA-256 8123a118a1aaf3b8bf4066961606b7637627daff889ebc88b3e2eac50213d13d。标记窗口审计、隔离清理、16 项 Widget 测试与 Dart 定向分析通过。更早一轮加 `--discover` 在自动重连超时，未执行截图；另一轮尝试回读既有失败记录，产品页未还原已结束运行，随后改为从页面实际运行。分别保留 /private/tmp/aggregate-a7-wss-result.suBT6L/runner.log 和 /private/tmp/aggregate-a7-wss-result.DSl0eT/runner.log。当前截图覆盖真实 Wi-Fi 的回环测试 Host、全屏和两种主题各一个案例；生产身份、真实 Node 缺失、无效 Token 与多尺寸截图仍待验。

### 2026-12-09 · Host 身份失效的运行恢复指引

撤销测试设备的配对授权并确认重连被拒后，从 Android 产品运行页输入并确认运行。已知 Host 认证失效时，RuntimePort 将该故障标为 hostAuthentication，结果页引导用户在设置中的 Mac Host 重新连接或配对。工具访问令牌失败仍显示登录或更新凭据提示。定向 Widget 测试先失败，修复后 62 项 Widget 与 RuntimePort/WSS 测试及 Dart 分析通过。

以 acabf11 加本次修改执行同一无窗口 Wi-Fi 截图命令，4 KiB 真机、标记审计及隔离清理通过。APK SHA-256 edceec0338bdb2594221d1c960dad515434fdb5df934cf35a298dbf33ef6d55c。日志 /private/tmp/aggregate-a7-host-auth.J6q9kQ/runner.log，SHA-256 61e90df9d8077ecd95bbca16ccf0308afce1a31becfd57cec85900bb5f61141c。[认证失效浅色截图](screenshots/android-a7.6/a7-wss-host-authentication-light.png) 1312×2848，SHA-256 05da9a31cf61acbc2e1f42f76678ebbe861d26508e57bc0e01b3a0c8b65f1d0b。首轮重新挂载时恢复了同一功能的未确定活动，弹出不同确认文案，测试提前失败；后续在原运行页继续。此轮使用撤销测试 Host 授权触发故障，生产 Host 与真实工具 Token 失效的设备验收保持开放。

### 2026-12-09 · 已连接 HTTP MCP 的 Token 失效

MacRuntime 在独立内存凭证存储中保存合成 Bearer Token，经真实 HTTP MCP 完成发现和一次成功调用。随后夹具让相同 Token 的工具 POST 返回 HTTP 401。Android 产品页经 Wi-Fi WSS 发起工具调用，在结果面板显示“结果待确认”，展开错误详情后提示 MCP 认证失效并指引检查执行端、更新连接凭据。屏幕不回显 Token，Mac 已保存连接文件也不包含 Token。后续 Host 撤销、CLI 和 PTY 释放、Host 身份失效结果页仍通过。早期失败分别涉及会话活动恢复后的确认文案和夹具长作业缺少清单 schema 字段，最后使用独立长作业功能复验。

以 685b913 加本次测试改动执行无窗口 Wi-Fi 截图命令，LGE-AN10 4 KiB，退出 0，崩溃审计和隔离清理通过。APK SHA-256 346fea0e2e930bf9120ef8161abc6962f526d92ce422a8e8ee8d5391131be97f。日志 /private/tmp/aggregate-a7-mcp-token.Zkyw13/runner.log，SHA-256 cc647ec34718a35233300ce6a66146107026a2516ce4fed227910acb128b9d9c。[Token 失效深色截图](screenshots/android-a7.6/a7-wss-mcp-token-expired-dark.png) 1312×2848，SHA-256 0c9b8367b848cc24b222ba279b9ebfecf202edd6cc4b681af28a9a7f0942b813。两个 Dart 文件的定向分析通过。使用真实 HTTP 状态及 WSS 传输、测试凭证和测试 Host，生产服务和正式签名仍需独立验收。

### 2026-12-09 · 普通候选在测试 Host 停止后的结果页

复用 4423f35 普通包名测试签名四片，在 LGE-AN10 现场 4 KiB 安装并回读匹配。手机经 Wi-Fi WSS 配对测试 Mac Host，先成功调用 CLI，Mac 夹具核对该次命令执行。保留新打开的远程命令页，然后结束测试 Host。首轮在自动重连期间提交，界面显示「运行失败」「配对 Mac」，详情为「正在连接 Mac Host」。该轮未满足稳定离线断言，保留 `product-host-reconnecting.log` 与 `product-host-reconnecting-details.xml`。

第二轮在 Host 退出后等 112 秒使自动重连窗口结束，再从保留页面提交。运行页显示「运行失败」「配对 Mac」及检查网络与执行端在线状态，展开详情显示「Mac Host 离线」，没有成功输出或「结果待确认」。测试 Host 已退出，手机仍将命令定位到原 Mac 执行端。目标包标记窗口审计及清理通过，Launcher 恢复前台。

在仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 -u /private/tmp/aggregate-terminal-denied.AdQykr/product-host-offline.py，第二轮退出 0。同目录日志 `product-host-offline.log` SHA-256 `be5be356b8185b86cbb934099ba6c8d65465d050ca7dd5438698e86bb237037d`，截图 `product-offline-cli-result.png` SHA-256 `22e645503ef732edeb02c558a3d24af5c96cc0e9bba4883baff9b9b41d4adaa6`。范围为测试 Host 和普通候选 4 KiB UI 的发起前断线；生产 WSS、已派发后断线和 16 KiB 真机另验。

### 2026-12-09 · 普通候选在远程命令派发后断线

复用 4423f35 普通包名测试签名四片，LGE-AN10 现场 4 KiB，安装后回读匹配。产品界面经过直连 Wi-Fi WSS 配对测试 Mac Host，先执行普通 CLI 基线，再打开固定的等待命令。确认 Mac 已启动该命令（PID 50312 当时存活），随后从 Mac 回环控制端点仅中断夹具自身的活动 WSS 隧道。手机结果页保留「配对 Mac」，显示「结果待确认」与「检查活动状态」。继续观察 20 秒后，Mac 夹具确认等待命令只启动一次。标记窗口无目标包崩溃，测试包已卸载，桌面恢复。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，执行 python3 -u /private/tmp/aggregate-terminal-denied.AdQykr/product-dispatched-drop.py，退出 0。Mac 夹具及定向 analyze 通过。同目录日志 `product-dispatched-drop.log` SHA-256 `bc7c786ccd7a27b13609ebd36509c22cf76fae75d28a20e8b6cbea61a1d22e4d`，结果页截图 `product-dispatched-cli-result.png` SHA-256 `a3be5c31373be66d29c316a7108259ee6f63a011c8387ba63dbc009f001b7517`。测试证明命令实际派发后失去后续响应的 UI 和观察窗口内无重跑，未证实首个派发回执丢失、Host 重启后幂等或生产环境。

### 2026-12-09 · 检查活动恢复同一次远程运行的终态

Android 运行页的「检查活动状态」在已收到 Mac 运行编号时，通过执行端及远程运行编号找到对应活动。Host 返回同一能力的明确终态才替换本次查询中的「结果待确认」；仍在运行的条目、同能力其他运行和没有回执的调用均保持待确认。查询不发送新的运行请求，本轮恢复结果未改写离线历史缓存。Android RuntimePort、运行页及回环 WSS 61 项定向测试和 analyze 通过。

以 2a1d648 加本次产品修改重建测试候选。原始 APK SHA-256 `3f91046abef55299efad62137d306fe4ff3e738eb3fabc90403c69afbb1e9dad`，AAB `c5c059e57f9fe3443fcfd89ba1b7b893838792edc853599086f1f9b1e5724630`；四片身份、测试签名、1788 项载荷、16 KiB 静态与 AAB 对齐配置通过。对照报告 `dd8d5c96a1266c941fbc0f45f9e0f4ce96fe1ae4e7c53a782bb492aa83c1a301`。

LGE-AN10 现场 4 KiB，四个候选分包回读匹配。经 Wi-Fi WSS 配对测试 Mac Host，收到 CLI 已启动（PID 53107）后切断本次测试隧道，手机显示「结果待确认」。Host 的 30 秒命令期限结束后，在原结果页点击「检查活动状态」，显示「已超时」和「配对 Mac」，Mac 只记录一次启动。标记窗口审计与清理通过。从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，运行 python3 -u /private/tmp/aggregate-remote-activity-recovery.L83KxQ/product-remote-activity.py，退出 0。日志 `product-remote-activity.log` SHA-256 `8ed28df6543bdf11152634efb91714ad54888de6e3985d6d27eca8cc59fdb3bd`，截图 `product-recovered-cli-result.png` SHA-256 `c2df70536d7a899c88e26f191e9cf6b4bead663fbb726dcd9f4ba6dbe0123b6e`。首次回执丢失、生产 Host 和 16 KiB 实体仍待验收。

### 2026-12-09 · 已确认远程终态在手机离线冷启动后保留

显式检查活动取得同一次 Mac 运行的最终结果后，Android 更新既有本机活动行，只存状态、时间和诊断，不保留结果正文。旧活动行已删除或被替换时，不通过迟到的查询结果重新创建。61 项定向 Flutter 测试通过，含检查后另开离线 RuntimePort 仍读到原运行编号和已确认状态，定向分析通过。

以 77d0b92 加本次修改构建普通候选，APK SHA-256 `9c5afc263bd3ee514a1a6babf8aaa11474acd68ced2532113959ed2ecd5c6d87`、AAB `7e71edf3b40069ed29ed741f18884ba78ad5bb59fb4847ae38b2dfc518497e43`。四片清单身份、测试证书、1788 项载荷、16 KiB 静态对齐及 AAB 配置通过，`split-parity.json` SHA-256 `1593d45c196cbeada08cc7ef6ba9cbbeac2666ecd2abc9a592b3143c8ef2c8db`。

LGE-AN10 现场 4 KiB，安装四片回读一致。测试 Mac 启动命令后切断测试 WSS，手机先显示「结果待确认」，检查活动后得到「已超时」。Mac 夹具确认等待命令只启动一次并随后退出。保持 Host 停止，强停并冷启动手机应用（PID 7601 → 10349），活动页仍读取到「超时」的远程记录。目标包审计通过，测试包卸载、Launcher 前台。首轮已见超时行，但脚本误把筛选标签认作记录，保留首轮 XML 和日志。复验仅匹配活动行，退出 0。

从仓库根设置 ALLOW_DEVICE_TEST=1、PYTHONPATH=app/tool，运行 python3 -u /private/tmp/aggregate-remote-activity-offline.PzKDo1/product-remote-activity-offline.py。日志 `product-remote-activity-offline.log` SHA-256 `f967f1dc8c124e8c64f3eba5556aac8a0a228435f1b409ed96b1f09530aa75e4`，同目录截图 `product-offline-recovered-activity.png` SHA-256 `c06de40e9456fa22215634a5eea151ecc6d6767fb0a6a19256ce2b2b75f83906`。范围限已确认运行编号和此测试 Host；首次回执缺失、生产 Host、正式签名和 16 KiB 实体仍开放。

### 2026-12-09 · 用只读操作查询恢复首次运行回执

发生派发超时且未收到远程运行编号时，「检查活动状态」可以使用当前手机进程中的原操作 ID 发出 `run.lookupOperation`。Host 仅在自身仍持有该操作对应运行、请求设备是原所有者且仍有相应能力授权时返回运行编号；查询不调用 `run.invoke`。手机随后按同一 Host、运行编号和能力核对已完成的活动。找不到记录、旧版 Host 不识别方法、仍未完成或身份失效时，保留原待确认结果。操作编号映射当前只在内存中，未覆盖手机冷启或 Host 重启恢复。

运行 Android RuntimePort、回环 WSS、Host RPC schema/dispatcher/授权、运行页六个测试文件，107 项通过，8 个改动文件的定向 analyze 通过。新增客户端测试模拟首次回执丢失和查不到记录，随后按相同操作 ID 读取终态并确认 `run.invoke` 只发一次；Host 测试验证跨会话查回原编号、不同设备查不到、原设备失去能力授权后拒绝。此轮未重建或运行设备，未验证生产链路或真实网络中首个响应包被丢弃。

### 2026-12-09 · 0fd3a1e 候选静态复验与 4 KiB 冷启动

普通包名 Release 候选以 arm64、严格 npm 隔离配置构建。APK、AAB 与目标四分包的 1788 项载荷一致；四分包通过测试证书绑定与清单身份检查。16 KiB ELF 和 APK ZIP 对齐通过，AAB 声明 PAGE_ALIGNMENT_16K。原始 APK SHA-256 为 `51a87ccaedcbe48755bdd5c88bb3ada51de61943f541939d27fde39327447c5a`，AAB 为 `7478c29da90698c1771e4f09ef2208a10a38a160243299fdbdc6ce5ef6b68aef`，对照报告为 `48ff1f4c5f19421694faf6784ac3038a9fbf9981f3af183693b2a7b15c20bada`。

LGE-AN10 实测页大小 4096，安装四片回读匹配，MainActivity 冷启动 1964 ms。自动安全审核在首次派发回执丢失专项进入目标场景前中断执行。未观察到首次回执丢失、原作业查回或终态恢复。仅卸载本轮候选并确认 Launcher 前台；已采集的标记窗口未见目标包崩溃。记录位于 `/private/tmp/aggregate-first-receipt-device.l0daSB/product-lost-receipt.log`。生产 Host、正式签名与 16 KiB 实机仍开放。

### 2026-12-09 · 运行失败提示按执行位置显示

运行页使用连接声明的实际执行目标选择 CLI 缺失和权限拒绝提示。已知执行目标为配对 Mac 时保留 Host 指引，本机或目标尚未确认时显示通用执行端和连接授权指引。14 项运行页 Widget 测试及三个文件的定向 analyze 通过，覆盖本机和配对 Mac 两类提示。此轮未构建或安装，生产 WSS 错误矩阵仍开放。

### 2026-12-09 · 新版普通候选本机 HTTP MCP

在 4 KiB LGE-AN10 上使用 98904b9 归档的 `ba6f047` 普通包名候选，安装前确认桌面前台及主用户无普通包，安装后四片回读哈希与报告 `7d45910f914be27d786d8c4b862472040add0e0a760882e3ab55a4c9d83c4f72` 一致。使用 ADB reverse 的临时回环 HTTP 夹具。产品 UI 完成测试、保存、工具发现和调用，夹具收到 initialize、initialized、tools/list 与 tools/call，结果显示 `A7-RELEASE-HTTP-ECHO-OK`。目标包标记窗口崩溃审计通过，仅卸载本轮普通包并移除临时转发，复查桌面前台。

运行命令为仓库根目录 `PYTHONDONTWRITEBYTECODE=1 python3 -u /private/tmp/aggregate-a7-current-http.iPfw3h/check.py`，退出 0。日志 `check.log` SHA-256 `1479cca856e1670f237e90602d5fc7f986c31d3d8dd6fb51a70f4b70e155698a`，同目录 `http-echo-result.png` SHA-256 `e8ca00fe7123ec4467d07c9f249b5213cfa8379cfd27b8dd4747183531b710ef`。范围限回环 HTTP 成功路径，不覆盖 A7 的失败恢复文案、生产 WSS 或 16 KiB。

### 2026-12-09 · 普通候选本机 HTTP MCP 明确失败

在同一 4 KiB LGE-AN10 及 98904b9 普通候选四分包上，回环 HTTP 夹具正常握手并发现工具，收到一次 `tools/call` 后以 HTTP 200 返回协议层 `isError: true` 和固定诊断。产品结果页显示「运行失败」、夹具诊断和「刷新连接或能力列表」，未出现「结果待确认」。四分包安装回读一致，目标包标记窗口崩溃审计通过，测试包及临时转发清理完成，Launcher 前台。

仓库根执行 `PYTHONDONTWRITEBYTECODE=1 python3 -u /private/tmp/aggregate-a7-current-http-error.Yc3lrG/check.py`，退出 0。日志 SHA-256 `dfefbdd8ef5e42c795d4fd96363f6c9a85ebf516e99a9284c0143fa6d8bb6cec`；同目录截图 `http-tool-error-result.png` SHA-256 `aa83701ad7cc02ea227072a8be1d45303183b34b578fc37c1540200deea5d3bb`。限收到明确 MCP 工具错误结果；独立的连接断线、HTTP 鉴权失败、生产 WSS 与 16 KiB 不由本轮验收。

### 2026-12-09 · HTTP 调用被拒后的凭据边界

新增 Android RuntimePort 回环测试，正常握手并保存连接后才拒绝工具 POST。无 OAuth 元数据的服务夹具实际走 403，确认收到一次带合成 Bearer Token 的 POST。客户端保留「结果待确认」与权限诊断，活动记录及捕获的 MCP 日志不含该 Token 或合成工具输入。17 项 HTTP 定向回归及静态分析通过，日志 `/private/tmp/aggregate-a7-http-call-auth.log`。本轮只补测试，未验证生产 Host 或真机。

随后增加带标准 Bearer 挑战的 401 夹具，并修正上一轮 403 用例遗漏的输入接线：服务端现在读取并断言两轮 POST 实际携带合成工具输入，再返回各自失败状态。Android 分别显示认证失败与访问被拒，局部运行记录和捕获的日志不回显合成 Token 或工具输入。18 项通过，定向 analyze 通过，日志 `/private/tmp/aggregate-a7-http-call-bearer.log`。本轮只更新回环测试。

### 2026-12-09 · 普通候选本机 HTTP 调用 401 真机复验

用 c35d75b 的严格隔离普通候选四分包在 LGE-AN10 4 KiB 验收。连接握手和发现正常，回环夹具验证工具 POST 只到达一次且携带合成 Bearer Token，然后返回带标准 Bearer 挑战的 HTTP 401。产品显示「结果待确认」，展开错误详情可见「MCP 认证失败，请检查 Bearer Token」，结果页未回显合成 Token 或响应正文。四片安装回读、目标包标记窗口崩溃审计和临时转发清理均通过，测试包已卸载，Launcher 前台。

首轮未展开错误详情，脚本等待诊断超时并清理；通过轮调整为先展开该详情，退出 0。首轮日志 `/private/tmp/aggregate-a7-release-call-401.xFUDW4/check.log`；通过日志 `/private/tmp/aggregate-a7-release-call-401-expanded.k2bZQa/check.log` SHA-256 `d77a765c78c63e2ccde1dd2cb049f2e78a33b00d269d9bd24301d894a0919333`，同目录留存 `result.xml` 和 `http-call-401-result.png`。范围为回环 HTTP、合成凭据和结果页；生产 WSS 及所有日志面的脱敏不由本轮设备复验。

### 2026-12-09 · HTTP 调用结果页直接显示认证与权限指引

Android 本机 HTTP MCP 调用收到 401 或 403 后，保留 `outcomeUnknown` 和原有活动检查入口。运行时标记认证或访问拒绝，结果页据此直接显示检查 Bearer Token 或账号权限的操作指引，同时要求确认原操作状态再决定是否重跑。通用传输失败与生产 Host 恢复分支维持原有语义。26 项回环与 Widget 测试通过，覆盖运行状态、活动记录错误阶段、折叠详情时可见指引及单次派发。定向分析通过，日志 `/private/tmp/aggregate-a7-http-call-recovery.log`。本轮未重建或操作设备。

以 `24425ac` 构建普通包名 arm64 严格隔离候选，APK SHA-256 `600dc3ed9ca016a2a57ee9a66fc36423f46cbb2b89483b9a4ad14518e3c6d9f5`、AAB `cdd07152f8bef376ce8fec294619060f585592a47d2a5ff05ab81e8524f1565b`。1788 项载荷、四片测试签名、清单身份和静态 16 KiB 对齐通过，配套报告 SHA-256 `2a718847f2ed8ff2287d112ec4ca08d8725dbab09e0a30b125bfc7666944b940`。

LGE-AN10 4 KiB 两轮分别实装四片并回读一致，经同一回环夹具验证各一次工具 POST。401 和 403 均保持「结果待确认」，在未展开详情时分别可见检查 Bearer Token 和账号权限的提示。结果页无合成凭据或响应正文，两轮均通过目标包标记窗口崩溃审计，结束清理测试包及临时转发并返回桌面。证据目录 `/private/tmp/aggregate-a7-inline-recovery-release.e0eTKE`，401 与 403 子目录的日志 SHA-256 分别是 `803c65ebab6bf0c49314ffcdda81ef8ab552396e18b0334cfa8ee367b62a7a3d` 和 `343315eeb0f8e06eb0535b6a351b09983a761801b22911038abd0f4435e7571e`，各有结果 XML 与截图。范围为回环 HTTP 和测试签名 4 KiB，生产 WSS 和实体 16 KiB 仍开放。

### 2026-12-09 · 24425ac 本机 HTTP 工具失败后再次调用

使用 A8 页首哈希绑定的 24425ac 普通 arm64 候选四片，实测 LGE-AN10 4 KiB。安装前桌面前台、用户 0 无同名包；无覆盖安装，固定测试证书与逐片设备回读哈希通过。临时回环 HTTP 夹具收到两次明确发起的 tools/call。第一次返回 HTTP 200 和 isError=true，界面显示运行失败、固定诊断和刷新提示。第二次从「最近使用」重新打开同一工具，未重建连接，返回固定文本并显示运行成功。两次结果均无「结果待确认」，夹具合计收到两次调用。Runner 退出 0，标记窗口目标包崩溃审计通过，测试包、临时转发和夹具均已清理。

首轮只到第一次失败。返回工作台后两处同名项让测试定位中止，清理成功。复跑限定「最近使用」项。首轮日志 `/private/tmp/aggregate-24425ac-http-tool-recovery.TFC8iO/check.log` SHA-256 `f88b9f32a56793557e2faf5e2cbc32bf7b1f1a076b68b900ba12b16b0157c47c`。通过轮目录 `/private/tmp/aggregate-24425ac-http-recovery-retry.WmUKjB/` 保存日志、两次结果 XML、截图和脚本，其 `check.log` SHA-256 `4c29e0dd686fb88f5922d303f664d6352cabf533919cb9f58002e67da41eafa6`。从仓库根以 `ALLOW_DEVICE_TEST=1 PYTHONDONTWRITEBYTECODE=1 python3 -u /private/tmp/aggregate-24425ac-http-recovery-retry.WmUKjB/check.py` 运行，ADB 在 PATH。范围限回环 HTTP 协议层工具失败与手动再次调用。
