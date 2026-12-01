#!/usr/bin/env python3
"""Create a hash-bound Node 26 Android static-link inventory from a build tree.

The linker map identifies which archive members contributed output sections.
GYP dependency command records bind each explicit archive object to its source
file. This records evidence; it does not claim a reproducible build, complete
header/generator closure, license conclusion, or legal review.
"""

from __future__ import annotations

import argparse
import collections
import hashlib
import json
import re
import shlex
import subprocess
import zipfile
from pathlib import Path
from typing import Any

from generate_nodeprobe_sbom import elf_needed_libraries


MAP_SECTION = re.compile(
    r"^\s*[0-9a-fA-F]+\s+[0-9a-fA-F]+\s+[0-9a-fA-F]+\s+\d+\s+"
    r"(?P<archive>\S+\.a)\((?P<member>[^()]*)\):\([^\r\n]*\)\s*$"
)
DIRECT_OBJECT_SECTION = re.compile(
    r"^\s*[0-9a-fA-F]+\s+[0-9a-fA-F]+\s+[0-9a-fA-F]+\s+\d+\s+"
    r"(?P<object>\S+\.o):\([^\r\n]*\)\s*$"
)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def run_text(args: list[str]) -> str:
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def parse_node_version(node_root: Path) -> str:
    header = (node_root / "src/node_version.h").read_text(encoding="utf-8")
    values = {}
    for field in ("MAJOR", "MINOR", "PATCH"):
        match = re.search(rf"^#define NODE_{field}_VERSION\s+(\d+)\s*$", header, re.MULTILINE)
        if match is None:
            raise ValueError(f"missing NODE_{field}_VERSION in src/node_version.h")
        values[field] = match.group(1)
    return f"{values['MAJOR']}.{values['MINOR']}.{values['PATCH']}"


def parse_ndk_revision(ndk_root: Path) -> str:
    properties = (ndk_root / "source.properties").read_text(encoding="utf-8")
    match = re.search(r"^Pkg\.Revision\s*=\s*(\S+)\s*$", properties, re.MULTILINE)
    if match is None:
        raise ValueError("missing Pkg.Revision in NDK source.properties")
    return match.group(1)


def safe_relative(path: Path, root: Path, label: str) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError as error:
        raise ValueError(f"{label} is outside its evidence root: {path}") from error


def parse_link_map(path: Path, node_root: Path) -> tuple[dict[Path, collections.Counter[str]], collections.Counter[str]]:
    archive_sections: dict[Path, collections.Counter[str]] = collections.defaultdict(collections.Counter)
    direct_sections: collections.Counter[str] = collections.Counter()
    with path.open(encoding="utf-8", errors="replace") as stream:
        for line in stream:
            if "Cross Reference Table" in line:
                break
            match = MAP_SECTION.match(line)
            if match:
                archive = Path(match.group("archive")).resolve()
                member = match.group("member")
                if archive.is_relative_to(node_root):
                    member_key = str(Path(member).resolve())
                else:
                    member_key = Path(member).name
                archive_sections[archive][member_key] += 1
                continue
            match = DIRECT_OBJECT_SECTION.match(line)
            if match:
                direct_sections[str(Path(match.group("object")).resolve())] += 1
    return archive_sections, direct_sections


def compiler_source_for_object(object_path: Path, node_root: Path) -> Path:
    relative_object = Path(*str(object_path.resolve()).lstrip("/").split("/"))
    depfile = node_root / "out/Release/.deps" / Path(f"{relative_object}.d")
    if not depfile.is_file():
        raise ValueError(f"missing compiler dependency record: {depfile}")
    first_line = depfile.read_text(encoding="utf-8", errors="replace").splitlines()[0]
    if ":=" not in first_line:
        raise ValueError(f"compiler dependency record has no command: {depfile}")
    arguments = shlex.split(first_line.split(":=", 1)[1])
    try:
        output_index = arguments.index("-o")
    except ValueError as error:
        raise ValueError(f"compiler command has no -o argument: {depfile}") from error
    if output_index + 2 >= len(arguments):
        raise ValueError(f"compiler command has no source path: {depfile}")
    source = Path(arguments[output_index + 2])
    if not source.is_absolute():
        # GYP's recorded commands are run from <node-root>/out.
        source = node_root / "out" / source
    source = source.resolve()
    if not source.is_file():
        raise ValueError(f"compiler input source does not exist: {source}")
    return source


def stable_source_path(source: Path, node_root: Path, ndk_root: Path, ndk_revision: str) -> tuple[str, str]:
    if source.is_relative_to(node_root):
        relative = source.relative_to(node_root).as_posix()
        status = "generated-output" if relative.startswith("out/") else "vendored-or-project-source"
        return relative, status
    if source.is_relative_to(ndk_root):
        return f"NDK {ndk_revision}/{source.relative_to(ndk_root).as_posix()}", "vendored-or-project-source"
    raise ValueError(f"compiler source is outside the Node and NDK trees: {source}")


def source_component_for_path(
    source_path: str,
    source_components: list[dict[str, Any]],
    *,
    generated_owner: str | None = None,
) -> str:
    if source_path.startswith("out/") and generated_owner is not None:
        return generated_owner
    matches = []
    for row in source_components:
        source_root = row.get("sourceRoot")
        if not isinstance(source_root, str):
            continue
        prefix = source_root.rstrip("/")
        if prefix == "." or source_path == prefix or source_path.startswith(prefix + "/"):
            matches.append((len(prefix), str(row["id"])))
    if not matches:
        raise ValueError(f"no source component owns compiler source {source_path}")
    longest = max(length for length, _ in matches)
    owners = sorted({component_id for length, component_id in matches if length == longest})
    if len(owners) != 1:
        raise ValueError(f"ambiguous source component for {source_path}: {owners}")
    return owners[0]


def archive_payload_matches(ar: Path, archive: Path, member: str, object_path: Path) -> bool:
    payload = subprocess.run(
        [str(ar), "p", str(archive), member], check=True, capture_output=True
    ).stdout
    return payload == object_path.read_bytes()


def rehash_source_components(
    template_rows: list[dict[str, Any]], node_root: Path, ndk_root: Path, ndk_revision: str
) -> list[dict[str, Any]]:
    result = json.loads(json.dumps(template_rows))
    for row in result:
        source_root = row["sourceRoot"]
        if source_root.startswith(f"NDK {ndk_revision}/"):
            source_path = ndk_root / source_root.removeprefix(f"NDK {ndk_revision}/")
        else:
            source_path = node_root / source_root
        if not source_path.exists():
            raise ValueError(f"source component root is absent from current tree: {row['id']} {source_root}")
        row["linkedArchiveNames"] = []
        row["linkedObjectEntryCount"] = 0
        row["linkedImplicitArchiveMemberLabelCount"] = 0
        for evidence in row.get("licenseEvidence", []):
            evidence_path = Path(evidence["path"])
            evidence_root = ndk_root if str(row["id"]).startswith("ndk_") else node_root
            resolved = evidence_root / evidence_path
            if not resolved.is_file():
                raise ValueError(f"license evidence file is absent from current tree: {resolved}")
            evidence["sha256"] = sha256_file(resolved)
            evidence["evidenceRoot"] = f"Android NDK {ndk_revision}" if evidence_root == ndk_root else f"Node v{parse_node_version(node_root)} source/build tree"
        row["legalReview"] = "not performed; evidence is not a legal conclusion"
    return result


def build_inventory(args: argparse.Namespace) -> dict[str, Any]:
    node_root = args.node_root.resolve()
    ndk_root = args.ndk_root.resolve()
    apk_path = args.apk.resolve()
    node_version = parse_node_version(node_root)
    ndk_revision = parse_ndk_revision(ndk_root)
    template = json.loads(args.component_template.read_text(encoding="utf-8"))
    source_components = rehash_source_components(template["sourceComponents"], node_root, ndk_root, ndk_revision)
    component_ids = {row["id"] for row in source_components}
    archive_owners: dict[str, set[str]] = collections.defaultdict(set)
    for row in template["explicitWholeArchiveInputs"]:
        for component_id in row["sourceComponentEntryCounts"]:
            archive_owners[row["name"]].add(component_id)

    archive_map, direct_map = parse_link_map(args.link_map.resolve(), node_root)
    explicit_archives = sorted(
        (path for path in archive_map if path.is_relative_to(node_root / "out/Release/obj.target")),
        key=lambda path: path.name,
    )
    if not explicit_archives:
        raise ValueError("linker map contains no Node target archives")

    prebuilt = ndk_root / "toolchains/llvm/prebuilt/darwin-x86_64"
    ar = prebuilt / "bin/llvm-ar"
    if not ar.is_file():
        raise ValueError(f"NDK llvm-ar is absent: {ar}")
    source_components_by_id = {row["id"]: row for row in source_components}
    for row in source_components:
        if row["id"] not in component_ids:
            raise ValueError(f"invalid source component id: {row['id']}")

    explicit_rows: list[dict[str, Any]] = []
    object_rows: list[dict[str, Any]] = []
    source_counts_by_id: collections.Counter[str] = collections.Counter()
    generated_counts: collections.Counter[str] = collections.Counter()
    for archive in explicit_archives:
        file_list = Path(str(archive) + ".ar-file-list")
        if not file_list.is_file():
            raise ValueError(f"missing GYP archive object list: {file_list}")
        listed_objects = [line for line in file_list.read_text(encoding="utf-8").splitlines() if line]
        archived_objects = run_text([str(ar), "t", str(archive)]).splitlines()
        if archived_objects != listed_objects:
            raise ValueError(f"archive member order differs from GYP object list: {archive.name}")
        if not archive.read_bytes().startswith(b"!<thin>\n"):
            raise ValueError(f"expected a thin archive with external object references: {archive}")

        owners = archive_owners.get(archive.name, set())
        basename_counts = collections.Counter(Path(member).name for member in listed_objects)
        label_map_rows: collections.Counter[str] = collections.Counter()
        source_count_for_archive: collections.Counter[str] = collections.Counter()
        archive_member_rows: list[dict[str, Any]] = []
        for ordinal, member in enumerate(listed_objects, start=1):
            object_path = Path(member).resolve()
            if not object_path.is_file() or not object_path.is_relative_to(node_root):
                raise ValueError(f"archive object is missing or outside the Node tree: {object_path}")
            exact_map_rows = archive_map[archive].get(str(object_path), 0)
            if exact_map_rows <= 0:
                raise ValueError(f"archive object has no output section in the linker map: {object_path}")
            label = f"{archive.name}({object_path.name})"
            label_map_rows[label] += exact_map_rows
            source = compiler_source_for_object(object_path, node_root)
            source_path, source_status = stable_source_path(source, node_root, ndk_root, ndk_revision)
            source_attribution_evidence = None
            generated_owner = None
            if source_status == "generated-output":
                if len(owners) != 1:
                    raise ValueError(f"generated source in mixed-owner archive {archive.name}: {source_path}")
                generated_owner = next(iter(owners))
            if source_path == "deps/android/cpu-features.c":
                ndk_source = ndk_root / "sources/android/cpufeatures/cpu-features.c"
                if sha256_file(source) != sha256_file(ndk_source):
                    raise ValueError("vendored cpufeatures copy does not byte-match the current NDK source")
                source_id = "ndk_cpufeatures"
                source_attribution_evidence = {
                    "basis": "byte-identical copied source",
                    "sourcePath": f"NDK {ndk_revision}/sources/android/cpufeatures/cpu-features.c",
                    "sourceSha256": sha256_file(ndk_source),
                }
            else:
                source_id = source_component_for_path(source_path, source_components, generated_owner=generated_owner)
            if source_id not in component_ids:
                raise ValueError(f"source path has no source component record: {source_path} -> {source_id}")
            object_hash = sha256_file(object_path)
            source_hash = sha256_file(source)
            if not archive_payload_matches(ar, archive, member, object_path):
                raise ValueError(f"thin archive member bytes differ from its object file: {archive.name}({member})")
            object_row = {
                    "archive": archive.name,
                    "archiveOrdinal": ordinal,
                    "memberName": object_path.name,
                    "mapMemberLabel": label,
                    "mapOutputSectionRowsForLabel": 0,
                    "mapLabelSharedBySameNameEntries": basename_counts[object_path.name] > 1,
                    "objectPath": safe_relative(object_path, node_root, "object path"),
                    "objectSha256": object_hash,
                    "archiveMemberPayloadEqualsObjectBytes": True,
                    "sourcePaths": [source_path],
                    "sourceSha256": source_hash,
                    "sourceStatus": source_status,
                    "sourceComponentId": source_id,
                }
            if source_attribution_evidence is not None:
                object_row["sourceAttributionEvidence"] = source_attribution_evidence
            archive_member_rows.append(object_row)
            source_count_for_archive[source_id] += 1
            source_counts_by_id[source_id] += 1
            if source_status == "generated-output":
                generated_counts[source_id] += 1
        for row in archive_member_rows:
            row["mapOutputSectionRowsForLabel"] = label_map_rows[row["mapMemberLabel"]]
        object_rows.extend(archive_member_rows)
        unique_member_names = sorted(basename_counts)
        duplicate_names = {name: count for name, count in basename_counts.items() if count > 1}
        mapped_names = [name for name in unique_member_names if label_map_rows[f"{archive.name}({name})"] > 0]
        explicit_rows.append(
            {
                "name": archive.name,
                "path": safe_relative(archive, node_root, "archive path"),
                "sha256": sha256_file(archive),
                "sizeBytes": archive.stat().st_size,
                "archiveMemberEntries": len(listed_objects),
                "archiveMemberNamesInOrderMatchObjectFileList": True,
                "allArchiveMemberPayloadsByteMatchListedObjectFiles": True,
                "arFileListSha256": sha256_file(file_list),
                "uniqueArchiveMemberNames": len(unique_member_names),
                "duplicateMemberNameEntries": sum(count - 1 for count in duplicate_names.values()),
                "duplicateMemberNames": duplicate_names,
                "uniqueMemberNamesWithLinkerMapOutputSections": len(mapped_names),
                "linkerMapOutputSectionRows": sum(label_map_rows[f"{archive.name}({name})"] for name in unique_member_names),
                "sourceComponentEntryCounts": dict(sorted(source_count_for_archive.items())),
                "sourcePathPrefixCounts": {},
                "generatedSourceObjectEntries": sum(1 for row in archive_member_rows if row["sourceStatus"] == "generated-output"),
            }
        )

    for row in source_components:
        row["linkedObjectEntryCount"] = source_counts_by_id[row["id"]]
        row["linkedArchiveNames"] = sorted(
            archive["name"] for archive in explicit_rows if row["id"] in archive["sourceComponentEntryCounts"]
        )

    implicit_archives = []
    ndk_archive_paths = sorted(
        (path for path in archive_map if path.is_relative_to(ndk_root)),
        key=lambda path: (0 if path.name == "libunwind.a" else 1, path.name),
    )
    for archive in ndk_archive_paths:
        member_names = run_text([str(ar), "t", str(archive)]).splitlines()
        mapped_rows: collections.Counter[str] = collections.Counter()
        for member, count in archive_map[archive].items():
            mapped_rows[Path(member).name] += count
        mapped_names = sorted(name for name in set(member_names) if mapped_rows[name] > 0)
        if not mapped_names:
            raise ValueError(f"implicit NDK archive has no map rows: {archive.name}")
        relative = safe_relative(archive, ndk_root, "NDK archive path")
        source_id = source_component_for_path(
            f"NDK {ndk_revision}/{relative}", source_components
        )
        source_components_by_id[source_id]["linkedImplicitArchiveMemberLabelCount"] += len(mapped_names)
        source_components_by_id[source_id]["linkedArchiveNames"].append(archive.name)
        implicit_archives.append(
            {
                "name": archive.name,
                "path": relative,
                "sha256": sha256_file(archive),
                "sizeBytes": archive.stat().st_size,
                "archiveMemberEntries": len(member_names),
                "distinctMemberNames": len(set(member_names)),
                "memberNamesWithLinkerMapOutputSections": mapped_names,
                "memberNamesWithLinkerMapOutputSectionCount": len(mapped_names),
                "linkerMapOutputSectionRowsForMappedNames": sum(mapped_rows[name] for name in mapped_names),
                "sourceObjectMapping": "Per-member source association is reconstructed from pinned NDK LLVM CMake rules by tool/android/generate_ndk_runtime_source_map.py; archive hashes are bound above.",
            }
        )
    for row in source_components:
        row["linkedArchiveNames"] = sorted(set(row["linkedArchiveNames"]))

    direct_name = "node_snapshot_stub.o"
    direct_paths = [Path(path) for path in direct_map if Path(path).name == direct_name]
    if len(direct_paths) != 1:
        raise ValueError(f"expected one direct {direct_name} map input, found {len(direct_paths)}")
    direct_object = direct_paths[0].resolve()
    direct_source = compiler_source_for_object(direct_object, node_root)
    direct_source_path, _ = stable_source_path(direct_source, node_root, ndk_root, ndk_revision)
    direct_source_id = source_component_for_path(direct_source_path, source_components)
    direct_rows = [
        {
            "objectPath": safe_relative(direct_object, node_root, "direct object path"),
            "objectSha256": sha256_file(direct_object),
            "sourcePaths": [direct_source_path],
            "sourceSha256": sha256_file(direct_source),
            "sourceComponentId": direct_source_id,
            "linkerMapSectionRows": direct_map[str(direct_object)],
        }
    ]

    with zipfile.ZipFile(apk_path) as archive:
        packaged_path = f"lib/{args.android_abi}/libnode.so"
        packaged_dso = archive.read(packaged_path)
    sidecar_bytes = "".join(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n" for row in object_rows).encode("utf-8")
    sidecar_hash = sha256_bytes(sidecar_bytes)
    sidecar_name = args.objects_output.name

    duplicate_evidence = []
    for archive in explicit_rows:
        duplicate_rows = [row for row in object_rows if row["archive"] == archive["name"] and row["mapLabelSharedBySameNameEntries"]]
        seen: set[str] = set()
        for row in duplicate_rows:
            if row["memberName"] in seen:
                continue
            seen.add(row["memberName"])
            duplicates = [item for item in duplicate_rows if item["memberName"] == row["memberName"]]
            duplicate_evidence.append(
                {
                    "archive": archive["name"],
                    "memberName": row["memberName"],
                    "archiveOrdinals": [item["archiveOrdinal"] for item in duplicates],
                    "objectPaths": [item["objectPath"] for item in duplicates],
                    "objectSha256": [item["objectSha256"] for item in duplicates],
                    "sourcePaths": [item["sourcePaths"] for item in duplicates],
                    "mapLabelsRemainAmbiguousByBasename": True,
                }
            )

    source_components = sorted(source_components, key=lambda row: row["id"])
    ndk_properties_hash = sha256_file(ndk_root / "source.properties")
    patch_files = []
    for patch in args.patch:
        patch_path = patch.resolve()
        patch_files.append({"path": patch_path.name, "sha256": sha256_file(patch_path)})
    prep_evidence = None
    if args.prepare_script is not None:
        prep = args.prepare_script.resolve()
        prep_evidence = {"path": prep.name, "sha256": sha256_file(prep)}

    inventory: dict[str, Any] = {
        "format": "aggregate-node26-static-link-inventory-v1",
        "candidate": {
            "nodeVersion": node_version,
            "androidAbi": args.android_abi,
            "androidApi": args.android_api,
            "ndkRevision": ndk_revision,
            "sourceArchiveSha256": sha256_file(args.source_archive.resolve()),
            "unstrippedLibnodeSha256": sha256_file(args.unstripped_libnode.resolve()),
            "packagedLibnodeSha256": sha256_bytes(packaged_dso),
            "apkSha256": sha256_file(apk_path),
            "linkMapSha256": sha256_file(args.link_map.resolve()),
            "linkMapSizeBytes": args.link_map.stat().st_size,
            "ndkSourcePropertiesSha256": ndk_properties_hash,
        },
        "buildEvidence": {
            "status": "freshly extracted source was configured and fully built in a temporary tree; no formal build attestation",
            "sourcePreparationScript": prep_evidence,
            "patchFiles": patch_files,
            "buildCommandScript": "not captured as a standalone script",
            "sourceArchiveOpenPgpSignature": "not verified locally",
        },
        "coverage": {
            "explicitArchiveCount": len(explicit_rows),
            "explicitArchiveMemberEntries": len(object_rows),
            "distinctExplicitArchiveMemberLabels": sum(row["uniqueArchiveMemberNames"] for row in explicit_rows),
            "distinctExplicitMemberLabelsWithOutputSections": sum(row["uniqueMemberNamesWithLinkerMapOutputSections"] for row in explicit_rows),
            "allDistinctExplicitMemberLabelsHaveOutputSections": all(row["uniqueMemberNamesWithLinkerMapOutputSections"] == row["uniqueArchiveMemberNames"] for row in explicit_rows),
            "duplicateMemberNameEntries": sum(row["duplicateMemberNameEntries"] for row in explicit_rows),
            "archivesWithDuplicateMemberNames": [row["name"] for row in explicit_rows if row["duplicateMemberNames"]],
            "explicitArchiveMemberSequencesMatchObjectFileLists": True,
            "allExplicitArchiveMemberPayloadsMatchListedObjectFiles": True,
            "explicitObjectEntryCount": len(object_rows),
            "sourceComponentCount": len(source_components),
            "generatedSourceObjectEntryCount": sum(generated_counts.values()),
            "vendoredOrProjectSourceObjectEntryCount": sum(1 for row in object_rows if row["sourceStatus"] == "vendored-or-project-source"),
            "sourceHeaderAndCompilerDependencyClosure": "incomplete; linked object inputs and their direct source/generated-source files are hash-bound, not every included header, compiler builtin, or generator input",
        },
        "explicitWholeArchiveInputs": explicit_rows,
        "duplicateArchiveMemberNameEvidence": duplicate_evidence,
        "implicitNdkArchives": implicit_archives,
        "directObjectInputs": direct_rows,
        "dynamicNeededLibraries": elf_needed_libraries(packaged_dso),
        "explicitDynamicSystemLinkInputs": ["-lm", "-ldl", "-llog"],
        "sourceComponents": source_components,
        "unresolved": [
            "This inventory binds the fresh-source build output to its source/object/archive/link-map hashes; it is not a signed or formally attested build.",
            "The Android patch disables V8 trap-handler support and changes build configuration; security and upstream patch review remain open.",
            "Generated sources are hash-bound, but all generators, their executable/link/header closure, and complete generator input data are not closed here.",
            "NDK compiler-rt/libunwind source associations are reconstructed from pinned LLVM source and CMake rules; per-member build commands, flags, package provenance, and an NDK archive rebuild remain open.",
            "ncrypto license attribution to the Node root license remains an inference; all source license classifications and legal review remain open.",
            "Gradle runtime closure, JNI bridge/static runtime attribution, Aggregate product integration, formal signing, and Android execution are outside this inventory.",
            "This 26.14.0 libnode hash has no 4 KB runtime execution evidence; 16 KB physical-device execution is unavailable. Product npm/CLI remains gated.",
        ],
        "archiveObjectEntriesFile": {
            "path": sidecar_name,
            "format": "JSON Lines; one self-describing object-source record per line",
            "entryCount": len(object_rows),
            "sha256": sidecar_hash,
            "sizeBytes": len(sidecar_bytes),
        },
    }
    args.objects_output.write_bytes(sidecar_bytes)
    return inventory


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--node-root", type=Path, required=True)
    parser.add_argument("--ndk-root", type=Path, required=True)
    parser.add_argument("--source-archive", type=Path, required=True)
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--unstripped-libnode", type=Path, required=True)
    parser.add_argument("--link-map", type=Path, required=True)
    parser.add_argument("--component-template", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--objects-output", type=Path, required=True)
    parser.add_argument("--android-abi", default="arm64-v8a")
    parser.add_argument("--android-api", type=int, default=24)
    parser.add_argument("--prepare-script", type=Path)
    parser.add_argument("--patch", type=Path, action="append", default=[])
    args = parser.parse_args()
    if args.output.parent.resolve() != args.objects_output.parent.resolve():
        parser.error("--output and --objects-output must share a directory")
    inventory = build_inventory(args)
    args.output.write_text(json.dumps(inventory, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        f"wrote {args.output} ({inventory['coverage']['explicitObjectEntryCount']} objects, "
        f"{inventory['coverage']['explicitArchiveCount']} archives)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
