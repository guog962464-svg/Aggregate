#!/usr/bin/env python3
"""Prepare hash-pinned Node 26.14.0 inputs for the isolated A4 Debug probe."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import tarfile
import tempfile
import zipfile


REPOSITORY_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_APK = Path(
    "/private/tmp/aggregate-node26-gradle-probe-2026-12-02/"
    "nodeprobe/build/outputs/apk/debug/nodeprobe-debug.apk"
)
DEFAULT_SOURCE_ARCHIVE = Path(
    "/private/tmp/aggregate-node-26.14.0-static-2026-12-01/"
    "node-v26.14.0.tar.xz"
)
EXPECTED_APK_SHA256 = "017c1b7f71dede9de47ee9a70e1eab18bf534ed361369a68f663fe1f2ae72ca8"
EXPECTED_SOURCE_SHA256 = "41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622"
EXPECTED_LIBRARIES = {
    "lib/arm64-v8a/libnode.so": "c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5",
    "lib/arm64-v8a/libc++_shared.so": "b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f",
}
EXPECTED_NOTICES = {
    "Node-v26.14.0-LICENSE.txt": "8e603aa87c70d36e497004f0dec63111511cb61b7d65ace12e10ea791599286c",
    "NDK-r30-NOTICE.txt": "a3c12eee897f63991da71464b690433a15d0d74a508ce0e275436279bdcaff58",
    "NDK-r30-LLVM-NOTICE.txt": "f96f763beb66a7ba7a667647fc64c0226ace875e590c831fdd9579ec1c1d91e1",
}
SOURCE_ROOT = "node-v26.14.0"
SOURCE_PREFIXES = (
    f"{SOURCE_ROOT}/src/",
    f"{SOURCE_ROOT}/deps/v8/include/",
    f"{SOURCE_ROOT}/deps/uv/include/",
)


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def checked_input(path: Path, expected: str, label: str) -> Path:
    resolved = path.expanduser().resolve(strict=True)
    actual = sha256_file(resolved)
    if actual != expected:
        raise ValueError(f"{label} SHA-256 mismatch: {actual}")
    return resolved


def safe_relative_member(name: str) -> PurePosixPath:
    member = PurePosixPath(name)
    if member.is_absolute() or any(part in ("", ".", "..") for part in member.parts):
        raise ValueError(f"unsafe source archive member: {name!r}")
    return member


def extract_node_headers(archive: Path, destination: Path) -> dict[str, str]:
    root = destination.resolve()
    extracted: dict[str, str] = {}
    with tarfile.open(archive, "r:xz") as source:
        for member in source:
            if not any(member.name.startswith(prefix) for prefix in SOURCE_PREFIXES):
                continue
            relative = safe_relative_member(member.name)
            if not member.isdir() and not member.isfile():
                continue
            target = root.joinpath(*relative.parts)
            if not target.resolve().is_relative_to(root):
                raise ValueError(f"source archive member escapes output: {member.name!r}")
            if member.isdir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            source_file = source.extractfile(member)
            if source_file is None:
                raise ValueError(f"could not read source archive member: {member.name}")
            target.parent.mkdir(parents=True, exist_ok=True)
            with source_file, target.open("wb") as output:
                shutil.copyfileobj(source_file, output)
            extracted[str(relative)] = sha256_file(target)
    if not extracted:
        raise ValueError("Node source archive did not contain the required header trees")
    return extracted


def stage_notices(source_archive: Path, ndk: Path, assets: Path) -> None:
    destination = assets / "a4-node26-notices"
    destination.mkdir(parents=True)
    with tarfile.open(source_archive, "r:xz") as archive:
        member = archive.getmember(f"{SOURCE_ROOT}/LICENSE")
        if not member.isfile():
            raise ValueError("Node LICENSE archive member is not a regular file")
        license_file = archive.extractfile(member)
        if license_file is None:
            raise ValueError("could not read the Node LICENSE archive member")
        with license_file:
            license_text = license_file.read()
    node_license = "Node-v26.14.0-LICENSE.txt"
    if sha256_bytes(license_text) != EXPECTED_NOTICES[node_license]:
        raise ValueError("Node LICENSE SHA-256 mismatch")
    (destination / node_license).write_bytes(license_text)
    llvm_notices = sorted(ndk.glob("toolchains/llvm/prebuilt/*/NOTICE"))
    if len(llvm_notices) != 1:
        raise ValueError("provide the installed NDK r30 root with one LLVM prebuilt NOTICE")
    for name, source in (
        ("NDK-r30-NOTICE.txt", ndk / "NOTICE"),
        ("NDK-r30-LLVM-NOTICE.txt", llvm_notices[0]),
    ):
        data = source.read_bytes()
        if sha256_bytes(data) != EXPECTED_NOTICES[name]:
            raise ValueError(f"{name} SHA-256 mismatch")
        (destination / name).write_bytes(data)


def prepare(apk: Path, source_archive: Path, output: Path, ndk: Path) -> dict[str, object]:
    apk = checked_input(apk, EXPECTED_APK_SHA256, "Node 26 candidate APK")
    source_archive = checked_input(
        source_archive, EXPECTED_SOURCE_SHA256, "Node v26.14.0 source archive"
    )
    output = output.expanduser().absolute()
    repository = REPOSITORY_ROOT.resolve()
    if output.resolve(strict=False).is_relative_to(repository):
        raise ValueError("prepared Node 26 inputs must be outside the Git worktree")
    if output.exists():
        raise ValueError("output path already exists; refusing to overwrite local inputs")
    output.parent.mkdir(parents=True, exist_ok=True)
    stage = Path(tempfile.mkdtemp(prefix=f".{output.name}.", dir=output.parent))
    try:
        jni_root = stage / "jniLibs" / "arm64-v8a"
        jni_root.mkdir(parents=True)
        library_hashes: dict[str, str] = {}
        with zipfile.ZipFile(apk) as package:
            names = package.namelist()
            for member, expected in EXPECTED_LIBRARIES.items():
                if names.count(member) != 1:
                    raise ValueError(f"candidate APK must contain one {member}")
                content = package.read(member)
                actual = sha256_bytes(content)
                if actual != expected:
                    raise ValueError(f"candidate {member} SHA-256 mismatch: {actual}")
                target = jni_root / PurePosixPath(member).name
                target.write_bytes(content)
                library_hashes[target.name] = actual

        source_root = stage / "source"
        extracted_headers = extract_node_headers(source_archive, source_root)
        node_version = source_root / SOURCE_ROOT / "src" / "node_version.h"
        version_header = node_version.read_text(encoding="utf-8")
        if not all(
            re.search(rf"#define NODE_{name}_VERSION {value}\b", version_header)
            for name, value in (("MAJOR", 26), ("MINOR", 14), ("PATCH", 0))
        ):
            raise ValueError("the extracted Node headers do not identify v26.14.0")
        required_headers = (
            source_root / SOURCE_ROOT / "src" / "node.h",
            node_version,
            source_root / SOURCE_ROOT / "deps" / "v8" / "include" / "v8.h",
            source_root / SOURCE_ROOT / "deps" / "uv" / "include" / "uv.h",
        )
        missing = [str(path.relative_to(stage)) for path in required_headers if not path.is_file()]
        if missing:
            raise ValueError(f"Node 26 include inputs are incomplete: {missing!r}")

        stage_notices(source_archive, ndk, stage / "assets")
        manifest: dict[str, object] = {
            "schemaVersion": 1,
            "candidateApk": str(apk),
            "candidateApkSha256": EXPECTED_APK_SHA256,
            "sourceArchive": str(source_archive),
            "sourceArchiveSha256": EXPECTED_SOURCE_SHA256,
            "nodeVersion": "v26.14.0",
            "abi": "arm64-v8a",
            "libraries": library_hashes,
            "noticeSha256": EXPECTED_NOTICES,
            "headerFilesExtracted": len(extracted_headers),
            "headerFileSha256": extracted_headers,
            "requiredHeaderSha256": {
                str(path.relative_to(stage)): sha256_file(path)
                for path in required_headers
            },
        }
        (stage / "input-manifest.json").write_text(
            json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8"
        )
        stage.rename(output)
    except BaseException:
        shutil.rmtree(stage, ignore_errors=True)
        raise
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apk", type=Path, default=DEFAULT_APK)
    parser.add_argument("--source-archive", type=Path, default=DEFAULT_SOURCE_ARCHIVE)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--ndk", type=Path,
                        default=Path.home() / "Library/Android/sdk/ndk/30.0.16248370")
    args = parser.parse_args()
    try:
        manifest = prepare(args.apk, args.source_archive, args.output, args.ndk.expanduser())
    except (OSError, ValueError, tarfile.TarError, zipfile.BadZipFile) as error:
        parser.error(str(error))
    print(
        json.dumps(
            {
                key: manifest[key]
                for key in (
                    "abi",
                    "candidateApkSha256",
                    "headerFilesExtracted",
                    "libraries",
                    "noticeSha256",
                    "nodeVersion",
                    "sourceArchiveSha256",
                )
            },
            indent=2,
            sort_keys=True,
        )
    )
    print(f"Prepared isolated Node 26 probe inputs at {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
