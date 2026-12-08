import base64
from contextlib import redirect_stdout
import hashlib
from io import StringIO
import json
import os
from pathlib import Path
import tempfile
import threading
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile

from run_android_host_setup_e2e import redact_fixture_key

from run_android_a4_user_package_test import (
    APK_PATH,
    EXPECTED_APPLICATION_ID,
    EXPECTED_SERIAL,
    NPM,
    HOST_IDENTITY,
    HTTP_STATUS,
    STDIO,
    ISOLATED_CLI,
    validate_isolated_cli_artifact,
    validate_stdio_artifact,
    PreflightError,
    _CrashLogCapture,
    _start_crash_audit,
    _finish_crash_audit,
    _cleanup_package,
    _forward_flutter_output,
    _package_crash_lines,
    _libc_signal_summaries,
    _package_path,
    _top_resumed_activity,
    dart_defines,
    build_flutter_drive_command,
    flutter_build_command,
    gradle_environment,
    run_device_test,
    preflight_device,
    validate_apk_identity,
    validate_node26_apk,
    validate_node26_headers,
)


class Node26HeaderInventoryTests(unittest.TestCase):
    def setUp(self):
        self.source = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.header = self.source / "node-v26.14.0" / "src" / "node.h"
        self.header.parent.mkdir(parents=True)
        self.header.write_bytes(b"pinned header")
        self.relative = self.header.relative_to(self.source).as_posix()
        self.hashes = {self.relative: hashlib.sha256(self.header.read_bytes()).hexdigest()}
        encoded = json.dumps(self.hashes, sort_keys=True, separators=(",", ":")).encode()
        self.enterContext(patch(
            "run_android_a4_user_package_test.NODE26_HEADER_INVENTORY_SHA256",
            hashlib.sha256(encoded).hexdigest(),
        ))

    def test_accepts_exact_inventory_and_rejects_a_missing_file(self):
        validate_node26_headers(self.source, self.hashes, 1)
        self.header.unlink()
        with self.assertRaisesRegex(PreflightError, "missing Node 26 source inputs"):
            validate_node26_headers(self.source, self.hashes, 1)

    def test_rejects_modified_header_with_a_matching_local_manifest(self):
        self.header.write_bytes(b"edited header")
        changed = {self.relative: hashlib.sha256(self.header.read_bytes()).hexdigest()}
        with self.assertRaisesRegex(PreflightError, "differs from the pinned source archive"):
            validate_node26_headers(self.source, changed, 1)
        with self.assertRaisesRegex(PreflightError, "source input hash mismatch"):
            validate_node26_headers(self.source, self.hashes, 1)

    def test_rejects_extra_files_and_symlinks(self):
        extra = self.header.with_name("unlisted.h")
        extra.write_bytes(b"extra")
        with self.assertRaisesRegex(PreflightError, "unexpected Node 26 source input"):
            validate_node26_headers(self.source, self.hashes, 1)
        extra.unlink()
        extra.symlink_to(self.header)
        with self.assertRaisesRegex(PreflightError, "unexpected symlink"):
            validate_node26_headers(self.source, self.hashes, 1)


class DevicePreflightTests(unittest.TestCase):
    def prepare_device(self, *, serial="physical16", page_size="16384", emulated=False,
                       top="com.example.home/.Launcher", abi="arm64-v8a"):
        def adb(_serial, *args):
            if args[:3] == ("shell", "getprop", "ro.product.cpu.abilist64"):
                return abi
            if args[:2] == ("shell", "getprop"):
                return "1" if emulated else ""
            if args == ("shell", "getconf", "PAGE_SIZE"):
                return page_size
            if args[:3] == ("shell", "cmd", "package"):
                return "priority=0\ncom.example.home/.Launcher"
            if args[:2] == ("shell", "dumpsys"):
                return f"topResumedActivity=ActivityRecord{{abc u0 {top} t1}}"
            self.fail(f"Unexpected ADB command {args}")

        self.enterContext(patch(
            "run_android_a4_user_package_test.subprocess.run",
            return_value=SimpleNamespace(
                returncode=0, stdout=f"List of devices attached\n{serial} device usb:1\n",
            ),
        ))
        self.enterContext(patch("run_android_a4_user_package_test._adb", side_effect=adb))
        self.enterContext(patch("run_android_a4_user_package_test._package_path", return_value=()))
        self.enterContext(patch(
            "run_android_a4_user_package_test._ordinary_package_snapshot", return_value=((), ()),
        ))

    def test_accepts_explicit_16k_physical_device_and_records_launcher(self):
        self.prepare_device()
        snapshot = preflight_device("physical16", 16384)
        self.assertEqual(snapshot["pageSize"], "16384")
        self.assertEqual(snapshot["homeComponent"], "com.example.home/.Launcher")

    def test_rejects_4k_when_16k_was_explicit(self):
        self.prepare_device(page_size="4096")
        with self.assertRaisesRegex(PreflightError, "expected PAGE_SIZE=16384"):
            preflight_device("physical16", 16384)

    def test_rejects_emulator_even_if_page_size_matches(self):
        self.prepare_device(emulated=True)
        with self.assertRaisesRegex(PreflightError, "physical Android hardware"):
            preflight_device("physical16", 16384)

    def test_refuses_device_that_is_not_on_its_home_screen(self):
        self.prepare_device(top="com.example.home/.LauncherOther")
        with self.assertRaisesRegex(PreflightError, "Home screen"):
            preflight_device("physical16", 16384)

    def test_existing_4k_device_is_still_the_default(self):
        self.prepare_device(serial=EXPECTED_SERIAL, page_size="4096")
        self.assertEqual(preflight_device(EXPECTED_SERIAL)["pageSize"], "4096")


class HostFixtureKeyRedactionTests(unittest.TestCase):
    def test_redacts_raw_and_command_line_forms(self):
        key = "synthetic fixture key"
        encoded = base64.b64encode(key.encode()).decode()
        diagnostic = f"fixture failed: {key}; --dart-define=fixture={encoded}"
        self.assertEqual(
            redact_fixture_key(diagnostic, key),
            "fixture failed: [fixture key redacted]; --dart-define=fixture=[fixture key redacted]",
        )


class AndroidWithoutNodeCaseTests(unittest.TestCase):
    def test_scenarios_use_isolated_package_without_node(self):
        for scenario in (HTTP_STATUS, HOST_IDENTITY):
            with self.subTest(target=scenario.target):
                with patch.dict(os.environ, {"A4_NODE26_PROBE": "1"}):
                    env = gradle_environment(scenario)
                self.assertEqual(env["ORG_GRADLE_PROJECT_aggregateIsolatedIntegration"], "true")
                self.assertEqual(env["ORG_GRADLE_PROJECT_a3Probe"], "false")
                self.assertEqual(env["ORG_GRADLE_PROJECT_a4Node26Probe"], "false")
                build = flutter_build_command("/flutter", scenario)
                drive = build_flutter_drive_command("/flutter", "serial", scenario)
                self.assertIn(scenario.target, build)
                self.assertIn("--target=" + scenario.target, drive)
                for define in scenario.defines:
                    self.assertIn(define, build)
                    self.assertIn(define, drive)


class StdioCaseTests(unittest.TestCase):
    def test_case_selects_matching_entrypoint_and_defines_for_build_and_drive(self):
        build = flutter_build_command("/flutter", STDIO)
        drive = build_flutter_drive_command("/flutter", "serial", STDIO)
        self.assertIn(STDIO.target, build)
        self.assertIn("--target=" + STDIO.target, drive)
        for command in (build, drive):
            self.assertIn("--dart-define=A4_STDIO_BINDER_TEST=true", command)
            self.assertNotIn("--dart-define=A4_LIVE_NPM_TEST=true", command)
        self.assertIn(NPM.target, flutter_build_command("/flutter"))

    def test_only_selected_completion_marker_counts(self):
        seen = threading.Event()
        with redirect_stdout(StringIO()):
            _forward_flutter_output(StringIO(NPM.marker + "\nAll tests passed\n"), seen, STDIO.marker)
            self.assertFalse(seen.is_set())
            _forward_flutter_output(StringIO(STDIO.marker + "\n"), seen, STDIO.marker)
            self.assertTrue(seen.is_set())

    def test_apk_must_contain_both_private_worker_and_stdio_kernel(self):
        good = ('E: service (line=93)\n'
                '  A: android:name(0x01010003)="io.github.guog962464.aggregate.nodeprobe.NodeStdioService"\n'
                '  A: android:exported(0x01010010)=(type 0x12)0x0\n'
                '  A: android:process(0x01010011)=":mcp_node"\n')
        primary = good
        secondary = primary.replace("NodeStdioService", "SecondNodeStdioService").replace(":mcp_node", ":mcp_node_2")
        good = primary + secondary
        with tempfile.TemporaryDirectory() as temp:
            apk = Path(temp) / "test.apk"
            def write_kernel(value):
                with zipfile.ZipFile(apk, "w") as out:
                    out.writestr("assets/flutter_assets/kernel_blob.bin", value)
            write_kernel(STDIO.marker)
            validate_stdio_artifact(good, apk)
            for bad in (primary, secondary, primary + primary, good.replace(":mcp_node_2", ":mcp_node"),
                        primary + secondary.replace("0x12)0x0", "0x12)0xffffffff"), good.replace(":mcp_node", ":node"), good.replace("0x12)0x0", "0x12)0xffffffff"),
                        good.replace("NodeStdioService", "OtherService")):
                with self.assertRaises(PreflightError):
                    validate_stdio_artifact(bad, apk)
            write_kernel(NPM.marker)
            with self.assertRaises(PreflightError):
                validate_stdio_artifact(good, apk)


class IsolatedCliCaseTests(unittest.TestCase):
    def test_cli_preflight_requires_isolated_worker_and_matching_entrypoint(self):
        good = ('E: service (line=93)\n'
                '  A: android:name(0x01010003)="io.github.guog962464.aggregate.nodeprobe.NodeIsolatedCliService"\n'
                '  A: android:exported(0x01010010)=(type 0x12)0x0\n'
                '  A: android:process(0x01010011)=":isolated_cli"\n'
                '  A: android:isolatedProcess(0x010103a9)=(type 0x12)0xffffffff\n')
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / "test.apk"
            with zipfile.ZipFile(apk, "w") as out:
                out.writestr("assets/flutter_assets/kernel_blob.bin", ISOLATED_CLI.marker)
            validate_isolated_cli_artifact(good, apk)
            for bad in (good.replace("0xffffffff", "0x0"), good.replace(":isolated_cli", ":node"),
                        good.replace("0x0\n", "0xffffffff\n"), good + good):
                with self.assertRaises(PreflightError):
                    validate_isolated_cli_artifact(bad, apk)
            with zipfile.ZipFile(apk, "w") as out:
                out.writestr("assets/flutter_assets/kernel_blob.bin", STDIO.marker)
            with self.assertRaises(PreflightError):
                validate_isolated_cli_artifact(good, apk)


class ApkIdentityTests(unittest.TestCase):
    def setUp(self):
        self.metadata = {
            "applicationId": EXPECTED_APPLICATION_ID,
            "variantName": "debug",
            "elements": [{"outputFile": "app-debug.apk"}],
        }
        self.badging = (
            "package: name='io.github.guog962464.aggregate.integration' "
            "versionCode='8' versionName='0.3.7'\n"
            "launchable-activity: name='io.github.guog962464.aggregate.MainActivity'\n"
        )
        self.manifest = (
            "E: manifest\n"
            "  A: package=\"io.github.guog962464.aggregate.integration\"\n"
            "  E: application\n"
            "    E: activity\n"
            "      A: android:name=\"io.github.guog962464.aggregate.MainActivity\"\n"
        )

    def test_accepts_exact_isolated_flutter_test_apk(self):
        validate_apk_identity(self.metadata, self.badging, self.manifest)

    def test_rejects_binary_whose_manifest_targets_the_ordinary_app(self):
        wrong_badging = self.badging.replace(
            "io.github.guog962464.aggregate.integration",
            "io.github.guog962464.aggregate",
            1,
        )
        wrong_manifest = self.manifest.replace(
            "io.github.guog962464.aggregate.integration",
            "io.github.guog962464.aggregate",
            1,
        )
        with self.assertRaises(PreflightError):
            validate_apk_identity(self.metadata, wrong_badging, wrong_manifest)

    def test_rejects_metadata_that_does_not_name_debug_output(self):
        wrong_metadata = {**self.metadata, "applicationId": "io.example.other"}
        with self.assertRaises(PreflightError):
            validate_apk_identity(wrong_metadata, self.badging, self.manifest)

    def test_rejects_an_unexpected_android_instrumentation_target(self):
        instrumented = self.manifest.replace(
            "  E: application\n",
            "  E: instrumentation\n"
            "    A: android:targetPackage=\"io.github.guog962464.aggregate\"\n"
            "  E: application\n",
        )
        with self.assertRaises(PreflightError):
            validate_apk_identity(self.metadata, self.badging, instrumented)


class Node26ApkTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.apk = Path(directory.name) / "app-debug.apk"
        self.entries = {
            "lib/arm64-v8a/libnode.so": b"node",
            "lib/arm64-v8a/libc++_shared.so": b"libc++",
            "lib/arm64-v8a/libaggregate_node_probe.so": b"probe",
            "assets/a4-user-package-probe.js": b"entry",
            "assets/a4-npm-cli/bin/npm-cli.js": b"npm",
            "assets/a4-npm-generated/envelope.js": b"envelope",
            "assets/a4-npm-manifest.json": b"{}",
        }
        hashes = {
            name: hashlib.sha256(self.entries[f"lib/arm64-v8a/{name}"]).hexdigest()
            for name in ("libnode.so", "libc++_shared.so")
        }
        self.enterContext(patch("run_android_a4_user_package_test.NODE26_LIBRARIES", hashes))
        self.notice = "assets/a4-node26-notices/Node-v26.14.0-LICENSE.txt"
        self.entries[self.notice] = b"node license"
        self.enterContext(patch("run_android_a4_user_package_test.NODE26_NOTICES", {
            "Node-v26.14.0-LICENSE.txt": hashlib.sha256(self.entries[self.notice]).hexdigest(),
        }))

    def test_rejects_replaced_notice(self):
        self.entries[self.notice] = b"old license"
        self.write_apk()
        with self.assertRaisesRegex(PreflightError, "notice hash mismatch"):
            validate_node26_apk(self.apk)


    def write_apk(self):
        with zipfile.ZipFile(self.apk, "w") as archive:
            for name, data in self.entries.items():
                archive.writestr(name, data)

    def test_accepts_pinned_embedded_runtime(self):
        self.write_apk()
        validate_node26_apk(self.apk)

    def test_rejects_a_stale_packaged_node_library(self):
        self.entries["lib/arm64-v8a/libnode.so"] = b"stale"
        self.write_apk()
        with self.assertRaisesRegex(PreflightError, "library hash mismatch"):
            validate_node26_apk(self.apk)

    def test_rejects_missing_npm_asset(self):
        del self.entries["assets/a4-npm-generated/envelope.js"]
        self.write_apk()
        with self.assertRaisesRegex(PreflightError, "envelope.js"):
            validate_node26_apk(self.apk)


class FlutterCommandTests(unittest.TestCase):
    def test_build_and_drive_use_the_same_dart_defines(self):
        build = flutter_build_command("/flutter")
        drive = build_flutter_drive_command("/flutter", "AEMN022427001360")
        defines = [item for item in build if item.startswith("--dart-define=")]
        drive_defines = [item for item in drive if item.startswith("--dart-define=")]
        self.assertEqual(defines, drive_defines)

    @patch.dict(os.environ, {"A4_EXPECTED_NODE_VERSION": "v26.14.0"})
    def test_expected_node_version_is_passed_to_build_and_drive(self):
        expected = "--dart-define=A4_EXPECTED_NODE_VERSION=v26.14.0"
        self.assertIn(expected, flutter_build_command("/flutter"))
        self.assertIn(
            expected,
            build_flutter_drive_command("/flutter", "AEMN022427001360"),
        )

    @patch.dict(
        os.environ,
        {
            "A4_NODE26_PROBE": "1",
            "A4_EXPECTED_NODE_VERSION": "v26.14.0",
            "A4_NODE26_INPUT_ROOT": "relative-node-inputs",
        },
    )
    def test_node26_build_requires_an_absolute_prepared_input_root(self):
        with self.assertRaisesRegex(PreflightError, "absolute directory"):
            gradle_environment()

    @patch.dict(
        os.environ,
        {
            "A4_NODE26_PROBE": "1",
            "A4_NODE26_INPUT_ROOT": "/tmp/node26-inputs",
        },
    )
    def test_node26_build_requires_the_expected_runtime_version(self):
        with self.assertRaisesRegex(PreflightError, "A4_EXPECTED_NODE_VERSION"):
            gradle_environment()

    def test_drive_uses_the_exact_prebuilt_apk_and_isolated_test_driver(self):
        command = build_flutter_drive_command("/flutter", "AEMN022427001360")
        self.assertIn("drive", command)
        self.assertIn("--driver=test_driver/integration_test.dart", command)
        self.assertIn(
            "--target=integration_test/android_node_probe_test.dart",
            command,
        )
        self.assertIn(f"--use-application-binary={APK_PATH}", command)
        self.assertNotIn("test", command)
        self.assertNotIn("--no-uninstall", command)
        self.assertIn("--dart-define=A3_PROBE_ENABLED=true", command)
        self.assertIn("--dart-define=A4_LOCAL_NODE_LAB=true", command)
        self.assertIn("--dart-define=A4_LIVE_NPM_TEST=true", command)
        self.assertEqual(command[-1], "AEMN022427001360")

    def test_flutter_output_confirms_live_semver_case_completed(self):
        marker_seen = threading.Event()
        output = StringIO()
        with redirect_stdout(output):
            _forward_flutter_output(
                StringIO("A4 live test\nflutter: A4_LIVE_NPM_TEST_COMPLETED\n"),
                marker_seen,
            )
        self.assertTrue(marker_seen.is_set())
        self.assertIn("A4_LIVE_NPM_TEST_COMPLETED", output.getvalue())

    def test_start_marker_alone_does_not_confirm_completion(self):
        marker_seen = threading.Event()
        with redirect_stdout(StringIO()):
            _forward_flutter_output(StringIO("A4_LIVE_NPM_TEST_STARTED\nAll tests passed\n"), marker_seen)
        self.assertFalse(marker_seen.is_set())


class DeviceCrashAuditTests(unittest.TestCase):
    START = "A4_DEVICE_TEST_START_run123"
    END = "A4_DEVICE_TEST_END_run123"

    def test_finds_destroyed_mutex_abort_for_isolated_node_process(self):
        logcat = "\n".join(
            (
                f"1796350000.000  100  100 I {CRASH_TAG}: {self.START}",
                "1796350001.000  501  501 F DEBUG: pid: 23787, tid: 23901, "
                "name: a3-event-reader >>> "
                "io.github.guog962464.aggregate.integration:node <<<",
                "1796350001.100 23787 23901 E libc: FORTIFY: "
                "pthread_mutex_lock called on a destroyed mutex",
                "1796350001.200  501  501 F DEBUG: Fatal signal 6 (SIGABRT), "
                "pid 23787 (io.github.guog962464.aggregate.integration:node)",
                f"1796350002.000  100  100 I {CRASH_TAG}: {self.END}",
            )
        )
        crashes = _package_crash_lines(logcat, self.START, self.END)
        self.assertEqual(len(crashes), 2)
        self.assertIn("destroyed mutex", crashes[0])
        self.assertIn("SIGABRT", crashes[1])

    def test_oem_isolated_service_process_matches_app_without_matching_reporter(self):
        owner = EXPECTED_APPLICATION_ID + ":isolated_cli:io.github.guog962464.aggregate.nodeprobe.NodeIsolatedCliService"
        start = f"1796350000.000 100 100 I {CRASH_TAG}: {self.START}"
        death = "1796350001.100 23787 23901 F libc: Fatal signal 6 (SIGABRT)"
        reporter_crash = "1796350001.150 501 501 F libc: Fatal signal 6 (SIGABRT)"
        native_event = f"1796350001.200 501 501 I am_crash: [501,0,{owner},0,Native crash,Aborted,unknown,0,0]"
        unrelated = native_event.replace(EXPECTED_APPLICATION_ID, EXPECTED_APPLICATION_ID + ".other")
        end = f"1796350002.000 100 100 I {CRASH_TAG}: {self.END}"
        window = "\n".join([
            start,
            f"1796350001.000 501 501 I am_proc_start: [0,23787,99672,{owner},service,{{}}]",
            death, reporter_crash, native_event, unrelated, end,
        ])
        self.assertEqual(_package_crash_lines(window, self.START, self.END), [death, native_event])

    def capture_lines(self, lines, package=EXPECTED_APPLICATION_ID):
        capture = _CrashLogCapture.__new__(_CrashLogCapture)
        capture.package = package
        capture.start, capture.end, capture.ready_marker = self.START, self.END, "READY"
        capture.drain_marker, capture.drained = "DRAIN", threading.Event()
        capture.started, capture.ended, capture.ready = (threading.Event() for _ in range(3))
        capture.error, capture.lines = None, []
        capture.process = SimpleNamespace(stdout=StringIO("\n".join(lines)))
        capture._read()
        return capture

    def crash_report(self, records):
        capture = self.capture_lines([
            f"1.0 1 1 I {CRASH_TAG}: READY",
            f"2.0 1 1 I {CRASH_TAG}: {self.START}",
            *records,
            f"4.0 1 1 I {CRASH_TAG}: {self.END}",
        ])
        capture.reader = SimpleNamespace(is_alive=lambda: False)
        capture.close = lambda: None
        capture.marker = lambda *_: None
        with patch("time.sleep"), redirect_stdout(StringIO()):
            return " ".join(_finish_crash_audit(capture))

    def test_debuggerd_signal_and_frames_from_target_thread_without_libc_fatal_line(self):
        header = f"pid: 500, tid: 510, name: a3-event-reader  >>> {EXPECTED_APPLICATION_ID}:node <<<"
        records = [
            f"2.1 900 901 F DEBUG : {header}",
            "2.2 900 901 F DEBUG : signal 6 (SIGABRT), code -1 (SI_QUEUE), fault addr --------",
            "2.3 900 901 F DEBUG : backtrace:",
            "2.3 850 855 F DEBUG : #00 pc bad0 /system/lib64/libc.so",
            "2.4 900 901 F DEBUG :   #00 pc 00001234  /private/secret/libc.so (abort+54) (BuildId: deadbeef)",
            "2.5 900 901 F DEBUG :   #01 pc 00005678  /private/secret/base.apk!libnode.so (sensitive symbol)",
            "2.6 900 901 F DEBUG : pid: 600, tid: 605, name: other >>> example.other <<<",
            "2.7 900 901 F DEBUG : #02 pc bad1 /system/lib64/libc.so",
        ]
        report = self.crash_report(records)
        for wanted in ("SIGABRT", "pid=500", "tid=510", "a3-event-reader", "libc.so", "00001234",
                       "deadbeef", "libnode.so", "00005678"):
            self.assertIn(wanted, report)
        for forbidden in ("bad0", "bad1", "/private", "sensitive symbol"):
            self.assertNotIn(forbidden, report)

    def test_tombstone_context_cannot_cross_package_or_window(self):
        header = "pid: 500, tid: 510, name: a3-event-reader >>> "
        for target, stamp in [(EXPECTED_APPLICATION_ID + ".other", "2.1"),
                              (EXPECTED_APPLICATION_ID + ":node", "1.9")]:
            with self.subTest(target=target, stamp=stamp):
                self.assertEqual(self.crash_report([
                    f"{stamp} 900 901 F DEBUG : {header}{target} <<<",
                    "2.2 900 901 F DEBUG : signal 6 (SIGABRT), code -1",
                    "2.3 900 901 F DEBUG : backtrace:",
                    "2.4 900 901 F DEBUG : #00 pc 00001234 /system/lib64/libc.so",
                ]), "")

    def test_frame_limit_window_and_diagnostic_dump_without_fatal_signal(self):
        reporter = "900 901 F DEBUG :"
        base = [f"2.1 {reporter} pid: 501, tid: 505, name: secret >>> {EXPECTED_APPLICATION_ID}:node <<<"]
        self.assertEqual(self.crash_report(base + [f"2.2 {reporter} signal 3 (SIGQUIT)"]), "")
        base += [f"2.2 {reporter} signal 6 (SIGABRT)", f"2.3 {reporter} backtrace:"]
        frames = [f"2.4 {reporter} #{i:02d} pc {i:08x} /data/private/undisclosed.so" for i in range(25)]
        report = self.crash_report(base + frames)
        self.assertIn("#23 <other> pc=", report)
        for forbidden in ("#24", "undisclosed", "secret"):
            self.assertNotIn(forbidden, report)
        report = self.crash_report(base + [f"4.1 {reporter} #00 pc bad9 /system/lib64/libc.so"])
        self.assertIn("no matching frames", report)
        self.assertNotIn("bad9", report)

    def test_simple_crash_output_omits_raw_message_and_prefix_siblings(self):
        def line(name):
            return f"2.5 80 81 F libc : Fatal signal 6 (SIGABRT) {name} arbitrary-private-text"
        self.assertEqual(self.crash_report([line(EXPECTED_APPLICATION_ID + ".test")]), "")
        report = self.crash_report([line(EXPECTED_APPLICATION_ID + ":node")])
        self.assertIn("SIGABRT", report)
        self.assertNotIn("arbitrary-private-text", report)

    def test_live_reader_keeps_target_crash_and_bounds_without_a_final_buffer_dump(self):
        lines = [
            f"1.0 1 1 I {CRASH_TAG}: READY",
            f"2.0 1 1 I {CRASH_TAG}: {self.START}",
            f"2.1 9 9 I Other: shell command mentions {self.START}",
            f"3.0 2 2 I am_proc_start: [0,501,11231,{EXPECTED_APPLICATION_ID}:node,service,x]",
            "3.1 501 505 F libc: Fatal signal 6 (SIGABRT)",
            f"4.0 1 1 I {CRASH_TAG}: {self.END}",
        ]
        capture = self.capture_lines(lines)
        self.assertTrue(capture.ready.is_set() and capture.ended.is_set())
        self.assertIsNone(capture.error)
        self.assertNotIn(lines[2], capture.lines)
        self.assertEqual(_package_crash_lines("\n".join(capture.lines), self.START, self.END), [lines[4]])

    def test_ordinary_audit_matches_only_ordinary_process(self):
        package = "io.github.guog962464.aggregate"
        fatal = "2.2 123 456 F libc: Fatal signal 6 (SIGABRT)"
        capture = self.capture_lines([
            f"1.0 1 1 I {CRASH_TAG}: {self.START}",
            f"2.0 8 8 I am_proc_start: [0,123,11231,{package}:node,service,x]",
            f"2.1 9 9 F DEBUG: pid: 123, tid: 456, name: main >>> {package}:node <<<",
            fatal,
            "2.3 9 9 F DEBUG: signal 6 (SIGABRT)",
            f"2.4 777 777 F libc: Fatal signal 6 (SIGABRT) {EXPECTED_APPLICATION_ID}:node",
            f"3.0 1 1 I {CRASH_TAG}: {self.END}",
        ], package=package)
        self.assertIsNone(capture.error)
        self.assertEqual(
            _package_crash_lines("\n".join(capture.lines), self.START, self.END, package),
            [fatal],
        )
        reports = capture.native.summaries(1.0, 3.0)
        self.assertEqual(len(reports), 1)
        self.assertIn(f"SIGABRT {package}:node pid=123", reports[0])

    def test_reader_drains_a_late_in_window_crash_after_end_marker(self):
        crash = f"2.000 44 44 F libc: Fatal signal 6 {EXPECTED_APPLICATION_ID}:node"
        capture = self.capture_lines([
            f"1.000 1 1 I {CRASH_TAG}: {self.START}",
            f"3.000 1 1 I {CRASH_TAG}: {self.END}",
            crash,
            f"4.000 44 44 F libc: SIGABRT {EXPECTED_APPLICATION_ID}:node",
        ])
        self.assertEqual(_package_crash_lines("\n".join(capture.lines), self.START, self.END), [crash])

    def test_reader_includes_crash_at_marker_millisecond(self):
        crash = f"3.000 44 44 F libc: SIGABRT {EXPECTED_APPLICATION_ID}:node"
        capture = self.capture_lines([
            f"1.000 1 1 I {CRASH_TAG}: {self.START}",
            crash,
            f"3.000 1 1 I {CRASH_TAG}: {self.END}",
        ])
        self.assertEqual(_package_crash_lines("\n".join(capture.lines), self.START, self.END), [crash])

    def test_live_audit_with_offline_adb_fixture(self):
        # The child emits only newly written records. There is no final ring buffer.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            binary = root / "adb"
            binary.write_text(
                "#!/usr/bin/env python3\n"
                "import sys, time, os\n"
                "path = os.environ['A4_FIXTURE_LOG']\n"
                "if sys.argv[3] == 'logcat':\n"
                "    with open(path) as stream:\n"
                "        while True:\n"
                "            line = stream.readline()\n"
                "            if line: print(line, end='', flush=True)\n"
                "            else: time.sleep(.01)\n"
                "elif sys.argv[3:5] == ['shell', 'log']:\n"
                "    with open(path, 'a') as stream:\n"
                "        stamp = time.time()\n"
                "        print(stamp, '1 1 I A4UserPackageRunner:', sys.argv[-1], file=stream)\n"
                "        if sys.argv[-1].startswith('A4_DEVICE_TEST_END_'):\n"
                f"            print(stamp, '501 501 F libc: Fatal signal 6 (SIGABRT) {EXPECTED_APPLICATION_ID}:node', file=stream)\n"
                f"            print(stamp, '910 911 F DEBUG : pid: 501, tid: 505, name: a3-event-reader >>> {EXPECTED_APPLICATION_ID}:node <<<', file=stream)\n"
                "            print(stamp, '910 911 F DEBUG : signal 6 (SIGABRT), code -1', file=stream)\n"
                "            print(stamp, '910 911 F DEBUG : backtrace:', file=stream)\n"
                "            print(stamp, '910 911 F DEBUG : #00 pc 2abc /apex/private/libc.so', file=stream)\n"
                "else: sys.exit(1)\n"
            )
            binary.chmod(0o700)
            log = root / "records"
            log.touch()
            with patch.dict(os.environ, {
                "PATH": tmp + os.pathsep + os.environ["PATH"],
                "A4_FIXTURE_LOG": str(log),
            }):
                capture = _start_crash_audit("fixture")
                try:
                    errors = _finish_crash_audit(capture)
                    self.assertRegex(" ".join(errors), "isolated app crash.*SIGABRT")
                    self.assertIn("thread=a3-event-reader #00 libc.so pc=2abc", " ".join(errors))
                    self.assertIsNotNone(capture.process.poll())
                finally:
                    if capture.process.poll() is None:
                        capture.close()

    def test_libc_signal_fallback_only_summarizes_attributed_matching_emitter(self):
        logcat = "\n".join((
            f"1.0 100 100 I {CRASH_TAG}: {self.START}",
            f"1.1 91 91 I am_proc_start: [0,23787,99672,{EXPECTED_APPLICATION_ID}:node,service,{{}}]",
            "1.2 23787 23812 F libc: Fatal signal 6 (SIGABRT), code -1 in "
            "tid 23812 (a3-event-reader), pid 23787 (ntegration:node) fixture-secret",
            "1.3 23787 23812 F libc: Fatal signal 6 (SIGABRT) in "
            "tid 3 (sensitive-thread), pid 23787 (ntegration:node) fixture-secret",
            "1.4 991 992 F libc: Fatal signal 6 (SIGABRT) in "
            "tid 992 (a3-event-reader), pid 991 (unrelated)",
            f"2.0 100 100 I {CRASH_TAG}: {self.END}",
        ))
        attributed = _package_crash_lines(logcat, self.START, self.END)
        self.assertEqual(_libc_signal_summaries(attributed), [
            "SIGABRT epoch=1.2 pid=23787 tid=23812 thread=a3-event-reader",
        ])

    def test_reader_requires_end_marker_even_if_stream_closes_cleanly(self):
        capture = self.capture_lines([f"1.0 1 1 I {CRASH_TAG}: {self.START}"])
        self.assertFalse(capture.ended.is_set())
        self.assertIn("ended before", capture.error)

    def test_ignores_unrelated_process_crash_in_same_log_window(self):
        logcat = "\n".join(
            (
                f"1796350000.000 100 100 I {CRASH_TAG}: {self.START}",
                "1796350001.000 501 501 E ActivityManager: Process com.cbdn.news "
                "(pid 22000) has crashed",
                "1796350001.100 22000 22001 F libc: Fatal signal 6 (SIGABRT)",
                f"1796350002.000 100 100 I {CRASH_TAG}: {self.END}",
            )
        )
        self.assertEqual(_package_crash_lines(logcat, self.START, self.END), [])

    def test_does_not_associate_package_mention_with_logcat_emitter_pid(self):
        logcat = "\n".join(
            (
                f"1796350000.000 100 100 I {CRASH_TAG}: {self.START}",
                "1796350001.000  501  501 E ActivityManager: Restarting process "
                "io.github.guog962464.aggregate.integration after package update",
                "1796350001.100  501  501 F libc: Fatal signal 6 (SIGABRT)",
                f"1796350002.000 100 100 I {CRASH_TAG}: {self.END}",
            )
        )
        self.assertEqual(_package_crash_lines(logcat, self.START, self.END), [])

    def test_ignores_old_isolated_app_crash_before_the_start_marker(self):
        logcat = "\n".join(
            (
                "1796349999.000 501 501 E ActivityManager: Process "
                "io.github.guog962464.aggregate.integration:node (pid 23787) has crashed",
                "1796349999.100 23787 23901 E libc: FORTIFY: "
                "pthread_mutex_lock called on a destroyed mutex",
                f"1796350000.000 100 100 I {CRASH_TAG}: {self.START}",
                f"1796350002.000 100 100 I {CRASH_TAG}: {self.END}",
            )
        )
        self.assertEqual(_package_crash_lines(logcat, self.START, self.END), [])

    def test_uses_marker_timestamps_when_logcat_buffers_are_not_ordered(self):
        logcat = "\n".join(
            (
                f"1796350000.000 100 100 I {CRASH_TAG}: {self.START}",
                f"1796350002.000 100 100 I {CRASH_TAG}: {self.END}",
                "1796350001.000 501 501 F DEBUG: pid: 23787, tid: 23901, "
                "name: a3-event-reader >>> "
                "io.github.guog962464.aggregate.integration:node <<<",
                "1796350001.100 23787 23901 E libc: FORTIFY: "
                "pthread_mutex_lock called on a destroyed mutex",
            )
        )
        crashes = _package_crash_lines(logcat, self.START, self.END)
        self.assertEqual(len(crashes), 1)
        self.assertIn("destroyed mutex", crashes[0])

    def test_treats_missing_log_markers_as_unknown(self):
        logcat = f"1796350000.000 100 100 I {CRASH_TAG}: {self.START}"
        with self.assertRaisesRegex(PreflightError, "status is unknown"):
            _package_crash_lines(logcat, self.START, self.END)

    def test_does_not_mistake_expected_node_process_exit_for_a_crash(self):
        logcat = "\n".join(
            (
                f"1796350000.000 100 100 I {CRASH_TAG}: {self.START}",
                "1796350001.000 501 501 I ActivityManager: Process "
                "io.github.guog962464.aggregate.integration:node (pid 23787) has died",
                f"1796350002.000 100 100 I {CRASH_TAG}: {self.END}",
            )
        )
        self.assertEqual(_package_crash_lines(logcat, self.START, self.END), [])


class DeviceTestExitTests(unittest.TestCase):
    @patch.dict("os.environ", {"ALLOW_DEVICE_TEST": "1"})
    @patch(
        "run_android_a4_user_package_test._start_crash_audit",
        return_value=("start", "end"),
    )
    @patch("run_android_a4_user_package_test._finish_crash_audit", return_value=[])
    @patch("run_android_a4_user_package_test._finish_device_test", return_value=[])
    @patch("run_android_a4_user_package_test.subprocess.Popen")
    def test_runner_returns_success_only_with_live_marker_and_clean_audit(
        self, popen, _finish, _audit, _start
    ):
        process = SimpleNamespace(
            stdout=StringIO("A4_LIVE_NPM_TEST_COMPLETED\n"),
            wait=lambda timeout: 0,
        )
        popen.return_value = process

        with redirect_stdout(StringIO()):
            self.assertEqual(run_device_test("/flutter", "serial", {}), 0)
            popen.return_value = SimpleNamespace(
                stdout=StringIO("A4_LIVE_NPM_TEST_STARTED\nAll tests passed\n"),
                wait=lambda timeout: 0,
            )
            with self.assertRaisesRegex(PreflightError, "completion marker"):
                run_device_test("/flutter", "serial", {})

    @patch.dict("os.environ", {"ALLOW_DEVICE_TEST": "1"})
    @patch(
        "run_android_a4_user_package_test._start_crash_audit",
        return_value=("start", "end"),
    )
    @patch(
        "run_android_a4_user_package_test._finish_crash_audit",
        return_value=["isolated app crash found in device log window: SIGABRT"],
    )
    @patch("run_android_a4_user_package_test._finish_device_test", return_value=[])
    @patch("run_android_a4_user_package_test.subprocess.Popen")
    def test_native_crash_fails_even_when_flutter_assertions_pass(
        self, popen, _finish, _audit, _start
    ):
        process = SimpleNamespace(
            stdout=StringIO("A4_LIVE_NPM_TEST_COMPLETED\n"),
            wait=lambda timeout: 0,
        )
        popen.return_value = process

        with redirect_stdout(StringIO()):
            with self.assertRaisesRegex(PreflightError, "isolated app crash.*SIGABRT"):
                run_device_test("/flutter", "serial", {})

    @patch.dict("os.environ", {"ALLOW_DEVICE_TEST": "1"})
    @patch(
        "run_android_a4_user_package_test._start_crash_audit",
        return_value=("start", "end"),
    )
    @patch(
        "run_android_a4_user_package_test._finish_crash_audit",
        return_value=["device crash status is unknown: logcat denied"],
    )
    @patch("run_android_a4_user_package_test._finish_device_test", return_value=[])
    @patch("run_android_a4_user_package_test.subprocess.Popen")
    def test_unknown_crash_status_fails_closed(
        self, popen, _finish, _audit, _start
    ):
        process = SimpleNamespace(
            stdout=StringIO("A4_LIVE_NPM_TEST_COMPLETED\n"),
            wait=lambda timeout: 0,
        )
        popen.return_value = process

        with redirect_stdout(StringIO()):
            with self.assertRaisesRegex(PreflightError, "status is unknown"):
                run_device_test("/flutter", "serial", {})


CRASH_TAG = "A4UserPackageRunner"


class CleanupTests(unittest.TestCase):
    @patch(
        "run_android_a4_user_package_test._package_path",
        side_effect=[("package:/x/base.apk",), ()],
    )
    @patch("run_android_a4_user_package_test._adb")
    @patch(
        "run_android_a4_user_package_test.subprocess.run",
        return_value=SimpleNamespace(returncode=0, stdout="Success\n", stderr=""),
    )
    def test_cleanup_confirms_isolated_package_was_removed(
        self, _run, adb, package_path
    ):
        _cleanup_package("serial", EXPECTED_APPLICATION_ID)
        package_path.assert_called_with("serial", EXPECTED_APPLICATION_ID)
        adb.assert_called_once_with(
            "serial",
            "shell",
            "am",
            "force-stop",
            EXPECTED_APPLICATION_ID,
            check=False,
            timeout=20,
        )

    @patch(
        "run_android_a4_user_package_test._package_path",
        side_effect=[("package:/x/base.apk",), ("package:/x/base.apk",)],
    )
    @patch("run_android_a4_user_package_test._adb")
    @patch(
        "run_android_a4_user_package_test.subprocess.run",
        return_value=SimpleNamespace(returncode=0, stdout="Success\n", stderr=""),
    )
    def test_cleanup_fails_if_isolated_package_remains(
        self, _run, adb, _package_path
    ):
        with self.assertRaisesRegex(PreflightError, "remains installed"):
            _cleanup_package("serial", EXPECTED_APPLICATION_ID)
        adb.assert_called_once()

    def test_top_resumed_activity_returns_the_matching_activity_line(self):
        dump = (
            "  ResumedActivity: ActivityRecord{abc u0 launcher/.Home}\n"
            "  topResumedActivity=ActivityRecord{def u0 com.hihonor.android.launcher/.Home}"
        )
        self.assertEqual(
            _top_resumed_activity(dump),
            "topResumedActivity=ActivityRecord{def u0 com.hihonor.android.launcher/.Home}",
        )

    @patch(
        "run_android_a4_user_package_test._adb",
        side_effect=[
            "Users:\n  UserInfo{0:Owner:4c13}\n  UserInfo{10:Privacy:2000410}\n",
            "package:io.github.guog962464.aggregate.integration.test\n",
            "",
        ],
    )
    def test_package_preflight_uses_exact_match_across_android_users(self, adb):
        package_paths = _package_path(
            "serial", "io.github.guog962464.aggregate.integration"
        )
        self.assertEqual(package_paths, ())
        self.assertEqual(adb.call_count, 3)

    @patch(
        "run_android_a4_user_package_test._adb",
        side_effect=[
            "Users:\n  UserInfo{0:Owner:4c13}\n  UserInfo{10:Privacy:2000410}\n",
            "",
            "package:io.github.guog962464.aggregate.integration\n",
            "package:/data/app/io.github.guog962464.aggregate.integration/base.apk\n",
        ],
    )
    def test_package_preflight_detects_install_in_secondary_user(self, adb):
        package_paths = _package_path(
            "serial", "io.github.guog962464.aggregate.integration"
        )
        self.assertEqual(
            package_paths,
            ("package:/data/app/io.github.guog962464.aggregate.integration/base.apk",),
        )
        self.assertEqual(adb.call_count, 4)


if __name__ == "__main__":
    unittest.main()
