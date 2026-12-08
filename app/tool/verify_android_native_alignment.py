"""Check 16 KiB ELF alignment of Aggregate's arm64 APK or AAB native payload.

Run Android SDK zipalign separately on every delivered APK, and check
BundleConfig for the AAB's requested split alignment.
"""
import argparse
from pathlib import Path
import re
import struct
from typing import BinaryIO
from zipfile import BadZipFile, ZipFile

_PAGE_SIZE = 16384
_ELF_HEADER = struct.Struct("<16sHHIQQQIHHHHHH")
_PROGRAM_HEADER = struct.Struct("<IIQQQQQQ")
_ARM64 = 183
_PT_LOAD = 1
_PT_GNU_RELRO = 0x6474E552
_PF_W = 2


def _check_elf(stream: BinaryIO, size: int) -> None:
    header = stream.read(_ELF_HEADER.size)
    if len(header) != _ELF_HEADER.size:
        raise ValueError("truncated ELF header")
    ident, _, machine, _, _, phoff, _, _, _, phentsize, phnum, *_ = (
        _ELF_HEADER.unpack(header)
    )
    if ident[:7] != b"\x7fELF\x02\x01\x01" or machine != _ARM64:
        raise ValueError("expected little-endian arm64 ELF64")
    if (
        not 0 < phnum < 0xffff
        or phoff < _ELF_HEADER.size
        or phentsize != _PROGRAM_HEADER.size
        or phoff + phentsize * phnum > size
    ):
        raise ValueError("invalid ELF program header table")
    stream.seek(phoff)
    load_count = 0
    writable_loads, relros = [], []
    for index in range(phnum):
        entry = stream.read(phentsize)
        if len(entry) != phentsize:
            raise ValueError("truncated ELF program header table")
        kind, flags, offset, address, _, file_size, mem_size, align = (
            _PROGRAM_HEADER.unpack(entry)
        )
        if kind == _PT_LOAD:
            load_count += 1
            if (
                align < _PAGE_SIZE or align & (align - 1)
                or offset % align != address % align
            ):
                raise ValueError(
                    f"PT_LOAD #{index} offset={offset:#x} vaddr={address:#x} "
                    f"align={align:#x} is incompatible with 16 KiB pages"
                )
            if file_size > mem_size or offset + file_size > size:
                raise ValueError(f"PT_LOAD #{index} exceeds ELF bounds")
            if flags & _PF_W:
                writable_loads.append((address, address + mem_size))
        elif kind == _PT_GNU_RELRO and mem_size:
            relros.append((address, address + mem_size))
    if not load_count:
        raise ValueError("ELF has no PT_LOAD segments")
    for start, end in relros:
        if end % _PAGE_SIZE and any(
            load_start <= start < end < load_end
            for load_start, load_end in writable_loads
        ):
            raise ValueError(f"GNU_RELRO ends at {end:#x} inside a writable LOAD page")


def verify_native_alignment(path: Path) -> int:
    if path.suffix not in {".apk", ".aab"}:
        raise ValueError(f"{path}: expected APK or AAB")
    pattern = r"[^/]+/lib/([^/]+)/[^/]+\.so" if path.suffix == ".aab" else (
        r"lib/([^/]+)/[^/]+\.so"
    )
    names: set[str] = set()
    with ZipFile(path) as archive:
        for entry in archive.infolist():
            name = entry.filename
            if (match := re.fullmatch(pattern, name)) is None:
                continue
            if match[1] != "arm64-v8a":
                raise ValueError(f"{path}: unexpected native ABI in {name}")
            if name in names:
                raise ValueError(f"{path}: duplicate native entry {name}")
            names.add(name)
            try:
                with archive.open(entry) as stream:
                    _check_elf(stream, entry.file_size)
            except ValueError as error:
                raise ValueError(f"{path}: {name}: {error}") from error
    if not names:
        raise ValueError(f"{path}: no arm64 libraries found")
    return len(names)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archives", nargs="+", type=Path)
    args = parser.parse_args()
    for archive in args.archives:
        try:
            count = verify_native_alignment(archive)
        except (BadZipFile, OSError, ValueError) as error:
            parser.exit(1, f"{error}\n")
        print(f"{archive}: {count} arm64 libraries passed 16 KiB ELF checks")
