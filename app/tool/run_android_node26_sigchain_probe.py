#!/usr/bin/env python3
"""Run one guarded Node 26.14 SIGCHAIN probe on the known 4 KB Android device.

This diagnostic launches one isolated probe APK. It never sends HOME or other
input events. Device mutation requires ALLOW_DEVICE_TEST=1 and a clean preflight.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from typing import Callable


PACKAGE = "io.github.guog962464.aggregate.nodeprobe"
ACTIVITY = PACKAGE + "/.ProbeActivity"
EXPECTED_SERIAL = "AEMN022427001360"
EXPECTED_LAUNCHER = "com.hihonor.android.launcher"


class NotReady(RuntimeError):
    """Raised when a read-only preflight guard refuses to start the probe."""


def adb(*args: str, serial: str | None = None, check: bool = True,
        timeout: int = 20) -> subprocess.CompletedProcess[str]:
    command = ["adb"]
    if serial is not None:
        command.extend(("-s", serial))
    command.extend(args)
    result = subprocess.run(command, capture_output=True, text=True, timeout=timeout)
    if check and result.returncode != 0:
        raise RuntimeError(
            f"adb {args!r} exit={result.returncode}: {result.stderr[-1200:]}"
        )
    return result


def parse_jsonl(text: str) -> list[dict[str, object]]:
    records: list[dict[str, object]] = []
    for line in text.splitlines():
        try:
            item = json.loads(line)
        except (json.JSONDecodeError, TypeError):
            continue
        if isinstance(item, dict):
            records.append(item)
    return records


def normalize_address(value: object) -> int | None:
    if not isinstance(value, str):
        return None
    try:
        return int(value.strip(), 16)
    except ValueError:
        return None


def _signal_evidence(log_text: str, package: str, pid: int,
                     target_address: int) -> dict[str, object]:
    package_pattern = re.compile(
        rf"(?<![A-Za-z0-9_.-]){re.escape(package)}(?![A-Za-z0-9_.-])",
        re.IGNORECASE,
    )
    signal_pattern = re.compile(
        r"(?:Fatal\s+signal\s+11\b|signal\s+11\s*\(\s*SIGSEGV\s*\))",
        re.IGNORECASE,
    )
    fatal_signal_pattern = re.compile(
        r"(?:Fatal\s+signal\s+\d+\b|signal\s+\d+\s*\(\s*SIG[A-Z0-9]+\s*\))",
        re.IGNORECASE,
    )
    pid_text = str(pid)
    pid_pattern = re.compile(rf"\bpid\s*[:=]?\s*{re.escape(pid_text)}\b",
                             re.IGNORECASE)
    logcat_pid_pattern = re.compile(
        rf"^\s*\d+(?:\.\d+)?\s+{re.escape(pid_text)}\s+\d+\s+[VDIWEF]\s+(?:DEBUG|libc)\b",
        re.MULTILINE,
    )
    address_pattern = re.compile(
        r"(?:fault\s+(?:addr(?:ess)?)|si_addr)\s*[:=]?\s*(0x[0-9a-f]+)",
        re.IGNORECASE,
    )
    address_matches = list(address_pattern.finditer(log_text))
    observed_addresses = sorted({normalize_address(match.group(1)) for match in address_matches
                                 if normalize_address(match.group(1)) is not None})
    address_seen = target_address in observed_addresses
    contexts = [log_text[max(0, match.start() - 12000):
                         min(len(log_text), match.end() + 12000)]
                for match in address_matches
                if normalize_address(match.group(1)) == target_address]
    crash_contexts = [log_text[max(0, match.start() - 12000):
                               min(len(log_text), match.end() + 12000)]
                      for match in address_matches]
    crash_contexts.extend(
        log_text[max(0, match.start() - 12000):min(len(log_text), match.end() + 12000)]
        for match in fatal_signal_pattern.finditer(log_text)
    )
    package_seen = any(package_pattern.search(context) for context in contexts)
    pid_seen = any(pid_pattern.search(context) or logcat_pid_pattern.search(context)
                   for context in contexts)
    signal_seen = any(signal_pattern.search(context) for context in contexts)
    fatal_signal_seen = any(fatal_signal_pattern.search(context) for context in contexts)
    code_seen = any("SEGV_ACCERR" in context for context in contexts)
    same_process_crash = any(
        package_pattern.search(context)
        and (pid_pattern.search(context) or logcat_pid_pattern.search(context))
        and fatal_signal_pattern.search(context)
        for context in crash_contexts
    )
    return {
        "packageMentioned": package_seen,
        "pidMentioned": pid_seen,
        "sigsegv11Mentioned": signal_seen,
        "fatalSignalMentioned": fatal_signal_seen,
        "segvAccerrMentioned": code_seen,
        "observedFaultAddresses": [f"0x{item:x}" for item in observed_addresses],
        "targetAddressMatched": address_seen,
        "sameProcessCrashMentioned": same_process_crash,
        "matchesExpectedFault": (package_seen and pid_seen and signal_seen
                                 and code_seen and address_seen),
    }


def classify_probe(marker_text: str, signal_trace: str, result_text: str,
                   crash_sources: dict[str, str],
                   package: str = PACKAGE) -> dict[str, object]:
    """Classify collection without treating marker/trace presence as a pass."""
    records = parse_jsonl(signal_trace)
    fault_states = [record for record in records if record.get("faultState")]
    snapshots = [record for record in records
                 if record.get("source") == "node-api-addon"
                 and record.get("stage") == "node-running-before-sync-fault"]
    armed = next((record for record in fault_states
                  if record.get("faultState") == "sync-fault-armed"), None)
    skipped = next((record for record in fault_states
                    if isinstance(record.get("faultState"), str)
                    and str(record["faultState"]).startswith("skipped-")), None)
    returned = next((record for record in fault_states
                     if record.get("faultState") == "sync-fault-returned"), None)

    def classification(status: str, reason: str, **fields: object) -> dict[str, object]:
        return {
            "status": status,
            "reason": reason,
            "markerPersisted": bool(marker_text.strip()),
            "faultStates": fault_states,
            "preFaultSnapshot": snapshots[-1] if snapshots else None,
            **fields,
        }

    if not marker_text.strip():
        return classification("INCONCLUSIVE", "one-shot marker was not readable")
    if not records:
        return classification("INCONCLUSIVE", "signal trace was empty or not valid JSONL")
    if skipped is not None:
        return classification(
            "INCONCLUSIVE",
            f"fault setup skipped: {skipped.get('faultState')}",
            resultFilePresent=bool(result_text.strip()),
        )
    if armed is None:
        return classification("INCONCLUSIVE", "no successful mprotect fault-arm record")
    if returned is not None or result_text.strip():
        return classification(
            "FAIL",
            "the PROT_NONE write returned and Node wrote a result file",
            armedFault=armed,
            writeReturned=returned is not None,
            resultFilePresent=True,
        )
    if not snapshots:
        return classification("INCONCLUSIVE", "pre-fault signal snapshot is missing",
                              armedFault=armed)
    snapshot = snapshots[-1]
    if snapshot.get("sigsegvOk") is not True or snapshot.get("sigbusOk") is not True:
        return classification("INCONCLUSIVE", "signal-action snapshot was incomplete",
                              armedFault=armed)

    target_address = normalize_address(armed.get("targetAddress"))
    try:
        pid = int(armed.get("pid", 0))
    except (TypeError, ValueError):
        pid = 0
    if target_address is None or pid <= 0:
        return classification("INCONCLUSIVE", "armed record lacks target address or pid",
                              armedFault=armed)
    if armed.get("signal") != "SIGSEGV" or armed.get("code") != "SEGV_ACCERR":
        return classification("FAIL", "armed record has unexpected signal expectations",
                              armedFault=armed)

    observations: dict[str, dict[str, object]] = {}
    for source_name, log_text in crash_sources.items():
        details = _signal_evidence(log_text, package, pid, target_address)
        observations[source_name] = details
        if details["matchesExpectedFault"]:
            return classification(
                "PASS",
                "the expected package process raised SIGSEGV/SEGV_ACCERR at the armed address",
                armedFault=armed,
                crashEvidence={"source": source_name, **details},
            )
    if any(details["sameProcessCrashMentioned"] for details in observations.values()):
        return classification("FAIL", "the probe process crashed without matching the armed fault",
                              armedFault=armed, crashEvidence=observations)
    return classification("INCONCLUSIVE", "no matching process crash evidence was collected",
                          armedFault=armed, crashEvidence=observations)


def best_effort_cleanup(actions: list[tuple[str, Callable[[], str]]]) -> list[dict[str, object]]:
    """Run every cleanup action even when an earlier action fails."""
    results: list[dict[str, object]] = []
    for name, action in actions:
        try:
            results.append({"action": name, "ok": True, "detail": action()})
        except Exception as error:  # cleanup must continue after each individual failure
            results.append({"action": name, "ok": False, "error": str(error)})
    return results


def _check_command(result: subprocess.CompletedProcess[str], label: str) -> str:
    if result.returncode != 0:
        raise RuntimeError(f"{label} exited {result.returncode}: {result.stderr[-1000:]}")
    return result.stdout.strip()


def _top_resumed(activities: str) -> str:
    return next((line.strip() for line in activities.splitlines()
                 if "topResumedActivity" in line), "unknown")


def _preflight(args: argparse.Namespace) -> dict[str, str]:
    if os.environ.get("ALLOW_DEVICE_TEST") != "1":
        raise NotReady("Set ALLOW_DEVICE_TEST=1 only after confirming exclusive device availability.")
    if not args.apk.is_file():
        raise NotReady(f"missing APK: {args.apk}")

    try:
        devices = adb("devices", "-l").stdout.splitlines()
        online = [line.split()[0] for line in devices[1:]
                  if len(line.split()) >= 2 and line.split()[1] == "device"]
        if online != [args.serial]:
            raise NotReady(f"expected only {args.serial} online, got {online}")
        state = adb("get-state", serial=args.serial).stdout.strip()
        if state != "device":
            raise NotReady(f"{args.serial} is in ADB state {state!r}")

        package_list = adb("shell", "pm", "list", "packages", "--user", "0",
                           PACKAGE, serial=args.serial, check=False)
        if package_list.returncode != 0:
            raise NotReady(f"cannot verify probe package state: {package_list.stderr[-1000:]}")
        if any(line.strip() == f"package:{PACKAGE}"
               for line in package_list.stdout.splitlines()):
            raise NotReady("probe package is already installed; refusing to replace it")
        top = _top_resumed(adb("shell", "dumpsys", "activity", "activities",
                               serial=args.serial).stdout)
        if EXPECTED_LAUNCHER not in top:
            raise NotReady(f"device is not on HONOR Launcher; refusing device use: {top}")

        props = {
            "serial": args.serial,
            "release": adb("shell", "getprop", "ro.build.version.release",
                            serial=args.serial).stdout.strip(),
            "sdk": adb("shell", "getprop", "ro.build.version.sdk",
                       serial=args.serial).stdout.strip(),
            "product": adb("shell", "getprop", "ro.product.device",
                           serial=args.serial).stdout.strip(),
            "pageSize": adb("shell", "getconf", "PAGE_SIZE", serial=args.serial).stdout.strip(),
            "topBefore": top,
        }
        if props["pageSize"] != "4096":
            raise NotReady(f"expected 4 KB device, got PAGE_SIZE={props['pageSize']}")
        return props
    except NotReady:
        raise
    except Exception as error:
        raise NotReady(f"read-only device preflight failed: {error}") from error


def _run(args: argparse.Namespace) -> tuple[dict[str, object], int]:
    props = _preflight(args)

    output_dir: Path = args.output_dir
    output_dir.mkdir(parents=True, exist_ok=True)
    summary: dict[str, object] = {
        "status": "ERROR",
        "device": props,
        "apk": str(args.apk.resolve()),
        "apkSha256": hashlib.sha256(args.apk.read_bytes()).hexdigest(),
        "startedUtc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "launcherInputSent": False,
        "mutationStarted": False,
    }
    mutation_started = False
    package_files: dict[str, str] = {}
    result_file_text = ""
    crash_sources: dict[str, str] = {}
    try:
        mutation_started = True
        summary["mutationStarted"] = True
        install = adb("install", str(args.apk.resolve()), serial=args.serial,
                      timeout=90)
        if "Success" not in install.stdout:
            raise RuntimeError(f"APK install did not succeed: {install.stdout} {install.stderr}")
        launch = adb("shell", "am", "start", "-n", ACTIVITY,
                     "--es", "probe", "a4-boundary",
                     "--es", "boundaryAction", "native-addon",
                     serial=args.serial, timeout=30)
        summary["launchOutput"] = launch.stdout.strip()

        deadline = time.monotonic() + args.timeout_seconds
        while time.monotonic() < deadline:
            marker = adb("shell", "run-as", PACKAGE, "cat",
                         "files/a3-sigchain-fault-once.marker", serial=args.serial,
                         check=False).stdout
            trace = adb("shell", "run-as", PACKAGE, "cat",
                        "files/a3-events.jsonl.signal", serial=args.serial,
                        check=False).stdout
            result_file_text = adb("shell", "run-as", PACKAGE, "cat",
                                   "files/a3-result.json", serial=args.serial,
                                   check=False).stdout
            if "sync-fault-armed" in trace:
                crash_log = adb("logcat", "-b", "crash", "-d", "-v", "epoch",
                                serial=args.serial, check=False, timeout=30).stdout
                provisional = classify_probe(
                    marker, trace, result_file_text,
                    {"logcat-crash-buffer": crash_log},
                )
                if provisional["status"] in ("PASS", "FAIL"):
                    break
                if result_file_text.strip():
                    break
                time.sleep(0.4)
                continue
            if marker and result_file_text:
                break
            time.sleep(0.4)

        for name in ("a3-result.json", "a3-events.jsonl", "a3-events.jsonl.signal",
                     "a3-sigchain-fault-once.marker"):
            contents = adb("shell", "run-as", PACKAGE, "cat", "files/" + name,
                           serial=args.serial, check=False).stdout
            package_files[name] = contents
            if contents:
                (output_dir / name).write_text(contents)
        result_file_text = package_files.get("a3-result.json", "")

        crash_log = adb("logcat", "-b", "crash", "-d", "-v", "epoch",
                        serial=args.serial, check=False, timeout=30).stdout
        dropbox_result = adb("shell", "dumpsys", "dropbox", "--print",
                             "SYSTEM_TOMBSTONE", serial=args.serial,
                             check=False, timeout=45)
        crash_sources = {
            "logcat-crash-buffer": crash_log,
            "dropbox-system-tombstone": dropbox_result.stdout,
        }
        measurement = classify_probe(
            package_files.get("a3-sigchain-fault-once.marker", ""),
            package_files.get("a3-events.jsonl.signal", ""),
            result_file_text,
            crash_sources,
        )
        summary["measurement"] = measurement
        summary["dropboxReadExitCode"] = dropbox_result.returncode
        summary["packageEvents"] = package_files.get("a3-events.jsonl", "")
        summary["nodeResult"] = result_file_text
        summary["signalTrace"] = package_files.get("a3-events.jsonl.signal", "")
        summary["status"] = measurement["status"]
    except Exception as error:
        summary["status"] = "ERROR"
        summary["error"] = str(error)
    finally:
        cleanup_actions: list[tuple[str, Callable[[], str]]] = []
        if mutation_started:
            def force_stop() -> str:
                result = adb("shell", "am", "force-stop", PACKAGE,
                             serial=args.serial, check=False, timeout=20)
                return _check_command(result, "force-stop")

            def uninstall() -> str:
                result = adb("uninstall", PACKAGE, serial=args.serial,
                             check=False, timeout=45)
                return _check_command(result, "uninstall")

            cleanup_actions.extend((("force-stop", force_stop), ("uninstall", uninstall)))
        cleanup = best_effort_cleanup(cleanup_actions)
        summary["cleanup"] = cleanup
        package_installed_after: bool | None = None
        try:
            packages_after = adb("shell", "pm", "list", "packages", "--user", "0",
                                 PACKAGE, serial=args.serial, check=False)
            if packages_after.returncode == 0:
                package_installed_after = any(
                    line.strip() == f"package:{PACKAGE}"
                    for line in packages_after.stdout.splitlines()
                )
            summary["probePackageInstalledAfterCleanup"] = package_installed_after
        except Exception as error:
            summary["probePackageInstalledAfterCleanup"] = "unavailable"
            summary["packageInstallCheckError"] = str(error)
        try:
            top_result = adb("shell", "dumpsys", "activity", "activities",
                             serial=args.serial, check=False)
            summary["topAfterCleanup"] = _top_resumed(top_result.stdout)
            summary["topAfterCleanupReadExitCode"] = top_result.returncode
        except Exception as error:
            summary["topAfterCleanup"] = "unavailable"
            summary["topAfterCleanupError"] = str(error)

        cleanup_ok = all(item.get("ok") is True for item in cleanup)
        package_removed = package_installed_after is False
        if mutation_started and (not cleanup_ok or not package_removed):
            summary["status"] = "ERROR"
            summary["cleanupComplete"] = False
        else:
            summary["cleanupComplete"] = True

        output_path = output_dir / "summary.json"
        try:
            output_path.write_text(json.dumps(summary, indent=2) + "\n")
        except Exception as error:
            summary["summaryWriteError"] = str(error)
            summary["status"] = "ERROR"
        print(json.dumps(summary, indent=2))

    status = summary.get("status")
    if status == "PASS":
        return summary, 0
    if status in ("INCONCLUSIVE", "NOT_RUN"):
        return summary, 2
    return summary, 1


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apk", type=Path, required=True, help="isolated Node 26 probe APK")
    parser.add_argument("--output-dir", type=Path, required=True,
                        help="directory for bounded probe evidence")
    parser.add_argument("--serial", default=EXPECTED_SERIAL,
                        help="expected exclusive Android device serial")
    parser.add_argument("--timeout-seconds", type=int, default=20)
    args = parser.parse_args(argv)
    try:
        summary, code = _run(args)
    except NotReady as error:
        summary = {"status": "NOT_RUN", "reason": str(error),
                   "deviceMutation": False, "launcherInputSent": False}
        print(json.dumps(summary, indent=2))
        return 2
    except Exception as error:
        summary = {"status": "ERROR", "reason": str(error),
                   "deviceMutation": False, "launcherInputSent": False}
        print(json.dumps(summary, indent=2))
        return 1
    return code


if __name__ == "__main__":
    sys.exit(main())
