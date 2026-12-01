#!/usr/bin/env python3
"""Record SPDX marker lines found in hash-bound Node Android compile inputs.

This is a source-evidence inventory only. It does not decide which license
expression applies to a linked binary or whether required notices are complete.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
import tempfile
from collections import Counter
from pathlib import Path
from typing import Any


FORMAT = "aggregate-node-spdx-header-observations-v1"
MARKER = b"SPDX-License-Identifier:"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def ndk_root_from_compiler(compiler: str, revision: str) -> Path:
    parts = Path(compiler).parts
    for index, part in enumerate(parts[:-1]):
        if part == "ndk" and parts[index + 1] == revision:
            return Path(*parts[: index + 2])
    raise ValueError(f"cannot derive NDK root from compiler path: {compiler}")


def resolve_input(path: str, build_root: Path, ndk_root: Path) -> Path:
    if path.startswith("source/"):
        candidate = build_root / path.removeprefix("source/")
    elif path.startswith("build/"):
        candidate = build_root / path.removeprefix("build/")
    elif path.startswith("ndk/"):
        candidate = ndk_root / path.removeprefix("ndk/")
    elif path.startswith("external/"):
        candidate = Path("/") / path.removeprefix("external/")
    else:
        raise ValueError(f"unrecognized canonical input path: {path}")
    return candidate.resolve(strict=True)


def scan_inventory(
    inventory: dict[str, Any], build_root: Path, ndk_root: Path
) -> tuple[list[dict[str, Any]], dict[str, Any]]:
    records: list[dict[str, Any]] = []
    kind_counts: Counter[str] = Counter()
    observed_bytes = 0
    hash_matches = 0
    total_lines = 0

    for dependency in inventory["dependencies"]:
        path = resolve_input(dependency["path"], build_root, ndk_root)
        content = path.read_bytes()
        if sha256_bytes(content) != dependency["sha256"]:
            raise ValueError(f"input hash mismatch: {dependency['path']}")
        if len(content) != dependency["sizeBytes"]:
            raise ValueError(f"input size mismatch: {dependency['path']}")

        observed_bytes += len(content)
        hash_matches += 1
        kind_counts[dependency["kind"]] += 1
        marker_lines = []
        for line_number, line in enumerate(content.splitlines(), start=1):
            if MARKER in line:
                marker_lines.append(
                    {"lineNumber": line_number, "text": line.decode("utf-8", errors="replace").strip()}
                )
        if marker_lines:
            total_lines += len(marker_lines)
            records.append(
                {
                    "path": dependency["path"],
                    "kind": dependency["kind"],
                    "sha256": dependency["sha256"],
                    "sizeBytes": dependency["sizeBytes"],
                    "spdxMarkerLines": marker_lines,
                }
            )

    stats = {
        "filesScanned": len(inventory["dependencies"]),
        "fileHashMatches": hash_matches,
        "bytesScanned": observed_bytes,
        "filesWithSpdxMarker": len(records),
        "spdxMarkerLineCount": total_lines,
        "filesWithoutSpdxMarker": hash_matches - len(records),
        "filesByInputKind": dict(sorted(kind_counts.items())),
    }
    return records, stats


def atomic_write(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        mode="w", encoding="utf-8", dir=path.parent, prefix=f".{path.name}.", delete=False
    ) as stream:
        temporary = Path(stream.name)
        stream.write(content)
        stream.flush()
        os.fsync(stream.fileno())
    os.replace(temporary, path)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--observations-output", type=Path, required=True)
    parser.add_argument("--summary-output", type=Path, required=True)
    args = parser.parse_args()

    try:
        inventory_path = args.inventory.resolve(strict=True)
        inventory = json.loads(inventory_path.read_text())
        build_root = Path(inventory["buildTree"]["sourceRootAtObservation"]).resolve(strict=True)
        if not inventory.get("objects"):
            raise ValueError("compile-input inventory has no object/compiler records")
        ndk_root = ndk_root_from_compiler(
            inventory["objects"][0]["compilerPath"], inventory["candidate"]["ndkRevision"]
        ).resolve(strict=True)
        records, stats = scan_inventory(inventory, build_root, ndk_root)
        payload = "\n".join(
            json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in records
        )
        if payload:
            payload += "\n"
        atomic_write(args.observations_output, payload)
        summary = {
            "format": FORMAT,
            "candidate": inventory["candidate"],
            "sourceInventoryPath": inventory_path.name,
            "sourceInventorySha256": sha256_file(inventory_path),
            "buildRootAtObservation": str(build_root),
            "ndkRootAtObservation": str(ndk_root),
            "scan": stats,
            "observationsArtifact": {
                "path": args.observations_output.name,
                "sha256": sha256_bytes(payload.encode()),
                "sizeBytes": len(payload.encode()),
            },
            "limits": [
                "The scan records only literal SPDX-License-Identifier marker lines in compiler input files; absence is not a license conclusion.",
                "It does not resolve file-level terms into binary SPDX expressions or determine NOTICE delivery and legal compliance.",
                "The source inputs are hash-bound to the recorded Node candidate; generator and licensing provenance outside those inputs remains separate.",
            ],
        }
        atomic_write(args.summary_output, json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    except Exception as error:  # noqa: BLE001 - CLI reports one actionable failure.
        print(f"error: {error}", file=sys.stderr)
        return 1

    print(
        f"wrote {args.observations_output}: {stats['filesWithSpdxMarker']} files with SPDX markers "
        f"from {stats['filesScanned']} hash-verified inputs"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
