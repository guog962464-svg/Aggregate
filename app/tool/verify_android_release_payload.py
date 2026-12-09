"""Compare Aggregate's base-module code, assets and Java resources across formats.

Supply an APK, its AAB, and one or more directories returned by bundletool
extract-apks. Android resources, manifests and APK signing metadata are
outside this comparison. This covers the base module, including base/root.
With --zipalign, also check ELF and APK ZIP alignment. Use --apksigner and
--split-signer-sha256 together to verify and pin the signer of every split.
Use --bundletool to validate the AAB and require PAGE_ALIGNMENT_16K.
Use --aapt to check the APK manifest identities in every split selection.
The standalone APK and AAB may be unsigned. No device or keys are used.
"""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZIP_STORED, ZipFile

from verify_android_native_alignment import verify_native_alignment


def logical_name(name, bundle):
    if bundle:
        for profile in ("baseline.prof", "baseline.profm"):
            if name == "BUNDLE-METADATA/com.android.tools.build.profiles/" + profile:
                return "assets/dexopt/" + profile
        if not name.startswith("base/"):
            return None
        name = name.removeprefix("base/")
        if name.startswith("root/"):
            return name.removeprefix("root/")
        if not name.startswith(("lib/", "assets/")):
            dex = re.fullmatch(r"dex/(classes(?:[0-9]+)?\.dex)", name)
            return dex[1] if dex else None
    if name in {"AndroidManifest.xml", "resources.arsc", "stamp-cert-sha256"} or name.startswith("res/"):
        return None
    if re.fullmatch(r"META-INF/(MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC)|SIG-[^/]+)",
                    name, re.IGNORECASE):
        return None
    return name


def stream_digest(stream):
    digest = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1 << 20), b""):
        digest.update(chunk)
    return digest.digest()


def inventory(paths, *, bundle=False):
    files = {}
    for path in paths:
        with ZipFile(path) as archive:
            for entry in archive.infolist():
                name = logical_name(entry.filename, bundle)
                if entry.is_dir() or name is None:
                    continue
                if name in files:
                    raise ValueError(f"{path}: duplicate payload {name}")
                with archive.open(entry) as stream:
                    files[name] = stream_digest(stream)
    return files


def compare(expected, actual, label):
    missing = expected.keys() - actual.keys()
    extra = actual.keys() - expected.keys()
    changed = {k for k in expected.keys() & actual.keys() if expected[k] != actual[k]}
    if missing or extra or changed:
        raise ValueError(f"{label}: missing={sorted(missing)}, extra={sorted(extra)}, changed={sorted(changed)}")


def native_zip_storage(apk):
    """Record which native entries can be checked for in-place alignment."""
    with ZipFile(apk) as archive:
        entries = [
            entry for entry in archive.infolist()
            if re.fullmatch(r"lib/[^/]+/[^/]+\.so", entry.filename)
        ]
    return {
        "stored": sorted(entry.filename for entry in entries if entry.compress_type == ZIP_STORED),
        "compressed": sorted(entry.filename for entry in entries if entry.compress_type != ZIP_STORED),
    }


def check_zip_alignment(zipalign, apk):
    result = subprocess.run(
        [str(zipalign), "-c", "-P", "16", "4", str(apk)],
        capture_output=True, text=True, timeout=60,
    )
    if result.returncode:
        detail = (result.stderr or result.stdout).strip()
        raise ValueError(f"{apk}: 16 KiB ZIP alignment failed: {detail}")


def verify_bundle_config(bundletool, aab):
    command = ["java", "-jar", str(bundletool)]
    bundle = f"--bundle={aab}"
    subprocess.run([*command, "validate", bundle], check=True, capture_output=True, text=True)
    result = subprocess.run(
        [*command, "dump", "config", bundle], check=True, capture_output=True, text=True,
    )
    config = json.loads(result.stdout)
    try:
        alignment = config["optimizations"]["uncompressNativeLibraries"]["alignment"]
    except (KeyError, TypeError):
        alignment = None
    if alignment != "PAGE_ALIGNMENT_16K":
        raise ValueError(f"{aab}: AAB configuration must declare PAGE_ALIGNMENT_16K")
    return alignment


def apk_signers(apksigner: Path, apk: Path) -> frozenset[str]:
    output = subprocess.run(
        [str(apksigner), "verify", "--print-certs", str(apk)],
        check=True, capture_output=True, text=True, timeout=60,
    ).stdout
    digests = re.findall(
        r"^Signer #[0-9]+ certificate SHA-256 digest: ([0-9a-fA-F]{64})\s*$",
        output, re.MULTILINE,
    )
    if not digests:
        raise ValueError(f"could not verify signing certificate identity: {apk.name}")
    return frozenset(digest.lower() for digest in digests)


def apk_manifest_identity(aapt, apk):
    output = subprocess.run(
        [str(aapt), "dump", "badging", str(apk)],
        check=True, capture_output=True, text=True, timeout=60,
    ).stdout
    package_lines = re.findall(r"^package: (.+)$", output, re.MULTILINE)
    if len(package_lines) != 1:
        raise ValueError(f"{apk}: expected one manifest package record")
    fields = dict(re.findall(r"(\w+)='([^']*)'", package_lines[0]))
    package_name = fields.get("name", "")
    version_code = fields.get("versionCode", "")
    if not package_name or not re.fullmatch(r"[0-9]+", version_code):
        raise ValueError(f"{apk}: manifest package name or versionCode missing")
    return {
        "packageName": package_name,
        "versionCode": version_code,
        "versionName": fields.get("versionName", ""),
        "splitName": fields.get("split", ""),
        "debuggable": bool(re.search(r"^application-debuggable(?:\s|$)", output, re.MULTILINE)),
    }


def verify_split_manifests(aapt, apk, directories, selections):
    standalone = apk_manifest_identity(aapt, apk)
    if standalone["splitName"]:
        raise ValueError(f"{apk}: the standalone APK must not declare a split")
    manifests = {apk: standalone}
    for directory, splits in zip(directories, selections):
        seen = set()
        for split in splits:
            observed = apk_manifest_identity(aapt, split)
            if any(observed[key] != standalone[key] for key in ("packageName", "versionCode")):
                raise ValueError(f"{split}: package name or versionCode differs from the standalone APK")
            name = observed["splitName"]
            if name in seen:
                raise ValueError(f"{split}: duplicate manifest split name {name or '(base)'}")
            if not name and observed != standalone:
                raise ValueError(f"{split}: base manifest identity differs from the standalone APK")
            seen.add(name)
            manifests[split] = observed
        if "" not in seen:
            raise ValueError(f"{directory}: missing base APK manifest")
    return manifests


def verify_bundle_manifest(bundletool, aab, standalone):
    result = subprocess.run(
        ["java", "-jar", str(bundletool), "dump", "manifest", f"--bundle={aab}", "--module=base"],
        check=True, capture_output=True, text=True, timeout=60,
    )
    try:
        manifest = ElementTree.fromstring(result.stdout)
    except ElementTree.ParseError as error:
        raise ValueError(f"{aab}: invalid base manifest XML") from error
    android = "{http://schemas.android.com/apk/res/android}"
    identity = {
        "packageName": manifest.get("package"),
        "versionCode": manifest.get(android + "versionCode"),
    }
    if manifest.tag != "manifest" or manifest.get("split") or any(
        value != standalone[key] for key, value in identity.items()
    ):
        raise ValueError(f"{aab}: base manifest package name or versionCode differs from the standalone APK")
    return identity


def archive_identity(path):
    with path.open("rb") as stream:
        return {"name": path.name, "sha256": stream_digest(stream).hex()}


def verify(apk, aab, directories, *, zipalign=None, report=None,
           apksigner=None, split_signer_sha256=None, aapt=None, bundletool=None):
    if (apksigner is None) != (split_signer_sha256 is None):
        raise ValueError("provide both --apksigner and --split-signer-sha256")
    if split_signer_sha256 is not None:
        if not re.fullmatch(r"[0-9a-fA-F]{64}", split_signer_sha256):
            raise ValueError("expected split signer must be a 64-digit SHA-256 digest")
        split_signer_sha256 = split_signer_sha256.lower()
    directories = list(directories)
    selections = [sorted(directory.glob("*.apk")) for directory in directories]
    split_apks = [split for splits in selections for split in splits]
    if apksigner is not None and (not selections or any(not splits for splits in selections)):
        raise ValueError("split signature verification requires nonempty selections")
    installable_apks = [apk, *split_apks]
    containers = [*installable_apks, aab]
    if report is not None:
        identities = {path: archive_identity(path) for path in containers}
    expected = inventory([apk])
    required = {"classes.dex", "lib/arm64-v8a/libapp.so", "lib/arm64-v8a/libflutter.so",
                "assets/flutter_assets/AssetManifest.bin"}
    if not required.issubset(expected):
        raise ValueError(f"APK missing {sorted(required - expected.keys())}")
    compare(expected, inventory([aab], bundle=True), aab)
    for directory, splits in zip(directories, selections):
        compare(expected, inventory(splits), directory)
    if zipalign is not None:
        # The byte comparison proves the same ELF files are in every selection.
        verify_native_alignment(apk)
        for installable in installable_apks:
            check_zip_alignment(zipalign, installable)
    if bundletool is not None:
        bundle_alignment = verify_bundle_config(bundletool, aab)
    if apksigner is not None:
        for split in split_apks:
            if apk_signers(apksigner, split) != {split_signer_sha256}:
                raise ValueError(f"{split}: signing certificate does not match expected split signer")
    if aapt is not None:
        manifests = verify_split_manifests(aapt, apk, directories, selections)
        if bundletool is not None:
            bundle_manifest = verify_bundle_manifest(bundletool, aab, manifests[apk])
    if report is not None:
        storage = {path: native_zip_storage(path) for path in installable_apks} if zipalign else {}
        if any(archive_identity(path) != identities[path] for path in containers):
            raise ValueError("an input archive changed during payload verification")
        for path, members in storage.items():
            identities[path]["nativeZipStorage"] = members
        evidence = {
            "format": "aggregate-android-base-payload-v1",
            "scope": "base-module DEX, native libraries, assets and Java resources",
            "apk": identities[apk],
            "aab": identities[aab],
            "splitSelections": [[identities[split] for split in splits] for splits in selections],
            "alignment16KiBChecked": zipalign is not None,
            "entries": {name: digest.hex() for name, digest in sorted(expected.items())},
        }
        if bundletool is not None:
            evidence["aab"]["verifiedPageAlignment"] = bundle_alignment
        if split_signer_sha256 is not None:
            evidence["verifiedSplitSignerSha256"] = split_signer_sha256
        if aapt is not None:
            evidence["apk"]["manifestIdentity"] = manifests[apk]
            if bundletool is not None:
                evidence["aab"]["manifestIdentity"] = bundle_manifest
            for selection, splits in zip(evidence["splitSelections"], selections):
                for identity, split in zip(selection, splits):
                    identity["manifestIdentity"] = manifests[split]
        with report.open("x", encoding="utf-8") as stream:
            json.dump(evidence, stream, indent=2, ensure_ascii=False)
            stream.write("\n")
    return len(expected)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("aab", type=Path)
    parser.add_argument("split_dirs", type=Path, nargs="+")
    parser.add_argument("--zipalign", type=Path, help="Build Tools 35+ zipalign executable")
    parser.add_argument("--report", type=Path, help="write a new JSON report with archive and payload hashes")
    parser.add_argument("--apksigner", type=Path, help="Android Build Tools apksigner executable")
    parser.add_argument("--split-signer-sha256", help="expected SHA-256 certificate digest for every split")
    parser.add_argument("--aapt", type=Path, help="Android Build Tools aapt executable for APK manifest checks")
    parser.add_argument("--bundletool", type=Path, help="bundletool JAR for AAB validation and alignment")
    args = parser.parse_args()
    try:
        count = verify(args.apk, args.aab, args.split_dirs, zipalign=args.zipalign, report=args.report,
                       apksigner=args.apksigner, split_signer_sha256=args.split_signer_sha256,
                       aapt=args.aapt, bundletool=args.bundletool)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{error}\n")
    print(f"{count} payload files match in the APK, AAB and each of {len(args.split_dirs)} split selections")
    if args.zipalign is not None:
        print("16 KiB ELF and APK ZIP alignment checks passed")
    if args.apksigner is not None:
        print("All delivered splits match the expected signing certificate")
    if args.aapt is not None:
        print("APK manifest identities and unique split names verified")
        if args.bundletool is not None:
            print("AAB base manifest package name and versionCode match the standalone APK")
    if args.bundletool is not None:
        print("AAB passed bundletool validation and declares PAGE_ALIGNMENT_16K")
