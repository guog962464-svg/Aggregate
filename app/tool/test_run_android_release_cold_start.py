from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from run_android_release_cold_start import ACTIVITY, PACKAGE, PreflightError, activity_is_resumed, main, validate_release_apk, validate_split_selection


class ReleaseArtifactTests(unittest.TestCase):
    @patch("run_android_release_cold_start.resolve_aapt", return_value="/sdk/aapt")
    @patch("run_android_release_cold_start.subprocess.run")
    def test_rejects_ordinary_and_debug_apks_before_other_checks(self, run, _aapt):
        for package, debug in [
            (PACKAGE.removesuffix(".integration"), ""),
            (PACKAGE, "application-debuggable\n"),
        ]:
            run.reset_mock()
            run.return_value = SimpleNamespace(stdout=f"package: name='{package}'\n{debug}")
            with self.assertRaises(PreflightError):
                validate_release_apk(Path("test.apk"))
            run.assert_called_once()

    @patch("run_android_release_cold_start.resolve_aapt", return_value="/sdk/aapt")
    @patch("run_android_release_cold_start.verify_native_alignment", return_value=7)
    @patch("run_android_release_cold_start.subprocess.run")
    def test_checks_native_alignment_signature_and_apk_zip_alignment(self, run, elf, _aapt):
        run.return_value = SimpleNamespace(stdout=f"package: name='{PACKAGE}'\n")
        apk = Path("test.apk")
        self.assertEqual(validate_release_apk(apk), 7)
        elf.assert_called_once_with(apk)
        self.assertEqual(
            [call.args[0] for call in run.call_args_list[1:]],
            [
                ["/sdk/apksigner", "verify", str(apk)],
                ["/sdk/zipalign", "-c", "-P", "16", "4", str(apk)],
            ],
        )


    @patch("run_android_release_cold_start.resolve_aapt", return_value="/sdk/aapt")
    @patch("run_android_release_cold_start.verify_release_payload")
    @patch("run_android_release_cold_start.subprocess.run")
    def test_split_selection_requires_matching_verified_signers(self, run, verify, _aapt):
        for split_certificate in ("a" * 64, "b" * 64, ""):
            with self.subTest(certificate=split_certificate), TemporaryDirectory() as tmp:
                directory = Path(tmp)
                (directory / "base.apk").touch()
                (directory / "config.apk").touch()
                verify.reset_mock()

                def output(args, **_kwargs):
                    if args[0] == "/sdk/aapt":
                        return SimpleNamespace(stdout=f"package: name='{PACKAGE}'\n")
                    self.assertIn("--print-certs", args)
                    certificate = split_certificate if args[-1].endswith("config.apk") else "a" * 64
                    return SimpleNamespace(stdout=f"Signer #1 certificate SHA-256 digest: {certificate}\n")

                run.side_effect = output
                if split_certificate == "a" * 64:
                    self.assertEqual(len(validate_split_selection(
                        Path("whole.apk"), Path("app.aab"), directory, bundletool=Path("bundletool.jar"),
                    )), 2)
                    verify.assert_called_once_with(
                        Path("whole.apk"), Path("app.aab"), [directory],
                        zipalign=Path("/sdk/zipalign"), aapt=Path("/sdk/aapt"), bundletool=Path("bundletool.jar"),
                    )
                else:
                    with self.assertRaises(PreflightError):
                        validate_split_selection(Path("whole.apk"), Path("app.aab"), directory)
                    verify.assert_not_called()


class ResumedActivityTests(unittest.TestCase):
    def test_android_accepts_full_and_relative_component_names_for_primary_user(self):
        package = ACTIVITY.rsplit(".", 1)[0]
        for class_name in (ACTIVITY, ".MainActivity"):
            self.assertTrue(activity_is_resumed(
                f"topResumedActivity=ActivityRecord{{id u0 {package}/{class_name} t1}}",
                package, ACTIVITY,
            ))

    def test_rejects_other_user_package_and_activity(self):
        for component in (
            f"u10 {PACKAGE}/{ACTIVITY}",
            f"u0 {PACKAGE}.other/{ACTIVITY}",
            f"u0 {PACKAGE}/{ACTIVITY}Alias",
            f"u0 {PACKAGE}/.MainActivity",
        ):
            with self.subTest(component=component):
                self.assertFalse(activity_is_resumed(
                    f"mResumedActivity: ActivityRecord{{id {component} t1}}",
                    PACKAGE, ACTIVITY,
                ))


class ReleaseCrashAuditTests(unittest.TestCase):
    @patch("run_android_release_cold_start.time.sleep")
    @patch("run_android_release_cold_start.require_home_foreground")
    @patch("run_android_release_cold_start.validate_release_apk", return_value=7)
    @patch("run_android_release_cold_start._start_crash_audit")
    @patch("run_android_release_cold_start._finish_crash_audit")
    @patch("run_android_release_cold_start.adb")
    def test_resumed_activity_passes_only_with_clean_audit(
        self, adb, finish, start, _validate, _home, _sleep
    ):
        for launch_state, errors in (
            ("COLD", []),
            ("COLD", ["isolated app native crash"]),
            ("COLD", ["device crash status is unknown"]),
            ("WARM", []),
        ):
            with self.subTest(launch_state=launch_state, errors=errors):
                start.reset_mock()
                finish.reset_mock()
                finish.return_value = errors
                adb.reset_mock()
                observations = [] if launch_state == "WARM" else [
                    "123", f"topResumedActivity=ActivityRecord{{test u0 {PACKAGE}/{ACTIVITY} t1}}",
                ]
                adb.side_effect = [
                    SimpleNamespace(returncode=0, stdout=output)
                    for output in (
                        "0", "4096", "", "Success", "", f"Status: ok\nLaunchState: {launch_state}",
                        *observations,
                        "", "Success", "",
                    )
                ]
                with (
                    patch("sys.argv", ["runner", "--apk", __file__, "--device", "physical"]),
                    patch("run_android_release_cold_start.subprocess.run") as run,
                    redirect_stdout(StringIO()) as output,
                    redirect_stderr(StringIO()) as diagnostic,
                ):
                    run.return_value = SimpleNamespace(stdout="physical device model:phone\n")
                    if launch_state == "WARM":
                        with self.assertRaisesRegex(RuntimeError, "successful cold Activity launch"):
                            main()
                        self.assertNotIn("PASS:", output.getvalue())
                    elif errors:
                        with self.assertRaisesRegex(RuntimeError, "cold-start check failed"):
                            main()
                        self.assertIn(errors[0], diagnostic.getvalue())
                        self.assertNotIn("PASS:", output.getvalue())
                    else:
                        self.assertEqual(main(), 0)
                        self.assertIn("PASS:", output.getvalue())
                start.assert_called_once_with("physical")
                finish.assert_called_once_with(start.return_value)
                adb.assert_any_call("physical", "uninstall", PACKAGE, check=False)


if __name__ == "__main__":
    unittest.main()
