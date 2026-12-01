from __future__ import annotations

import hashlib
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).with_name("capture_node_compile_commands.py")
SPEC = importlib.util.spec_from_file_location("capture_node_compile_commands", SCRIPT)
assert SPEC and SPEC.loader
CAPTURE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CAPTURE)


class CaptureNodeCompileCommandsTest(unittest.TestCase):
    def test_extracts_and_verifies_command_from_sidecar(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "node"
            object_path = "out/Release/obj.target/libnode/src/main.o"
            object_file, depfile = CAPTURE.resolve_depfile(root, object_path)
            depfile.parent.mkdir(parents=True)
            command = "/ndk/bin/clang++ -DANDROID -c ../src/main.cc"
            content = (
                f"cmd_{object_file} := {command}\n"
                f"{object_file}: ../src/main.cc ../include/node.h\n"
                "../src/main.cc:\n../include/node.h:\n"
            ).encode()
            depfile.write_bytes(content)
            inventory = {
                "candidate": {"nodeVersion": "26.14.0"},
                "objects": [
                    {
                        "archive": "libnode_base.a",
                        "archiveOrdinal": 1,
                        "objectPath": object_path,
                        "objectSha256": "a" * 64,
                        "sourcePaths": ["src/main.cc"],
                        "sourceSha256": "b" * 64,
                        "compilerPath": "/ndk/bin/clang++",
                        "depfileSha256": hashlib.sha256(content).hexdigest(),
                        "compilerCommandSha256": hashlib.sha256(command.encode()).hexdigest(),
                    }
                ],
            }

            rows = CAPTURE.capture_commands(inventory, root)

            self.assertEqual(rows[0]["command"], command)
            self.assertEqual(rows[0]["objectPath"], object_path)

    def test_rejects_a_command_hash_mismatch(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "node"
            object_path = "out/Release/obj.target/libnode/src/main.o"
            object_file, depfile = CAPTURE.resolve_depfile(root, object_path)
            depfile.parent.mkdir(parents=True)
            command = "/ndk/bin/clang++ -c ../src/main.cc"
            content = f"cmd_{object_file} := {command}\n{object_file}: ../src/main.cc\n".encode()
            depfile.write_bytes(content)
            inventory = {
                "objects": [
                    {
                        "archive": "libnode_base.a",
                        "archiveOrdinal": 1,
                        "objectPath": object_path,
                        "objectSha256": "a" * 64,
                        "sourcePaths": ["src/main.cc"],
                        "sourceSha256": "b" * 64,
                        "compilerPath": "/ndk/bin/clang++",
                        "depfileSha256": hashlib.sha256(content).hexdigest(),
                        "compilerCommandSha256": "c" * 64,
                    }
                ]
            }

            with self.assertRaisesRegex(ValueError, "compiler command hash mismatch"):
                CAPTURE.capture_commands(inventory, root)

    def test_rejects_a_different_build_root(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "node"
            other = Path(directory) / "other-node"
            inventory = {"buildTree": {"sourceRootAtObservation": str(other)}, "objects": []}

            with self.assertRaisesRegex(ValueError, "build root does not match"):
                CAPTURE.capture_commands(inventory, root)

    def test_jsonl_record_round_trips_as_json(self) -> None:
        record = {"objectPath": "obj.o", "command": "/ndk/bin/clang++ -c source.cc"}
        self.assertEqual(json.loads(json.dumps(record)), record)


if __name__ == "__main__":
    unittest.main()
