#!/usr/bin/env python3
"""Build, verify, and optionally run an isolated A4 Android acceptance case."""
from __future__ import annotations

import argparse
from contextlib import redirect_stdout
from dataclasses import dataclass, field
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
import time
import uuid
import zipfile
from typing import BinaryIO, TextIO

from verify_android_native_alignment import verify_native_alignment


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
LIVE_TEST_MARKER = "A4_LIVE_NPM_TEST_COMPLETED"


@dataclass(frozen=True)
class Scenario:
    target: str
    marker: str
    defines: tuple[str, ...]
    with_node: bool = True


NPM = Scenario(INTEGRATION_TEST, LIVE_TEST_MARKER, DART_DEFINES)
STDIO = Scenario("integration_test/android_node_stdio_test.dart", "A4_STDIO_BINDER_TEST_COMPLETED",
                 ("--dart-define=A4_STDIO_BINDER_TEST=true",))
ISOLATED_CLI = Scenario("integration_test/android_isolated_cli_test.dart", "A4_ISOLATED_CLI_TEST_COMPLETED",
                        ("--dart-define=A4_ISOLATED_CLI_TEST=true",
                         "--dart-define=A4_ISOLATED_NPM_CLI=true",
                         "--dart-define=A4_ISOLATED_NPM_MCP=true",
                         "--dart-define=A4_REQUIRE_ISOLATED_NPM=true"))
HTTP_STATUS = Scenario(
    "integration_test/android_http_status_test.dart",
    "A7_HTTP_STATUS_TEST_COMPLETED",
    ("--dart-define=A7_HTTP_STATUS_TEST=true",),
    with_node=False,
)
HOST_IDENTITY = Scenario(
    "integration_test/android_host_identity_test.dart",
    "A5_HOST_IDENTITY_TEST_COMPLETED",
    ("--dart-define=A5_HOST_IDENTITY_TEST=true",),
    with_node=False,
)
SCENARIOS = {
    "npm": NPM,
    "stdio": STDIO,
    "isolated-cli": ISOLATED_CLI,
    "http-status": HTTP_STATUS,
    "host-identity": HOST_IDENTITY,
}

NODE26_LIBRARIES = {
    "libnode.so": "c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5",
    "libc++_shared.so": "b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f",
}
# SHA-256 of the sorted, compact JSON path-to-SHA map independently read
# from the pinned Node source archive, using the preparer's source prefixes.
NODE26_HEADER_INVENTORY_SHA256 = "5001ee90f45bbfe14205a3521e759eeb9a71bf3f5e8eaa36ef4bf584af9a8275"
NODE26_NOTICES = {
    "Node-v26.14.0-LICENSE.txt": "8e603aa87c70d36e497004f0dec63111511cb61b7d65ace12e10ea791599286c",
    "NDK-r30-NOTICE.txt": "a3c12eee897f63991da71464b690433a15d0d74a508ce0e275436279bdcaff58",
    "NDK-r30-LLVM-NOTICE.txt": "f96f763beb66a7ba7a667647fc64c0226ace875e590c831fdd9579ec1c1d91e1",
}
CRASH_AUDIT_TAG = "A4UserPackageRunner"
CRASH_INDICATOR = re.compile(
    r"(?:pthread_mutex_lock called on a destroyed mutex|fatal signal|SIGABRT|"
    r"SIGSEGV|SIGBUS|FATAL EXCEPTION|\bhas crashed\b|\bam_crash\b)",
    re.IGNORECASE,
)


# The ordinary app and the instrumentation package are different processes.
def _process_name_pattern(package: str) -> str:
    return re.escape(package) + r"(?::[\w.-]+)*"


def _process_token(package: str) -> re.Pattern[str]:
    return re.compile(r"(?<![\w.:-])" + _process_name_pattern(package) + r"(?![\w.:-])")

_DEBUG_LINE = re.compile(r"^\s*(\d+(?:\.\d+)?)\s+(\d+)\s+(\d+)\s+F\s+DEBUG\s*:\s*(.*)")
_FRAME = re.compile(r"#(\d{2,3})\s+pc\s+([0-9a-fA-F]{1,16})\s+(\S+)")
_MODULES = {"libc.so", "libart.so", "libartbase.so", "libbase.so", "liblog.so", "libnode.so",
            "libaggregate_node_probe.so", "libc++_shared.so", "libandroid_runtime.so", "libflutter.so"}


@dataclass
class _NativeDump:
    epoch: float
    process: str
    pid: str
    tid: str
    thread: str
    signal: tuple[float, str] | None = None
    backtrace: bool = False
    frames: list[tuple[float, str]] = field(default_factory=list)


class _DebuggerdReports:
    """Keep only structural fields for the matching debuggerd reporter PID/TID."""

    def __init__(self, package: str = EXPECTED_APPLICATION_ID):
        self.header = re.compile(
            r"pid:\s*(\d+),\s*tid:\s*(\d+),\s*name:\s*(.*?)\s*>>>\s*("
            + _process_name_pattern(package) + r")\s*<<<\s*$"
        )
        self.current: dict[tuple[str, str], _NativeDump] = {}
        self.dumps: list[_NativeDump] = []

    def consume(self, line: str) -> None:
        record = _DEBUG_LINE.match(line)
        if not record:
            return
        stamp, reporter, writer, msg = record.groups()
        key = reporter, writer
        if msg.startswith(("pid:", "Cmdline:", "*** ***", "-----")):
            self.current.pop(key, None)
            header = self.header.fullmatch(msg)
            if header:
                if len(self.dumps) >= 32:
                    raise PreflightError("native report count exceeds the crash audit limit")
                pid, tid, thread, process = header.groups()
                dump = _NativeDump(float(stamp), process, pid, tid,
                                   thread if thread in {"a3-event-reader", "mcp-node", "main"} else "<other>")
                self.current[key] = dump
                self.dumps.append(dump)
            return
        dump = self.current.get(key)
        if dump is None:
            return
        sig = re.match(r"signal \d+ \((SIG(?:ABRT|SEGV|BUS|ILL|FPE|TRAP|SYS))\)", msg)
        if sig and dump.signal is None:
            dump.signal = float(stamp), sig[1]
        elif msg == "backtrace:" and dump.signal:
            dump.backtrace = True
        elif dump.backtrace and len(dump.frames) < 24:
            frame = _FRAME.match(msg)
            if frame and int(frame[1]) == len(dump.frames):
                module = re.split(r"[/!]", frame[3])[-1]
                build = re.search(r"\(BuildId:\s*([a-fA-F0-9]{8,128})\)\s*$", msg)
                label = module if module in _MODULES else "<other>"
                info = f"#{frame[1]} {label} pc={frame[2]}" + (f" build={build[1]}" if build else "")
                dump.frames.append((float(stamp), info))

    def summaries(self, start: float, end: float) -> list[str]:
        reports = []
        for dump in self.dumps:
            if not dump.signal or not start <= dump.epoch <= dump.signal[0] <= end:
                continue
            frames = [f for stamp, f in dump.frames if dump.signal[0] <= stamp <= end]
            reports.append(f"{dump.signal[1]} {dump.process} pid={dump.pid} tid={dump.tid} "
                           f"thread={dump.thread} " + ("; ".join(frames) or "(no matching frames)"))
        return reports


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


def build_flutter_drive_command(flutter: str, serial: str, scenario: Scenario = NPM) -> list[str]:
    return [
        flutter,
        "drive",
        "--driver=test_driver/integration_test.dart",
        f"--target={scenario.target}",
        f"--use-application-binary={APK_PATH}",
        "--no-pub",
        *dart_defines(scenario),
        "-d",
        serial,
    ]


def gradle_environment(scenario: Scenario = NPM) -> dict[str, str]:
    env = os.environ.copy()
    env["ORG_GRADLE_PROJECT_aggregateIsolatedIntegration"] = "true"
    if not scenario.with_node:
        for flag in ("a3Probe", "a4Node26Probe", "a4IsolatedNodeRelease",
                     "a4NodeProductCandidate", "a4RequireIsolatedNpm"):
            env[f"ORG_GRADLE_PROJECT_{flag}"] = "false"
        return env
    env["ORG_GRADLE_PROJECT_a3Probe"] = "true"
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
        for name, expected_hash in NODE26_LIBRARIES.items():
            library = input_root / "jniLibs" / "arm64-v8a" / name
            if not library.is_file() or _sha256_file(library) != expected_hash:
                raise PreflightError(f"Node 26 candidate input hash mismatch: {name}")
        if manifest.get("libraries") != NODE26_LIBRARIES:
            raise PreflightError("Node 26 candidate library hashes differ from its manifest")
        archive_path = Path(str(manifest.get("sourceArchive", "")))
        if (
            not archive_path.is_file()
            or _sha256_file(archive_path)
            != "41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622"
        ):
            raise PreflightError("Node 26 source archive no longer matches its pinned SHA-256")
        validate_node26_headers(
            input_root / "source",
            manifest.get("headerFileSha256"),
            manifest.get("headerFilesExtracted"),
        )
        if manifest.get("noticeSha256") != NODE26_NOTICES:
            raise PreflightError("prepare the Node 26 inputs again with the pinned NOTICE assets")
        for name, expected in NODE26_NOTICES.items():
            notice = input_root / "assets" / "a4-node26-notices" / name
            if not notice.is_file() or _sha256_file(notice) != expected:
                raise PreflightError(f"Node 26 input notice hash mismatch: {name}")
        env["ORG_GRADLE_PROJECT_a4Node26Probe"] = "true"
        env["ORG_GRADLE_PROJECT_a4Node26InputRoot"] = str(input_root.resolve())
    return env


def validate_node26_headers(source: Path, manifest_hashes: object, count: object) -> None:
    if not isinstance(manifest_hashes, dict) or len(manifest_hashes) != count:
        raise PreflightError("Node 26 extracted header hash inventory is incomplete")
    encoded = json.dumps(manifest_hashes, sort_keys=True, separators=(",", ":")).encode()
    if hashlib.sha256(encoded).hexdigest() != NODE26_HEADER_INVENTORY_SHA256:
        raise PreflightError("Node 26 header inventory differs from the pinned source archive")
    if not source.is_dir() or source.is_symlink():
        raise PreflightError("Node 26 extracted source directory is missing or a symlink")
    actual_files: set[str] = set()
    for candidate in source.rglob("*"):
        relative = candidate.relative_to(source).as_posix()
        if candidate.is_symlink():
            raise PreflightError(f"unexpected symlink in Node 26 source inputs: {relative}")
        if candidate.is_dir():
            continue
        expected_hash = manifest_hashes.get(relative)
        if expected_hash is None or not candidate.is_file():
            raise PreflightError(f"unexpected Node 26 source input: {relative}")
        if _sha256_file(candidate) != expected_hash:
            raise PreflightError(f"Node 26 extracted source input hash mismatch: {relative}")
        actual_files.add(relative)
    if missing := manifest_hashes.keys() - actual_files:
        raise PreflightError(f"missing Node 26 source inputs: {sorted(missing)}")


def _sha256_stream(source: BinaryIO) -> str:
    digest = hashlib.sha256()
    for chunk in iter(lambda: source.read(1024 * 1024), b""):
        digest.update(chunk)
    return digest.hexdigest()


def _sha256_file(path: Path) -> str:
    with path.open("rb") as source:
        return _sha256_stream(source)


def dart_defines(scenario: Scenario = NPM) -> tuple[str, ...]:
    defines = list(scenario.defines)
    expected_version = os.environ.get("A4_EXPECTED_NODE_VERSION")
    if expected_version:
        defines.append(f"--dart-define=A4_EXPECTED_NODE_VERSION={expected_version}")
    return tuple(defines)


def flutter_build_command(flutter: str, scenario: Scenario = NPM) -> list[str]:
    return [
        flutter,
        "build",
        "apk",
        "--debug",
        "--no-pub",
        "--target-platform",
        "android-arm64",
        "--target",
        scenario.target,
        *dart_defines(scenario),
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


def validate_node26_apk(apk: Path) -> None:
    prefix = "lib/arm64-v8a/"
    required = {
        prefix + "libaggregate_node_probe.so",
        "assets/a4-user-package-probe.js",
        "assets/a4-npm-cli/bin/npm-cli.js",
        "assets/a4-npm-generated/envelope.js",
        "assets/a4-npm-manifest.json",
        *(prefix + name for name in NODE26_LIBRARIES),
        *("assets/a4-node26-notices/" + name for name in NODE26_NOTICES),
    }
    try:
        with zipfile.ZipFile(apk) as archive:
            names = archive.namelist()
            for name in sorted(required):
                if names.count(name) != 1:
                    raise PreflightError(f"Node 26 APK must contain exactly one {name}")
            for name in names:
                if name.startswith("lib/") and name.endswith(".so") and (
                    not name.startswith(prefix) or name.endswith("/libnode_cli.so")
                ):
                    raise PreflightError(f"Unexpected native library in Node 26 APK: {name}")
            for name, expected in NODE26_LIBRARIES.items():
                with archive.open(prefix + name) as entry:
                    actual = _sha256_stream(entry)
                if actual != expected:
                    raise PreflightError(f"Node 26 APK library hash mismatch: {name}")
            for name, expected in NODE26_NOTICES.items():
                with archive.open("assets/a4-node26-notices/" + name) as entry:
                    actual = _sha256_stream(entry)
                if actual != expected:
                    raise PreflightError(f"Node 26 APK notice hash mismatch: {name}")
    except zipfile.BadZipFile as error:
        raise PreflightError(f"Node 26 APK ZIP could not be read: {error}") from error


def validate_stdio_artifact(manifest_dump: str, apk: Path) -> None:
    blocks = [block for block in re.split(r"(?m)^\s*E: ", manifest_dump) if block.startswith("service ")]
    for service, process in (("NodeStdioService", ":mcp_node"), ("SecondNodeStdioService", ":mcp_node_2")):
        full_name = re.escape("io.github.guog962464.aggregate.nodeprobe." + service)
        matches = [block for block in blocks if re.search(r'android:name\([^)]*\)="' + full_name + '"', block)]
        if (len(matches) != 1 or
                not re.search(r'android:process\([^)]*\)="' + process + '"', matches[0]) or
                not re.search(r"android:exported\([^)]*\)=\(type 0x12\)0x0(?:\s|$)", matches[0])):
            raise PreflightError(f"missing private MCP worker {service} in isolated APK")
    with zipfile.ZipFile(apk) as package:
        kernel = "assets/flutter_assets/kernel_blob.bin"
        if kernel not in package.namelist() or STDIO.marker.encode() not in package.read(kernel):
            raise PreflightError("isolated APK lacks the stdio integration test entrypoint")


def validate_isolated_cli_artifact(manifest_dump: str, apk: Path) -> None:
    blocks = [block for block in re.split(r"(?m)^\s*E: ", manifest_dump) if block.startswith("service ")]
    service = re.escape("io.github.guog962464.aggregate.nodeprobe.NodeIsolatedCliService")
    matches = [block for block in blocks if re.search(r'android:name\([^)]*\)="' + service + '"', block)]
    attributes = (
        r'android:process\([^)]*\)=":isolated_cli"',
        r'android:exported\([^)]*\)=\(type 0x12\)0x0(?:\s|$)',
        r'android:isolatedProcess\([^)]*\)=\(type 0x12\)0xffffffff(?:\s|$)',
    )
    if len(matches) != 1 or not all(re.search(attribute, matches[0]) for attribute in attributes):
        raise PreflightError("missing private isolated UID CLI worker in isolated APK")
    with zipfile.ZipFile(apk) as package:
        kernel = "assets/flutter_assets/kernel_blob.bin"
        if kernel not in package.namelist() or ISOLATED_CLI.marker.encode() not in package.read(kernel):
            raise PreflightError("isolated APK lacks the isolated CLI integration test entrypoint")


def build_and_validate_apk(flutter: str, aapt: str, scenario: Scenario = NPM) -> dict[str, str]:
    env = gradle_environment(scenario)
    if scenario in (STDIO, ISOLATED_CLI) and env.get("A4_NODE26_PROBE") != "1":
        raise PreflightError("the Binder case requires verified Node 26 inputs")
    command = flutter_build_command(flutter, scenario)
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
    if scenario == STDIO:
        validate_stdio_artifact(manifest, APK_PATH)
    elif scenario == ISOLATED_CLI:
        validate_isolated_cli_artifact(manifest, APK_PATH)
    package_id = parse_aapt_package(badging)
    build_tools = Path(aapt).parent
    _run([str(build_tools / "apksigner"), "verify", str(APK_PATH)],
         cwd=APP_DIR, env=env, timeout=60)
    _run([str(build_tools / "zipalign"), "-c", "-P", "16", "4", str(APK_PATH)],
         cwd=APP_DIR, env=env, timeout=60)
    try:
        native_count = verify_native_alignment(APK_PATH)
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        raise PreflightError(f"APK ELF alignment validation failed: {error}") from error
    print(f"Verified 16 KiB ZIP alignment and ELF headers for {native_count} arm64 libraries.", flush=True)
    if scenario.with_node and env.get("A4_NODE26_PROBE") == "1":
        validate_node26_apk(APK_PATH)
        print("Verified pinned Node 26 libraries and npm assets in APK.", flush=True)
    apk_hash = _sha256_file(APK_PATH)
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


def _is_home_foreground(top_line: str, component: str) -> bool:
    return component in top_line.split()


def require_home_foreground(serial: str) -> tuple[str, str]:
    home = _adb(
        serial, "shell", "cmd", "package", "resolve-activity", "--brief",
        "-a", "android.intent.action.MAIN", "-c", "android.intent.category.HOME",
    ).splitlines()
    component = home[-1].strip() if home else ""
    top_line = _top_resumed_activity(_adb(serial, "shell", "dumpsys", "activity", "activities"))
    if not re.fullmatch(r"[\w.]+/[\w.$]+", component) or not _is_home_foreground(top_line, component):
        raise PreflightError(f"leave the unlocked physical device on its Home screen: {top_line}")
    return component, top_line


def preflight_device(serial: str, expected_page_size: int = 4096) -> dict[str, object]:
    if expected_page_size not in {4096, 16384}:
        raise PreflightError("expected page size must be 4096 or 16384")
    if serial != EXPECTED_SERIAL and expected_page_size != 16384:
        raise PreflightError(f"only the known 4 KiB physical device {EXPECTED_SERIAL} is allowed")
    if serial.startswith("emulator-"):
        raise PreflightError("this acceptance check requires physical Android hardware")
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

    for property_name in ("ro.kernel.qemu", "ro.boot.qemu"):
        if _adb(serial, "shell", "getprop", property_name) not in {"", "0"}:
            raise PreflightError("this acceptance check requires physical Android hardware")
    if "arm64-v8a" not in _adb(
        serial, "shell", "getprop", "ro.product.cpu.abilist64"
    ).split(","):
        raise PreflightError("the isolated APK requires arm64-v8a hardware")
    page_size = _adb(serial, "shell", "getconf", "PAGE_SIZE")
    if page_size != str(expected_page_size):
        raise PreflightError(f"expected PAGE_SIZE={expected_page_size}, got {page_size!r}")
    home, top_line = require_home_foreground(serial)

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
        "homeComponent": home,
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


def _forward_flutter_output(stream: TextIO, marker_seen: threading.Event, marker: str = LIVE_TEST_MARKER) -> None:
    for line in stream:
        sys.stdout.write(line)
        sys.stdout.flush()
        if re.search(rf"(?:^|\s){re.escape(marker)}$", line.rstrip()):
            marker_seen.set()
    stream.close()


def _logcat_pids(line: str) -> set[int]:
    pids: set[int] = set()
    header = re.match(r"^\s*\d+(?:\.\d+)?\s+(\d+)\s+\d+\s+", line)
    if header:
        pids.add(int(header.group(1)))
    pids.update(
        int(match.group(1))
        for match in re.finditer(r"\bpid[:=\s]+(\d+)\b", line, re.IGNORECASE)
    )
    return pids


def _explicit_logcat_pids(line: str, package: str = EXPECTED_APPLICATION_ID) -> set[int]:
    # am_proc_start records carry [user, pid, uid, process, ...].
    match = re.search(
        r"\bam_proc_start\s*:\s*\[\d+,\s*(\d+),\s*\d+,\s*"
        + _process_name_pattern(package) + r"\s*,",
        line,
    )
    pids = {int(match.group(1))} if match else set()
    pids.update(
        int(match.group(1))
        for match in re.finditer(r"\bpid[:=\s]+(\d+)\b", line, re.IGNORECASE)
    )
    return pids


def _logcat_epoch(line: str) -> float | None:
    match = re.match(r"^\s*(\d+(?:\.\d+)?)\s+", line)
    return float(match.group(1)) if match else None


def _log_window(lines: list[str], start_marker: str, end_marker: str) -> tuple[float, float]:
    starts = [i for i, line in enumerate(lines) if line.rstrip().endswith(f"{CRASH_AUDIT_TAG}: {start_marker}")]
    ends = [i for i, line in enumerate(lines) if line.rstrip().endswith(f"{CRASH_AUDIT_TAG}: {end_marker}")]
    if len(starts) != 1 or len(ends) != 1:
        raise PreflightError(
            "could not bound the device crash-log window; crash status is unknown"
        )

    start_epoch = _logcat_epoch(lines[starts[0]])
    end_epoch = _logcat_epoch(lines[ends[0]])
    if start_epoch is None or end_epoch is None or start_epoch >= end_epoch:
        raise PreflightError(
            "could not bound the device crash-log window; crash status is unknown"
        )
    return start_epoch, end_epoch


def _package_crash_lines(
    logcat: str, start_marker: str, end_marker: str, package: str = EXPECTED_APPLICATION_ID,
) -> list[str]:
    target = _process_token(package)
    lines = logcat.splitlines()
    start_epoch, end_epoch = _log_window(lines, start_marker, end_marker)
    window = [
        line
        for line in lines
        if (timestamp := _logcat_epoch(line)) is not None
        and start_epoch <= timestamp <= end_epoch
    ]
    package_pids: set[int] = set()
    for line in window:
        if target.search(line):
            # Package names in system_server records describe their subject, not
            # the log emitter. Only bind a PID when the record spells it out;
            # otherwise a system_server crash could inherit the emitter PID.
            package_pids.update(_explicit_logcat_pids(line, package))

    crashes: list[str] = []
    for line in window:
        if not CRASH_INDICATOR.search(line):
            continue
        if target.search(line) or package_pids.intersection(_logcat_pids(line)):
            crashes.append(line.strip())
    return crashes


class _CrashLogCapture:
    """Keep relevant evidence while the test runs, before the device ring rotates."""

    def __init__(self, serial: str, package: str = EXPECTED_APPLICATION_ID):
        self.serial = serial
        self.package = package
        token = uuid.uuid4().hex
        self.ready_marker = f"A4_DEVICE_TEST_READY_{token}"
        self.ready = threading.Event()
        self.start = f"A4_DEVICE_TEST_START_{token}"
        self.end = f"A4_DEVICE_TEST_END_{token}"
        self.drain_marker = f"A4_DEVICE_TEST_DRAIN_{token}"
        self.drained = threading.Event()
        self.started = threading.Event()
        self.ended = threading.Event()
        self.lines: list[str] = []
        self.error = None
        self.process = subprocess.Popen(
            ["adb", "-s", serial, "logcat", "-b", "all", "-T", "1", "-v", "epoch", "*:V"],
            stdout=subprocess.PIPE, text=True, encoding="utf-8", errors="replace",
        )
        self.reader = threading.Thread(target=self._read, daemon=True)
        self.reader.start()

    def _read(self):
        try:
            total_bytes = 0
            self.native = _DebuggerdReports(self.package)
            target = _process_token(self.package)
            with self.process.stdout as stream:
                for line in stream:
                    if line.rstrip().endswith(f"{CRASH_AUDIT_TAG}: {self.ready_marker}"):
                        self.ready.set()
                        continue
                    if line.rstrip().endswith(f"{CRASH_AUDIT_TAG}: {self.drain_marker}"):
                        self.drained.set()
                        continue
                    start = line.rstrip().endswith(f"{CRASH_AUDIT_TAG}: {self.start}")
                    end = line.rstrip().endswith(f"{CRASH_AUDIT_TAG}: {self.end}")
                    if self.ready.is_set() or self.started.is_set():
                        self.native.consume(line.rstrip())
                    if not (start or end or target.search(line)
                            or CRASH_INDICATOR.search(line)):
                        continue
                    if not start and not self.ready.is_set() and not self.started.is_set():
                        continue
                    total_bytes += len(line.encode("utf-8"))
                    if total_bytes > 8 * 1024 * 1024:
                        raise PreflightError("device crash evidence exceeded the capture limit")
                    self.lines.append(line.rstrip())
                    if start:
                        self.started.set()
                    if end:
                        self.ended.set()
                if not self.ended.is_set():
                    self.error = "device log stream ended before the end marker"
        except Exception as error:
            self.error = str(error)

    def marker(self, value: str, observed: threading.Event):
        _adb(self.serial, "shell", "log", "-t", CRASH_AUDIT_TAG, value, timeout=20)
        if not observed.wait(10) or self.error:
            raise PreflightError(self.error or "device log marker was not observed")

    def close(self):
        self.process.terminate()
        try:
            self.process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait(timeout=5)
        self.reader.join(timeout=5)


def _start_crash_audit(
    serial: str, package: str = EXPECTED_APPLICATION_ID,
) -> _CrashLogCapture:
    capture = _CrashLogCapture(serial, package)
    try:
        for _ in range(5):
            _adb(serial, "shell", "log", "-t", CRASH_AUDIT_TAG, capture.ready_marker)
            if capture.ready.wait(1):
                break
            if capture.error:
                break
        if not capture.ready.is_set():
            raise PreflightError(capture.error or "device log stream was not ready")
        capture.marker(capture.start, capture.started)
    except BaseException:
        capture.close()
        raise
    return capture


def _finish_crash_audit(capture: _CrashLogCapture) -> list[str]:
    try:
        time.sleep(1)
        capture.marker(capture.end, capture.ended)
        # END bounds timestamps, not delivery order across Android log buffers.
        # Drain through a later marker, then read the host pipe through EOF.
        time.sleep(1)
        capture.marker(capture.drain_marker, capture.drained)
    except Exception as error:
        return [f"device crash status is unknown: {error}"]
    finally:
        capture.close()

    if capture.reader.is_alive() or capture.error:
        return [f"device crash status is unknown: {capture.error or 'log reader did not finish'}"]
    try:
        crashes = _package_crash_lines(
            "\n".join(capture.lines), capture.start, capture.end, capture.package,
        )
        native = capture.native.summaries(*_log_window(capture.lines, capture.start, capture.end))
    except PreflightError as error:
        return [f"device crash status is unknown: {error}"]
    label = "isolated app" if capture.package == EXPECTED_APPLICATION_ID else capture.package
    if crashes or native:
        # Log text can include command arguments, paths and credentials. Return
        # indicator names and sanitized debuggerd frames, never a raw message.
        indicators = list(dict.fromkeys(
            match.group(0) for line in crashes for match in CRASH_INDICATOR.finditer(line)
        ))
        shown = " | ".join(indicators + _libc_signal_summaries(crashes) + native)
        return [f"{label} crash found in device log window: {shown}"]

    print(
        "A4 device crash audit passed: no isolated-app crash records in the marked log window."
        if capture.package == EXPECTED_APPLICATION_ID
        else f"Device crash audit passed: no {label} crash records in the marked log window.",
        flush=True,
    )
    return []


_LIBC_FATAL_SIGNAL = re.compile(
    r"^\s*(\d+(?:\.\d+)?)\s+(\d+)\s+(\d+)\s+F\s+libc\s*:\s*"
    r"Fatal signal \d+ \((SIG(?:ABRT|SEGV|BUS|ILL|FPE|TRAP|SYS))\)"
    r"[^\r\n]*?\bin tid (\d+) \(([^)]+)\), pid (\d+)\s*\("
)


def _libc_signal_summaries(attributed_crashes: list[str]) -> list[str]:
    """Preserve structural signal evidence when a debuggerd dump is missing."""
    summaries = []
    for line in attributed_crashes:
        match = _LIBC_FATAL_SIGNAL.match(line)
        if match is None:
            continue
        epoch, emitter_pid, emitter_tid, signal_name, tid, thread, pid = match.groups()
        if (pid, tid) != (emitter_pid, emitter_tid):
            continue
        thread = thread if thread in {"a3-event-reader", "mcp-node", "main"} else "<other>"
        summaries.append(f"{signal_name} epoch={epoch} pid={pid} tid={tid} thread={thread}")
    return list(dict.fromkeys(summaries))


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
        home = str(before["homeComponent"])
        if not _is_home_foreground(top_line, home):
            errors.append(f"device did not return to its Home screen: {top_line}")
    except Exception as error:
        errors.append(f"could not verify final foreground: {error}")
    return errors


def run_device_test(flutter: str, serial: str, before: dict[str, object], scenario: Scenario = NPM) -> int:
    if os.environ.get("ALLOW_DEVICE_TEST") != "1":
        raise PreflightError("set ALLOW_DEVICE_TEST=1 to opt into the isolated physical-device test")

    command = build_flutter_drive_command(flutter, serial, scenario)
    env = gradle_environment(scenario)
    capture = _start_crash_audit(serial)
    process: subprocess.Popen[str] | None = None
    output_thread: threading.Thread | None = None
    marker_seen = threading.Event()
    test_error: str | None = None
    try:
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
        assert process.stdout is not None
        output_thread = threading.Thread(
            target=_forward_flutter_output,
            args=(process.stdout, marker_seen, scenario.marker),
            name="a4-flutter-drive-output",
            daemon=True,
        )
        output_thread.start()
        try:
            exit_code = process.wait(timeout=900)
            output_thread.join(timeout=10)
            if output_thread.is_alive():
                test_error = "Flutter test output did not close after the drive process exited"
            if exit_code != 0:
                test_error = f"Flutter integration test exited {exit_code}"
            elif not marker_seen.is_set():
                test_error = (
                    "Flutter drive exited without the A4 live-test completion marker"
                )
        except subprocess.TimeoutExpired:
            _terminate_process_group(process)
            output_thread.join(timeout=10)
            test_error = "Flutter integration test timed out after 900 seconds"
    except BaseException:
        cleanup_errors: list[str] = []
        if process is not None and process.poll() is None:
            try:
                _terminate_process_group(process)
            except Exception as error:
                cleanup_errors.append(f"could not terminate Flutter test process: {error}")
        if output_thread is not None:
            output_thread.join(timeout=10)
        try:
            cleanup_errors.extend(_finish_crash_audit(capture))
        except Exception as error:
            cleanup_errors.append(f"could not audit device crash logs: {error}")
        try:
            cleanup_errors.extend(_finish_device_test(serial, before))
        except Exception as error:
            cleanup_errors.append(f"device cleanup raised an error: {error}")
        if cleanup_errors:
            print(
                "A4 cleanup or crash audit after interruption was incomplete: "
                + "; ".join(cleanup_errors),
                file=sys.stderr,
                flush=True,
            )
        raise

    crash_errors = _finish_crash_audit(capture)
    cleanup_errors = _finish_device_test(serial, before)

    failures = ([test_error] if test_error else []) + crash_errors
    if cleanup_errors:
        failures.append(
            "device cleanup/ordinary-package verification failed: "
            + "; ".join(cleanup_errors)
        )
    if failures:
        raise PreflightError("; ".join(failures))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-device", action="store_true", help="run only after static and device preflight")
    parser.add_argument("--device", help=f"physical device serial (default: {EXPECTED_SERIAL})")
    parser.add_argument("--page-size", type=int, choices=(4096, 16384), default=4096,
                        help="required PAGE_SIZE; 16384 also requires an explicit --device")
    parser.add_argument("--scenario", choices=SCENARIOS, default="npm",
                        help="select the pinned npm, stdio, isolated CLI, or HTTP diagnostics test")
    args = parser.parse_args()
    scenario = SCENARIOS[args.scenario]
    if args.page_size == 16384 and (not args.run_device or not args.device):
        parser.error("--page-size 16384 requires --run-device and an explicit --device")
    serial = args.device or EXPECTED_SERIAL

    try:
        flutter = resolve_flutter()
        aapt = resolve_aapt()
        artifact = build_and_validate_apk(flutter, aapt, scenario)
        if not args.run_device:
            print("Build-only mode: no ADB commands or device mutations were performed.")
            return 0
        if os.environ.get("ALLOW_DEVICE_TEST") != "1":
            raise PreflightError(
                "set ALLOW_DEVICE_TEST=1 to opt into the isolated physical-device test"
            )
        before = preflight_device(serial, args.page_size)
        print(
            f"Device preflight passed: {before['serial']} / {before['pageSize']} bytes/page; "
            "ordinary package state captured read-only.",
            flush=True,
        )
        print(f"Running the isolated {args.scenario} test for {artifact['applicationId']}.", flush=True)
        if _sha256_file(APK_PATH) != artifact["sha256"]:
            raise PreflightError("The verified APK changed during device preflight")
        return run_device_test(flutter, serial, before, scenario)
    except (PreflightError, OSError, subprocess.SubprocessError, json.JSONDecodeError) as error:
        print(f"A4 runner failed closed or the device test failed: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
