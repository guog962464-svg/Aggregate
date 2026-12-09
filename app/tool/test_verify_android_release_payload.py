import hashlib
import json
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from types import SimpleNamespace
from unittest.mock import patch
from zipfile import ZIP_DEFLATED, ZipFile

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

    @patch("verify_android_release_payload.verify_native_alignment")
    @patch("verify_android_release_payload.subprocess.run")
    def test_report_distinguishes_stored_and_compressed_native_entries(self, run, elf):
        run.return_value = SimpleNamespace(returncode=0, stdout="", stderr="")
        with ZipFile(self.parts / "arm64.apk", "w", compression=ZIP_DEFLATED) as archive:
            for name, content in self.libs.items():
                archive.writestr(name, content)
        report = self.root / "storage.json"
        verify(self.apk, self.aab, [self.parts], zipalign=Path("zipalign"), report=report)
        evidence = json.loads(report.read_text())
        self.assertEqual(evidence["apk"]["nativeZipStorage"],
                         {"stored": sorted(self.libs), "compressed": []})
        arm64, base = evidence["splitSelections"][0]
        self.assertEqual(arm64["nativeZipStorage"],
                         {"stored": [], "compressed": sorted(self.libs)})
        self.assertEqual(base["nativeZipStorage"], {"stored": [], "compressed": []})
        elf.assert_called_once_with(self.apk)

    @patch("verify_android_release_payload.subprocess.run")
    def test_bundle_alignment_is_validated_and_bound_to_aab_report(self, run):
        jar = Path("/sdk/bundletool.jar")
        report = self.root / "report.json"
        config = {"optimizations": {"uncompressNativeLibraries": {"alignment": "PAGE_ALIGNMENT_16K"}}}
        run.side_effect = [None, SimpleNamespace(stdout=json.dumps(config))]
        verify(self.apk, self.aab, [self.parts], bundletool=jar, report=report)
        self.assertEqual(
            [call.args[0] for call in run.call_args_list],
            [
                ["java", "-jar", str(jar), "validate", f"--bundle={self.aab}"],
                ["java", "-jar", str(jar), "dump", "config", f"--bundle={self.aab}"],
            ],
        )
        aab_evidence = json.loads(report.read_text())["aab"]
        self.assertEqual(aab_evidence["verifiedPageAlignment"], "PAGE_ALIGNMENT_16K")
        self.assertEqual(aab_evidence["sha256"], hashlib.sha256(self.aab.read_bytes()).hexdigest())

    @patch("verify_android_release_payload.subprocess.run")
    def test_bundle_validation_failure_skips_config_and_report(self, run):
        jar = Path("bundletool.jar")
        report = self.root / "report.json"
        command = ["java", "-jar", str(jar), "validate", f"--bundle={self.aab}"]
        run.side_effect = subprocess.CalledProcessError(1, command, stderr="invalid bundle")
        with self.assertRaises(subprocess.CalledProcessError):
            verify(self.apk, self.aab, [self.parts], bundletool=jar, report=report)
        run.assert_called_once_with(command, check=True, capture_output=True, text=True)
        self.assertFalse(report.exists())

    @patch("verify_android_release_payload.subprocess.run")
    def test_missing_or_wrong_bundle_alignment_prevents_report(self, run):
        report = self.root / "report.json"
        for native in ({}, {"alignment": "PAGE_ALIGNMENT_4K"}):
            with self.subTest(native=native):
                config = {"optimizations": {"uncompressNativeLibraries": native}}
                run.side_effect = [None, SimpleNamespace(stdout=json.dumps(config))]
                with self.assertRaisesRegex(ValueError, "must declare PAGE_ALIGNMENT_16K"):
                    verify(self.apk, self.aab, [self.parts], bundletool=Path("bundletool.jar"), report=report)
                self.assertFalse(report.exists())

    @patch("verify_android_release_payload.verify_split_manifests")
    @patch("verify_android_release_payload.verify_bundle_config", return_value="PAGE_ALIGNMENT_16K")
    @patch("verify_android_release_payload.subprocess.run")
    def test_bundle_identity_must_match_apk_before_report(self, run, _config, split_manifests):
        identity = {"packageName": "fixture.aggregate", "versionCode": "8"}
        split_manifests.return_value = dict.fromkeys(
            [self.apk, self.parts / "base.apk", self.parts / "arm64.apk"], identity,
        )
        report = self.root / "report.json"
        for package, version in (("fixture.other", "8"), ("fixture.aggregate", "9")):
            with self.subTest(package=package, version=version):
                run.return_value = SimpleNamespace(stdout=(
                    '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
                    f'package="{package}" android:versionCode="{version}" />'
                ))
                with self.assertRaisesRegex(ValueError, "base manifest package name or versionCode differs"):
                    verify(self.apk, self.aab, [self.parts], bundletool=Path("bundletool.jar"),
                           aapt=Path("aapt"), report=report)
                self.assertFalse(report.exists())

        run.return_value = SimpleNamespace(stdout=(
            '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
            'package="fixture.aggregate" android:versionCode="8" />'
        ))
        verify(self.apk, self.aab, [self.parts], bundletool=Path("bundletool.jar"),
               aapt=Path("aapt"), report=report)
        self.assertEqual(json.loads(report.read_text())["aab"]["manifestIdentity"], identity)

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

    @patch("verify_android_release_payload.subprocess.run")
    def test_binds_each_apk_manifest_identity_to_report(self, run):
        base = "package: name='app.test' versionCode='8' versionName='0.3.7'\n"
        config = "package: name='app.test' versionCode='8' versionName='' split='config.arm64'\n"
        run.side_effect = [SimpleNamespace(stdout=value) for value in (base, config, base)]
        report = self.root / "manifest-identity.json"
        verify(self.apk, self.aab, [self.parts], aapt=Path("/sdk/aapt"), report=report)
        evidence = json.loads(report.read_text())
        self.assertEqual(evidence["apk"]["manifestIdentity"]["versionCode"], "8")
        split, split_base = evidence["splitSelections"][0]
        self.assertEqual(split["manifestIdentity"]["splitName"], "config.arm64")
        self.assertEqual(split_base["manifestIdentity"], evidence["apk"]["manifestIdentity"])

    @patch("verify_android_release_payload.subprocess.run")
    def test_rejects_invalid_manifest_identities_with_matching_payload(self, run):
        base = "package: name='app.test' versionCode='8' versionName='0.3.7'\n"
        config = "package: name='app.test' versionCode='8' versionName='' split='config.arm64'\n"
        for split_record, base_record, error in (
            (config.replace("app.test", "other.app"), base, "package name or versionCode differs"),
            (config.replace("versionCode='8'", "versionCode='7'"), base, "package name or versionCode differs"),
            (config, config, "duplicate manifest split name"),
            (config, config.replace("config.arm64", "config.zh"), "missing base APK manifest"),
            (config, base + "application-debuggable\n", "base manifest identity differs"),
            ("package: name='app.test'\n", base, "versionCode missing"),
        ):
            with self.subTest(error=error):
                run.side_effect = [SimpleNamespace(stdout=value)
                                   for value in (base, split_record, base_record)]
                report = self.root / "rejected-manifest.json"
                with self.assertRaisesRegex(ValueError, error):
                    verify(self.apk, self.aab, [self.parts], aapt=Path("/sdk/aapt"), report=report)
                self.assertFalse(report.exists())
