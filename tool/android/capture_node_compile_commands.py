#!/usr/bin/env python3
"""Export hash-verified Android compile commands from Node GYP sidecars.

The compile-input inventory already binds each object to its dependency
sidecar and command hash. This utility exports the command text after
rechecking those bindings; it does not compile or attest the binary.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shlex
import sys
import tempfile
from pathlib import Path
from typing import Any


FORMAT = "aggregate-node-compile-commands-v1"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def command_from_depfile(text: str) -> str:
    for line in text.splitlines():
        if line.startswith("cmd_") and " := " in line:
            return line.split(" := ", 1)[1]
    raise ValueError("depfile has no recorded compiler command")


def resolve_depfile(build_root: Path, object_path: str) -> tuple[Path, Path]:
    absolute_object = build_root / object_path
    depfile = build_root / "out/Release/.deps" / absolute_object.as_posix().lstrip("/")
    return absolute_object, Path(f"{depfile}.d")


def capture_commands(inventory: dict[str, Any], build_root: Path) -> list[dict[str, Any]]:
    recorded_root = inventory.get("buildTree", {}).get("sourceRootAtObservation")
    if recorded_root and Path(recorded_root).resolve() != build_root.resolve():
        raise ValueError("build root does not match the compile-input inventory")

    records: list[dict[str, Any]] = []
    for row in inventory["objects"]:
        object_file, depfile = resolve_depfile(build_root, row["objectPath"])
        content = depfile.read_bytes()
        depfile_hash = sha256_bytes(content)
        if depfile_hash != row["depfileSha256"]:
            raise ValueError(f"depfile hash mismatch: {row['objectPath']}")

        text = content.decode("utf-8", errors="strict")
        command = command_from_depfile(text)
        command_hash = sha256_bytes(command.encode())
        if command_hash != row["compilerCommandSha256"]:
            raise ValueError(f"compiler command hash mismatch: {row['objectPath']}")
        if not any(line.startswith(f"{object_file}:") for line in text.splitlines()):
            raise ValueError(f"depfile target mismatch: {row['objectPath']}")

        argv = shlex.split(command)
        if not argv or argv[0] != row["compilerPath"]:
            raise ValueError(f"compiler path mismatch: {row['objectPath']}")

        records.append(
            {
                "archive": row["archive"],
                "archiveOrdinal": row["archiveOrdinal"],
                "objectPath": row["objectPath"],
                "objectSha256": row["objectSha256"],
                "sourcePaths": row["sourcePaths"],
                "sourceSha256": row["sourceSha256"],
                "compilerPath": row["compilerPath"],
                "compilerCommandSha256": command_hash,
                "depfileSha256": depfile_hash,
                "command": command,
            }
        )
    return records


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
    parser.add_argument("--build-root", type=Path, required=True)
    parser.add_argument("--commands-output", type=Path, required=True)
    parser.add_argument("--summary-output", type=Path, required=True)
    args = parser.parse_args()

    try:
        inventory_path = args.inventory.resolve(strict=True)
        build_root = args.build_root.resolve(strict=True)
        inventory = json.loads(inventory_path.read_text())
        records = capture_commands(inventory, build_root)
        lines = [json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in records]
        payload = "\n".join(lines) + "\n"
        atomic_write(args.commands_output, payload)

        compilers: dict[str, int] = {}
        for row in records:
            compiler = row["compilerPath"]
            compilers[compiler] = compilers.get(compiler, 0) + 1
        summary = {
            "format": FORMAT,
            "candidate": inventory["candidate"],
            "sourceInventoryPath": inventory_path.name,
            "sourceInventorySha256": sha256_file(inventory_path),
            "staticLinkInventorySha256": inventory["buildTree"]["staticLinkInventorySha256"],
            "buildRootAtObservation": str(build_root),
            "verifiedBindings": {
                "objectCount": len(records),
                "depfileHashMatches": len(records),
                "compilerCommandHashMatches": len(records),
                "depfileTargetMatches": len(records),
                "compilerPathMatches": len(records),
            },
            "uniqueCommandCount": len({row["command"] for row in records}),
            "compilerCounts": compilers,
            "commandsArtifact": {
                "path": args.commands_output.name,
                "sha256": sha256_bytes(payload.encode()),
                "sizeBytes": len(payload.encode()),
            },
            "limits": [
                "Commands are recovered from the existing candidate's GYP sidecars; this is not a fresh compile or binary build attestation.",
                "These records cover objects in the Node static-link inventory; NDK implicit archive member compile commands remain separate.",
            ],
        }
        atomic_write(args.summary_output, json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    except Exception as error:  # noqa: BLE001 - CLI reports one actionable failure.
        print(f"error: {error}", file=sys.stderr)
        return 1

    print(
        f"wrote {args.commands_output}: {len(records)} hash-verified commands; "
        f"summary {args.summary_output}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
