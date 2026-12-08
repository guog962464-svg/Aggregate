import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from types import SimpleNamespace
from unittest.mock import patch
from zipfile import ZipFile

from verify_android_release_payload import inventory, verify


class ReleasePayloadTest(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.apk = self.root / "product.apk"
        self.aab = self.root / "product.aab"
        self.parts = self.root / "parts"
        self.parts.mkdir()
        self.base = {"classes.dex": b"dex", "assets/flutter_assets/AssetManifest.bin": b"assets",
                     "assets/dexopt/baseline.prof": b"profile"}
        self.libs = {"lib/arm64-v8a/libapp.so": b"app", "lib/arm64-v8a/libflutter.so": b"engine"}
        self.write(self.apk, {**self.base, **self.libs})
        self.write(self.aab, {"base/dex/classes.dex": b"dex",
                              "BUNDLE-METADATA/com.android.tools.build.profiles/baseline.prof": b"profile",
                              "base/assets/flutter_assets/AssetManifest.bin": b"assets",
                              **{"base/" + k: v for k, v in self.libs.items()}})
        self.write(self.parts / "base.apk", self.base)
        self.write(self.parts / "arm64.apk", self.libs)

    @staticmethod
    def write(path, contents):
        with ZipFile(path, "w") as archive:
            for name, value in contents.items():
                archive.writestr(name, value)

    def test_bundle_paths_and_split_union(self):
        self.assertEqual(verify(self.apk, self.aab, [self.parts]), 5)

    @patch("verify_android_release_payload.verify_native_alignment")
    @patch("verify_android_release_payload.subprocess.run")
    def test_each_delivered_split_must_pass_zip_alignment(self, run, elf):
        zipalign = Path("/sdk/zipalign")
        ok = SimpleNamespace(returncode=0, stdout="", stderr="")
        bad = SimpleNamespace(returncode=1, stdout="", stderr="unaligned")
        run.side_effect = [ok, bad]
        with self.assertRaisesRegex(ValueError, r"arm64\.apk: 16 KiB ZIP alignment failed"):
            verify(self.apk, self.aab, [self.parts], zipalign=zipalign)
        elf.assert_called_once_with(self.apk)
        self.assertEqual(
            [call.args[0] for call in run.call_args_list],
            [
                [str(zipalign), "-c", "-P", "16", "4", str(self.apk)],
                [str(zipalign), "-c", "-P", "16", "4", str(self.parts / "arm64.apk")],
            ],
        )

    def test_rejects_missing_extra_or_modified_payload(self):
        for label, items in [("missing", {}), ("extra", {**self.libs, "assets/probe.js": b"bad"}),
                             ("changed", {**self.libs, "lib/arm64-v8a/libapp.so": b"wrong"})]:
            with self.subTest(label=label):
                self.write(self.parts / "arm64.apk", items)
                with self.assertRaisesRegex(ValueError, label + r"=\['"):
                    verify(self.apk, self.aab, [self.parts])

    def test_aab_dex_must_be_in_the_base_dex_directory(self):
        with ZipFile(self.aab) as archive:
            contents = {n: archive.read(n) for n in archive.namelist()}
        contents["base/classes.dex"] = contents.pop("base/dex/classes.dex")
        self.write(self.aab, contents)
        with self.assertRaisesRegex(ValueError, r"missing=\['classes.dex'"):
            verify(self.apk, self.aab, [self.parts])

    def test_rejects_overlapping_payload_even_if_identical(self):
        with self.assertRaisesRegex(ValueError, "duplicate payload"):
            inventory([self.apk, self.apk])

    def test_report_binds_java_notice_to_all_delivery_archives(self):
        notice = "META-INF/NOTICE.md"
        data = b"packaged Java notice"
        with ZipFile(self.apk, "a") as apk, ZipFile(self.aab, "a") as aab:
            apk.writestr(notice, data)
            apk.writestr("META-INF/APK.SF", b"container signature metadata")
            aab.writestr("base/root/" + notice, data)
        part = self.parts / "base.apk"
        self.write(part, {**self.base, notice: data})
        report = self.root / "verified.json"
        self.assertEqual(verify(self.apk, self.aab, [self.parts], report=report), 6)
        evidence = json.loads(report.read_text())
        self.assertEqual(evidence["entries"][notice], hashlib.sha256(data).hexdigest())
        self.assertNotIn("META-INF/APK.SF", evidence["entries"])
        self.assertEqual(evidence["aab"]["sha256"], hashlib.sha256(self.aab.read_bytes()).hexdigest())
        self.assertEqual(evidence["splitSelections"][0][1]["sha256"], hashlib.sha256(part.read_bytes()).hexdigest())
        self.assertFalse(evidence["alignment16KiBChecked"])
        self.write(part, {**self.base, notice: b"incorrect notice"})
        failed = self.root / "failed.json"
        with self.assertRaisesRegex(ValueError, "changed=.*NOTICE.md"):
            verify(self.apk, self.aab, [self.parts], report=failed)
        self.assertFalse(failed.exists())

    @patch("verify_android_release_payload.subprocess.run")
    def test_verifies_each_split_and_binds_pinned_certificate_to_report(self, run):
        signer = "a" * 64
        run.return_value = SimpleNamespace(
            stdout=f"Signer #1 certificate SHA-256 digest: {signer.upper()}\n",
        )
        apksigner = Path("/sdk/apksigner")
        report = self.root / "signed-splits.json"
        verify(self.apk, self.aab, [self.parts], report=report,
               apksigner=apksigner, split_signer_sha256=signer)
        self.assertEqual(json.loads(report.read_text())["verifiedSplitSignerSha256"], signer)
        self.assertEqual(
            [call.args[0] for call in run.call_args_list],
            [[str(apksigner), "verify", "--print-certs", str(self.parts / name)]
             for name in ("arm64.apk", "base.apk")],
        )
        self.assertTrue(all(call.kwargs["check"] for call in run.call_args_list))

    @patch("verify_android_release_payload.subprocess.run")
    def test_rejects_split_with_different_or_missing_certificate(self, run):
        signer = "a" * 64
        valid = SimpleNamespace(stdout=f"Signer #1 certificate SHA-256 digest: {signer}\n")
        wrong = SimpleNamespace(stdout=f"Signer #1 certificate SHA-256 digest: {'b' * 64}\n")
        for invalid in (wrong, SimpleNamespace(stdout="")):
            with self.subTest(output=invalid.stdout):
                run.side_effect = [valid, invalid]
                report = self.root / "rejected.json"
                with self.assertRaisesRegex(ValueError, "signing certificate"):
                    verify(self.apk, self.aab, [self.parts], report=report,
                           apksigner=Path("/sdk/apksigner"), split_signer_sha256=signer)
                self.assertFalse(report.exists())

    def test_rejects_incomplete_or_invalid_signer_pin(self):
        for kwargs in (
            {"apksigner": Path("/sdk/apksigner")},
            {"split_signer_sha256": "a" * 64},
            {"apksigner": Path("/sdk/apksigner"), "split_signer_sha256": "a" * 63},
        ):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                verify(self.apk, self.aab, [self.parts], **kwargs)
