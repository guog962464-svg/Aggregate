from contextlib import redirect_stdout
from io import StringIO
import os
import threading
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from run_android_a4_user_package_test import (
    APK_PATH,
    EXPECTED_APPLICATION_ID,
    PreflightError,
    _cleanup_package,
    _forward_flutter_output,
    _package_path,
    _top_resumed_activity,
    dart_defines,
    build_flutter_drive_command,
    flutter_build_command,
    gradle_environment,
    validate_apk_identity,
)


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

    def test_flutter_output_confirms_live_semver_case_started(self):
        marker_seen = threading.Event()
        output = StringIO()
        with redirect_stdout(output):
            _forward_flutter_output(
                StringIO("A4 live test\nA4_LIVE_NPM_TEST_STARTED\n"),
                marker_seen,
            )
        self.assertTrue(marker_seen.is_set())
        self.assertIn("A4_LIVE_NPM_TEST_STARTED", output.getvalue())

    def test_flutter_output_without_live_marker_does_not_claim_test_started(self):
        marker_seen = threading.Event()
        with redirect_stdout(StringIO()):
            _forward_flutter_output(StringIO("All tests passed\n"), marker_seen)
        self.assertFalse(marker_seen.is_set())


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
