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

These results strengthen local A5/A7 regression coverage. They do not satisfy A5.4/A5.5 production Host pairing and business RPC acceptance, or A7.6's device content-scroll confirmation and production Host error walkthrough/screenshots. No dedicated Android accessibility suite was run.

An unrestricted attempt to run the full Flutter suite entered `macos_dynamic_backdrop_text_contrast_test.dart`, which is outside the agreed A7 scope. It reported one glass-button contrast failure (4.002652 against that test's 4.5 threshold); 397 tests had passed when the run ended with exit code 1. The suite did not complete, this macOS contrast result is not Android acceptance evidence, and no source or test was changed to address it.

No emulator, device/ADB, Keychain, production Host, or LAN service was used for these runs.

## 2026-12-03 WSS failure identity-read ordering

- Re-ran `flutter test --no-pub test/android_host_pairing_client_test.dart --plain-name 'does not load device identity until WSS is established'`: 1/1 passed. The case injects `hostUnavailable` and `tlsPinMismatch` through the fake connector, exercises both `requestPairing` and `authenticate`, and asserts the fake identity load count remains zero and no socket is handed off.
- This verifies the pairing-client ordering at the fake connector seam. `android_host_socket_connector_test.dart` separately covers certificate pin mismatch with a local TLS fixture; the combined case does not claim a production Host or Keychain run. A5.4 remains open for production Host pairing and identity lifecycle acceptance.
- No macOS Keychain, Android Keystore, device/ADB, Host, LAN, or UI was accessed.

## 2026-12-03 A7 short-pane system-inset recalibration

- A read-only LGE-AN10 `dumpsys activity activities` snapshot reported the Android `statusBars` frame as `[0,0][1312,141]`; display-cutout frame height was also 141px. At DPR 2.976 this is about 47.38dp. This is an OS-reported frame, not a direct Flutter `MediaQuery.fromView` measurement.
- Updated `android_workspace_short_pane_test.dart` to set `FakeViewPadding.top` to the reported 141 physical pixels instead of the earlier 24dp approximation. The existing 1312×1417 CLI and HTTP-only cases still scroll their actions into view and tap the expected connection kind. The 1653px case starts at offset zero and asserts that the HTTP-only message intersects the viewport while its lower edge remains outside.
- `nice -n 19 flutter test --no-pub test/android_workspace_short_pane_test.dart`: 3/3 passed. `dart format` reported 0 changed; `dart analyze test/android_workspace_short_pane_test.dart` reported no issues. No product code changed.
- This is a Widget viewport simulation calibrated to an Android OS frame. The Flutter app's actual `MediaQuery` inset remains unread, and this does not establish a stable real split, device content-area gesture, or A7.6 production Host error matrix. The device state was observed read-only on the full-screen Host invitation/offline page; no input was sent.
