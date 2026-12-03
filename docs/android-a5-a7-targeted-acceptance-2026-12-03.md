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
