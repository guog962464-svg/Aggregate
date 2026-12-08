from pathlib import Path
import struct
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from verify_android_native_alignment import verify_native_alignment


def elf(*, align=0x4000, address=0x4000, relro_size=None):
    ident = b"\x7fELF\x02\x01\x01".ljust(16, b"\0")
    header = struct.pack(
        "<16sHHIQQQIHHHHHH", ident, 3, 183, 1, 0, 64, 0, 0, 64,
        56, 1 if relro_size is None else 2, 0, 0, 0,
    )
    load = struct.pack("<IIQQQQQQ", 1, 6, 0, address, 0, 128, 0x4000, align)
    if relro_size is None:
        return header + load + bytes(8)
    relro = struct.pack(
        "<IIQQQQQQ", 0x6474E552, 4, 0, address, 0, 128, relro_size, 1,
    )
    return header + load + relro


class NativeAlignmentTests(unittest.TestCase):
    def verify(self, entries, suffix=".apk"):
        with TemporaryDirectory() as directory:
            path = Path(directory) / ("test" + suffix)
            with ZipFile(path, "w") as archive:
                for name, payload in entries:
                    archive.writestr(name, payload)
            return verify_native_alignment(path)

    def test_checks_all_arm64_libraries_in_apk_and_bundle(self):
        for suffix, prefix in [(".apk", ""), (".aab", "base/")]:
            entries = [
                (prefix + "lib/arm64-v8a/lib16.so", elf()),
                (prefix + "lib/arm64-v8a/lib64.so", elf(align=0x10000, address=0)),
            ]
            self.assertEqual(self.verify(entries, suffix), 2)

    def test_rejects_4k_alignment_and_disagreeing_offsets(self):
        for payload in [elf(align=0x1000), elf(address=0x1000)]:
            with self.assertRaisesRegex(ValueError, "PT_LOAD #0"):
                self.verify([("lib/arm64-v8a/libbad.so", payload)])

    def test_rejects_relro_sharing_trailing_page_with_writable_data(self):
        with self.assertRaisesRegex(ValueError, "GNU_RELRO"):
            self.verify([("lib/arm64-v8a/libbad.so", elf(relro_size=0x1000))])
        self.assertEqual(
            self.verify([("lib/arm64-v8a/libok.so", elf(relro_size=0x4000))]),
            1,
        )

    def test_rejects_missing_and_truncated_native_payload(self):
        with self.assertRaisesRegex(ValueError, "no arm64 libraries"):
            self.verify([("assets/lib.so", elf())])
        with self.assertRaisesRegex(ValueError, "truncated ELF"):
            self.verify([("lib/arm64-v8a/libbad.so", b"truncated")])


if __name__ == "__main__":
    unittest.main()
