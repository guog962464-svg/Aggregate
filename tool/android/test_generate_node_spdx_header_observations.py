from __future__ import annotations

import hashlib
import importlib.util
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).with_name("generate_node_spdx_header_observations.py")
SPEC = importlib.util.spec_from_file_location("generate_node_spdx_header_observations", SCRIPT)
assert SPEC and SPEC.loader
SCAN = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(SCAN)


class GenerateNodeSpdxHeaderObservationsTest(unittest.TestCase):
    def test_resolves_source_build_ndk_and_external_paths(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            build = root / "node"
            ndk = root / "ndk"
            files = {
                "source/src/node.cc": build / "src/node.cc",
                "build/out/generated.h": build / "out/generated.h",
                "ndk/sysroot/include/stdint.h": ndk / "sysroot/include/stdint.h",
                f"external/{(root / 'external.h').as_posix().lstrip('/')}": root / "external.h",
            }
            for path in files.values():
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("header\n")
            for display, expected in files.items():
                self.assertEqual(SCAN.resolve_input(display, build, ndk), expected.resolve())

    def test_records_marker_lines_only_after_hash_match(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "node/src/node.h"
            source.parent.mkdir(parents=True)
            content = b"// SPDX-License-Identifier: BSD-3-Clause\nint value;\n"
            source.write_bytes(content)
            inventory = {
                "dependencies": [
                    {
                        "path": "source/src/node.h",
                        "kind": "source-or-generated",
                        "sha256": hashlib.sha256(content).hexdigest(),
                        "sizeBytes": len(content),
                    }
                ]
            }

            records, stats = SCAN.scan_inventory(inventory, root / "node", root / "ndk")

            self.assertEqual(records[0]["spdxMarkerLines"][0]["lineNumber"], 1)
            self.assertEqual(stats["filesScanned"], 1)
            self.assertEqual(stats["filesWithSpdxMarker"], 1)

    def test_rejects_hash_mismatch(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "node/src/node.h"
            source.parent.mkdir(parents=True)
            source.write_text("// SPDX-License-Identifier: MIT\n")
            inventory = {
                "dependencies": [
                    {
                        "path": "source/src/node.h",
                        "kind": "source-or-generated",
                        "sha256": "0" * 64,
                        "sizeBytes": source.stat().st_size,
                    }
                ]
            }

            with self.assertRaisesRegex(ValueError, "input hash mismatch"):
                SCAN.scan_inventory(inventory, root / "node", root / "ndk")


if __name__ == "__main__":
    unittest.main()
