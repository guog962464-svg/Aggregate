#!/usr/bin/env python3
"""Prepare a bounded, fixed semver module-map fixture for the FD probe."""

import argparse
import base64
import hashlib
import io
import json
import os
import stat
from pathlib import Path, PurePosixPath
import tarfile

EXPECTED_SRI = (
    "9lpSSU4Mly3mrtruwLs1eLK6+gzbzqeBFwRNjIjE+9LuDpWdYctrQlQ3ej1Ilgi7gknpsTRnPoLP8DpCHqHIJw=="
)


def read_archive(archive: Path) -> dict[str, bytes]:
    data = archive.read_bytes()
    if base64.b64encode(hashlib.sha512(data).digest()).decode() != EXPECTED_SRI:
        raise ValueError("semver archive hash mismatch")
    files = {}
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as package:
        for member in package.getmembers():
            path = PurePosixPath(member.name)
            if (
                not member.isfile()
                or not path.is_relative_to("package")
                or ".." in path.parts
                or path.suffix not in {".js", ".json"}
            ):
                continue
            name = path.relative_to("package").as_posix()
            if name in files:
                raise ValueError("duplicate fixture module")
            files[name] = package.extractfile(member).read()
    if json.loads(files["package.json"])["version"] != "7.8.6":
        raise ValueError("unexpected semver version")
    return files


def verified_installed_modules(root: Path, expected: dict[str, bytes]) -> dict[str, bytes]:
    """Read only pinned module paths and return their verified bytes."""
    directory_flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW

    def read_module(directory: int, parts: tuple[str, ...], limit: int) -> bytes:
        if len(parts) > 1:
            child = os.open(parts[0], directory_flags, dir_fd=directory)
            try:
                return read_module(child, parts[1:], limit)
            finally:
                os.close(child)
        flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
        with os.fdopen(os.open(parts[0], flags, dir_fd=directory), "rb") as module:
            if not stat.S_ISREG(os.fstat(module.fileno()).st_mode):
                raise ValueError("installed module is not a regular file")
            return module.read(limit)

    directory = os.open(root, directory_flags)
    try:
        files = {}
        for name, expected_bytes in expected.items():
            try:
                data = read_module(directory, PurePosixPath(name).parts, len(expected_bytes) + 1)
            except (OSError, ValueError) as error:
                raise ValueError(f"could not read installed module: {name}") from error
            if data != expected_bytes:
                raise ValueError(f"installed module differs from pinned archive: {name}")
            files[name] = data
        return files
    finally:
        os.close(directory)


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("archive", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("--installed-package", type=Path)
    args = cli.parse_args()
    modules = read_archive(args.archive)
    if args.installed_package is not None:
        modules = verified_installed_modules(args.installed_package, modules)
    files = {name: data.decode("utf-8") for name, data in modules.items()}
    loader = (Path(__file__).resolve().parents[4] /
              "app/android/nodebridge/src/main/assets/a4-isolated-cli-loader.js").read_text()
    args.output.write_text(
        f"const fixtureFiles = {json.dumps(files, sort_keys=True)};\n"
        f"const entryPath = 'bin/semver.js';\nconst graphPackages = [];\nprocess.argv[2] = '1.2.3';\n{loader}"
    )


if __name__ == "__main__":
    main()
