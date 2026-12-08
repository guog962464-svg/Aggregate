from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from run_android_release_cold_start import PACKAGE, PreflightError, validate_release_apk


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


if __name__ == "__main__":
    unittest.main()
