#!/usr/bin/env python3
"""Offline tests for the Node 26 SIGCHAIN runner's result and cleanup rules."""
from __future__ import annotations

import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_android_node26_sigchain_probe import best_effort_cleanup, classify_probe


PACKAGE = "io.github.guog962464.aggregate.nodeprobe"
PID = 4321
ADDRESS = "0x7abc0000"


def trace(*fault_states: dict[str, object]) -> str:
    snapshot = {
        "source": "node-api-addon",
        "pid": PID,
        "stage": "node-running-before-sync-fault",
        "sigsegvOk": True,
        "sigbusOk": True,
        "libsigchainMapped": 1,
    }
    return "\n".join(json.dumps(item) for item in (snapshot, *fault_states)) + "\n"


def armed() -> dict[str, object]:
    return {
        "source": "node-api-addon",
        "pid": PID,
        "faultState": "sync-fault-armed",
        "signal": "SIGSEGV",
        "code": "SEGV_ACCERR",
        "targetAddress": ADDRESS,
    }


def matching_tombstone() -> str:
    return (
        f"Cmdline: {PACKAGE}\n"
        f"pid: {PID}, tid: {PID}, name: main >>> {PACKAGE} <<<\n"
        f"signal 11 (SIGSEGV), code 2 (SEGV_ACCERR), fault addr {ADDRESS}\n"
    )


class ClassificationTests(unittest.TestCase):
    def test_marker_and_trace_without_actual_fault_is_not_pass(self) -> None:
        result = classify_probe("attempted\n", trace(armed()), "", {})
        self.assertEqual(result["status"], "INCONCLUSIVE")

    def test_skipped_mprotect_is_inconclusive_even_with_marker_and_result(self) -> None:
        skipped = {"source": "node-api-addon", "pid": PID,
                   "faultState": "skipped-mprotect-error", "errno": 1}
        result = classify_probe("attempted\n", trace(skipped), "{}", {})
        self.assertEqual(result["status"], "INCONCLUSIVE")

    def test_expected_fault_matches_process_signal_code_and_address(self) -> None:
        result = classify_probe("attempted\n", trace(armed()), "",
                                {"dropbox": matching_tombstone()})
        self.assertEqual(result["status"], "PASS")
        self.assertEqual(result["crashEvidence"]["source"], "dropbox")

    def test_android_15_epoch_crash_and_tombstone_format_matches(self) -> None:
        log = (
            f"1796244201.197 {PID} 6406 F libc : Fatal signal 11 (SIGSEGV), "
            f"code 2 (SEGV_ACCERR), fault addr {ADDRESS} in tid 6406, pid {PID} (.nodeprobe:node)\n"
            f"1796244202.682 6593 6593 F DEBUG : Cmdline: {PACKAGE}:node\n"
            f"1796244202.682 6593 6593 F DEBUG : pid: {PID}, tid: 6406, name: node-MainThread >>> {PACKAGE}:node <<<\n"
            f"1796244202.682 6593 6593 F DEBUG : signal 11 (SIGSEGV), code 2 (SEGV_ACCERR), "
            f"fault addr 0x000000{int(ADDRESS, 16):012x}\n"
        )
        result = classify_probe("attempted\n", trace(armed()), "",
                                {"logcat-crash-buffer": log})
        self.assertEqual(result["status"], "PASS")
        self.assertTrue(result["crashEvidence"]["pidMentioned"])

    def test_similar_package_prefix_does_not_count_as_probe_crash(self) -> None:
        stale = matching_tombstone().replace(PACKAGE, PACKAGE + "26131")
        result = classify_probe("attempted\n", trace(armed()), "",
                                {"logcat-crash-buffer": stale})
        self.assertEqual(result["status"], "INCONCLUSIVE")

    def test_wrong_fault_address_is_failure(self) -> None:
        wrong = matching_tombstone().replace(ADDRESS, "0x7abc1000")
        result = classify_probe("attempted\n", trace(armed()), "",
                                {"dropbox": wrong})
        self.assertEqual(result["status"], "FAIL")

    def test_unexpected_process_signal_is_failure(self) -> None:
        abort_log = (f"Cmdline: {PACKAGE}\npid: {PID}, tid: {PID}\n"
                     "signal 6 (SIGABRT), code -1 (SI_QUEUE)\n")
        result = classify_probe("attempted\n", trace(armed()), "",
                                {"dropbox": abort_log})
        self.assertEqual(result["status"], "FAIL")

    def test_result_written_after_arming_means_fault_write_returned(self) -> None:
        result = classify_probe("attempted\n", trace(armed()), "{}", {})
        self.assertEqual(result["status"], "FAIL")

    def test_cleanup_attempts_uninstall_after_force_stop_fails(self) -> None:
        called: list[str] = []

        def force_stop() -> str:
            called.append("force-stop")
            raise RuntimeError("simulated adb failure")

        def uninstall() -> str:
            called.append("uninstall")
            return "Success"

        results = best_effort_cleanup([("force-stop", force_stop), ("uninstall", uninstall)])
        self.assertEqual(called, ["force-stop", "uninstall"])
        self.assertFalse(results[0]["ok"])
        self.assertTrue(results[1]["ok"])


if __name__ == "__main__":
    unittest.main()
