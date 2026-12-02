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
- Total across the runs: 132 tests passed.

The parallel launch of the last three Widget checks initially raced over Flutter's shared `build/native_assets` manifest and two commands exited before test discovery. Running those checks serially succeeded without cleaning or modifying the generated build directory. There were no assertion failures in the completed runs.

## Verification boundary

The tests exercise Dart protocol, authorization, persistence, setup, reconnect and error-state behavior with fixture identities, in-memory state, temporary files, a sandbox setup port, and local loopback WSS. They do not invoke macOS Keychain or a physical Android Keystore. The offline/invalid-token/Node-missing Widget case injects `RunEvent.failed` from a fake runtime; the saved Host connection tests do not connect to a production Host.

These results strengthen local A5/A7 regression coverage. They do not satisfy A5.4/A5.5 production Host pairing and business RPC acceptance, or A7.6's device walkthrough and screenshots for production Host errors. Accessibility tests were not run. No emulator, device/ADB, Keychain, production Host, or LAN service was used.
