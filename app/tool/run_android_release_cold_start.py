#!/usr/bin/env python3
"""Install, cold-start, and remove an isolated test-signed Android Release APK."""

from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
import re
import subprocess
import sys
import time
from zipfile import BadZipFile

from run_android_a4_user_package_test import (
    PreflightError, _finish_crash_audit, _start_crash_audit,
    parse_aapt_package, require_home_foreground, resolve_aapt,
)
from verify_android_native_alignment import verify_native_alignment
from verify_android_release_payload import apk_signers as verified_apk_signers
from verify_android_release_payload import verify as verify_release_payload


PACKAGE = "io.github.guog962464.aggregate.integration"
ACTIVITY = "io.github.guog962464.aggregate.MainActivity"


def adb(device: str, *args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["adb", "-s", device, *args],
        check=check,
        capture_output=True,
        text=True,
    )


def activity_is_resumed(activity_dump: str, package: str, activity: str) -> bool:
    for line in activity_dump.splitlines():
        if not re.match(r"\s*(?:mResumedActivity|topResumedActivity)\s*[:=]", line):
            continue
        match = re.search(r"\bu0\s+([^\s/]+)/([^\s}]+)", line)
        if match and match[1] == package:
            reported = package + match[2] if match[2].startswith(".") else match[2]
            if reported == activity:
                return True
    return False


def validate_release_apk(apk: Path) -> int:
    aapt = resolve_aapt()
    badging = subprocess.run(
        [aapt, "dump", "badging", str(apk)],
        check=True, capture_output=True, text=True, timeout=30,
    ).stdout
    if parse_aapt_package(badging) != PACKAGE:
        raise PreflightError(f"cold start requires the isolated APK for {PACKAGE}")
    if re.search(r"^application-debuggable(?:\s|$)", badging, re.MULTILINE):
        raise PreflightError("cold start requires a non-debuggable Release APK")

    count = verify_native_alignment(apk)
    build_tools = Path(aapt).parent
    for tool, args in [
        ("apksigner", ["verify"]),
        ("zipalign", ["-c", "-P", "16", "4"]),
    ]:
        subprocess.run(
            [str(build_tools / tool), *args, str(apk)], check=True, timeout=60,
        )
    return count


def apk_signers(apksigner: Path, apk: Path) -> frozenset[str]:
    try:
        return verified_apk_signers(apksigner, apk)
    except ValueError as error:
        raise PreflightError(str(error)) from error


def validate_split_selection(
    apk: Path, aab: Path, directory: Path, *, bundletool: Path | None = None,
) -> dict[Path, str]:
    splits = sorted(directory.glob("*.apk"))
    if len(splits) < 2:
        raise PreflightError("a split selection must contain multiple APKs")
    aapt = resolve_aapt()
    build_tools = Path(aapt).parent
    apksigner = build_tools / "apksigner"
    expected_signers = apk_signers(apksigner, apk)
    for split in splits:
        badging = subprocess.run(
            [aapt, "dump", "badging", str(split)],
            check=True, capture_output=True, text=True, timeout=30,
        ).stdout
        if parse_aapt_package(badging) != PACKAGE or re.search(
            r"^application-debuggable(?:\s|$)", badging, re.MULTILINE,
        ):
            raise PreflightError(f"invalid isolated Release split: {split.name}")
        if apk_signers(apksigner, split) != expected_signers:
            raise PreflightError(f"split signing certificates differ from the standalone APK: {split.name}")
    verify_release_payload(
        apk, aab, [directory], zipalign=build_tools / "zipalign",
        aapt=Path(aapt), bundletool=bundletool,
    )
    return {split: hashlib.sha256(split.read_bytes()).hexdigest() for split in splits}


def verify_installed_splits(device: str, expected: dict[Path, str]) -> None:
    entries = adb(device, "shell", "pm", "path", PACKAGE).stdout.splitlines()
    actual = []
    for entry in entries:
        if not entry.startswith("package:"):
            raise RuntimeError("unexpected installed split path response")
        digest = adb(device, "shell", "sha256sum", entry.removeprefix("package:")).stdout
        actual.append(digest.split(maxsplit=1)[0] if digest.strip() else "")
    if sorted(actual) != sorted(expected.values()):
        raise RuntimeError("installed split hashes differ from validated inputs")
    print(f"Installed split hashes match: {len(actual)}", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", help="ADB serial of physical hardware")
    parser.add_argument("--page-size", type=int, choices=(4096, 16384), default=4096,
                        help="required device PAGE_SIZE (default: 4096)")
    parser.add_argument("--apk", required=True, type=Path, help="test-signed isolated Release APK")
    parser.add_argument("--validate-only", action="store_true", help="verify the APK without using ADB")
    parser.add_argument("--aab", type=Path, help="bundle paired with --split-dir")
    parser.add_argument("--split-dir", type=Path, help="one complete extracted device split selection")
    parser.add_argument("--bundletool", type=Path, help="validate the AAB configuration and manifest before installation")
    args = parser.parse_args()
    if (args.aab is None) != (args.split_dir is None):
        parser.error("--aab and --split-dir must be supplied together")
    if args.bundletool is not None and args.aab is None:
        parser.error("--bundletool requires --aab and --split-dir")
    apk = args.apk.expanduser().resolve()
    if not apk.is_file():
        parser.error(f"APK does not exist: {apk}")
    count = validate_release_apk(apk)
    print(f"Verified signed isolated Release APK and 16 KiB alignment of {count} arm64 libraries.", flush=True)
    splits = (
        validate_split_selection(
            apk, args.aab.resolve(), args.split_dir.resolve(),
            bundletool=args.bundletool.resolve() if args.bundletool is not None else None,
        )
        if args.split_dir is not None else {}
    )
    if args.bundletool is not None:
        print("Verified AAB base manifest identity and PAGE_ALIGNMENT_16K.", flush=True)
    if args.validate_only:
        return 0
    if not args.device:
        parser.error("--device is required for the cold-start run")

    devices = subprocess.run(
        ["adb", "devices", "-l"], check=True, capture_output=True, text=True
    ).stdout
    line = next((item for item in devices.splitlines() if item.startswith(args.device + " ")), None)
    if line is None or " device " not in line:
        parser.error(f"{args.device} is not an online ADB device")
    if args.device.startswith("emulator-") or re.search(
        r"(?:^|\s)(?:model:.*(?:emulator|sdk)|device:.*(?:emulator|generic))",
        line,
        re.IGNORECASE,
    ):
        parser.error("this acceptance check requires physical Android hardware")

    require_home_foreground(args.device)
    if adb(args.device, "shell", "am", "get-current-user").stdout.strip() != "0":
        raise PreflightError("cold start requires the primary Android user")

    page_size = adb(args.device, "shell", "getconf", "PAGE_SIZE").stdout.strip()
    if page_size != str(args.page_size):
        raise PreflightError(f"expected PAGE_SIZE={args.page_size}, got {page_size!r}")
    print(f"Device PAGE_SIZE verified: {page_size}", flush=True)

    installed = adb(args.device, "shell", "pm", "path", PACKAGE, check=False)
    if installed.returncode == 0 and installed.stdout.strip().startswith("package:"):
        parser.error(f"{PACKAGE} is already installed; refusing to replace an existing test package")

    capture = _start_crash_audit(args.device)
    installed_by_this_run = False
    try:
        if splits:
            adb(args.device, "install-multiple", *(str(split) for split in splits))
        else:
            adb(args.device, "install", str(apk))
        installed_by_this_run = True
        if splits:
            verify_installed_splits(args.device, splits)
        adb(args.device, "shell", "am", "force-stop", PACKAGE, check=False)
        started = adb(
            args.device,
            "shell",
            "am",
            "start",
            "-W",
            "-n",
            f"{PACKAGE}/{ACTIVITY}",
            check=False,
        )
        print(started.stdout.strip())
        launch_fields = set(started.stdout.splitlines())
        if started.returncode != 0 or not {"Status: ok", "LaunchState: COLD"} <= launch_fields:
            raise RuntimeError("Android did not report a successful cold Activity launch")

        time.sleep(3)
        pid = adb(args.device, "shell", "pidof", PACKAGE, check=False).stdout.strip()
        activity_state = adb(
            args.device, "shell", "dumpsys", "activity", "activities", check=False
        ).stdout
        resumed = activity_is_resumed(activity_state, PACKAGE, ACTIVITY)
        audit = capture
        capture = None
        crash_errors = _finish_crash_audit(audit)
        for error in crash_errors:
            print(error, file=sys.stderr)
        if not pid or not resumed or crash_errors:
            if not pid:
                print("The isolated app process exited during the cold-start window.", file=sys.stderr)
            if not resumed:
                print("MainActivity is not the resumed Activity.", file=sys.stderr)
            raise RuntimeError("isolated Release cold-start check failed")
        print(f"PASS: {PACKAGE} remained alive and MainActivity resumed (pid {pid}).")
        return 0
    finally:
        try:
            if capture is not None:
                for error in _finish_crash_audit(capture):
                    print(error, file=sys.stderr)
        finally:
            if installed_by_this_run:
                adb(args.device, "shell", "am", "force-stop", PACKAGE, check=False)
                removed = adb(args.device, "uninstall", PACKAGE, check=False)
                after = adb(args.device, "shell", "pm", "path", PACKAGE, check=False)
                if removed.returncode != 0 or removed.stdout.strip() != "Success" or "package:" in after.stdout:
                    raise RuntimeError("could not verify removal of the isolated Release package")


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (BadZipFile, OSError, subprocess.SubprocessError, RuntimeError, ValueError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        raise SystemExit(1)
