from io import BytesIO
from pathlib import Path
import sys
import tarfile
import tempfile
import unittest


NODEPROBE_DIR = Path(__file__).resolve().parents[1] / "android" / "nodeprobe"
sys.path.insert(0, str(NODEPROBE_DIR))

from prepare_a4_node26_probe import extract_node_headers  # noqa: E402


class ExtractNodeHeadersTests(unittest.TestCase):
    def make_archive(self, path: Path, member_name: str, content: bytes) -> None:
        with tarfile.open(path, "w:xz") as archive:
            member = tarfile.TarInfo(member_name)
            member.size = len(content)
            archive.addfile(member, BytesIO(content))

    def test_rejects_an_archive_without_node_header_trees(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            root = Path(temporary_directory)
            archive = root / "unrelated.tar.xz"
            self.make_archive(archive, "other/file.txt", b"not a Node input")

            with self.assertRaisesRegex(ValueError, "required header trees"):
                extract_node_headers(archive, root / "out")

    def test_extracts_and_hashes_a_pinned_tree_member(self):
        with tempfile.TemporaryDirectory() as temporary_directory:
            root = Path(temporary_directory)
            archive = root / "node.tar.xz"
            content = b"#define NODE_MAJOR_VERSION 26\n"
            self.make_archive(
                archive,
                "node-v26.14.0/src/node_version.h",
                content,
            )

            extracted = extract_node_headers(archive, root / "out")

            self.assertEqual(
                extracted,
                {
                    "node-v26.14.0/src/node_version.h": (
                        "3691b3685764f5b8109a0ab2682789f2208df5e4b82beb6c93f1093bdc2b7989"
                    )
                },
            )


if __name__ == "__main__":
    unittest.main()
