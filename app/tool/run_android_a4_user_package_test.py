#!/usr/bin/env python3
"""Build, verify, and optionally run the isolated A4 npm/bin device test."""
from __future__ import annotations

import argparse
from contextlib import redirect_stdout
import hashlib
from io import StringIO
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import threading
from typing import TextIO


APP_DIR = Path(__file__).resolve().parents[1]
EXPECTED_SERIAL = "AEMN022427001360"
EXPECTED_APPLICATION_ID = "io.github.guog962464.aggregate.integration"
ORDINARY_APPLICATION_ID = "io.github.guog962464.aggregate"
TEST_APPLICATION_ID = EXPECTED_APPLICATION_ID + ".test"
APK_PATH = APP_DIR / "build/app/outputs/flutter-apk/app-debug.apk"
METADATA_PATH = APP_DIR / "build/app/outputs/apk/debug/output-metadata.json"
INTEGRATION_TEST = "integration_test/android_node_probe_test.dart"
DART_DEFINES = (
    "--dart-define=A3_PROBE_ENABLED=true",
    "--dart-define=A4_LOCAL_NODE_LAB=true",
    "--dart-define=A4_LIVE_NPM_TEST=true",
)
LIVE_TEST_MARKER = "A4_LIVE_NPM_TEST_STARTED"


class PreflightError(RuntimeError):
    """Raised when an artifact or device does not satisfy the safety gate."""


def parse_aapt_package(badging: str) -> str:
    matches = re.findall(r"^package: name='([^']+)'(?:\s|$)", badging, re.MULTILINE)
    if len(matches) != 1:
        raise PreflightError("aapt did not report exactly one APK applicationId")
    return matches[0]


def validate_apk_identity(
    metadata: dict[str, object], badging: str, manifest_dump: str
) -> None:
    if metadata.get("applicationId") != EXPECTED_APPLICATION_ID:
        raise PreflightError(
            "Gradle output metadata is not the isolated .integration application"
        )
    if metadata.get("variantName") != "debug":
        raise PreflightError("the A4 live npm test must use the Debug variant")
    elements = metadata.get("elements")
    if not isinstance(elements, list) or not any(
        isinstance(item, dict) and item.get("outputFile") == "app-debug.apk"
        for item in elements
    ):
        raise PreflightError("Gradle metadata does not identify app-debug.apk")

    package_id = parse_aapt_package(badging)
    if package_id != EXPECTED_APPLICATION_ID:
        raise PreflightError(
            f"APK manifest package is {package_id!r}; refusing to run against the ordinary app"
        )

    manifest_match = re.search(
        r"^\s*A: package=\"([^\"]+)\"", manifest_dump, re.MULTILINE
    )
    if manifest_match is None or manifest_match.group(1) != EXPECTED_APPLICATION_ID:
        raise PreflightError("aapt manifest dump does not confirm the isolated package id")
    if re.search(r"^\s*E: instrumentation(?:\s|$)", manifest_dump, re.MULTILINE):
        raise PreflightError(
            "unexpected Android instrumentation APK; Flutter integration_test must run "
            "inside the isolated app package"
        )
    activity = re.search(
        r"^launchable-activity: name='([^']+)'", badging, re.MULTILINE
    )
    if activity is None or activity.group(1) != "io.github.guog962464.aggregate.MainActivity":
        raise PreflightError("APK does not expose the expected Aggregate MainActivity")


def build_flutter_drive_command(flutter: str, serial: str) -> list[str]:
    return [
        flutter,
        "drive",
        "--driver=test_driver/integration_test.dart",
        f"--target={INTEGRATION_TEST}",
        f"--use-application-binary={APK_PATH}",
        "--no-pub",
        *dart_defines(),
        "-d",
        serial,
    ]


def gradle_environment() -> dict[str, str]:
    env = os.environ.copy()
    env["ORG_GRADLE_PROJECT_a3Probe"] = "true"
    env["ORG_GRADLE_PROJECT_aggregateIsolatedIntegration"] = "true"
    if env.get("A4_NODE26_PROBE") == "1":
        if env.get("A4_EXPECTED_NODE_VERSION") != "v26.14.0":
            raise PreflightError("the Node 26 probe requires A4_EXPECTED_NODE_VERSION=v26.14.0")
        input_root = Path(env.get("A4_NODE26_INPUT_ROOT", "")).expanduser()
        if not input_root.is_absolute() or not input_root.is_dir():
            raise PreflightError("A4_NODE26_INPUT_ROOT must be an existing absolute directory")
        manifest_path = input_root / "input-manifest.json"
        try:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as error:
            raise PreflightError(f"Node 26 input manifest could not be read: {error}") from error
        if not isinstance(manifest, dict):
            raise PreflightError("Node 26 input manifest is not a JSON object")
        if (
            manifest.get("nodeVersion") != "v26.14.0"
            or manifest.get("abi") != "arm64-v8a"
            or manifest.get("candidateApkSha256")
            != "017c1b7f71dede9de47ee9a70e1eab18bf534ed361369a68f663fe1f2ae72ca8"
            or manifest.get("sourceArchiveSha256")
            != "41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622"
        ):
            raise PreflightError("Node 26 input manifest does not match the pinned candidate")
        expected_libraries = {
            "libnode.so": "c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5",
            "libc++_shared.so": "b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f",
        }
        for name, expected_hash in expected_libraries.items():
            library = input_root / "jniLibs" / "arm64-v8a" / name
            if not library.is_file() or _sha256_file(library) != expected_hash:
                raise PreflightError(f"Node 26 candidate input hash mismatch: {name}")
        if manifest.get("libraries") != expected_libraries:
            raise PreflightError("Node 26 candidate library hashes differ from its manifest")
        archive_path = Path(str(manifest.get("sourceArchive", "")))
        if (
            not archive_path.is_file()
            or _sha256_file(archive_path)
            != "41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622"
        ):
            raise PreflightError("Node 26 source archive no longer matches its pinned SHA-256")
        source_headers = input_root / "source" / "node-v26.14.0"
        if not (source_headers / "src/node.h").is_file():
            raise PreflightError("Node 26 source headers are missing")
        header_hashes = manifest.get("headerFileSha256")
        if not isinstance(header_hashes, dict) or len(header_hashes) != manifest.get(
            "headerFilesExtracted"
        ):
            raise PreflightError("Node 26 extracted header hash inventory is incomplete")
        for relative_path, expected_hash in header_hashes.items():
            relative = Path(relative_path)
            candidate = input_root / "source" / relative
            if (
                relative.is_absolute()
                or ".." in relative.parts
                or not candidate.is_file()
                or _sha256_file(candidate) != expected_hash
            ):
                raise PreflightError(f"Node 26 extracted source input hash mismatch: {relative_path}")
        env["ORG_GRADLE_PROJECT_a4Node26Probe"] = "true"
        env["ORG_GRADLE_PROJECT_a4Node26InputRoot"] = str(input_root.resolve())
    return env


def _sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def dart_defines() -> tuple[str, ...]:
    defines = list(DART_DEFINES)
    expected_version = os.environ.get("A4_EXPECTED_NODE_VERSION")
    if expected_version:
        defines.append(f"--dart-define=A4_EXPECTED_NODE_VERSION={expected_version}")
    return tuple(defines)


def flutter_build_command(flutter: str) -> list[str]:
    return [
        flutter,
        "build",
        "apk",
        "--debug",
        "--no-pub",
        "--target-platform",
        "android-arm64",
        "--target",
        INTEGRATION_TEST,
        *dart_defines(),
    ]


def _run(command: list[str], *, cwd: Path, env: dict[str, str], timeout: int) -> str:
    result = subprocess.run(
        command,
        cwd=cwd,
        env=env,
        capture_output=True,
        text=True,
        timeout=timeout,
    )
    if result.returncode != 0:
        raise PreflightError(
            f"command failed ({result.returncode}): {command!r}\n"
            f"{result.stdout[-3000:]}\n{result.stderr[-3000:]}"
        )
    return result.stdout


def resolve_flutter() -> str:
    explicit = os.environ.get("FLUTTER_BIN")
    if explicit:
        return explicit
    discovered = shutil.which("flutter")
    if discovered:
        return discovered
    known = Path("/Users/guo/Developer/flutter/bin/flutter")
    if known.is_file():
        return str(known)
    raise PreflightError("Flutter SDK was not found; set FLUTTER_BIN")


def resolve_aapt() -> str:
    sdk = os.environ.get("ANDROID_SDK_ROOT") or os.environ.get("ANDROID_HOME")
    candidates: list[Path] = []
    if sdk:
        candidates.extend(Path(sdk).glob("build-tools/*/aapt"))
    candidates.extend(Path("/Users/guo/Library/Android/sdk").glob("build-tools/*/aapt"))
    available = [path for path in candidates if path.is_file()]
    if not available:
        raise PreflightError("Android Build Tools aapt was not found")

    def version_key(path: Path) -> tuple[int, ...]:
        version = path.parent.name.split("-")[0]
        return tuple(int(part) if part.isdigit() else 0 for part in version.split("."))

    return str(max(available, key=version_key))


def build_and_validate_apk(flutter: str, aapt: str) -> dict[str, str]:
    env = gradle_environment()
    command = flutter_build_command(flutter)
    print("Building the exact Flutter integration-test APK without installing it.", flush=True)
    subprocess.run(command, cwd=APP_DIR, env=env, check=True, timeout=900)

    if not APK_PATH.is_file() or not METADATA_PATH.is_file():
        raise PreflightError("Flutter did not produce the expected Debug APK metadata")
    metadata = json.loads(METADATA_PATH.read_text(encoding="utf-8"))
    if not isinstance(metadata, dict):
        raise PreflightError("Gradle output metadata is not a JSON object")
    badging = _run(
        [aapt, "dump", "badging", str(APK_PATH)], cwd=APP_DIR, env=env, timeout=30
    )
    manifest = _run(
        [aapt, "dump", "xmltree", str(APK_PATH), "AndroidManifest.xml"],
        cwd=APP_DIR,
        env=env,
        timeout=30,
    )
    validate_apk_identity(metadata, badging, manifest)
    package_id = parse_aapt_package(badging)
    apk_hash = hashlib.sha256(APK_PATH.read_bytes()).hexdigest()
    print(f"Verified APK applicationId: {package_id}", flush=True)
    print(f"Verified APK SHA-256: {apk_hash}", flush=True)
    print("Verified Flutter integration_test uses the app APK, with no instrumentation target.", flush=True)
    return {"applicationId": package_id, "sha256": apk_hash}


def _adb(serial: str, *args: str, check: bool = True, timeout: int = 30) -> str:
    result = subprocess.run(
        ["adb", "-s", serial, *args],
        capture_output=True,
        text=True,
        timeout=timeout,
    )
    if check and result.returncode != 0:
        raise PreflightError(
            f"adb {args!r} exited {result.returncode}: {result.stderr[-1200:]}"
        )
    return result.stdout.strip()


def _package_path(serial: str, package: str) -> tuple[str, ...]:
    users_output = _adb(serial, "shell", "pm", "list", "users")
    users = re.findall(r"UserInfo\{(\d+):", users_output)
    if not users:
        raise PreflightError("Android did not report any package-manager users")

    package_line = f"package:{package}"
    for user in users:
        packages = _adb(
            serial, "shell", "pm", "list", "packages", "--user", user, package
        )
        if package_line in {line.strip() for line in packages.splitlines()}:
            output = _adb(serial, "shell", "pm", "path", package)
            paths = tuple(
                sorted(
                    line.strip()
                    for line in output.splitlines()
                    if line.startswith("package:")
                )
            )
            if not paths:
                raise PreflightError(
                    f"package {package} is listed for user {user} but has no code path"
                )
            return paths
    return ()


def _top_resumed_activity(activity_dump: str) -> str:
    return next(
        (line.strip() for line in activity_dump.splitlines() if "topResumedActivity" in line),
        "unknown",
    )


def _ordinary_package_snapshot(serial: str) -> tuple[tuple[str, ...], tuple[str, ...]]:
    paths = _package_path(serial, ORDINARY_APPLICATION_ID)
    details = _adb(
        serial, "shell", "dumpsys", "package", ORDINARY_APPLICATION_ID
    )
    stable_lines = tuple(
        line.strip()
        for line in details.splitlines()
        if re.match(
            r"\s*(?:versionCode=|firstInstallTime=|lastUpdateTime=|userId=|codePath=)",
            line,
        )
    )
    return paths, stable_lines


def preflight_device(serial: str) -> dict[str, object]:
    if serial != EXPECTED_SERIAL:
        raise PreflightError(f"only the known physical device {EXPECTED_SERIAL} is allowed")
    listing = subprocess.run(
        ["adb", "devices", "-l"], capture_output=True, text=True, timeout=20
    )
    if listing.returncode != 0:
        raise PreflightError("adb devices failed; refusing to start the device test")
    online = [
        line.split()[0]
        for line in listing.stdout.splitlines()[1:]
        if len(line.split()) > 1 and line.split()[1] == "device"
    ]
    if online != [serial]:
        raise PreflightError(f"expected only {serial} online; found {online!r}")

    page_size = _adb(serial, "shell", "getconf", "PAGE_SIZE")
    if page_size != "4096":
        raise PreflightError(f"expected the known 4 KB device, got PAGE_SIZE={page_size!r}")
    top = _adb(serial, "shell", "dumpsys", "activity", "activities")
    top_line = _top_resumed_activity(top)
    if "com.hihonor.android.launcher" not in top_line:
        raise PreflightError(f"device is not idle on HONOR Launcher: {top_line}")

    existing_test = _package_path(serial, EXPECTED_APPLICATION_ID)
    existing_instrumentation = _package_path(serial, TEST_APPLICATION_ID)
    if existing_test or existing_instrumentation:
        raise PreflightError(
            "an isolated A4 test package is already installed; refusing to replace it"
        )
    return {
        "serial": serial,
        "pageSize": page_size,
        "topBefore": top_line,
        "ordinaryPackage": _ordinary_package_snapshot(serial),
    }


def _terminate_process_group(process: subprocess.Popen[str]) -> None:
    try:
        os.killpg(process.pid, signal.SIGTERM)
    except ProcessLookupError:
        return
    try:
        process.wait(timeout=8)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait(timeout=8)


def _forward_flutter_output(stream: TextIO, marker_seen: threading.Event) -> None:
    for line in stream:
        sys.stdout.write(line)
        sys.stdout.flush()
        if LIVE_TEST_MARKER in line:
            marker_seen.set()
    stream.close()


def _cleanup_package(serial: str, package: str) -> None:
    if not _package_path(serial, package):
        return
    _adb(serial, "shell", "am", "force-stop", package, check=False, timeout=20)
    result = subprocess.run(
        ["adb", "-s", serial, "uninstall", package],
        capture_output=True,
        text=True,
        timeout=90,
    )
    if result.returncode != 0 or "Success" not in result.stdout:
        raise PreflightError(
            f"could not remove isolated test package {package}: "
            f"{result.stdout[-500:]} {result.stderr[-500:]}"
        )
    if _package_path(serial, package):
        raise PreflightError(f"isolated test package remains installed: {package}")


def _finish_device_test(serial: str, before: dict[str, object]) -> list[str]:
    errors: list[str] = []
    for package in (EXPECTED_APPLICATION_ID, TEST_APPLICATION_ID):
        try:
            _cleanup_package(serial, package)
        except Exception as error:  # continue checking remaining isolated state
            errors.append(str(error))

    try:
        after = _ordinary_package_snapshot(serial)
        if after != before["ordinaryPackage"]:
            errors.append("ordinary Aggregate package state changed during the test")
    except Exception as error:
        errors.append(f"could not verify ordinary Aggregate package state: {error}")

    try:
        top_after = _adb(serial, "shell", "dumpsys", "activity", "activities")
        top_line = _top_resumed_activity(top_after)
        if "com.hihonor.android.launcher" not in top_line:
            errors.append(f"device did not return to HONOR Launcher: {top_line}")
    except Exception as error:
        errors.append(f"could not verify final foreground: {error}")
    return errors


def run_device_test(flutter: str, serial: str, before: dict[str, object]) -> int:
    if os.environ.get("ALLOW_DEVICE_TEST") != "1":
        raise PreflightError("set ALLOW_DEVICE_TEST=1 to opt into the isolated physical-device test")

    command = build_flutter_drive_command(flutter, serial)
    env = gradle_environment()
    process = subprocess.Popen(
        command,
        cwd=APP_DIR,
        env=env,
        start_new_session=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        bufsize=1,
    )
    marker_seen = threading.Event()
    assert process.stdout is not None
    output_thread = threading.Thread(
        target=_forward_flutter_output,
        args=(process.stdout, marker_seen),
        name="a4-flutter-drive-output",
        daemon=True,
    )
    output_thread.start()
    test_error: str | None = None
    try:
        exit_code = process.wait(timeout=900)
        output_thread.join(timeout=10)
        if output_thread.is_alive():
            test_error = "Flutter test output did not close after the drive process exited"
        if exit_code != 0:
            test_error = f"Flutter integration test exited {exit_code}"
        elif not marker_seen.is_set():
            test_error = (
                "Flutter drive exited without the A4 live-test marker; "
                "the semver device test may have been skipped"
            )
    except subprocess.TimeoutExpired:
        _terminate_process_group(process)
        output_thread.join(timeout=10)
        test_error = "Flutter integration test timed out after 900 seconds"
    except BaseException:
        cleanup_errors: list[str] = []
        try:
            _terminate_process_group(process)
        except Exception as error:
            cleanup_errors.append(f"could not terminate Flutter test process: {error}")
        output_thread.join(timeout=10)
        try:
            cleanup_errors.extend(_finish_device_test(serial, before))
        except Exception as error:
            cleanup_errors.append(f"device cleanup raised an error: {error}")
        if cleanup_errors:
            print(
                "A4 cleanup after interruption was incomplete: " + "; ".join(cleanup_errors),
                file=sys.stderr,
                flush=True,
            )
        raise

    cleanup_errors = _finish_device_test(serial, before)

    if cleanup_errors:
        raise PreflightError("device cleanup/ordinary-package verification failed: " + "; ".join(cleanup_errors))
    if test_error:
        raise PreflightError(test_error)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-device", action="store_true", help="run only after static and device preflight")
    parser.add_argument("--device", default=EXPECTED_SERIAL)
    args = parser.parse_args()

    try:
        flutter = resolve_flutter()
        aapt = resolve_aapt()
        artifact = build_and_validate_apk(flutter, aapt)
        if not args.run_device:
            print("Build-only mode: no ADB commands or device mutations were performed.")
            return 0
        if os.environ.get("ALLOW_DEVICE_TEST") != "1":
            raise PreflightError(
                "set ALLOW_DEVICE_TEST=1 to opt into the isolated physical-device test"
            )
        before = preflight_device(args.device)
        print(
            f"Device preflight passed: {before['serial']} / {before['pageSize']} bytes/page; "
            "ordinary package state captured read-only.",
            flush=True,
        )
        print(f"Running the isolated live npm test for {artifact['applicationId']}.", flush=True)
        return run_device_test(flutter, args.device, before)
    except (PreflightError, OSError, subprocess.SubprocessError, json.JSONDecodeError) as error:
        print(f"A4 preflight refused to continue: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
