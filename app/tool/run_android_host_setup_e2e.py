#!/usr/bin/env python3
"""Run the isolated Mac Host ↔ physical Android setup integration fixture."""

from __future__ import annotations

import argparse
import base64
from contextlib import redirect_stdout
import ipaddress
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlsplit

from run_android_a4_user_package_test import (
    APK_PATH, PreflightError, Scenario, _sha256_file, build_and_validate_apk,
    preflight_device, resolve_aapt, resolve_flutter, run_device_test,
)


APP_DIR = Path(__file__).resolve().parents[1]
SERVICE_TYPE = "_aggregate-host._tcp"


def run(args: list[str], *, cwd: Path | None = None, **kwargs):
    return subprocess.run(args, cwd=cwd, check=True, **kwargs)


def redact_fixture_key(text: str, secret: str) -> str:
    if not secret:
        return text
    encoded = base64.b64encode(secret.encode()).decode()
    return text.replace(secret, "[fixture key redacted]").replace(encoded, "[fixture key redacted]")


def tail(path: Path, secret: str, count: int = 100) -> str:
    if not path.exists():
        return "(no log was produced)"
    content = path.read_text(errors="replace")
    content = redact_fixture_key(content, secret)
    return "\n".join(content.splitlines()[-count:])


def write_executable(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content)
    path.chmod(0o700)


def prepare_fake_ncm(fixture_dir: Path) -> Path:
    fake_home = fixture_dir / "fake-home"
    fake_bin = fake_home / ".local" / "bin"
    for name, output in (
        ("node", "v24.22.3\n"),
        ("npm", "11.11.0\n"),
        ("mpv", "mpv isolated fixture\n"),
    ):
        write_executable(
            fake_bin / name,
            "#!/bin/sh\nprintf '%s\\n' '" + output.rstrip() + "'\n",
        )

    package = fake_home / ".local" / "lib" / "node_modules" / "@music163" / "ncm-cli"
    (package / "bin").mkdir(parents=True)
    (package / "package.json").write_text(
        json.dumps(
            {
                "name": "@music163/ncm-cli",
                "version": "0.1.7-fixture",
                "bin": {"ncm-cli": "bin/ncm-cli"},
            }
        )
    )
    shutil.copyfile(
        APP_DIR / "integration_test" / "fixtures" / "android_host_tui_fixture.py",
        fake_home / "fixture_tui.py",
    )
    write_executable(
        package / "bin" / "ncm-cli",
        "#!/bin/sh\n"
        "set -eu\n"
        "case \"${1:-}\" in\n"
        "  --version) printf 'ncm-cli isolated fixture\\n' ;;\n"
        "  --help) printf 'isolated fixture only\\n' ;;\n"
        "  config)\n"
        "    if [ \"${2:-}\" = set ] && [ \"${3:-}\" = appId ]; then\n"
        "      printf '%s' \"$4\" > \"$HOME/app-id.txt\"\n"
        "      chmod 600 \"$HOME/app-id.txt\"\n"
        "    elif [ \"${2:-}\" = set ] && [ \"${3:-}\" = privateKey ]; then\n"
        "      cp \"$4\" \"$HOME/private-key.pem\"\n"
        "      chmod 600 \"$HOME/private-key.pem\"\n"
        "    fi\n"
        "    ;;\n"
        "  login)\n"
        "    if [ \"${2:-}\" = \"--check\" ]; then\n"
        "      printf '{\"success\":false}\\n'\n"
        "      exit 1\n"
        "    fi\n"
        "    printf 'fixture login is disabled\\n'\n"
        "    exit 1\n"
        "    ;;\n"
        "  state) printf '{\"state\":\"fixture-playback-idle\"}\\n' ;;\n"
        "  fixture-tui) exec "
        + shlex.quote(sys.executable)
        + " \"$HOME/fixture_tui.py\" ;;\n"
        "  fixture-terminal-revoked)\n"
        "    printf '%s\\n' \"$$\" > \"$HOME/host-revoked-terminal-pid\"\n"
        "    printf 'FIXTURE_REVOKED_TERMINAL_READY\\n'\n"
        "    while :; do sleep 1; done ;;\n"
        "  fixture-terminal-held)\n"
        "    printf '%s\\n' \"$$\" > \"$HOME/host-terminal-pid\"\n"
        "    trap 'printf stopped > \"$HOME/host-terminal-stopped\"; exit 0' TERM\n"
        "    printf 'FIXTURE_TUI_HELD_READY\\n'\n"
        "    while :; do sleep 1; done\n"
        "    ;;\n"
        "  *) exit 0 ;;\n"
        "esac\n",
    )
    (fake_bin / "ncm-cli").symlink_to(package / "bin" / "ncm-cli")
    return fake_home


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--device",
        default=os.environ.get("ANDROID_SERIAL"),
        help="ADB serial of a connected physical Android device",
    )
    parser.add_argument(
        "--host-address",
        help=(
            "optional current en0 private IPv4 address; when set, the WSS "
            "fixture is reached directly over Wi-Fi instead of ADB reverse"
        ),
    )
    parser.add_argument(
        "--headless",
        action="store_true",
        help="use a headless Flutter tester and standalone CryptoKit verifier",
    )
    parser.add_argument(
        "--discover",
        action="store_true",
        help="require Bonjour/Android NSD during headless Wi-Fi reconnect",
    )
    parser.add_argument(
        "--screenshots",
        action="store_true",
        help="capture Android WSS failure pages in Flutter integration response data",
    )
    options = parser.parse_args()
    if options.discover and not (options.headless and options.host_address):
        parser.error("--discover requires --headless and --host-address")
    if not options.device:
        parser.error("pass --device or set ANDROID_SERIAL")

    host_address: ipaddress.IPv4Address | None = None
    if options.host_address:
        try:
            host_address = ipaddress.IPv4Address(options.host_address)
        except ipaddress.AddressValueError:
            parser.error("--host-address must be an IPv4 address")
        if not host_address.is_private or host_address.is_loopback:
            parser.error("--host-address must be a private LAN IPv4 address")
        current_en0 = subprocess.run(
            ["ipconfig", "getifaddr", "en0"],
            capture_output=True,
            text=True,
        )
        if current_en0.returncode or current_en0.stdout.strip() != str(host_address):
            parser.error("--host-address must match the current en0 IPv4 address")

    device = options.device
    if os.environ.get("ALLOW_DEVICE_TEST") != "1":
        parser.error("set ALLOW_DEVICE_TEST=1 to run the isolated physical-device fixture")
    try:
        preflight_device(device)
    except PreflightError as error:
        parser.error(str(error))

    peer_address: ipaddress.IPv4Address | None = None
    if options.headless and host_address is not None:
        route = run(
            ["adb", "-s", device, "shell", "ip", "route", "get", str(host_address)],
            capture_output=True,
            text=True,
        ).stdout.partition("\n")[0].split()
        try:
            if "via" in route or route[route.index("dev") + 1] != "wlan0":
                raise ValueError("not a direct Wi-Fi route")
            peer_address = ipaddress.IPv4Address(route[route.index("src") + 1])
            if not peer_address.is_private or peer_address.is_loopback:
                raise ValueError("not a private Android Wi-Fi address")
        except (ValueError, IndexError):
            parser.error("headless LAN mode requires a direct private Android wlan0 route")

    fixture_dir = Path(tempfile.mkdtemp(prefix="aggregate-host-setup-e2e-"))
    mac_log = fixture_dir / "mac.log"
    android_log = fixture_dir / "android.log"
    fixture_secret_file = fixture_dir / "setup-private-key.pem"
    fixture_secret = ""
    mac_process: subprocess.Popen | None = None
    bonjour_process: subprocess.Popen | None = None
    reverse_ports: list[int] = []
    installed_reverse_ports: list[int] = []
    android_result_written = False
    success = False

    try:
        run(
            [
                "openssl",
                "pkey",
                "-in",
                str(APP_DIR / "test" / "fixtures" / "host_test_key.pem"),
                "-out",
                str(fixture_secret_file),
            ],
            capture_output=True,
            text=True,
        )
        fixture_secret_file.chmod(0o600)
        fixture_secret = fixture_secret_file.read_text().strip()
        fake_home = prepare_fake_ncm(fixture_dir)
        flutter_executable = shutil.which("flutter")
        if flutter_executable is None:
            raise RuntimeError("flutter executable was not found on PATH")
        dart_executable = (
            Path(flutter_executable).resolve().parent
            / "cache"
            / "dart-sdk"
            / "bin"
            / "dart"
        )
        if not dart_executable.is_file():
            raise RuntimeError("Flutter's bundled Dart executable was not found")
        mac_environment = os.environ.copy()
        mac_environment["HOME"] = str(fake_home)
        mac_environment["AGGREGATE_DART_EXECUTABLE"] = str(dart_executable)
        if options.headless:
            verifier = fixture_dir / "verify-fixture-signature"
            run(
                [
                    "xcrun", "swiftc",
                    str(APP_DIR / "integration_test" / "fixtures" / "android_host_verify_signature.swift"),
                    "-o", str(verifier),
                ],
                capture_output=True,
                text=True,
            )
            mac_environment["AGGREGATE_FIXTURE_SIGNATURE_VERIFIER"] = str(verifier)
            mac_target = ["tool/macos_android_host_headless_test.dart"]
        else:
            mac_target = ["integration_test/macos_android_host_setup_fixture_test.dart", "-d", "macos"]
        with mac_log.open("w") as output:
            mac_process = subprocess.Popen(
                [
                    "flutter",
                    "test",
                    "--no-pub",
                    "--reporter",
                    "expanded",
                    *mac_target,
                    f"--dart-define=aggregateHostSetupFixtureDirectory={fixture_dir}",
                    *(
                        [f"--dart-define=aggregateHostSetupFixtureTcpPeerAddress={peer_address}"]
                        if peer_address is not None
                        else []
                    ),
                    *(
                        [
                            "--dart-define=aggregateHostSetupFixtureTcpBindAddress="
                            + str(host_address)
                        ]
                        if host_address is not None
                        else []
                    ),
                ],
                cwd=APP_DIR,
                env=mac_environment,
                stdout=output,
                stderr=subprocess.STDOUT,
            )

        invitation_file = fixture_dir / "invitation.json"
        mcp_invitation_file = fixture_dir / "mcp-invitation.json"
        deadline = time.monotonic() + 300
        while time.monotonic() < deadline:
            if (
                invitation_file.exists()
                and invitation_file.stat().st_size
                and mcp_invitation_file.exists()
                and mcp_invitation_file.stat().st_size
                and (fixture_dir / "drop-control-port.txt").exists()
            ):
                break
            if mac_process.poll() is not None:
                raise RuntimeError(
                    f"Mac fixture exited before creating an invitation "
                    f"(exit {mac_process.returncode})"
                )
            time.sleep(0.25)
        else:
            raise TimeoutError("timed out waiting for the isolated Host invitation")

        payload = invitation_file.read_text()
        invitation = json.loads(payload)
        mcp_payload = mcp_invitation_file.read_text()
        mcp_invitation = json.loads(mcp_payload)
        endpoints = invitation.get("endpoints")
        if invitation.get("serviceType") != SERVICE_TYPE or not isinstance(
            endpoints, list
        ) or len(endpoints) != 1:
            raise RuntimeError("unexpected isolated Host invitation")
        endpoint = endpoints[0].get("uri") if isinstance(endpoints[0], dict) else None
        parsed = urlsplit(endpoint or "")
        if (
            parsed.scheme != "wss"
            or parsed.hostname
            not in (
                {"127.0.0.1", "localhost"}
                if host_address is None
                else {str(host_address)}
            )
            or parsed.path != "/host"
            or parsed.port is None
            or parsed.query
            or parsed.fragment
            or parsed.username
            or parsed.password
        ):
            raise RuntimeError("fixture invitation has an unexpected WSS endpoint")
        if (
            mcp_invitation.get("hostId") != invitation.get("hostId")
            or mcp_invitation.get("certificateSha256")
            != invitation.get("certificateSha256")
            or mcp_invitation.get("endpoints") != endpoints
            or mcp_invitation.get("serviceType") != SERVICE_TYPE
        ):
            raise RuntimeError("MCP fixture invitation does not match the Host")
        reverse_port = parsed.port
        if options.discover:
            host_id = invitation.get("hostId")
            if not isinstance(host_id, str) or not re.fullmatch(r"host-[a-f0-9]{32}", host_id):
                raise RuntimeError("invalid fixture Host ID for discovery")
            bonjour_process = subprocess.Popen(
                [
                    "/usr/bin/dns-sd", "-i", "en0", "-R", f"Aggregate Fixture {host_id[-8:]}",
                    "_aggregate-host._tcp", "local.", str(reverse_port), f"hostId={host_id}",
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )

        try:
            drop_control_port = int(
                (fixture_dir / "drop-control-port.txt").read_text().strip()
            )
        except ValueError as error:
            raise RuntimeError("invalid loopback drop-control port") from error
        if not 1 <= drop_control_port <= 65535 or drop_control_port == reverse_port:
            raise RuntimeError("drop-control port is outside the fixture range")
        existing_reverse = run(
            ["adb", "-s", device, "reverse", "--list"],
            capture_output=True,
            text=True,
        ).stdout
        # WSS traverses the explicit private en0 address in LAN mode. The
        # control port remains loopback-only and is the only reverse mapping.
        reverse_ports = (
            [drop_control_port]
            if host_address is not None
            else [reverse_port, drop_control_port]
        )
        if any(
            re.search(rf"(?:^|\s)tcp:{port}(?:\s|$)", existing_reverse)
            for port in reverse_ports
        ):
            raise RuntimeError("ADB already has a reverse mapping on a fixture port")
        for port in reverse_ports:
            run(
                [
                    "adb",
                    "-s",
                    device,
                    "reverse",
                    "--no-rebind",
                    f"tcp:{port}",
                    f"tcp:{port}",
                ],
                capture_output=True,
                text=True,
            )
            installed_reverse_ports.append(port)

        scenario = Scenario(
            "integration_test/android_host_setup_e2e_test.dart",
            "A5_HOST_SETUP_TEST_COMPLETED",
            (
                "--dart-define=aggregateHostSetupFixtureInvitationBase64="
                + base64.b64encode(payload.encode()).decode(),
                "--dart-define=aggregateHostSetupFixtureSecretBase64="
                + base64.b64encode(fixture_secret.encode()).decode(),
                "--dart-define=aggregateHostMcpFixtureInvitationBase64="
                + base64.b64encode(mcp_payload.encode()).decode(),
                f"--dart-define=aggregateHostSetupFixtureDropControlPort={drop_control_port}",
                *(
                    ("--dart-define=aggregateHostSetupFixtureCaptureScreenshots=true",)
                    if options.screenshots
                    else ()
                ),
                *(
                    ("--dart-define=aggregateHostSetupFixtureRequireDiscovery=true",)
                    if options.discover
                    else ()
                ),
            ),
            with_node=False,
        )
        with android_log.open("w") as output, redirect_stdout(output):
            flutter = resolve_flutter()
            artifact = build_and_validate_apk(flutter, resolve_aapt(), scenario)
            before = preflight_device(device)
            if _sha256_file(APK_PATH) != artifact["sha256"]:
                raise RuntimeError("the verified Android APK changed before installation")
            android_result = run_device_test(flutter, device, before, scenario)
        result = "passed" if android_result == 0 else f"failed:{android_result}"
        (fixture_dir / "android-result.txt").write_text(result)
        android_result_written = True
        if android_result:
            raise RuntimeError(f"Android integration test exited {android_result}")

        mac_return = mac_process.wait(timeout=90)
        if mac_return:
            raise RuntimeError(f"Mac fixture test exited {mac_return}")
        for log_path in (mac_log, android_log):
            content = log_path.read_text(errors="replace")
            if redact_fixture_key(content, fixture_secret) != content:
                raise RuntimeError("fixture private key appeared in an integration log")
        if bonjour_process is not None:
            if bonjour_process.poll() is not None:
                raise RuntimeError("fixture Bonjour publisher exited prematurely")
            print("Android native NSD and discovered-endpoint WSS reconnect: PASS")
        success = True
        print(
            "Mac LAN WSS fixture: PASS"
            if host_address is not None
            else "Mac loopback Host fixture: PASS"
        )
        print("Android physical Keystore + WSS setup flow: PASS")
        print(f"Android verified APK SHA-256: {artifact['sha256']}")
        print(f"Android physical device page size: {before['pageSize']} bytes")
        print("Android marked-window crash audit and isolation cleanup: PASS")
        if options.headless:
            print("Mac host mode: headless with standalone CryptoKit verifier")
        if peer_address is not None:
            print(f"Android direct WSS: {peer_address} over wlan0 to {host_address}")
            print("ADB reverse forwarded only the loopback fixture control port.")
        print(
            "Scope: direct private-LAN WSS proxy, test certificate, fake "
            "Node/npm/mpv/CLI, isolated HOME and MacRuntime data"
            if host_address is not None
            else "Scope: test certificate, fake Node/npm/mpv/CLI, isolated HOME and MacRuntime data"
        )
    except Exception as error:
        print(f"INTEGRATION FAILURE: {type(error).__name__}: {redact_fixture_key(str(error), fixture_secret)}")
        print("--- Mac fixture (last 100 lines) ---")
        print(tail(mac_log, fixture_secret))
        print("--- Android client (last 100 lines) ---")
        print(tail(android_log, fixture_secret))
    finally:
        if not android_result_written:
            (fixture_dir / "android-result.txt").write_text("failed")
        if mac_process is not None and mac_process.poll() is None:
            mac_process.terminate()
            try:
                mac_process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                mac_process.kill()
                mac_process.wait()
        if bonjour_process is not None and bonjour_process.poll() is None:
            bonjour_process.terminate()
            try:
                bonjour_process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                bonjour_process.kill()
                bonjour_process.wait()
        for port in reversed(installed_reverse_ports):
            removed = subprocess.run(
                ["adb", "-s", device, "reverse", "--remove", f"tcp:{port}"],
                capture_output=True,
                text=True,
            )
            if removed.returncode:
                success = False
                print(f"Could not remove fixture reverse mapping tcp:{port}")
        shutil.rmtree(fixture_dir, ignore_errors=True)
        print("Fixture cleanup finished; Android package cleanup uses the guarded runner.")

    return 0 if success else 1


if __name__ == "__main__":
    sys.exit(main())
