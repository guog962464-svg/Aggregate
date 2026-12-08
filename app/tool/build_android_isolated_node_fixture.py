#!/usr/bin/env python3
"""Build the standalone Android isolated Node UID fixture with pinned inputs."""

from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

from run_android_a4_user_package_test import gradle_environment, parse_aapt_package, resolve_aapt
from verify_android_native_alignment import verify_native_alignment


ROOT = Path(__file__).resolve().parents[2]
FIXTURE = ROOT / "tool/android/fixtures/isolated-node-fd"
PACKAGE = "io.github.guog962464.aggregate.uidprobe"


def run(*args: str | Path, **kwargs):
    return subprocess.run([str(arg) for arg in args], check=True, timeout=120, **kwargs)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="path for the new fixture APK")
    parser.add_argument("--installed-semver", type=Path, help="verify an installed semver package tree")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        parser.error(f"output already exists: {output}")
    if os.environ.get("A4_NODE26_PROBE") != "1":
        parser.error("set A4_NODE26_PROBE=1 and supply the pinned Node 26 inputs")
    env = gradle_environment()
    inputs = Path(env["ORG_GRADLE_PROJECT_a4Node26InputRoot"])
    node = inputs / "source/node-v26.14.0"
    aapt = Path(resolve_aapt())
    build_tools = aapt.parent
    sdk = build_tools.parents[1]
    android_jar = sdk / "platforms/android-36/android.jar"
    [compiler] = (sdk / "ndk/30.0.16248370/toolchains/llvm/prebuilt").glob(
        "*/bin/aarch64-linux-android29-clang++"
    )
    with tempfile.TemporaryDirectory(prefix="aggregate-uid-fixture-") as directory:
        work = Path(directory)
        classes = work / "classes"
        classes.mkdir()
        native = work / "libuidnode.so"
        libraries = inputs / "jniLibs/arm64-v8a"
        run(
            compiler, "-std=c++20", "-shared", "-fPIC", "-Wl,-z,max-page-size=16384",
            "-I", ROOT / "app/android/nodebridge/src/main/cpp",
            "-I", node / "src", "-I", node / "deps/v8/include", "-I", node / "deps/uv/include",
            "-L", libraries, FIXTURE / "main.cpp", "-lnode", "-o", native,
        )
        run(
            "javac", "-source", "17", "-target", "17", "-cp", android_jar, "-d", classes,
            FIXTURE / "Probe.java", FIXTURE / "Worker.java",
        )
        run(build_tools / "d8", "--lib", android_jar, "--min-api", "24", "--output", work,
            *sorted(classes.rglob("*.class")))
        bundle = work / "semver-bundle.js"
        installed_args = (
            ["--installed-package", args.installed_semver]
            if args.installed_semver is not None else []
        )
        run(
            "python3", FIXTURE / "build-semver-bundle.py",
            ROOT / "app/test/fixtures/npm/semver-7.8.6.tgz", bundle, *installed_args,
        )
        unsigned = work / "unsigned.apk"
        run(aapt, "package", "-f", "-M", FIXTURE / "AndroidManifest.xml", "-I", android_jar,
            "-F", unsigned)
        with zipfile.ZipFile(unsigned, "a", compression=zipfile.ZIP_STORED) as apk:
            apk.write(work / "classes.dex", "classes.dex")
            apk.write(bundle, "assets/semver-bundle.js")
            for library in (libraries / "libnode.so", libraries / "libc++_shared.so", native):
                apk.write(library, f"lib/arm64-v8a/{library.name}")
        aligned, signed = work / "aligned.apk", work / "signed.apk"
        run(build_tools / "zipalign", "-P", "16", "-f", "4", unsigned, aligned)
        run(
            build_tools / "apksigner", "sign", "--ks", Path.home() / ".android/debug.keystore",
            "--ks-pass", "pass:android", "--out", signed, aligned,
        )
        run(build_tools / "apksigner", "verify", signed)
        run(build_tools / "zipalign", "-c", "-P", "16", "4", signed)
        count = verify_native_alignment(signed)
        badging = run(aapt, "dump", "badging", signed, capture_output=True, text=True).stdout
        if parse_aapt_package(badging) != PACKAGE or count != 3:
            raise ValueError("unexpected package or library count in signed fixture")
        with output.open("xb") as target, signed.open("rb") as source:
            shutil.copyfileobj(source, target)
    print(f"Verified {count} aligned libraries. APK SHA-256: {hashlib.sha256(output.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    main()
