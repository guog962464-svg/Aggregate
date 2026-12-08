"""Compare Aggregate's base-module code, assets and Java resources across formats.

Supply an APK, its AAB, and one or more directories returned by bundletool
extract-apks. Android resources, manifests and APK signing metadata are
outside this comparison. This covers the base module, including base/root.
With --zipalign, also check ELF and APK ZIP alignment. No device or keys are used.
"""
import argparse
import hashlib
import json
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


def check_zip_alignment(zipalign, apk):
    result = subprocess.run(
        [str(zipalign), "-c", "-P", "16", "4", str(apk)],
        capture_output=True, text=True, timeout=60,
    )
    if result.returncode:
        detail = (result.stderr or result.stdout).strip()
        raise ValueError(f"{apk}: 16 KiB ZIP alignment failed: {detail}")


def archive_identity(path):
    with path.open("rb") as stream:
        return {"name": path.name, "sha256": stream_digest(stream).hex()}


def verify(apk, aab, directories, *, zipalign=None, report=None):
    directories = list(directories)
    selections = [sorted(directory.glob("*.apk")) for directory in directories]
    installable_apks = [apk, *(split for splits in selections for split in splits)]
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
    if report is not None:
        if any(archive_identity(path) != identities[path] for path in containers):
            raise ValueError("an input archive changed during payload verification")
        evidence = {
            "format": "aggregate-android-base-payload-v1",
            "scope": "base-module DEX, native libraries, assets and Java resources",
            "apk": identities[apk],
            "aab": identities[aab],
            "splitSelections": [[identities[split] for split in splits] for splits in selections],
            "alignment16KiBChecked": zipalign is not None,
            "entries": {name: digest.hex() for name, digest in sorted(expected.items())},
        }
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
    args = parser.parse_args()
    try:
        count = verify(args.apk, args.aab, args.split_dirs, zipalign=args.zipalign, report=args.report)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{error}\n")
    print(f"{count} payload files match in the APK, AAB and each of {len(args.split_dirs)} split selections")
    if args.zipalign is not None:
        print("16 KiB ELF and APK ZIP alignment checks passed")
