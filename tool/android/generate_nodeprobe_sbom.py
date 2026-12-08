#!/usr/bin/env python3
"""Generate an explicitly incomplete CycloneDX inventory from a NodeProbe APK/AAB.

The archive is the source of truth for packaged native libraries, npm package
metadata, and embedded license/notice files. Packaged ELF dynamic requirements
and declared npm dependencies/peer dependencies are recorded. A Gradle runtime
manifest embedded in the archive or supplied separately records resolved Maven
artifacts and their dependency edges. An optional candidate-specific static-link inventory
can add linker archive components and direct link edges after matching the
inventory to the exact APK/AAB and packaged libnode.so. For Node 26 containers,
explicit opt-in supports reuse scoped to a byte-identical libnode.so. Platform
library versions and legal approval remain outside this generator; the output
keeps its composition marked incomplete.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import uuid
import zipfile
from pathlib import Path, PurePosixPath
from typing import BinaryIO
from urllib.parse import quote

LICENSE_FILE_PREFIXES = ("license", "licence", "notice", "copying", "copyright")
NODE26_STATIC_LINK_INVENTORY_FORMATS = {
    "aggregate-node26-static-link-inventory-v1",
    "aggregate-node26.13.1-static-link-inventory-v1",
}
SPDX_EXPRESSION_TOKEN_PATTERN = re.compile(
    r"\s*(?:(?P<operator>AND|OR|WITH)(?![A-Za-z0-9.+:-])|"
    r"(?P<identifier>[A-Za-z0-9][A-Za-z0-9.+:-]*)|(?P<open>\()|(?P<close>\)))"
)
SPDX_IDENTIFIER_PATTERN = re.compile(r"[A-Za-z0-9][A-Za-z0-9.-]*\+?")
SPDX_LICENSE_REF_PATTERN = re.compile(
    r"(?:DocumentRef-[A-Za-z0-9.-]+:)?LicenseRef-[A-Za-z0-9.-]+"
)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_stream(stream: BinaryIO) -> str:
    digest = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(chunk)
    return digest.hexdigest()


def sha256_file(path: Path) -> str:
    with path.open("rb") as stream:
        return sha256_stream(stream)


def packaged_notice_assets(
    archive: zipfile.ZipFile, artifact_kind: str
) -> dict[str, str]:
    """Record shipped notice bytes without inferring their license scope."""
    prefix = "assets/third-party-notices/"
    if artifact_kind == "aab":
        prefix = "base/" + prefix
    digests: dict[str, str] = {}
    for entry in archive.infolist():
        if entry.is_dir() or not entry.filename.startswith(prefix):
            continue
        if entry.filename in digests:
            raise ValueError(f"duplicate packaged notice asset: {entry.filename}")
        with archive.open(entry) as stream:
            digests[entry.filename] = sha256_stream(stream)
    return dict(sorted(digests.items()))


def runtime_loader_evidence_properties(
    archive: zipfile.ZipFile, artifact_kind: str, archive_hash: str, evidence_bytes: bytes
) -> list[dict[str, str]]:
    evidence = json.loads(evidence_bytes)
    if (
        artifact_kind != "apk"
        or not isinstance(evidence, dict)
        or evidence.get("candidateApkSha256") != archive_hash
    ):
        raise ValueError("runtime loader evidence requires its exact candidate APK")
    packaged = evidence.get("packagedObjects")
    if not isinstance(packaged, dict) or packaged.keys() != {
        "libnode.so", "libc++_shared.so", "libaggregate_node_probe.so",
    }:
        raise ValueError("runtime loader evidence must identify all three Worker libraries")
    names = archive.namelist()
    for name, expected_hash in packaged.items():
        member = f"lib/arm64-v8a/{name}"
        if names.count(member) != 1:
            raise ValueError(f"expected exactly one runtime loader APK member: {member}")
        with archive.open(member) as stream:
            if sha256_stream(stream) != expected_hash:
                raise ValueError(f"runtime loader evidence APK member hash mismatch: {member}")

    return [
        property_item("aggregate:runtime-loader-evidence-sha256", sha256(evidence_bytes)),
        property_item(
            "aggregate:runtime-loader-evidence-scope",
            "single Worker startup observation; platform objects are not APK components",
        ),
    ]


def is_node26_static_link_inventory(inventory: object) -> bool:
    if not isinstance(inventory, dict):
        return False
    inventory_format = inventory.get("format")
    return isinstance(inventory_format, str) and inventory_format in NODE26_STATIC_LINK_INVENTORY_FORMATS


def is_spdx_expression(value: str) -> bool:
    """Check SPDX expression syntax, including grouping and LicenseRef IDs."""
    value = value.strip()
    if not value:
        return False
    tokens: list[str] = []
    offset = 0
    while offset < len(value):
        match = SPDX_EXPRESSION_TOKEN_PATTERN.match(value, offset)
        if match is None:
            return False
        token = next(item for item in match.groups() if item is not None)
        tokens.append(token)
        offset = match.end()
    if not tokens:
        return False

    def identifier_is_valid(token: str) -> bool:
        return bool(
            SPDX_LICENSE_REF_PATTERN.fullmatch(token)
            or SPDX_IDENTIFIER_PATTERN.fullmatch(token)
        ) and token not in {"AND", "OR", "WITH"}

    def parse_primary(index: int) -> int | None:
        if index >= len(tokens):
            return None
        if tokens[index] == "(":
            end = parse_or(index + 1)
            if end is None or end >= len(tokens) or tokens[end] != ")":
                return None
            return end + 1
        token = tokens[index]
        if not identifier_is_valid(token):
            return None
        index += 1
        if index < len(tokens) and tokens[index] == "WITH":
            if index + 1 >= len(tokens) or not identifier_is_valid(tokens[index + 1]):
                return None
            index += 2
        return index

    def parse_and(index: int) -> int | None:
        end = parse_primary(index)
        if end is None:
            return None
        while end < len(tokens) and tokens[end] == "AND":
            end = parse_primary(end + 1)
            if end is None:
                return None
        return end

    def parse_or(index: int) -> int | None:
        end = parse_and(index)
        if end is None:
            return None
        while end < len(tokens) and tokens[end] == "OR":
            end = parse_and(end + 1)
            if end is None:
                return None
        return end

    return parse_or(0) == len(tokens)


def elf_needed_libraries(data: bytes) -> list[str]:
    if len(data) < 16 or data[:4] != b"\x7fELF":
        raise ValueError("packaged shared library is not an ELF file")
    elf_class = data[4]
    byte_order = data[5]
    if byte_order not in (1, 2):
        raise ValueError(f"unsupported ELF byte order: {byte_order}")
    endian = "<" if byte_order == 1 else ">"
    if elf_class == 2:
        if len(data) < 64:
            raise ValueError("truncated ELF64 header")
        phoff = struct.unpack_from(endian + "Q", data, 32)[0]
        phentsize, phnum = struct.unpack_from(endian + "HH", data, 54)
        ph_format = endian + "IIQQQQQQ"
        dynamic_format = endian + "qQ"
        minimum_phentsize = struct.calcsize(ph_format)
    elif elf_class == 1:
        if len(data) < 52:
            raise ValueError("truncated ELF32 header")
        phoff = struct.unpack_from(endian + "I", data, 28)[0]
        phentsize, phnum = struct.unpack_from(endian + "HH", data, 42)
        ph_format = endian + "IIIIIIII"
        dynamic_format = endian + "iI"
        minimum_phentsize = struct.calcsize(ph_format)
    else:
        raise ValueError(f"unsupported ELF class: {elf_class}")
    if phentsize < minimum_phentsize or phoff + phentsize * phnum > len(data):
        raise ValueError("invalid ELF program header table")

    load_segments: list[tuple[int, int, int]] = []
    dynamic_segment: tuple[int, int] | None = None
    for index in range(phnum):
        entry = struct.unpack_from(ph_format, data, phoff + index * phentsize)
        if elf_class == 2:
            segment_type, _, offset, virtual_address, _, file_size, _, _ = entry
        else:
            segment_type, offset, virtual_address, _, file_size, _, _, _ = entry
        if segment_type == 1:
            load_segments.append((virtual_address, offset, file_size))
        elif segment_type == 2:
            dynamic_segment = (offset, file_size)
    if dynamic_segment is None:
        return []

    dynamic_offset, dynamic_size = dynamic_segment
    dynamic_entry_size = struct.calcsize(dynamic_format)
    if dynamic_offset + dynamic_size > len(data) or dynamic_size % dynamic_entry_size:
        raise ValueError("invalid ELF dynamic segment")
    needed_offsets: list[int] = []
    string_table_address: int | None = None
    string_table_size: int | None = None
    for offset in range(dynamic_offset, dynamic_offset + dynamic_size, dynamic_entry_size):
        tag, value = struct.unpack_from(dynamic_format, data, offset)
        if tag == 0:
            break
        if tag == 1:
            needed_offsets.append(value)
        elif tag == 5:
            string_table_address = value
        elif tag == 10:
            string_table_size = value
    if not needed_offsets:
        return []
    if string_table_address is None or string_table_size is None:
        raise ValueError("ELF DT_NEEDED entries have no complete string table metadata")

    string_table_offset: int | None = None
    for virtual_address, file_offset, file_size in load_segments:
        if virtual_address <= string_table_address < virtual_address + file_size:
            string_table_offset = file_offset + string_table_address - virtual_address
            break
    if string_table_offset is None or string_table_offset + string_table_size > len(data):
        raise ValueError("ELF dynamic string table is outside file-backed PT_LOAD data")
    string_table = data[string_table_offset : string_table_offset + string_table_size]
    needed: list[str] = []
    for name_offset in needed_offsets:
        if name_offset >= len(string_table):
            raise ValueError("ELF DT_NEEDED name offset exceeds its string table")
        terminator = string_table.find(b"\0", name_offset)
        if terminator < 0:
            raise ValueError("unterminated ELF DT_NEEDED library name")
        needed.append(string_table[name_offset:terminator].decode("utf-8"))
    return needed


def ref_for_path(path: str) -> str:
    return f"urn:aggregate:archive-entry:{sha256(path.encode('utf-8'))}"


def property_item(name: str, value: object) -> dict[str, str]:
    return {"name": name, "value": str(value)}


def file_component(path: str, data: bytes, category: str) -> dict[str, object]:
    return {
        "type": "file",
        "bom-ref": ref_for_path(path),
        "name": PurePosixPath(path).name,
        "hashes": [{"alg": "SHA-256", "content": sha256(data)}],
        "properties": [
            property_item("aggregate:archive-path", path),
            property_item("aggregate:inventory-category", category),
        ],
    }


def npm_license_entry(value: object) -> dict[str, object] | None:
    if isinstance(value, str) and value.strip():
        text = value.strip()
        if any(operator in text for operator in (" AND ", " OR ", " WITH ")):
            return {"expression": text}
        if all(char.isalnum() or char in ".-+" for char in text):
            return {"license": {"id": text}}
        return {"license": {"name": text}}
    if isinstance(value, dict):
        license_type = value.get("type")
        if not isinstance(license_type, str) or not license_type.strip():
            license_type = value.get("name")
        if isinstance(license_type, str) and license_type.strip():
            license_data: dict[str, str] = {"name": license_type.strip()}
            license_url = value.get("url")
            if isinstance(license_url, str) and license_url.strip():
                license_data["url"] = license_url.strip()
            return {"license": license_data}
    return None


def package_component(
    path: str,
    package: dict[str, object],
    data: bytes,
    license_paths: list[str],
) -> dict[str, object] | None:
    name = package.get("name")
    version = package.get("version")
    if not isinstance(name, str) or not isinstance(version, str):
        return None

    encoded_name = quote(name, safe="/")
    encoded_version = quote(version, safe=".+-")
    component: dict[str, object] = {
        "type": "library",
        "bom-ref": ref_for_path(path),
        "name": name,
        "version": version,
        "purl": f"pkg:npm/{encoded_name}@{encoded_version}",
        "properties": [
            property_item("aggregate:archive-package-json-path", path),
            property_item("aggregate:package-json-sha256", sha256(data)),
        ],
    }

    license_value = package.get("license")
    license_source = "license"
    if license_value is None and "licenses" in package:
        license_value = package.get("licenses")
        license_source = "licenses"
    if license_value is None:
        component["properties"].append(property_item("aggregate:license-metadata", "missing"))
    else:
        values = license_value if isinstance(license_value, list) else [license_value]
        license_entries = [
            entry for value in values if (entry := npm_license_entry(value)) is not None
        ]
        if license_entries:
            component["licenses"] = license_entries
            if license_source == "licenses":
                component["properties"].append(
                    property_item("aggregate:license-metadata-source", "licenses")
                )
        else:
            component["properties"].append(
                property_item("aggregate:license-metadata", json.dumps(license_value, sort_keys=True))
            )

    if license_paths:
        for license_path in sorted(license_paths):
            component["properties"].append(property_item("aggregate:license-file-path", license_path))
    else:
        component["properties"].append(property_item("aggregate:license-file", "not found beside package.json"))
    return component


def gradle_component_ref(group: str, name: str, version: str) -> str:
    namespace = quote(group, safe=".-")
    artifact = quote(name, safe=".-")
    artifact_version = quote(version, safe=".+-")
    return f"pkg:maven/{namespace}/{artifact}@{artifact_version}"


def gradle_runtime_components(
    manifest: dict[str, object], archive_names: list[str], archive: zipfile.ZipFile
) -> tuple[list[dict[str, object]], dict[str, str]]:
    if not isinstance(manifest, dict):
        raise ValueError("NodeProbe Gradle runtime manifest must be a JSON object")
    if manifest.get("format") != "aggregate-nodeprobe-gradle-runtime-v1":
        raise ValueError("unsupported NodeProbe Gradle runtime manifest format")
    configuration = manifest.get("configuration")
    if not isinstance(configuration, str) or not configuration:
        raise ValueError("Gradle runtime manifest has no configuration name")
    raw_components = manifest.get("components")
    if not isinstance(raw_components, list):
        raise ValueError("Gradle runtime manifest components must be a list")

    components: list[dict[str, object]] = []
    refs_by_coordinate: dict[str, str] = {}
    for raw in raw_components:
        if not isinstance(raw, dict):
            raise ValueError("Gradle runtime component must be an object")
        group = raw.get("group")
        name = raw.get("name")
        version = raw.get("version")
        coordinate = raw.get("coordinate")
        artifact_sha256 = raw.get("artifact_sha256")
        license_id = raw.get("license_id")
        license_asset_path = raw.get("license_asset_path")
        license_asset_sha256 = raw.get("license_asset_sha256")
        verified_dex_packages = raw.get("verified_dex_packages")
        if not all(isinstance(value, str) and value for value in (group, name, version)):
            raise ValueError("Gradle runtime component is missing Maven coordinates")
        expected_coordinate = f"{group}:{name}:{version}"
        if coordinate != expected_coordinate:
            raise ValueError(f"Gradle runtime coordinate does not match fields: {coordinate}")
        if coordinate in refs_by_coordinate:
            raise ValueError(f"duplicate Gradle runtime component: {coordinate}")
        if (
            not isinstance(artifact_sha256, str)
            or len(artifact_sha256) != 64
            or any(char not in "0123456789abcdef" for char in artifact_sha256.lower())
        ):
            raise ValueError(f"invalid source artifact SHA-256 for {coordinate}")
        if not isinstance(license_id, str) or not license_id:
            raise ValueError(f"missing license id for {coordinate}")
        if not isinstance(license_asset_path, str) or not isinstance(license_asset_sha256, str):
            raise ValueError(f"missing bundled license asset metadata for {coordinate}")
        license_path = PurePosixPath(license_asset_path.removeprefix("assets/"))
        if license_path.is_absolute() or ".." in license_path.parts:
            raise ValueError(f"unsafe license asset path for {coordinate}")
        if len(license_asset_sha256) != 64 or any(
            char not in "0123456789abcdef" for char in license_asset_sha256.lower()
        ):
            raise ValueError(f"invalid license asset SHA-256 for {coordinate}")
        if not isinstance(verified_dex_packages, list) or not all(
            isinstance(package, str) for package in verified_dex_packages
        ):
            raise ValueError(f"invalid DEX package evidence for {coordinate}")

        normalized_license_path = license_path.as_posix()
        matching_paths = [
            path
            for path in archive_names
            if path.endswith("/assets/" + normalized_license_path)
            or path == "assets/" + normalized_license_path
        ]
        if len(matching_paths) != 1:
            raise ValueError(
                f"expected one bundled license file for {coordinate}, found {len(matching_paths)}"
            )
        packaged_license_path = matching_paths[0]
        if sha256(archive.read(packaged_license_path)) != license_asset_sha256:
            raise ValueError(f"bundled license hash does not match manifest for {coordinate}")

        purl = gradle_component_ref(group, name, version)
        refs_by_coordinate[coordinate] = purl
        components.append(
            {
                "type": "library",
                "bom-ref": purl,
                "name": name,
                "group": group,
                "version": version,
                "purl": purl,
                "hashes": [{"alg": "SHA-256", "content": artifact_sha256}],
                "licenses": [{"license": {"id": license_id}}],
                "properties": [
                    property_item("aggregate:gradle-configuration", configuration),
                    property_item("aggregate:maven-coordinate", coordinate),
                    property_item("aggregate:source-artifact-sha256", artifact_sha256),
                    property_item(
                        "aggregate:artifact-representation",
                        "resolved source JAR; runtime classes merged into Android DEX",
                    ),
                    property_item(
                        "aggregate:verified-dex-packages",
                        json.dumps(sorted(verified_dex_packages)),
                    ),
                    property_item("aggregate:license-file-path", packaged_license_path),
                ],
            }
        )
    return components, refs_by_coordinate


def validate_gradle_pom_evidence(evidence: object, coordinate: str) -> dict[str, object]:
    if not isinstance(evidence, dict):
        raise ValueError(f"invalid POM evidence for {coordinate}")
    status = evidence.get("status")
    query_outcome = evidence.get("queryOutcome")
    normalized = {"status": status}
    if "queryOutcome" in evidence:
        if query_outcome not in (
            "resolved", "verification-failed", "component-unresolved", "component-not-listed",
            "artifact-unresolved", "artifact-not-listed",
        ):
            raise ValueError(f"invalid POM query outcome for {coordinate}")
        normalized["queryOutcome"] = query_outcome
    if status == "query-verification-failed" or query_outcome == "verification-failed":
        if status != "query-verification-failed" or query_outcome != "verification-failed" or (
            {"source", "sha256", "declarations", "parent"} & evidence.keys()
        ):
            raise ValueError(f"invalid POM evidence after verification failure for {coordinate}")
        return normalized
    if status in ("no-pom-found", "ambiguous-cache-pom"):
        if query_outcome == "resolved":
            raise ValueError(f"missing POM evidence for resolved query for {coordinate}")
        return normalized
    if status not in ("direct-declarations", "no-direct-declarations", "no-direct-name-or-url"):
        raise ValueError(f"invalid POM evidence status for {coordinate}")
    source = evidence.get("source")
    if source not in ("gradle-query", "single-coordinate-cache-pom"):
        raise ValueError(f"invalid POM evidence source for {coordinate}")
    if query_outcome is not None and (source == "gradle-query") != (query_outcome == "resolved"):
        raise ValueError(f"POM evidence source does not match query outcome for {coordinate}")
    digest = validate_inventory_digest(evidence.get("sha256"), f"POM for {coordinate}")
    declarations = evidence.get("declarations")
    if not isinstance(declarations, list) or bool(declarations) != (status == "direct-declarations"):
        raise ValueError(f"invalid POM license declaration list for {coordinate}")
    for row in declarations:
        if (
            not isinstance(row, dict) or not isinstance(row.get("name"), str)
            or not isinstance(row.get("url"), str) or not (row["name"] or row["url"])
        ):
            raise ValueError(f"invalid POM license declaration for {coordinate}")
    normalized.update({
        "source": source, "sha256": digest,
        "declarations": [{"name": row["name"], "url": row["url"]} for row in declarations],
    })
    if isinstance(parent := evidence.get("parent"), str) and parent:
        normalized["parent"] = parent
    return normalized


def resolved_gradle_components(
    manifest: dict[str, object], archive_hash: str,
) -> tuple[list[dict[str, object]], dict[str, str]]:
    if validate_inventory_digest(manifest.get("apkSha256"), "Gradle graph APK hash") != archive_hash:
        raise ValueError("Gradle runtime graph APK SHA-256 does not match the archive")
    configuration = manifest.get("configuration")
    if configuration not in ("debugRuntimeClasspath", "releaseRuntimeClasspath"):
        raise ValueError("invalid Gradle runtime configuration")
    rows = manifest.get("components")
    if not isinstance(rows, list) or not rows:
        raise ValueError("resolved Gradle graph requires components")

    components: list[dict[str, object]] = []
    refs: dict[str, str] = {}
    for row in rows:
        if not isinstance(row, dict):
            raise ValueError("resolved Gradle component must be an object")
        coordinate, name = row.get("coordinate"), row.get("name")
        if not isinstance(name, str) or not name or not isinstance(coordinate, str):
            raise ValueError("invalid resolved Gradle component identity")
        if coordinate in refs:
            raise ValueError(f"duplicate Gradle component: {coordinate}")
        properties = [
            property_item("aggregate:gradle-configuration", configuration),
            property_item("aggregate:artifact-representation", "resolved input, not packaged bytes"),
        ]
        component: dict[str, object] = {
            "type": "library", "name": name, "properties": properties,
        }
        if row.get("kind") == "maven":
            group, version = row.get("group"), row.get("version")
            if (
                not isinstance(group, str) or not group or not isinstance(version, str)
                or not version or coordinate != f"{group}:{name}:{version}"
            ):
                raise ValueError(f"invalid Maven coordinate: {coordinate}")
            ref = gradle_component_ref(group, name, version)
            artifacts = row.get("artifacts")
            if not isinstance(artifacts, list):
                raise ValueError(f"missing resolved artifact list for {coordinate}")
            for artifact in artifacts:
                if not isinstance(artifact, dict) or not isinstance(artifact.get("name"), str):
                    raise ValueError(f"invalid resolved artifact for {coordinate}")
                validate_inventory_digest(artifact.get("sha256"), f"source artifact for {coordinate}")
            component.update(group=group, version=version, purl=ref)
            properties.append(property_item("aggregate:resolved-source-artifacts", json.dumps(artifacts)))
            if "pomLicenseEvidence" in row:
                evidence = validate_gradle_pom_evidence(row["pomLicenseEvidence"], coordinate)
                properties.append(property_item("aggregate:pom-license-evidence", json.dumps(evidence)))
        elif row.get("kind") == "project" and coordinate == "project:" + name:
            ref = "urn:aggregate:gradle-project:" + quote(name, safe="")
            properties.append(property_item("aggregate:gradle-project", name))
        else:
            raise ValueError(f"invalid resolved Gradle component kind for {coordinate}")
        refs[coordinate] = ref
        component["bom-ref"] = ref
        components.append(component)
    return components, refs


def resolve_npm_dependency(
    package_dir: str,
    npm_root: str,
    dependency_name: str,
    package_refs: dict[str, dict[str, object]],
) -> str | None:
    current = PurePosixPath(package_dir)
    root = PurePosixPath(npm_root)
    while current == root or root in current.parents:
        candidate = (current / "node_modules" / dependency_name).as_posix()
        if candidate in package_refs:
            return candidate
        if current == root:
            break
        current = current.parent
    return None


def load_static_link_inventory(path: Path) -> dict[str, object]:
    inventory = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(inventory, dict):
        raise ValueError("static-link inventory must be a JSON object")
    inventory_format = inventory.get("format")
    if not isinstance(inventory_format, str) or inventory_format not in {
        "aggregate-node-static-link-inventory-v1",
        *NODE26_STATIC_LINK_INVENTORY_FORMATS,
    }:
        raise ValueError("unsupported static-link inventory format")
    if inventory_format in NODE26_STATIC_LINK_INVENTORY_FORMATS:
        legacy_node_26_13_1 = inventory_format == "aggregate-node26.13.1-static-link-inventory-v1"
        candidate = inventory.get("candidate")
        if not isinstance(candidate, dict):
            raise ValueError("Node 26 static-link inventory is missing candidate data")
        required_fields = [
            "nodeVersion",
            "androidAbi",
            "ndkRevision",
            "sourceArchiveSha256",
            "packagedLibnodeSha256",
            "unstrippedLibnodeSha256",
            "apkSha256",
            "linkMapSha256",
        ]
        if legacy_node_26_13_1:
            required_fields.extend(("buildScriptSha256", "buildPatchScriptSha256"))
        for field in required_fields:
            if not isinstance(candidate.get(field), str) or not candidate[field]:
                raise ValueError(f"Node 26 static-link inventory has no {field}")
        digest_fields = [
            "sourceArchiveSha256",
            "packagedLibnodeSha256",
            "unstrippedLibnodeSha256",
            "apkSha256",
            "linkMapSha256",
        ]
        if legacy_node_26_13_1:
            digest_fields.extend(("buildScriptSha256", "buildPatchScriptSha256"))
        else:
            digest_fields.extend(
                field
                for field in ("buildScriptSha256", "buildPatchScriptSha256")
                if candidate.get(field) is not None
            )
        for field in digest_fields:
            validate_inventory_digest(candidate[field], field)
        if not isinstance(candidate.get("androidApi"), int) or isinstance(candidate.get("androidApi"), bool):
            raise ValueError("Node 26 Android API level must be an integer")
        if (
            not isinstance(candidate.get("linkMapSizeBytes"), int)
            or isinstance(candidate.get("linkMapSizeBytes"), bool)
            or candidate["linkMapSizeBytes"] < 0
        ):
            raise ValueError("Node 26 link-map size must be a non-negative integer")
        if not isinstance(inventory.get("sourceComponents"), list):
            raise ValueError("Node 26 sourceComponents must be a list")
        if not isinstance(inventory.get("explicitWholeArchiveInputs"), list):
            raise ValueError("Node 26 explicitWholeArchiveInputs must be a list")
        if not isinstance(inventory.get("implicitNdkArchives"), list):
            raise ValueError("Node 26 implicitNdkArchives must be a list")
        if not isinstance(inventory.get("archiveObjectEntriesFile"), dict):
            raise ValueError("Node 26 inventory is missing its object-entry sidecar")
        sidecar = inventory["archiveObjectEntriesFile"]
        assert isinstance(sidecar, dict)
        if sidecar.get("format") != "JSON Lines; one self-describing object-source record per line":
            raise ValueError("Node 26 object-entry sidecar has an unsupported format")
        if not isinstance(inventory.get("directObjectInputs"), list):
            raise ValueError("Node 26 directObjectInputs must be a list")
        return inventory
    candidate = inventory.get("candidate")
    link_map = inventory.get("linkMap")
    if not isinstance(candidate, dict) or not isinstance(link_map, dict):
        raise ValueError("static-link inventory is missing candidate or linkMap data")
    if not isinstance(inventory.get("sourceComponents"), list):
        raise ValueError("static-link inventory sourceComponents must be a list")
    if not isinstance(candidate.get("releaseArtifacts"), dict):
        raise ValueError("static-link inventory is missing releaseArtifacts")
    if not isinstance(link_map.get("explicitArchiveInputs"), list):
        raise ValueError("static-link inventory explicitArchiveInputs must be a list")
    if not isinstance(link_map.get("implicitNdkToolchainArchives"), list):
        raise ValueError("static-link inventory implicitNdkToolchainArchives must be a list")
    return inventory


def validate_inventory_digest(value: object, field: str) -> str:
    if (not isinstance(value, str) or len(value) != 64 or
            any(char not in "0123456789abcdefABCDEF" for char in value)):
        raise ValueError(f"{field} must be a SHA-256 hex digest")
    return value.lower()


def license_candidate_fields(
    candidate: object, owner: str, evidence: object
) -> tuple[list[dict[str, object]] | None, list[dict[str, str]]]:
    if not isinstance(candidate, dict):
        raise ValueError(f"{owner} is missing its license-candidate record")
    status = candidate.get("status")
    if status == "candidate":
        expression = candidate.get("expression")
        name = candidate.get("name")
        text = candidate.get("text")
        if not isinstance(evidence, (list, dict)) or not evidence:
            raise ValueError(f"{owner} has a license candidate without evidence")
        license_properties = [
            property_item("aggregate:license-candidate-status", "candidate; legal review pending"),
        ]
        if "expression" in candidate:
            if name is not None or text is not None:
                raise ValueError(
                    f"{owner} mixes SPDX expression and named-text license candidates"
                )
            if (
                not isinstance(expression, str)
                or not is_spdx_expression(expression)
            ):
                raise ValueError(f"{owner} has an invalid SPDX candidate expression")
            license_properties.append(
                property_item("aggregate:license-candidate-expression", expression)
            )
            return [{"expression": expression}], license_properties
        if isinstance(name, str) and name.strip() and isinstance(text, str) and text.strip():
            text_digest = validate_inventory_digest(
                candidate.get("textSha256"), f"{owner} license text sha256"
            )
            if sha256(text.encode("utf-8")) != text_digest:
                raise ValueError(f"{owner} license text hash does not match its content")
            text_evidence = candidate.get("textEvidence")
            if not isinstance(text_evidence, dict):
                raise ValueError(
                    f"{owner} named-text license candidate requires source evidence"
                )
            evidence_path = text_evidence.get("path")
            evidence_digest = validate_inventory_digest(
                text_evidence.get("sha256"), f"{owner} license text evidence sha256"
            )
            evidence_rows = evidence if isinstance(evidence, list) else [evidence]
            if not any(
                isinstance(item, dict)
                and item.get("path") == evidence_path
                and item.get("sha256") == evidence_digest
                for item in evidence_rows
            ):
                raise ValueError(
                    f"{owner} named-text license evidence is not in the source evidence"
                )
            license_properties.extend([
                property_item("aggregate:license-candidate-name", name),
                property_item("aggregate:license-candidate-text-sha256", text_digest),
            ])
            return [
                {
                    "license": {
                        "name": name,
                        "text": {"contentType": "text/plain", "content": text},
                    }
                }
            ], license_properties
        raise ValueError(f"{owner} has an invalid license candidate")
    if status == "unresolved":
        reason = candidate.get("reason")
        if not isinstance(reason, str) or not reason.strip():
            raise ValueError(f"{owner} has no reason for its unresolved license")
        if any(key in candidate for key in ("expression", "name", "text")):
            raise ValueError(f"{owner} has license content marked unresolved")
        license_properties = [
            property_item("aggregate:license-candidate-status", "unresolved"),
            property_item("aggregate:license-candidate-reason", reason),
        ]
        return None, license_properties
    raise ValueError(f"{owner} has an unsupported license-candidate status")


def load_binary_license_inventory(path: Path) -> dict[str, object]:
    inventory = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(inventory, dict):
        raise ValueError("binary-license inventory must be a JSON object")
    if inventory.get("format") != "aggregate-nodeprobe-binary-license-inventory-v1":
        raise ValueError("unsupported binary-license inventory format")
    if not isinstance(inventory.get("archive"), dict):
        raise ValueError("binary-license inventory is missing its archive identity")
    if not isinstance(inventory.get("binaries"), list) or not inventory["binaries"]:
        raise ValueError("binary-license inventory must contain at least one binary")
    coverage = inventory.get("coverage", "partial")
    if not isinstance(coverage, str) or coverage not in {
        "partial",
        "all-packaged-native-libraries",
    }:
        raise ValueError("unsupported binary-license inventory coverage")
    return inventory


def safe_archive_path(value: object, field: str) -> str:
    if not isinstance(value, str) or not value or "\\" in value:
        raise ValueError(f"{field} must be a safe archive-relative path")
    parsed = PurePosixPath(value)
    if (
        parsed.is_absolute()
        or parsed.as_posix() != value
        or any(part in {"", ".", ".."} for part in parsed.parts)
    ):
        raise ValueError(f"{field} must be a safe archive-relative path")
    return value


def validate_binary_license_inventory(
    inventory: dict[str, object],
    names: list[str],
    archive: zipfile.ZipFile,
    archive_hash: str,
    archive_size: int,
    lib_prefixes: tuple[str, ...],
) -> dict[str, dict[str, object]]:
    archive_identity = inventory["archive"]
    assert isinstance(archive_identity, dict)
    expected_archive_hash = validate_inventory_digest(
        archive_identity.get("sha256"), "binary-license archive sha256"
    )
    expected_archive_size = archive_identity.get("sizeBytes")
    if expected_archive_hash != archive_hash:
        raise ValueError("archive SHA-256 does not match the binary-license inventory")
    if (
        not isinstance(expected_archive_size, int)
        or isinstance(expected_archive_size, bool)
        or expected_archive_size != archive_size
    ):
        raise ValueError("archive size does not match the binary-license inventory")

    result: dict[str, dict[str, object]] = {}
    raw_binaries = inventory["binaries"]
    assert isinstance(raw_binaries, list)
    for index, raw_mapping in enumerate(raw_binaries):
        owner = f"binary-license entry {index + 1}"
        if not isinstance(raw_mapping, dict):
            raise ValueError(f"{owner} must be a JSON object")
        packaged_path = safe_archive_path(
            raw_mapping.get("archivePath"), f"{owner} archivePath"
        )
        if (
            not packaged_path.endswith(".so")
            or not packaged_path.startswith(lib_prefixes)
        ):
            raise ValueError(f"{owner} must map a packaged native library")
        if names.count(packaged_path) != 1:
            raise ValueError(f"{owner} archive path must occur exactly once: {packaged_path}")
        if packaged_path in result:
            raise ValueError(f"duplicate binary-license mapping: {packaged_path}")

        expected_binary_hash = validate_inventory_digest(
            raw_mapping.get("sha256"), f"{owner} binary sha256"
        )
        if sha256(archive.read(packaged_path)) != expected_binary_hash:
            raise ValueError(f"packaged binary hash mismatch for {packaged_path}")

        candidate = raw_mapping.get("licenseCandidate")
        candidate_status = candidate.get("status") if isinstance(candidate, dict) else None
        raw_evidence = raw_mapping.get("evidence", [])
        if (
            not isinstance(raw_evidence, list)
            or (candidate_status == "candidate" and not raw_evidence)
        ):
            raise ValueError(f"{owner} must contain a list of packaged license evidence")
        evidence: list[dict[str, str]] = []
        evidence_paths: set[str] = set()
        for evidence_index, raw_evidence_item in enumerate(raw_evidence):
            evidence_owner = f"{owner} evidence {evidence_index + 1}"
            if not isinstance(raw_evidence_item, dict):
                raise ValueError(f"{evidence_owner} must be a JSON object")
            evidence_path = safe_archive_path(
                raw_evidence_item.get("path"), f"{evidence_owner} path"
            )
            if evidence_path in evidence_paths:
                raise ValueError(f"duplicate {evidence_owner} path: {evidence_path}")
            evidence_paths.add(evidence_path)
            if names.count(evidence_path) != 1:
                raise ValueError(
                    f"{evidence_owner} path must occur exactly once: {evidence_path}"
                )
            if not PurePosixPath(evidence_path).name.lower().startswith(
                LICENSE_FILE_PREFIXES
            ):
                raise ValueError(f"{evidence_owner} is not a license or notice asset")
            expected_evidence_hash = validate_inventory_digest(
                raw_evidence_item.get("sha256"), f"{evidence_owner} sha256"
            )
            if sha256(archive.read(evidence_path)) != expected_evidence_hash:
                raise ValueError(f"packaged license evidence hash mismatch: {evidence_path}")
            evidence.append({"path": evidence_path, "sha256": expected_evidence_hash})

        license_entries, license_properties = license_candidate_fields(
            candidate, packaged_path, evidence
        )
        provenance = raw_mapping.get("provenance")
        if not isinstance(provenance, dict):
            raise ValueError(f"{owner} is missing binary source provenance")
        source = provenance.get("source")
        transform = provenance.get("transform")
        if not isinstance(source, str) or not source.strip():
            raise ValueError(f"{owner} provenance source must be non-empty")
        if not isinstance(transform, str) or not transform.strip():
            raise ValueError(f"{owner} provenance transform must be non-empty")
        provenance_status = provenance.get("status")
        if not isinstance(provenance_status, str) or not provenance_status.strip():
            raise ValueError(f"{owner} provenance status must be non-empty")
        source_hash = validate_inventory_digest(
            provenance.get("sourceSha256"), f"{owner} source sha256"
        )
        output_hash = validate_inventory_digest(
            provenance.get("outputSha256"), f"{owner} output sha256"
        )
        if output_hash != expected_binary_hash:
            raise ValueError(f"{owner} provenance output hash does not match the packaged binary")

        mapping = dict(raw_mapping)
        mapping["archivePath"] = packaged_path
        mapping["sha256"] = expected_binary_hash
        mapping["evidence"] = evidence
        mapping["_licenseEntries"] = license_entries
        mapping["_licenseProperties"] = license_properties
        mapping["_provenanceProperties"] = [
            property_item("aggregate:binary-provenance-status", provenance_status),
            property_item("aggregate:binary-source", source),
            property_item("aggregate:binary-source-sha256", source_hash),
            property_item("aggregate:binary-transform", transform),
            property_item("aggregate:binary-output-sha256", output_hash),
        ]
        result[packaged_path] = mapping

    if inventory.get("coverage", "partial") == "all-packaged-native-libraries":
        packaged_native_paths = {
            path
            for path in names
            if path.endswith(".so") and path.startswith(lib_prefixes)
        }
        if packaged_native_paths != set(result):
            missing = sorted(packaged_native_paths - set(result))
            unexpected = sorted(set(result) - packaged_native_paths)
            raise ValueError(
                "binary-license inventory coverage does not match packaged native libraries; "
                f"unmapped={missing}, unexpected={unexpected}"
            )
    return result


def static_link_components(
    inventory: dict[str, object],
) -> tuple[list[dict[str, object]], list[dict[str, object]], list[str], dict[str, int]]:
    source_rows = inventory["sourceComponents"]
    link_map = inventory["linkMap"]
    assert isinstance(source_rows, list)
    assert isinstance(link_map, dict)

    components: list[dict[str, object]] = []
    source_refs: dict[str, str] = {}
    source_by_id: dict[str, dict[str, object]] = {}
    for raw in source_rows:
        if not isinstance(raw, dict):
            raise ValueError("static-link source component must be an object")
        component_id = raw.get("id")
        name = raw.get("name")
        version = raw.get("version")
        if not isinstance(component_id, str) or not component_id:
            raise ValueError("static-link source component requires an id")
        if component_id in source_refs:
            raise ValueError(f"duplicate static-link source component id: {component_id}")
        if not isinstance(name, str) or not name or not isinstance(version, str) or not version:
            raise ValueError(f"static-link source component {component_id} needs name and version")
        tree_id = raw.get("sourceGitTreeObjectId")
        if tree_id is not None and not isinstance(tree_id, str):
            raise ValueError(f"invalid source Git tree object ID for {component_id}")
        ref_suffix = tree_id or f"version-{sha256(version.encode('utf-8'))[:16]}"
        source_ref = f"urn:aggregate:node-static-source:{component_id}:{ref_suffix}"
        source_refs[component_id] = source_ref
        source_by_id[component_id] = raw
        properties = [
            property_item("aggregate:static-link-source-component-id", component_id),
            property_item("aggregate:source-version-evidence", json.dumps(raw.get("versionEvidence", []), sort_keys=True)),
            property_item("aggregate:source-license-evidence", json.dumps(raw.get("licenseEvidence", []), sort_keys=True)),
        ]
        source_license_candidate = raw.get("licenseCandidate")
        license_entries, license_properties = license_candidate_fields(
            source_license_candidate,
            f"static-link source component {component_id}",
            raw.get("licenseEvidence"),
        )
        properties.extend(license_properties)
        source_root = raw.get("sourceRoot")
        if isinstance(source_root, str):
            properties.append(property_item("aggregate:source-root", source_root))
        if tree_id:
            properties.append(property_item("aggregate:source-git-tree-object-id", tree_id))
        notes = raw.get("notes")
        if isinstance(notes, list):
            properties.extend(
                property_item("aggregate:source-review-note", note)
                for note in notes
                if isinstance(note, str)
            )
        source_component: dict[str, object] = {
            "type": "library",
            "bom-ref": source_ref,
            "name": name,
            "version": version,
            "properties": properties,
        }
        if license_entries is not None:
            source_component["licenses"] = license_entries
        components.append(source_component)

    explicit_archives = link_map["explicitArchiveInputs"]
    implicit_archives = link_map["implicitNdkToolchainArchives"]
    assert isinstance(explicit_archives, list)
    assert isinstance(implicit_archives, list)
    zero_retained_names_raw = link_map.get("archivesWithNoRetainedSections", [])
    zero_retained_names = (
        {name for name in zero_retained_names_raw if isinstance(name, str)}
        if isinstance(zero_retained_names_raw, list)
        else set()
    )
    archive_names: set[str] = set()
    archive_dependency_nodes: list[dict[str, object]] = []
    retained_archive_refs: list[str] = []
    retained_archive_count = 0
    explicit_member_count = 0

    for raw in explicit_archives:
        if not isinstance(raw, dict):
            raise ValueError("static-link archive input must be an object")
        name = raw.get("name")
        component_id = raw.get("sourceComponentId")
        if not isinstance(name, str) or not name.endswith(".a") or name in archive_names:
            raise ValueError(f"invalid or duplicate static-link archive input: {name!r}")
        archive_names.add(name)
        if not isinstance(component_id, str) or component_id not in source_refs:
            raise ValueError(f"static-link archive {name} references an unknown source component")
        digest = validate_inventory_digest(raw.get("sha256"), f"{name} sha256")
        member_count = raw.get("archiveMemberCount")
        retained_members = raw.get("membersWithRetainedSections")
        if (not isinstance(member_count, int) or member_count < 0 or
                not isinstance(retained_members, int) or retained_members < 0 or
                retained_members > member_count):
            raise ValueError(f"invalid member counts for static-link archive {name}")
        explicit_member_count += member_count
        source_row = source_by_id[component_id]
        source_tree = source_row.get("sourceGitTreeObjectId")
        archive_ref = f"urn:aggregate:node-static-archive:{name}:sha256:{digest}"
        properties = [
            property_item("aggregate:component-role", "static-link build archive; object code may be compiled into libnode.so"),
            property_item("aggregate:source-component-id", component_id),
            property_item("aggregate:source-component-ref", source_refs[component_id]),
            property_item("aggregate:archive-member-count", member_count),
            property_item("aggregate:members-with-retained-sections", retained_members),
            property_item("aggregate:archive-make-input", raw.get("makeInput", "")),
        ]
        archive_license_candidate = raw.get(
            "licenseCandidate", source_row.get("licenseCandidate")
        )
        archive_license_evidence = raw.get(
            "licenseEvidence", source_row.get("licenseEvidence")
        )
        license_entries, license_properties = license_candidate_fields(
            archive_license_candidate,
            f"static-link archive {name}",
            archive_license_evidence,
        )
        properties.extend(license_properties)
        if "licenseEvidence" in raw:
            properties.append(
                property_item(
                    "aggregate:archive-license-evidence",
                    json.dumps(archive_license_evidence, sort_keys=True),
                )
            )
        if isinstance(source_tree, str):
            properties.append(property_item("aggregate:source-git-tree-object-id", source_tree))
        archive_component: dict[str, object] = {
            "type": "library",
            "bom-ref": archive_ref,
            "name": name,
            "version": str(source_row["version"]),
            "hashes": [{"alg": "SHA-256", "content": digest}],
            "properties": properties,
        }
        if license_entries is not None:
            archive_component["licenses"] = license_entries
        components.append(archive_component)
        archive_dependency_nodes.append({"ref": archive_ref, "dependsOn": []})
        if retained_members > 0:
            retained_archive_count += 1
            retained_archive_refs.append(archive_ref)
        elif name not in zero_retained_names:
            raise ValueError(f"zero-retained archive {name} is missing from inventory summary")

    if link_map.get("explicitStaticArchiveCount") != len(explicit_archives):
        raise ValueError("explicit static archive count does not match its entries")
    if link_map.get("explicitArchiveMemberCount") != explicit_member_count:
        raise ValueError("explicit archive member count does not match its entries")
    if link_map.get("archivesWithRetainedSections") != retained_archive_count:
        raise ValueError("retained archive count does not match its entries")
    if not isinstance(link_map.get("retainedArchiveObjectPairs"), int):
        raise ValueError("static-link inventory is missing retained archive object-pair count")
    actual_zero_names = {
        raw["name"] for raw in explicit_archives
        if isinstance(raw, dict) and raw.get("membersWithRetainedSections") == 0
    }
    if zero_retained_names != actual_zero_names:
        raise ValueError("zero-retained archive names do not match their entries")

    for raw in implicit_archives:
        if not isinstance(raw, dict):
            raise ValueError("implicit NDK archive must be an object")
        name = raw.get("name")
        component_id = raw.get("sourceComponentId")
        if not isinstance(name, str) or not name.endswith(".a"):
            raise ValueError("implicit NDK archive requires a .a name")
        if name in archive_names:
            raise ValueError(f"duplicate static-link archive input: {name}")
        archive_names.add(name)
        if not isinstance(component_id, str) or component_id not in source_refs:
            raise ValueError(f"implicit NDK archive {name} references an unknown source component")
        digest = validate_inventory_digest(raw.get("sha256"), f"{name} sha256")
        retained_members = raw.get("members_with_retained_sections_in_link_map")
        if not isinstance(retained_members, int) or retained_members <= 0:
            raise ValueError(f"implicit NDK archive {name} has no retained member evidence")
        source_row = source_by_id[component_id]
        source_tree = source_row.get("sourceGitTreeObjectId")
        archive_ref = f"urn:aggregate:node-static-archive:{name}:sha256:{digest}"
        properties = [
            property_item("aggregate:component-role", "implicit NDK static runtime archive linked into libnode.so"),
            property_item("aggregate:source-component-id", component_id),
            property_item("aggregate:source-component-ref", source_refs[component_id]),
            property_item("aggregate:members-with-retained-sections", retained_members),
            property_item("aggregate:ndk-relative-path", raw.get("ndkRelativePath", "")),
        ]
        archive_license_candidate = source_row.get("licenseCandidate")
        license_entries, license_properties = license_candidate_fields(
            archive_license_candidate,
            f"implicit NDK archive {name}",
            source_row.get("licenseEvidence"),
        )
        properties.extend(license_properties)
        if isinstance(source_tree, str):
            properties.append(property_item("aggregate:source-git-tree-object-id", source_tree))
        archive_component: dict[str, object] = {
            "type": "library",
            "bom-ref": archive_ref,
            "name": name,
            "version": str(source_row["version"]),
            "hashes": [{"alg": "SHA-256", "content": digest}],
            "properties": properties,
        }
        if license_entries is not None:
            archive_component["licenses"] = license_entries
        components.append(archive_component)
        archive_dependency_nodes.append({"ref": archive_ref, "dependsOn": []})
        retained_archive_refs.append(archive_ref)

    return components, archive_dependency_nodes, retained_archive_refs, {
        "sourceComponents": len(source_rows),
        "explicitArchives": len(explicit_archives),
        "explicitArchiveMembers": explicit_member_count,
        "explicitRetainedArchives": retained_archive_count,
        "retainedArchiveObjectPairs": link_map["retainedArchiveObjectPairs"],
        "zeroRetainedArchives": len(zero_retained_names),
        "implicitNdkArchives": len(implicit_archives),
        "retainedArchiveEdges": len(retained_archive_refs),
    }


def node26_static_link_components(
    inventory: dict[str, object], inventory_path: Path
) -> tuple[
    list[dict[str, object]],
    list[dict[str, object]],
    list[str],
    list[str],
    dict[str, int],
]:
    """Build hash-bound Node 26 source/archive graph from the v2 inventory."""
    if not is_node26_static_link_inventory(inventory):
        raise ValueError("Node 26 static-link inventory has an unsupported format")
    candidate = inventory["candidate"]
    assert isinstance(candidate, dict)
    source_rows = inventory["sourceComponents"]
    explicit_archives = inventory["explicitWholeArchiveInputs"]
    implicit_archives = inventory["implicitNdkArchives"]
    sidecar = inventory["archiveObjectEntriesFile"]
    assert isinstance(source_rows, list)
    assert isinstance(explicit_archives, list)
    assert isinstance(implicit_archives, list)
    assert isinstance(sidecar, dict)

    relative_sidecar = sidecar.get("path")
    if not isinstance(relative_sidecar, str):
        raise ValueError("Node 26 object-entry sidecar requires a relative path")
    sidecar_relpath = PurePosixPath(relative_sidecar)
    if sidecar_relpath.is_absolute() or ".." in sidecar_relpath.parts:
        raise ValueError("Node 26 object-entry sidecar path must stay beside the inventory")
    sidecar_path = inventory_path.parent.joinpath(*sidecar_relpath.parts)
    sidecar_bytes = sidecar_path.read_bytes()
    if sha256(sidecar_bytes) != validate_inventory_digest(
        sidecar.get("sha256"), "Node 26 object-entry sidecar sha256"
    ):
        raise ValueError("Node 26 object-entry sidecar SHA-256 does not match the inventory")
    if sidecar.get("sizeBytes") != len(sidecar_bytes):
        raise ValueError("Node 26 object-entry sidecar size does not match the inventory")
    expected_entry_count = sidecar.get("entryCount")
    if not isinstance(expected_entry_count, int) or expected_entry_count < 0:
        raise ValueError("Node 26 object-entry sidecar entryCount is invalid")

    source_by_id: dict[str, dict[str, object]] = {}
    source_refs: dict[str, str] = {}
    source_archive_digest = validate_inventory_digest(
        candidate["sourceArchiveSha256"], "Node 26 source archive sha256"
    )
    ndk_revision = candidate["ndkRevision"]
    ndk_properties_digest = candidate.get("ndkSourcePropertiesSha256")
    if ndk_properties_digest is not None:
        ndk_properties_digest = validate_inventory_digest(
            ndk_properties_digest, "NDK source.properties sha256"
        )
    components: list[dict[str, object]] = []
    for raw in source_rows:
        if not isinstance(raw, dict):
            raise ValueError("Node 26 source component must be an object")
        component_id = raw.get("id")
        name = raw.get("name")
        source_root = raw.get("sourceRoot")
        evidence_rows = raw.get("licenseEvidence")
        if not isinstance(component_id, str) or not component_id:
            raise ValueError("Node 26 source component requires an id")
        if component_id in source_by_id:
            raise ValueError(f"duplicate Node 26 source component id: {component_id}")
        if not isinstance(name, str) or not name:
            raise ValueError(f"Node 26 source component {component_id} requires a name")
        if not isinstance(source_root, str):
            raise ValueError(f"Node 26 source component {component_id} requires sourceRoot")
        if not isinstance(evidence_rows, list):
            raise ValueError(f"Node 26 source component {component_id} requires licenseEvidence")
        for evidence in evidence_rows:
            if not isinstance(evidence, dict) or not isinstance(evidence.get("path"), str):
                raise ValueError(f"invalid Node 26 license evidence for {component_id}")
            validate_inventory_digest(evidence.get("sha256"), f"{component_id} license evidence sha256")
        is_ndk_source = component_id.startswith("ndk_")
        if is_ndk_source:
            source_ref = f"urn:aggregate:ndk-source:{component_id}:{ndk_revision}"
            source_properties = []
            if ndk_properties_digest is not None:
                source_properties.append(property_item(
                    "aggregate:ndk-source-properties-sha256", ndk_properties_digest
                ))
        else:
            source_ref = f"urn:aggregate:node26-source:{component_id}:{source_archive_digest}"
            source_properties = [property_item(
                "aggregate:containing-source-archive-sha256", source_archive_digest
            )]
        source_by_id[component_id] = raw
        source_refs[component_id] = source_ref
        license_entries, license_properties = license_candidate_fields(
            {
                "status": "unresolved",
                "reason": "Source and license evidence is hash-bound, but component attribution and legal review are incomplete.",
            },
            f"Node 26 source component {component_id}",
            evidence_rows,
        )
        properties = [
            property_item("aggregate:static-link-source-component-id", component_id),
            property_item("aggregate:source-root", source_root),
            *source_properties,
            property_item("aggregate:source-license-evidence", json.dumps(evidence_rows, sort_keys=True)),
            *license_properties,
        ]
        if isinstance(raw.get("linkedObjectEntryCount"), int):
            properties.append(property_item("aggregate:linked-object-entry-count", raw["linkedObjectEntryCount"]))
        if isinstance(raw.get("linkedImplicitArchiveMemberLabelCount"), int):
            properties.append(property_item("aggregate:implicit-archive-map-label-count", raw["linkedImplicitArchiveMemberLabelCount"]))
        if raw.get("spdxExpression") is None:
            properties.append(property_item("aggregate:spdx-expression", "not asserted"))
        component: dict[str, object] = {
            "type": "library",
            "bom-ref": source_ref,
            "name": name,
            "properties": properties,
        }
        if component_id == "node":
            component["version"] = candidate["nodeVersion"]
        elif is_ndk_source:
            component["version"] = ndk_revision
        if license_entries is not None:
            component["licenses"] = license_entries
        components.append(component)

    explicit_names: set[str] = set()
    archive_refs: list[str] = []
    archive_dependency_nodes: list[dict[str, object]] = []
    explicit_member_total = 0
    sidecar_rows_by_archive: dict[str, list[dict[str, object]]] = {}
    ordinals_by_archive: dict[str, set[int]] = {}
    try:
        sidecar_text = sidecar_bytes.decode("utf-8")
    except UnicodeDecodeError as error:
        raise ValueError("Node 26 object-entry sidecar is not UTF-8") from error
    for line_number, line in enumerate(sidecar_text.splitlines(), start=1):
        if not line.strip():
            raise ValueError(f"Node 26 object-entry sidecar has a blank line at {line_number}")
        try:
            row = json.loads(line)
        except json.JSONDecodeError as error:
            raise ValueError(f"invalid JSON on Node 26 object-entry line {line_number}") from error
        if not isinstance(row, dict):
            raise ValueError(f"Node 26 object-entry line {line_number} is not an object")
        archive_name = row.get("archive")
        ordinal = row.get("archiveOrdinal")
        member_name = row.get("memberName")
        object_path = row.get("objectPath")
        source_paths = row.get("sourcePaths")
        source_id = row.get("sourceComponentId")
        if not isinstance(archive_name, str) or not isinstance(ordinal, int) or ordinal < 1:
            raise ValueError(f"invalid Node 26 archive identity on object-entry line {line_number}")
        if not isinstance(member_name, str) or not isinstance(object_path, str):
            raise ValueError(f"invalid Node 26 object/member path on object-entry line {line_number}")
        if not isinstance(source_paths, list) or not source_paths or any(not isinstance(value, str) for value in source_paths):
            raise ValueError(f"Node 26 object-entry line {line_number} has no source path list")
        if not isinstance(source_id, str) or source_id not in source_refs:
            raise ValueError(f"Node 26 object-entry line {line_number} references an unknown source component")
        validate_inventory_digest(row.get("objectSha256"), f"Node 26 object hash on line {line_number}")
        validate_inventory_digest(row.get("sourceSha256"), f"Node 26 source hash on line {line_number}")
        if row.get("archiveMemberPayloadEqualsObjectBytes") is not True:
            raise ValueError(f"Node 26 archive member bytes are not verified on object-entry line {line_number}")
        member_label_rows = row.get("mapOutputSectionRowsForLabel")
        if not isinstance(member_label_rows, int) or member_label_rows < 0:
            raise ValueError(f"invalid Node 26 link-map section count on line {line_number}")
        if archive_name not in sidecar_rows_by_archive:
            sidecar_rows_by_archive[archive_name] = []
            ordinals_by_archive[archive_name] = set()
        if ordinal in ordinals_by_archive[archive_name]:
            raise ValueError(f"duplicate archive ordinal {archive_name}#{ordinal} in Node 26 sidecar")
        ordinals_by_archive[archive_name].add(ordinal)
        sidecar_rows_by_archive[archive_name].append(row)
    if len(sidecar_text.splitlines()) != expected_entry_count:
        raise ValueError("Node 26 object-entry sidecar count does not match the inventory")

    def make_archive_component(
        raw: dict[str, object],
        *,
        source_ids: list[str],
        role: str,
        member_count: int,
        mapped_label_count: int,
        map_rows: int,
        source_mapping: str,
    ) -> str:
        name = raw.get("name")
        path = raw.get("path")
        if not isinstance(name, str) or not name.endswith(".a"):
            raise ValueError("Node 26 static archive requires a .a filename")
        if name in explicit_names:
            raise ValueError(f"duplicate Node 26 static archive: {name}")
        explicit_names.add(name)
        if not isinstance(path, str) or PurePosixPath(path).is_absolute() or ".." in PurePosixPath(path).parts:
            raise ValueError(f"unsafe Node 26 archive path for {name}")
        digest = validate_inventory_digest(raw.get("sha256"), f"{name} sha256")
        if not isinstance(raw.get("sizeBytes"), int) or raw["sizeBytes"] < 0:
            raise ValueError(f"invalid Node 26 archive size for {name}")
        if not isinstance(member_count, int) or member_count < 0:
            raise ValueError(f"invalid Node 26 member count for {name}")
        if not isinstance(mapped_label_count, int) or mapped_label_count < 0 or mapped_label_count > member_count:
            raise ValueError(f"invalid Node 26 mapped member count for {name}")
        if not isinstance(map_rows, int) or map_rows < 0:
            raise ValueError(f"invalid Node 26 map row count for {name}")
        unique_source_ids = sorted(set(source_ids))
        if not unique_source_ids or any(source_id not in source_refs for source_id in unique_source_ids):
            raise ValueError(f"Node 26 archive {name} has missing or unknown source components")
        archive_ref = f"urn:aggregate:node26-static-archive:{name}:sha256:{digest}"
        license_entries, license_properties = license_candidate_fields(
            {
                "status": "unresolved",
                "reason": "Archive source licenses are not fully classified or legally reviewed.",
            },
            f"Node 26 static archive {name}",
            [source_by_id[source_id].get("licenseEvidence", []) for source_id in unique_source_ids],
        )
        properties = [
            property_item("aggregate:component-role", role),
            property_item("aggregate:archive-input-path", path),
            property_item("aggregate:archive-size-bytes", raw["sizeBytes"]),
            property_item("aggregate:archive-member-entry-count", member_count),
            property_item("aggregate:member-labels-with-linker-map-output", mapped_label_count),
            property_item("aggregate:linker-map-output-section-rows", map_rows),
            property_item("aggregate:archive-source-component-refs", json.dumps([source_refs[value] for value in unique_source_ids])),
            property_item("aggregate:archive-source-mapping", source_mapping),
            *license_properties,
        ]
        component: dict[str, object] = {
            "type": "library",
            "bom-ref": archive_ref,
            "name": name,
            "hashes": [{"alg": "SHA-256", "content": digest}],
            "properties": properties,
        }
        if license_entries is not None:
            component["licenses"] = license_entries
        components.append(component)
        archive_dependency_nodes.append(
            {"ref": archive_ref, "dependsOn": [source_refs[value] for value in unique_source_ids]}
        )
        archive_refs.append(archive_ref)
        return archive_ref

    mapped_label_count_total = 0
    for raw in explicit_archives:
        if not isinstance(raw, dict):
            raise ValueError("Node 26 explicit archive row must be an object")
        name = raw.get("name")
        member_count = raw.get("archiveMemberEntries")
        source_counts = raw.get("sourceComponentEntryCounts")
        if not isinstance(name, str) or not isinstance(member_count, int) or member_count < 0:
            raise ValueError("Node 26 explicit archive is missing its member count")
        if not isinstance(source_counts, dict) or not source_counts:
            raise ValueError(f"Node 26 explicit archive {name} has no source component counts")
        if any(
            not isinstance(source_id, str)
            or not isinstance(count, int)
            or isinstance(count, bool)
            or count < 0
            for source_id, count in source_counts.items()
        ):
            raise ValueError(f"Node 26 explicit archive {name} has invalid source component counts")
        rows = sidecar_rows_by_archive.get(name, [])
        if len(rows) != member_count:
            raise ValueError(f"Node 26 sidecar object count does not match archive {name}")
        if ordinals_by_archive.get(name) != set(range(1, member_count + 1)):
            raise ValueError(f"Node 26 sidecar ordinals do not match archive {name}")
        actual_source_counts: dict[str, int] = {}
        for row in rows:
            source_id = row["sourceComponentId"]
            actual_source_counts[source_id] = actual_source_counts.get(source_id, 0) + 1
        if actual_source_counts != source_counts:
            raise ValueError(f"Node 26 source component counts do not match archive {name}")
        if any(not isinstance(row.get("mapLabelSharedBySameNameEntries"), bool) for row in rows):
            raise ValueError(f"Node 26 map-label duplicate status is invalid in archive {name}")
        if (
            raw.get("archiveMemberNamesInOrderMatchObjectFileList") is not True
            or raw.get("allArchiveMemberPayloadsByteMatchListedObjectFiles") is not True
        ):
            raise ValueError(f"Node 26 archive member/object sequence or payload is unverified for {name}")
        unique_map_labels = {
            str(row["mapMemberLabel"])
            for row in rows
            if isinstance(row.get("mapMemberLabel"), str)
        }
        mapped_labels = {
            str(row["mapMemberLabel"])
            for row in rows
            if isinstance(row.get("mapMemberLabel"), str)
            and row.get("mapOutputSectionRowsForLabel", 0) > 0
        }
        map_rows = raw.get("linkerMapOutputSectionRows")
        if not isinstance(map_rows, int) or map_rows < 0:
            raise ValueError(f"Node 26 explicit archive {name} has invalid map row count")
        label_rows: dict[str, int] = {}
        member_names: set[str] = set()
        for row in rows:
            label = row.get("mapMemberLabel")
            member_name = row.get("memberName")
            section_count = row.get("mapOutputSectionRowsForLabel")
            assert isinstance(label, str) and isinstance(member_name, str)
            assert isinstance(section_count, int)
            member_names.add(member_name)
            previous_count = label_rows.setdefault(label, section_count)
            if previous_count != section_count:
                raise ValueError(f"Node 26 duplicate map label has inconsistent section counts in {name}")
        if raw.get("uniqueArchiveMemberNames") != len(member_names):
            raise ValueError(f"Node 26 distinct member-name count does not match archive {name}")
        if raw.get("uniqueMemberNamesWithLinkerMapOutputSections") != len(mapped_labels):
            raise ValueError(f"Node 26 mapped member-label count does not match archive {name}")
        if map_rows != sum(label_rows.values()):
            raise ValueError(f"Node 26 linker-map section rows do not match archive {name}")
        explicit_member_total += member_count
        mapped_label_count_total += len(mapped_labels)
        make_archive_component(
            raw,
            source_ids=[str(value) for value in source_counts],
            role="explicit --whole-archive input to the Node.js mobile runtime linker",
            member_count=member_count,
            mapped_label_count=len(mapped_labels),
            map_rows=map_rows,
            source_mapping=f"{len(unique_map_labels)} distinct archive-member labels; duplicate labels remain ambiguous in the map",
        )
    if set(sidecar_rows_by_archive) != {str(row["name"]) for row in explicit_archives if isinstance(row, dict)}:
        raise ValueError("Node 26 object-entry sidecar contains unknown or missing archives")
    if expected_entry_count != explicit_member_total:
        raise ValueError("Node 26 sidecar entry count does not equal explicit archive member count")

    implicit_member_total = 0
    implicit_mapped_member_count = 0
    for raw in implicit_archives:
        if not isinstance(raw, dict):
            raise ValueError("Node 26 implicit NDK archive row must be an object")
        archive_path = raw.get("path")
        if not isinstance(archive_path, str):
            raise ValueError("Node 26 implicit NDK archive requires its path")
        matching_sources: list[str] = []
        for source_id, source_row in source_by_id.items():
            source_root = source_row.get("sourceRoot")
            if not isinstance(source_root, str):
                continue
            prefix = f"NDK {ndk_revision}/"
            relative_root = source_root[len(prefix):] if source_root.startswith(prefix) else source_root
            if archive_path == relative_root or archive_path.startswith(relative_root.rstrip("/") + "/"):
                matching_sources.append(source_id)
        longest_root_matches = [
            source_id for source_id in matching_sources
            if len(str(source_by_id[source_id].get("sourceRoot", "")))
            == max(len(str(source_by_id[item].get("sourceRoot", ""))) for item in matching_sources)
        ] if matching_sources else []
        if len(longest_root_matches) != 1:
            raise ValueError(f"Node 26 implicit archive {raw.get('name')} has no unique NDK source root")
        source_id = longest_root_matches[0]
        member_count = raw.get("archiveMemberEntries")
        mapped_count = raw.get("memberNamesWithLinkerMapOutputSectionCount")
        map_rows = raw.get("linkerMapOutputSectionRowsForMappedNames")
        if not all(isinstance(value, int) and value >= 0 for value in (member_count, mapped_count, map_rows)):
            raise ValueError(f"Node 26 implicit archive {raw.get('name')} has invalid map counts")
        labels = raw.get("memberNamesWithLinkerMapOutputSections")
        if not isinstance(labels, list) or len(labels) != mapped_count:
            raise ValueError(f"Node 26 implicit archive {raw.get('name')} map-label count mismatch")
        if any(not isinstance(label, str) for label in labels) or len(set(labels)) != len(labels):
            raise ValueError(f"Node 26 implicit archive {raw.get('name')} map labels are invalid")
        implicit_member_total += member_count
        implicit_mapped_member_count += mapped_count
        make_archive_component(
            raw,
            source_ids=[source_id],
            role="implicit Android NDK static archive linked into libnode.so",
            member_count=member_count,
            mapped_label_count=mapped_count,
            map_rows=map_rows,
            source_mapping=str(raw.get("sourceObjectMapping", "NDK source-object mapping unavailable")),
        )

    direct_objects = inventory["directObjectInputs"]
    assert isinstance(direct_objects, list)
    if len(direct_objects) != 1:
        raise ValueError("Node 26 inventory must identify its direct Node snapshot object")
    direct_object = direct_objects[0]
    if not isinstance(direct_object, dict):
        raise ValueError("Node 26 direct object row must be an object")
    object_path = direct_object.get("objectPath")
    source_paths = direct_object.get("sourcePaths")
    source_id = direct_object.get("sourceComponentId")
    section_rows = direct_object.get("linkerMapSectionRows")
    if not isinstance(object_path, str) or not isinstance(source_paths, list) or any(not isinstance(value, str) for value in source_paths):
        raise ValueError("Node 26 direct object row has invalid source paths")
    if not isinstance(source_id, str) or source_id not in source_refs:
        raise ValueError("Node 26 direct object references an unknown source component")
    object_digest = validate_inventory_digest(direct_object.get("objectSha256"), "Node 26 direct object sha256")
    source_digest = validate_inventory_digest(direct_object.get("sourceSha256"), "Node 26 direct source sha256")
    if not isinstance(section_rows, int) or section_rows < 0:
        raise ValueError("Node 26 direct object linker-map count is invalid")
    direct_ref = f"urn:aggregate:node26-direct-object:node_snapshot_stub.o:sha256:{object_digest}"
    components.append({
        "type": "file",
        "bom-ref": direct_ref,
        "name": PurePosixPath(object_path).name,
        "hashes": [{"alg": "SHA-256", "content": object_digest}],
        "properties": [
            property_item("aggregate:component-role", "direct object input linked into libnode.so"),
            property_item("aggregate:object-input-path", object_path),
            property_item("aggregate:source-paths", json.dumps(source_paths)),
            property_item("aggregate:source-sha256", source_digest),
            property_item("aggregate:linker-map-section-rows", section_rows),
            property_item("aggregate:source-component-ref", source_refs[source_id]),
            property_item("aggregate:license-candidate-status", "unresolved"),
            property_item("aggregate:license-candidate-reason", "The object is attributed to Node source; full source and license closure remains incomplete."),
        ],
    })
    archive_dependency_nodes.append({"ref": direct_ref, "dependsOn": [source_refs[source_id]]})

    coverage = inventory.get("coverage")
    if not isinstance(coverage, dict):
        raise ValueError("Node 26 inventory is missing coverage totals")
    if coverage.get("explicitArchiveCount") != len(explicit_archives):
        raise ValueError("Node 26 explicit archive count does not match coverage")
    if coverage.get("explicitArchiveMemberEntries") != explicit_member_total:
        raise ValueError("Node 26 explicit archive member count does not match coverage")
    if coverage.get("explicitObjectEntryCount") != expected_entry_count:
        raise ValueError("Node 26 object-entry count does not match coverage")
    if coverage.get("sourceComponentCount") != len(source_rows):
        raise ValueError("Node 26 source component count does not match coverage")

    return components, archive_dependency_nodes, archive_refs, [direct_ref], {
        "sourceComponents": len(source_rows),
        "explicitArchives": len(explicit_archives),
        "explicitArchiveMembers": explicit_member_total,
        "explicitMappedMemberLabels": mapped_label_count_total,
        "implicitNdkArchives": len(implicit_archives),
        "implicitArchiveMembers": implicit_member_total,
        "implicitMappedMemberLabels": implicit_mapped_member_count,
        "retainedArchiveEdges": len(archive_refs),
        "directObjectInputs": len(direct_objects),
    }


def archive_member_by_suffix(names: list[str], suffix: str) -> str:
    matches = [name for name in names if name == suffix or name.endswith("/" + suffix)]
    if len(matches) != 1:
        raise ValueError(
            f"expected one packaged archive entry ending in {suffix!r}; found {len(matches)}"
        )
    return matches[0]


def validate_node26_archive_binding(
    archive: zipfile.ZipFile,
    candidate: dict[str, object],
    archive_hash: str,
    *,
    allow_repackaged: bool,
    artifact_kind: str = "apk",
) -> str:
    expected_apk_hash = validate_inventory_digest(candidate.get("apkSha256"), "Node 26 APK sha256")
    if artifact_kind not in {"apk", "aab"}:
        raise ValueError(f"unsupported Node 26 container kind: {artifact_kind}")
    same_apk = artifact_kind == "apk" and expected_apk_hash == archive_hash
    if not same_apk and not allow_repackaged:
        if artifact_kind == "aab":
            raise ValueError("AAB requires explicit Node 26 library-hash reuse")
        raise ValueError("APK SHA-256 does not match the Node 26 static-link inventory")
    abi = candidate.get("androidAbi")
    if not isinstance(abi, str) or not abi:
        raise ValueError("Node 26 static-link inventory candidate ABI is missing")
    prefix = "base/" if artifact_kind == "aab" else ""
    expected_path = f"{prefix}lib/{abi}/libnode.so"
    paths = [name for name in archive.namelist() if PurePosixPath(name).name == "libnode.so"]
    if paths != [expected_path]:
        raise ValueError(f"expected exactly one Node 26 library at {expected_path}; found {paths}")
    expected_library = validate_inventory_digest(
        candidate.get("packagedLibnodeSha256"), "Node 26 packaged libnode sha256"
    )
    if sha256(archive.read(expected_path)) != expected_library:
        raise ValueError("packaged Node 26 libnode.so SHA-256 does not match the inventory")
    return "exact-apk" if same_apk else "exact-libnode-only"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="NodeProbe APK or AAB to inventory")
    parser.add_argument("output", type=Path, help="CycloneDX JSON output path")
    parser.add_argument("--artifact-version", required=True, help="Human-readable candidate label")
    parser.add_argument("--node-version", default="unknown")
    parser.add_argument("--node-mobile-version", default="unknown")
    parser.add_argument("--ndk-version", default="unknown")
    parser.add_argument(
        "--source-git-tree",
        "--source-tree-sha256",
        dest="source_git_tree",
        default="unknown",
        help=(
            "Git tree object ID (SHA-1) for the exact Node source tree; "
            "the old option name is kept as an alias"
        ),
    )
    parser.add_argument("--upstream-commit", default="unknown")
    parser.add_argument("--recipe-commit", default="unknown")
    parser.add_argument(
        "--static-link-inventory",
        type=Path,
        help="candidate-specific JSON with Node source and linker archive evidence",
    )
    parser.add_argument(
        "--reuse-node26-static-link-by-library-hash",
        action="store_true",
        help="reuse Node 26 link evidence for an APK or AAB with the exact same libnode.so",
    )
    parser.add_argument(
        "--binary-license-inventory",
        type=Path,
        help=(
            "candidate-specific JSON binding selected packaged native-library license "
            "evidence to this exact APK/AAB, without asserting static-link closure"
        ),
    )
    parser.add_argument(
        "--gradle-runtime-manifest",
        type=Path,
        help=(
            "resolved Gradle runtime manifest JSON; use this when the archive "
            "does not embed one"
        ),
    )
    parser.add_argument(
        "--runtime-loader-evidence",
        type=Path,
        help="observational report bound to the exact candidate APK and Worker library bytes",
    )
    args = parser.parse_args()

    if args.reuse_node26_static_link_by_library_hash and args.static_link_inventory is None:
        parser.error("Node 26 library-hash reuse requires --static-link-inventory")

    archive_hash = sha256_file(args.archive)
    artifact_kind = args.archive.suffix.lower().lstrip(".")
    if artifact_kind not in {"apk", "aab"}:
        parser.error("archive must be an APK or AAB")

    static_inventory: dict[str, object] | None = None
    static_components: list[dict[str, object]] = []
    static_archive_dependency_nodes: list[dict[str, object]] = []
    static_archive_refs: list[str] = []
    static_additional_link_refs: list[str] = []
    static_inventory_stats: dict[str, int] = {}
    static_inventory_hash: str | None = None
    node26_binding: str | None = None
    binary_license_inventory: dict[str, object] | None = None
    binary_license_inventory_hash: str | None = None
    binary_license_inventory_stats: dict[str, object] = {}
    if args.static_link_inventory is not None:
        static_inventory = load_static_link_inventory(args.static_link_inventory)
        candidate = static_inventory["candidate"]
        assert isinstance(candidate, dict)
        static_inventory_hash = sha256_file(args.static_link_inventory)
        if is_node26_static_link_inventory(static_inventory):
            if artifact_kind == "aab" and not args.reuse_node26_static_link_by_library_hash:
                parser.error("AAB requires explicit Node 26 library-hash reuse")
            inventory_values = {
                "node_version": candidate.get("nodeVersion"),
                "ndk_version": candidate.get("ndkRevision"),
            }
            for argument_name, inventory_value in inventory_values.items():
                if not isinstance(inventory_value, str) or not inventory_value:
                    parser.error(f"static-link inventory has no candidate value for {argument_name}")
                supplied_value = getattr(args, argument_name)
                if supplied_value != "unknown" and supplied_value != inventory_value:
                    parser.error(f"--{argument_name.replace('_', '-')} does not match the static-link inventory")
                setattr(args, argument_name, inventory_value)
            (
                static_components,
                static_archive_dependency_nodes,
                static_archive_refs,
                static_additional_link_refs,
                static_inventory_stats,
            ) = node26_static_link_components(static_inventory, args.static_link_inventory)
        else:
            if args.reuse_node26_static_link_by_library_hash:
                parser.error("library-hash reuse is only supported for Node 26 static-link evidence")
            release_artifacts = candidate["releaseArtifacts"]
            assert isinstance(release_artifacts, dict)
            artifact_record = release_artifacts.get(artifact_kind)
            if not isinstance(artifact_record, dict):
                parser.error(f"static-link inventory has no {artifact_kind.upper()} artifact record")
            if artifact_record.get("sha256") != archive_hash:
                parser.error("archive SHA-256 does not match the static-link inventory candidate")
            if artifact_record.get("sizeBytes") != args.archive.stat().st_size:
                parser.error("archive size does not match the static-link inventory candidate")

            inventory_values = {
                "node_version": candidate.get("nodeVersion"),
                "node_mobile_version": candidate.get("nodeMobileVersion"),
                "ndk_version": candidate.get("ndkRevision"),
                "source_git_tree": candidate.get("nodeSourceGitTreeObjectId"),
                "upstream_commit": candidate.get("upstreamNodeCommit"),
                "recipe_commit": candidate.get("mobileRecipeCommit"),
            }
            for argument_name, inventory_value in inventory_values.items():
                if not isinstance(inventory_value, str) or not inventory_value:
                    parser.error(f"static-link inventory has no candidate value for {argument_name}")
                supplied_value = getattr(args, argument_name)
                if supplied_value != "unknown" and supplied_value != inventory_value:
                    parser.error(f"--{argument_name.replace('_', '-')} does not match the static-link inventory")
                setattr(args, argument_name, inventory_value)

            static_components, static_archive_dependency_nodes, static_archive_refs, static_inventory_stats = (
                static_link_components(static_inventory)
            )
    if args.binary_license_inventory is not None:
        binary_license_inventory = load_binary_license_inventory(
            args.binary_license_inventory
        )
        binary_license_inventory_hash = sha256_file(args.binary_license_inventory)

    components: list[dict[str, object]] = []
    package_components: dict[str, dict[str, object]] = {}
    package_metadata: dict[str, dict[str, object]] = {}
    native_library_refs: dict[str, str] = {}
    native_needed_libraries: dict[str, list[str]] = {}
    static_node_ref: str | None = None
    npm_root: str | None = None
    gradle_runtime_manifest: dict[str, object] | None = None
    gradle_runtime_manifest_bytes: bytes | None = None
    gradle_runtime_manifest_source: str | None = None
    gradle_runtime_refs: dict[str, str] = {}
    binary_license_mappings_by_path: dict[str, dict[str, object]] = {}
    loader_evidence_properties = []
    with zipfile.ZipFile(args.archive) as archive:
        if args.runtime_loader_evidence is not None:
            loader_evidence_properties = runtime_loader_evidence_properties(
                archive, artifact_kind, archive_hash, args.runtime_loader_evidence.read_bytes()
            )
        names = archive.namelist()
        notice_assets = packaged_notice_assets(archive, artifact_kind)
        lib_prefixes = ("lib/", "base/lib/")
        gradle_manifest_paths = [
            path
            for path in names
            if PurePosixPath(path).name == "nodejs-mobile-gradle-runtime-manifest.json"
        ]
        if len(gradle_manifest_paths) > 1:
            raise ValueError("archive contains multiple NodeProbe Gradle runtime manifests")
        if gradle_manifest_paths and args.gradle_runtime_manifest is not None:
            parser.error(
                "--gradle-runtime-manifest cannot be combined with a manifest embedded in the archive"
            )
        if gradle_manifest_paths:
            gradle_runtime_manifest_bytes = archive.read(gradle_manifest_paths[0])
            gradle_runtime_manifest = json.loads(gradle_runtime_manifest_bytes)
            gradle_runtime_manifest_source = "archive"
        elif args.gradle_runtime_manifest is not None:
            gradle_runtime_manifest_bytes = args.gradle_runtime_manifest.read_bytes()
            gradle_runtime_manifest = json.loads(gradle_runtime_manifest_bytes)
            gradle_runtime_manifest_source = "external"
        if gradle_runtime_manifest is not None:
            if not isinstance(gradle_runtime_manifest, dict):
                raise ValueError("NodeProbe Gradle runtime manifest must be a JSON object")
            if gradle_runtime_manifest.get("format") == "aggregate-android-gradle-resolved-v1":
                gradle_components, gradle_runtime_refs = resolved_gradle_components(
                    gradle_runtime_manifest, archive_hash,
                )
            else:
                gradle_components, gradle_runtime_refs = gradle_runtime_components(
                    gradle_runtime_manifest, names, archive,
                )
            components.extend(gradle_components)

        if (
            static_inventory is not None
            and static_inventory.get("format") == "aggregate-node-static-link-inventory-v1"
        ):
            candidate = static_inventory["candidate"]
            assert isinstance(candidate, dict)
            abi = candidate.get("abi")
            if not isinstance(abi, str) or not abi:
                raise ValueError("static-link inventory candidate ABI is missing")
            packaged_node_paths = [
                path for path in names if PurePosixPath(path).name == "libnode.so"
            ]
            if len(packaged_node_paths) != 1:
                raise ValueError(
                    f"expected one packaged libnode.so for candidate; found {len(packaged_node_paths)}"
                )
            node_path = archive_member_by_suffix(names, f"{abi}/libnode.so")
            if packaged_node_paths[0] != node_path:
                raise ValueError("packaged libnode.so ABI does not match the static-link inventory")
            node_hash = sha256(archive.read(node_path))
            if node_hash != candidate.get("libnodePackagedStrippedSha256"):
                raise ValueError("packaged libnode.so SHA-256 does not match the static-link inventory")

            manifest_hash = validate_inventory_digest(
                candidate.get("licenseManifestSha256"), "license manifest sha256"
            )
            manifest_path = archive_member_by_suffix(
                names, "nodejs-mobile-static-licenses/native-licenses-manifest.json"
            )
            if sha256(archive.read(manifest_path)) != manifest_hash:
                raise ValueError("packaged static license manifest hash does not match the inventory")

            for source_row in static_inventory["sourceComponents"]:
                if not isinstance(source_row, dict):
                    raise ValueError("static-link source component must be an object")
                for evidence in source_row.get("licenseEvidence", []):
                    if not isinstance(evidence, dict):
                        continue
                    if isinstance(evidence.get("packagedAsset"), str):
                        packaged_path = archive_member_by_suffix(
                            names, evidence["packagedAsset"]
                        )
                        expected_packaged_digest = validate_inventory_digest(
                            evidence.get("packagedAssetSha256", evidence.get("sha256")),
                            "packaged static license asset sha256",
                        )
                        if sha256(archive.read(packaged_path)) != expected_packaged_digest:
                            raise ValueError(
                                f"packaged static license asset hash mismatch: {packaged_path}"
                            )
                    if (
                        evidence.get("path") == "LICENSE"
                        and evidence.get("status") == "source-project license file"
                    ):
                        expected_source_license = validate_inventory_digest(
                            evidence.get("sha256"), "Node source license sha256"
                        )
                        matching_source_licenses = [
                            path for path in names
                            if PurePosixPath(path).name == "nodejs-mobile-LICENSE.txt"
                            and sha256(archive.read(path)) == expected_source_license
                        ]
                        if len(matching_source_licenses) != 1:
                            raise ValueError("packaged Node source license does not match the inventory")
            link_map = static_inventory["linkMap"]
            assert isinstance(link_map, dict)
            explicit_archives = link_map.get("explicitArchiveInputs")
            assert isinstance(explicit_archives, list)
            for archive_row in explicit_archives:
                if not isinstance(archive_row, dict):
                    raise ValueError("static-link archive input must be an object")
                for evidence in archive_row.get("licenseEvidence", []):
                    if not isinstance(evidence, dict):
                        continue
                    packaged_asset = evidence.get("packagedAsset")
                    if not isinstance(packaged_asset, str):
                        continue
                    packaged_path = archive_member_by_suffix(names, packaged_asset)
                    expected_packaged_digest = validate_inventory_digest(
                        evidence.get("packagedAssetSha256", evidence.get("sha256")),
                        "static archive license asset sha256",
                    )
                    if sha256(archive.read(packaged_path)) != expected_packaged_digest:
                        raise ValueError(
                            f"packaged static archive license asset hash mismatch: {packaged_path}"
                        )
            for notice in static_inventory.get("embeddedNdkNotices", []):
                if not isinstance(notice, dict) or not isinstance(notice.get("path"), str):
                    continue
                notice_path = notice["path"]
                if not notice_path.startswith("assets/"):
                    continue
                packaged_path = archive_member_by_suffix(names, notice_path)
                if sha256(archive.read(packaged_path)) != notice.get("sha256"):
                    raise ValueError(f"packaged NDK notice hash mismatch: {packaged_path}")

            raw_binary_mappings = static_inventory.get("binaryLicenseMappings")
            if not isinstance(raw_binary_mappings, list):
                raise ValueError("static-link inventory is missing packaged binary license mappings")
            expected_binary_paths: set[str] = set()
            for raw_mapping in raw_binary_mappings:
                if not isinstance(raw_mapping, dict):
                    raise ValueError("packaged binary license mapping must be an object")
                name = raw_mapping.get("name")
                paths = raw_mapping.get("archivePaths")
                if not isinstance(name, str) or not isinstance(paths, dict):
                    raise ValueError("packaged binary license mapping needs a name and archive paths")
                packaged_path = paths.get(artifact_kind)
                if not isinstance(packaged_path, str) or PurePosixPath(packaged_path).name != name:
                    raise ValueError(f"invalid {artifact_kind.upper()} path for packaged binary {name}")
                if packaged_path in binary_license_mappings_by_path:
                    raise ValueError(f"duplicate packaged binary license mapping: {packaged_path}")
                if packaged_path not in names:
                    raise ValueError(f"packaged binary license mapping path is absent: {packaged_path}")
                expected_digest = validate_inventory_digest(
                    raw_mapping.get("sha256"), f"{name} binary sha256"
                )
                if sha256(archive.read(packaged_path)) != expected_digest:
                    raise ValueError(f"packaged binary hash mismatch for {packaged_path}")
                candidate_record = raw_mapping.get("licenseCandidate")
                evidence = raw_mapping.get("evidence")
                license_entries, license_properties = license_candidate_fields(
                    candidate_record,
                    f"packaged binary {name}",
                    evidence,
                )
                if isinstance(candidate_record, dict) and candidate_record.get("status") == "candidate":
                    evidence_path = evidence.get("path") if isinstance(evidence, dict) else None
                    evidence_digest = validate_inventory_digest(
                        evidence.get("sha256") if isinstance(evidence, dict) else None,
                        f"{name} license evidence sha256",
                    )
                    matching_notice = [
                        notice for notice in static_inventory.get("embeddedNdkNotices", [])
                        if isinstance(notice, dict)
                        and notice.get("path") == evidence_path
                        and notice.get("sha256") == evidence_digest
                    ]
                    candidate_metadata = static_inventory.get("candidate")
                    candidate_link_map_digest = (
                        candidate_metadata.get("linkMapSha256")
                        if isinstance(candidate_metadata, dict)
                        else None
                    )
                    matching_link_map = (
                        name == "libnode.so"
                        and evidence_path == "candidate.linkMapSha256"
                        and evidence_digest == candidate_link_map_digest
                    )
                    if not matching_notice and not matching_link_map:
                        raise ValueError(f"{name} license evidence is not bound to a verified candidate source")
                mapping = dict(raw_mapping)
                mapping["_licenseEntries"] = license_entries
                mapping["_licenseProperties"] = license_properties
                binary_license_mappings_by_path[packaged_path] = mapping
                expected_binary_paths.add(packaged_path)
            actual_binary_paths = {
                path for path in names
                if path.endswith(".so") and path.startswith(lib_prefixes)
            }
            if actual_binary_paths != expected_binary_paths:
                raise ValueError(
                    "packaged native library paths do not match the binary license inventory"
                )

        if (
            static_inventory is not None
            and is_node26_static_link_inventory(static_inventory)
        ):
            candidate = static_inventory["candidate"]
            assert isinstance(candidate, dict)
            node26_binding = validate_node26_archive_binding(
                archive, candidate, archive_hash,
                allow_repackaged=args.reuse_node26_static_link_by_library_hash,
                artifact_kind=artifact_kind,
            )

        if binary_license_inventory is not None:
            external_binary_mappings = validate_binary_license_inventory(
                binary_license_inventory,
                names,
                archive,
                archive_hash,
                args.archive.stat().st_size,
                lib_prefixes,
            )
            duplicate_paths = (
                set(binary_license_mappings_by_path) & set(external_binary_mappings)
            )
            if duplicate_paths:
                raise ValueError(
                    "binary-license inventory duplicates static-link mappings: "
                    + ", ".join(sorted(duplicate_paths))
                )
            binary_license_mappings_by_path.update(external_binary_mappings)
            binary_license_inventory_stats = {
                "mappedBinaries": len(external_binary_mappings),
                "coverage": binary_license_inventory.get("coverage", "partial"),
            }

        for path in sorted(names):
            if path.endswith("/"):
                continue
            data = archive.read(path)
            basename = PurePosixPath(path).name

            if (
                basename.lower().startswith(("license", "licence", "notice", "copying", "copyright"))
                or path in {
                    "assets/a4-node26-notices/Node-v26.14.0-LICENSE.txt",
                    "assets/a4-node26-notices/NDK-r30-NOTICE.txt",
                    "assets/a4-node26-notices/NDK-r30-LLVM-NOTICE.txt",
                }
            ):
                components.append(file_component(path, data, "license-or-notice"))

            if path.endswith(".so") and path.startswith(lib_prefixes):
                name = basename
                needed_libraries = elf_needed_libraries(data)
                native_ref = ref_for_path(path)
                native_library_refs[path] = native_ref
                native_needed_libraries[path] = needed_libraries
                component: dict[str, object] = {
                    "type": "library",
                    "bom-ref": native_ref,
                    "name": name,
                    "hashes": [{"alg": "SHA-256", "content": sha256(data)}],
                    "properties": [
                        property_item("aggregate:archive-path", path),
                        *[
                            property_item("aggregate:needed-library", needed)
                            for needed in needed_libraries
                        ],
                    ],
                }
                binary_license_mapping = binary_license_mappings_by_path.get(path)
                if binary_license_mapping is not None:
                    component["properties"].extend(
                        binary_license_mapping["_licenseProperties"]
                    )
                    component["properties"].extend(
                        binary_license_mapping.get("_provenanceProperties", [])
                    )
                    component["properties"].append(
                        property_item(
                            "aggregate:license-evidence",
                            json.dumps(binary_license_mapping.get("evidence", {}), sort_keys=True),
                        )
                    )
                    license_entries = binary_license_mapping["_licenseEntries"]
                    if license_entries is not None:
                        component["licenses"] = license_entries
                if name == "libnode.so":
                    component["name"] = "Node.js mobile runtime"
                    component["version"] = args.node_version
                    component["purl"] = f"pkg:generic/nodejs-mobile@{quote(args.node_version, safe='.+-')}"
                    component["properties"].append(property_item("aggregate:node-mobile-version", args.node_mobile_version))
                elif name == "libc++_shared.so":
                    component["name"] = "Android NDK libc++ shared runtime"
                    component["version"] = args.ndk_version
                    component["purl"] = f"pkg:generic/android-ndk-libcxx@{quote(args.ndk_version, safe='.+-')}"
                elif name == "libaggregate_node_probe.so":
                    component["name"] = "Aggregate NodeProbe JNI bridge"
                components.append(component)

            if path.endswith(".node") or path.endswith(".tgz"):
                components.append(file_component(path, data, "packaged-test-fixture"))

            path_parts = path.split("/")
            is_package_manifest = path.endswith("/package.json") and (
                "node_modules" in path_parts
                or path.endswith(("/a4-npm-cli/package.json", "/a4-json5/package.json"))
            )
            if is_package_manifest:
                try:
                    package = json.loads(data)
                except (UnicodeDecodeError, json.JSONDecodeError):
                    continue
                package_dir = path.rsplit("/", 1)[0]
                direct_license_paths = [
                    candidate
                    for candidate in names
                    if candidate.startswith(package_dir + "/")
                    and "/" not in candidate[len(package_dir) + 1 :]
                    and PurePosixPath(candidate).name.lower().startswith(LICENSE_FILE_PREFIXES)
                ]
                component = package_component(path, package, data, direct_license_paths)
                if component is not None:
                    components.append(component)
                    package_components[package_dir] = component
                    package_metadata[package_dir] = package
                    if path.endswith("/a4-npm-cli/package.json"):
                        npm_root = package_dir

            if path.endswith(("-manifest.json", "-package-lock.json")) or basename == "a4-ncm-package.json":
                components.append(file_component(path, data, "packaged-manifest-or-lock"))

    if static_inventory is not None:
        candidate = static_inventory["candidate"]
        assert isinstance(candidate, dict)
        abi = candidate.get("abi", candidate.get("androidAbi"))
        if not isinstance(abi, str) or not abi:
            raise ValueError("static-link inventory candidate ABI is missing")
        node_paths = [
            path for path in native_library_refs
            if path.endswith(f"/{abi}/libnode.so")
        ]
        if len(node_paths) != 1:
            raise ValueError(f"expected one packaged libnode.so for {abi}; found {len(node_paths)}")
        static_node_ref = native_library_refs[node_paths[0]]
        components.extend(static_components)

    npm_dependencies: list[dict[str, object]] = []
    resolved_npm_edges = 0
    unresolved_npm_edges: list[tuple[str, str, object]] = []
    optional_peer_dependencies_not_packaged: list[tuple[str, str, object]] = []
    if npm_root is not None:
        for package_dir in sorted(package_components):
            if package_dir != npm_root and not package_dir.startswith(npm_root + "/node_modules/"):
                continue
            manifest = package_metadata[package_dir]
            declared: dict[str, object] = {}
            for field in ("dependencies", "optionalDependencies"):
                values = manifest.get(field)
                if isinstance(values, dict):
                    declared.update(values)
            regular_dependency_names = set(declared)
            peer_dependencies = manifest.get("peerDependencies")
            peer_dependency_names = set(peer_dependencies) if isinstance(peer_dependencies, dict) else set()
            if isinstance(peer_dependencies, dict):
                declared.update(peer_dependencies)
            peer_metadata = manifest.get("peerDependenciesMeta")
            targets: set[str] = set()
            for dependency_name, version_range in sorted(declared.items()):
                target = resolve_npm_dependency(
                    package_dir, npm_root, dependency_name, package_components
                )
                if target is None:
                    peer_details = peer_metadata.get(dependency_name) if isinstance(peer_metadata, dict) else None
                    is_optional_peer = (
                        dependency_name in peer_dependency_names
                        and dependency_name not in regular_dependency_names
                        and isinstance(peer_details, dict)
                        and peer_details.get("optional") is True
                    )
                    if is_optional_peer:
                        optional_peer_dependencies_not_packaged.append(
                            (package_dir, dependency_name, version_range)
                        )
                        continue
                    unresolved_npm_edges.append((package_dir, dependency_name, version_range))
                    continue
                targets.add(str(package_components[target]["bom-ref"]))
                resolved_npm_edges += 1
            npm_dependencies.append(
                {
                    "ref": package_components[package_dir]["bom-ref"],
                    "dependsOn": sorted(targets),
                }
            )

    native_dependencies: list[dict[str, object]] = []
    native_packaged_edges = 0
    native_unbundled_edges: list[tuple[str, str]] = []
    for path, needed_libraries in sorted(native_needed_libraries.items()):
        abi_directory = path.rsplit("/", 1)[0]
        targets: set[str] = set()
        for needed in needed_libraries:
            target_path = f"{abi_directory}/{needed}"
            target_ref = native_library_refs.get(target_path)
            if target_ref is None:
                native_unbundled_edges.append((path, needed))
                continue
            targets.add(target_ref)
            native_packaged_edges += 1
        native_dependencies.append(
            {
                "ref": native_library_refs[path],
                "dependsOn": sorted(targets),
            }
        )

    if static_inventory is not None:
        assert static_node_ref is not None
        for dependency in native_dependencies:
            if dependency["ref"] == static_node_ref:
                dependency["dependsOn"] = sorted(
                    set(dependency["dependsOn"])
                    | set(static_archive_refs)
                    | set(static_additional_link_refs)
                )
                break
        else:
            raise ValueError("packaged libnode.so has no native dependency node")
        native_dependencies.extend(static_archive_dependency_nodes)

    # The exact archive digest gives every archive-level component a stable anchor.
    artifact_ref = f"urn:aggregate:nodeprobe-{artifact_kind}:{archive_hash}"
    gradle_dependency_map: dict[str, set[str]] = {
        ref: set() for ref in gradle_runtime_refs.values()
    }
    if gradle_runtime_manifest is not None:
        raw_dependencies = gradle_runtime_manifest.get("dependencies")
        if not isinstance(raw_dependencies, list):
            raise ValueError("Gradle runtime manifest dependencies must be a list")
        for raw_dependency in raw_dependencies:
            if not isinstance(raw_dependency, dict):
                raise ValueError("Gradle runtime dependency must be an object")
            source = raw_dependency.get("from")
            target = raw_dependency.get("to")
            if not isinstance(source, str) or not isinstance(target, str):
                raise ValueError("Gradle runtime dependency requires from/to coordinates")
            source_ref = artifact_ref if source == "application" else gradle_runtime_refs.get(source)
            target_ref = gradle_runtime_refs.get(target)
            if source_ref is None or target_ref is None:
                raise ValueError(f"Gradle runtime dependency references an unknown component: {raw_dependency}")
            constraint = raw_dependency.get("constraint", False)
            if not isinstance(constraint, bool):
                raise ValueError("Gradle constraint flag must be boolean")
            if not constraint:
                gradle_dependency_map.setdefault(source_ref, set()).add(target_ref)
    gradle_dependencies = [
        {"ref": ref, "dependsOn": sorted(targets)}
        for ref, targets in sorted(gradle_dependency_map.items())
    ]

    gradle_configuration = (
        gradle_runtime_manifest.get("configuration", "")
        if gradle_runtime_manifest is not None
        else ""
    )
    gradle_edge_count = sum(len(item["dependsOn"]) for item in gradle_dependencies)
    if static_inventory is None:
        scope_limit = (
            "static libnode link closure is not included; platform-provided dynamic libraries are named but not versioned; npm version-range satisfaction is not verified by this generator"
        )
    else:
        scope_limit = (
            "candidate-specific static archives and direct linker edges are included; source and license evidence is not legal approval; platform-provided dynamic libraries are named but not versioned; npm version-range satisfaction is not verified by this generator"
        )
    if node26_binding == "exact-libnode-only":
        scope_limit += (
            "; Node 26 static-link evidence is reused only for byte-identical libnode.so; "
            "other container contents do not inherit candidate license or provenance"
        )
    if binary_license_inventory is not None:
        if binary_license_inventory_stats["coverage"] == "all-packaged-native-libraries":
            scope_limit += (
                "; license/provenance status records cover all "
                f"{binary_license_inventory_stats['mappedBinaries']} packaged native libraries, "
                "but unresolved rows remain and this does not establish full static-link closure or legal approval"
            )
        else:
            scope_limit += (
                "; binary license/provenance evidence is limited to "
                f"{binary_license_inventory_stats['mappedBinaries']} explicitly mapped packaged "
                "native libraries and does not establish full static-link closure or legal approval"
            )
    if gradle_runtime_manifest is not None:
        scope_limit += "; Android Gradle runtime graph is limited to the supplied resolved configuration manifest"
        if gradle_runtime_manifest.get("format") == "aggregate-android-gradle-resolved-v1":
            scope_limit += (
                "; Gradle artifacts represent resolved inputs, not packaged bytes or license approval; "
                "resolution constraints are retained only in the graph input"
            )
    metadata_properties = [
        *loader_evidence_properties,
        property_item("aggregate:artifact-kind", artifact_kind),
        property_item("aggregate:artifact-sha256", archive_hash),
        property_item("aggregate:node-version", args.node_version),
        property_item("aggregate:node-mobile-version", args.node_mobile_version),
        property_item("aggregate:ndk-version", args.ndk_version),
        property_item("aggregate:node-source-git-tree", args.source_git_tree),
        property_item("aggregate:node-upstream-commit", args.upstream_commit),
        property_item("aggregate:mobile-recipe-commit", args.recipe_commit),
        property_item("aggregate:npm-dependency-edges-resolved", resolved_npm_edges),
        property_item("aggregate:npm-dependency-edges-unresolved", len(unresolved_npm_edges)),
        property_item(
            "aggregate:npm-optional-peer-dependencies-not-packaged",
            len(optional_peer_dependencies_not_packaged),
        ),
        property_item("aggregate:native-packaged-dynamic-edges", native_packaged_edges),
        property_item("aggregate:native-unbundled-dynamic-edges", len(native_unbundled_edges)),
        property_item(
            "aggregate:native-unbundled-needed-libraries",
            json.dumps(sorted({name for _, name in native_unbundled_edges})),
        ),
        property_item(
            "aggregate:scope-limit",
            scope_limit,
        ),
    ]
    if static_inventory is not None:
        if is_node26_static_link_inventory(static_inventory):
            sidecar = static_inventory["archiveObjectEntriesFile"]
            assert isinstance(sidecar, dict)
            candidate = static_inventory["candidate"]
            assert isinstance(candidate, dict)
            metadata_properties.extend(
                [
                    property_item("aggregate:static-link-inventory-format", static_inventory["format"]),
                    property_item("aggregate:static-link-inventory-sha256", static_inventory_hash or "unknown"),
                    property_item("aggregate:static-link-binding", node26_binding or "unknown"),
                    property_item("aggregate:static-link-source-apk-sha256", candidate.get("apkSha256", "unknown")),
                    property_item("aggregate:static-link-object-entries-sha256", sidecar.get("sha256", "unknown")),
                    property_item("aggregate:static-link-source-archive-sha256", candidate.get("sourceArchiveSha256", "unknown")),
                    property_item("aggregate:static-link-unstripped-libnode-sha256", candidate.get("unstrippedLibnodeSha256", "unknown")),
                    property_item("aggregate:static-link-map-sha256", candidate.get("linkMapSha256", "unknown")),
                    property_item("aggregate:static-link-map-size-bytes", candidate.get("linkMapSizeBytes", "unknown")),
                    property_item("aggregate:static-link-build-script-sha256", candidate.get("buildScriptSha256") or "not captured"),
                    property_item("aggregate:static-link-build-patch-script-sha256", candidate.get("buildPatchScriptSha256") or "not captured"),
                    property_item("aggregate:static-link-android-abi", candidate.get("androidAbi", "unknown")),
                    property_item("aggregate:static-link-android-api", candidate.get("androidApi", "unknown")),
                    property_item("aggregate:static-link-source-components", static_inventory_stats["sourceComponents"]),
                    property_item("aggregate:static-link-explicit-archives", static_inventory_stats["explicitArchives"]),
                    property_item("aggregate:static-link-explicit-archive-members", static_inventory_stats["explicitArchiveMembers"]),
                    property_item("aggregate:static-link-explicit-mapped-member-labels", static_inventory_stats["explicitMappedMemberLabels"]),
                    property_item("aggregate:static-link-implicit-ndk-archives", static_inventory_stats["implicitNdkArchives"]),
                    property_item("aggregate:static-link-implicit-archive-members", static_inventory_stats["implicitArchiveMembers"]),
                    property_item("aggregate:static-link-implicit-mapped-member-labels", static_inventory_stats["implicitMappedMemberLabels"]),
                    property_item("aggregate:static-link-libnode-archive-edges", static_inventory_stats["retainedArchiveEdges"]),
                    property_item("aggregate:static-link-direct-object-inputs", static_inventory_stats["directObjectInputs"]),
                    property_item("aggregate:static-link-license-status", "unresolved; no legal review performed"),
                ]
            )
        else:
            metadata_properties.extend(
                [
                    property_item("aggregate:static-link-inventory-format", static_inventory["format"]),
                    property_item("aggregate:static-link-source-components", static_inventory_stats["sourceComponents"]),
                    property_item("aggregate:static-link-explicit-archives", static_inventory_stats["explicitArchives"]),
                    property_item("aggregate:static-link-explicit-archive-members", static_inventory_stats["explicitArchiveMembers"]),
                    property_item("aggregate:static-link-retained-archives", static_inventory_stats["explicitRetainedArchives"]),
                    property_item("aggregate:static-link-retained-archive-object-pairs", static_inventory_stats["retainedArchiveObjectPairs"]),
                    property_item("aggregate:static-link-zero-retained-archives", static_inventory_stats["zeroRetainedArchives"]),
                    property_item("aggregate:static-link-implicit-ndk-archives", static_inventory_stats["implicitNdkArchives"]),
                    property_item("aggregate:static-link-libnode-archive-edges", static_inventory_stats["retainedArchiveEdges"]),
                ]
            )
    if binary_license_inventory is not None:
        metadata_properties.extend(
            [
                property_item(
                    "aggregate:binary-license-inventory-format",
                    binary_license_inventory["format"],
                ),
                property_item(
                    "aggregate:binary-license-inventory-sha256",
                    binary_license_inventory_hash or "unknown",
                ),
                property_item(
                    "aggregate:binary-license-inventory-mapped-binaries",
                    binary_license_inventory_stats["mappedBinaries"],
                ),
                property_item(
                    "aggregate:binary-license-inventory-coverage",
                    binary_license_inventory_stats["coverage"],
                ),
            ]
        )
    if notice_assets:
        metadata_properties.append(
            property_item("aggregate:packaged-third-party-notice-sha256", json.dumps(notice_assets))
        )
    if gradle_runtime_manifest is None:
        metadata_properties.append(
            property_item("aggregate:android-gradle-runtime-graph", "not provided")
        )
    else:
        metadata_properties.extend(
            [
                property_item("aggregate:gradle-runtime-configuration", gradle_configuration),
                property_item("aggregate:gradle-runtime-components", len(gradle_runtime_refs)),
                property_item("aggregate:gradle-runtime-edges", gradle_edge_count),
                property_item("aggregate:android-gradle-runtime-graph", "resolved manifest included"),
                property_item(
                    "aggregate:android-gradle-runtime-manifest-source",
                    gradle_runtime_manifest_source or "unknown",
                ),
                property_item(
                    "aggregate:android-gradle-runtime-manifest-sha256",
                    sha256(gradle_runtime_manifest_bytes or b""),
                ),
            ]
        )
    bom = {
        "bomFormat": "CycloneDX",
        "specVersion": "1.6",
        "serialNumber": f"urn:uuid:{uuid.uuid5(uuid.NAMESPACE_URL, archive_hash)}",
        "version": 1,
        "metadata": {
            "component": {
                "type": "application",
                "bom-ref": artifact_ref,
                "name": "Aggregate Android NodeProbe (experimental)",
                "version": args.artifact_version,
                "hashes": [{"alg": "SHA-256", "content": archive_hash}],
                "properties": metadata_properties,
            }
        },
        "components": sorted(components, key=lambda item: (str(item.get("name", "")), str(item.get("bom-ref", "")))),
        "compositions": [{"aggregate": "incomplete"}],
    }
    dependencies = npm_dependencies + native_dependencies + gradle_dependencies
    if dependencies:
        bom["dependencies"] = sorted(dependencies, key=lambda item: str(item.get("ref", "")))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(bom, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(components)} components for {args.archive} ({archive_hash})")
    print(
        f"Resolved {resolved_npm_edges} npm dependency edges; "
        f"{len(unresolved_npm_edges)} required declared edges were unresolved; "
        f"{len(optional_peer_dependencies_not_packaged)} optional peer dependencies are not packaged"
    )
    print(
        f"Recorded {native_packaged_edges} packaged native dynamic edges; "
        f"{len(native_unbundled_edges)} Android/platform dynamic requirements are unbundled"
    )
    print(
        "Composition: incomplete (platform-library versions and legal approval "
        "are not included)"
    )
    if static_inventory is not None:
        print(
            f"Recorded {static_inventory_stats['sourceComponents']} static source components, "
            f"{static_inventory_stats['explicitArchives']} explicit archives, "
            f"{static_inventory_stats['implicitNdkArchives']} implicit NDK archives, and "
            f"{static_inventory_stats['retainedArchiveEdges']} direct libnode archive edges"
        )
    if binary_license_inventory is not None:
        print(
            "Recorded binary license/provenance evidence for "
            f"{binary_license_inventory_stats['mappedBinaries']} packaged native libraries"
        )
    if gradle_runtime_manifest is not None:
        print(
            f"Recorded {len(gradle_runtime_refs)} Gradle runtime components and "
            f"{gradle_edge_count} runtime dependency edges for {gradle_configuration}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
