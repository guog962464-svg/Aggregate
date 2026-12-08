#!/usr/bin/env python3
"""Prepare a bounded, fixed semver module-map fixture for the FD probe."""

import base64
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import sys
import tarfile

EXPECTED_SRI = (
    "9lpSSU4Mly3mrtruwLs1eLK6+gzbzqeBFwRNjIjE+9LuDpWdYctrQlQ3ej1Ilgi7gknpsTRnPoLP8DpCHqHIJw=="
)


def main() -> None:
    archive, output = map(Path, sys.argv[1:])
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
            files[name] = package.extractfile(member).read().decode("utf-8")
    if json.loads(files["package.json"])["version"] != "7.8.6":
        raise ValueError("unexpected semver version")
    loader = Path(__file__).with_name("semver-loader.js").read_text()
    output.write_text(f"const fixtureFiles = {json.dumps(files, sort_keys=True)};\n{loader}")


if __name__ == "__main__":
    main()
