"""Compare Aggregate's base-module arm64 code and assets across delivery formats.

Supply the ordinary APK, its AAB, and one or more directories returned by
bundletool extract-apks. Resource tables and manifests are rewritten by
bundletool and are outside this byte comparison. With --zipalign, also check
ELF alignment and the ZIP alignment of each selected APK. No device or keys are used.
"""
import argparse
import hashlib
import re
import subprocess
from pathlib import Path
from zipfile import ZipFile

from verify_android_native_alignment import verify_native_alignment


def logical_name(name, bundle):
    if bundle:
        for profile in ("baseline.prof", "baseline.profm"):
            if name == "BUNDLE-METADATA/com.android.tools.build.profiles/" + profile:
                return "assets/dexopt/" + profile
        if not name.startswith("base/"):
            return None
        name = name.removeprefix("base/")
        if not name.startswith(("lib/", "assets/")):
            dex = re.fullmatch(r"dex/(classes(?:[0-9]+)?\.dex)", name)
            return dex[1] if dex else None
    if name.startswith(("lib/", "assets/")) or re.fullmatch(r"classes(?:[0-9]+)?\.dex", name):
        return name
    return None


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
                digest = hashlib.sha256()
                with archive.open(entry) as stream:
                    for chunk in iter(lambda: stream.read(1 << 20), b""):
                        digest.update(chunk)
                files[name] = digest.digest()
    return files


def compare(expected, actual, label):
    missing = expected.keys() - actual.keys()
    extra = actual.keys() - expected.keys()
    changed = {k for k in expected.keys() & actual.keys() if expected[k] != actual[k]}
    if missing or extra or changed:
        raise ValueError(f"{label}: missing={sorted(missing)}, extra={sorted(extra)}, changed={sorted(changed)}")


def check_zip_alignment(zipalign, apk):
    result = subprocess.run(
        [str(zipalign), "-c", "-P", "16", "4", str(apk)],
        capture_output=True, text=True, timeout=60,
    )
    if result.returncode:
        detail = (result.stderr or result.stdout).strip()
        raise ValueError(f"{apk}: 16 KiB ZIP alignment failed: {detail}")


def verify(apk, aab, directories, *, zipalign=None):
    expected = inventory([apk])
    required = {"classes.dex", "lib/arm64-v8a/libapp.so", "lib/arm64-v8a/libflutter.so",
                "assets/flutter_assets/AssetManifest.bin"}
    if not required.issubset(expected):
        raise ValueError(f"ordinary APK missing {sorted(required - expected.keys())}")
    compare(expected, inventory([aab], bundle=True), aab)
    installable_apks = [apk]
    for directory in directories:
        splits = sorted(directory.glob("*.apk"))
        compare(expected, inventory(splits), directory)
        installable_apks.extend(splits)
    if zipalign is not None:
        # The byte comparison proves the same ELF files are in every selection.
        verify_native_alignment(apk)
        for installable in installable_apks:
            check_zip_alignment(zipalign, installable)
    return len(expected)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("aab", type=Path)
    parser.add_argument("split_dirs", type=Path, nargs="+")
    parser.add_argument("--zipalign", type=Path, help="Build Tools 35+ zipalign executable")
    args = parser.parse_args()
    try:
        count = verify(args.apk, args.aab, args.split_dirs, zipalign=args.zipalign)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{error}\n")
    print(f"{count} payload files match in the APK, AAB and each of {len(args.split_dirs)} split selections")
    if args.zipalign is not None:
        print("16 KiB ELF and APK ZIP alignment checks passed")
