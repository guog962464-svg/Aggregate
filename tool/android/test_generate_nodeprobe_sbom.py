import hashlib
import importlib.util
from io import BytesIO
import json
import tempfile
import unittest
import zipfile
from pathlib import Path


MODULE_PATH = Path(__file__).with_name("generate_nodeprobe_sbom.py")
SPEC = importlib.util.spec_from_file_location("generate_nodeprobe_sbom", MODULE_PATH)
assert SPEC is not None and SPEC.loader is not None
GENERATOR = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(GENERATOR)


class PackagedNoticeAssetTest(unittest.TestCase):
    def test_records_actual_apk_and_aab_notice_paths_and_hashes(self):
        for artifact_kind, prefix in (("apk", ""), ("aab", "base/")):
            with self.subTest(artifact_kind=artifact_kind):
                path = prefix + "assets/third-party-notices/fixture/licenses.txt"
                fixture = BytesIO()
                with zipfile.ZipFile(fixture, "w") as archive:
                    archive.writestr(path, b"fixture notice")
                    archive.writestr(prefix + "assets/flutter_assets/NOTICES.Z", b"outside scope")
                with zipfile.ZipFile(fixture) as archive:
                    self.assertEqual(
                        GENERATOR.packaged_notice_assets(archive, artifact_kind),
                        {path: hashlib.sha256(b"fixture notice").hexdigest()},
                    )

    def test_rejects_ambiguous_zip_entries(self):
        fixture = BytesIO()
        path = "assets/third-party-notices/fixture/licenses.txt"
        with zipfile.ZipFile(fixture, "w") as archive:
            archive.writestr(path, b"first")
            with self.assertWarns(UserWarning):
                archive.writestr(path, b"second")
        with zipfile.ZipFile(fixture) as archive:
            with self.assertRaisesRegex(ValueError, "duplicate packaged notice"):
                GENERATOR.packaged_notice_assets(archive, "apk")


class RuntimeLoaderEvidenceTest(unittest.TestCase):
    def test_exact_apk_and_all_three_libraries_are_required(self):
        fixture = BytesIO()
        libraries = ("libnode.so", "libc++_shared.so", "libaggregate_node_probe.so")
        with zipfile.ZipFile(fixture, "w") as archive:
            for library in libraries:
                archive.writestr(f"lib/arm64-v8a/{library}", library.encode())
        apk_hash = hashlib.sha256(fixture.getvalue()).hexdigest()
        packaged = {library: hashlib.sha256(library.encode()).hexdigest() for library in libraries}
        evidence = {"candidateApkSha256": apk_hash, "packagedObjects": packaged}
        with zipfile.ZipFile(fixture) as archive:
            evidence_bytes = json.dumps(evidence).encode()
            properties = GENERATOR.runtime_loader_evidence_properties(
                archive, "apk", apk_hash, evidence_bytes
            )
            self.assertEqual(len(properties), 2)
            self.assertEqual(properties[0]["value"], hashlib.sha256(evidence_bytes).hexdigest())
            for kind, digest in (("aab", apk_hash), ("apk", "0" * 64)):
                with self.subTest(kind=kind, digest=digest):
                    with self.assertRaisesRegex(ValueError, "exact candidate APK"):
                        GENERATOR.runtime_loader_evidence_properties(
                            archive, kind, digest, evidence_bytes
                        )
            packaged["libnode.so"] = "0" * 64
            with self.assertRaisesRegex(ValueError, "member hash mismatch"):
                GENERATOR.runtime_loader_evidence_properties(
                    archive, "apk", apk_hash, json.dumps(evidence).encode()
                )


class SpdxExpressionSyntaxTest(unittest.TestCase):
    def test_accepts_grouped_composite_license_candidate(self) -> None:
        expression = (
            "Apache-2.0 AND (Apache-2.0 WITH LLVM-exception) AND "
            "(BSD-2-Clause OR CC0-1.0) AND BSD-3-Clause AND "
            "(BSD-3-Clause AND LicenseRef-V8-fdlibm-Sun) AND "
            "LicenseRef-SQLite-public-domain-dedication AND MIT AND "
            "(MIT AND BSD-2-Clause AND ISC) AND (NCSA OR MIT) AND "
            "Unicode-3.0 AND Zlib"
        )
        self.assertTrue(GENERATOR.is_spdx_expression(expression))

    def test_accepts_with_custom_document_reference(self) -> None:
        self.assertTrue(
            GENERATOR.is_spdx_expression(
                "GPL-2.0-only WITH Autoconf-exception-3.0 OR "
                "DocumentRef-third-party:LicenseRef-custom"
            )
        )

    def test_accepts_and_precedence_over_or(self) -> None:
        self.assertTrue(
            GENERATOR.is_spdx_expression("MIT OR Apache-2.0 AND BSD-3-Clause")
        )

    def test_rejects_incomplete_or_unbalanced_expressions(self) -> None:
        for expression in (
            "",
            "MIT AND",
            "MIT OR (BSD-3-Clause",
            "(MIT) WITH LLVM-exception",
            "MIT && BSD-3-Clause",
        ):
            with self.subTest(expression=expression):
                self.assertFalse(GENERATOR.is_spdx_expression(expression))


class BinaryLicenseInventoryTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp_dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp_dir.cleanup)
        self.root = Path(self.temp_dir.name)
        self.archive_path = self.root / "candidate.apk"
        self.binary_path = "lib/arm64-v8a/libc++_shared.so"
        self.evidence_path = "assets/NOTICE-NDK-toolchain"
        self.binary = b"candidate native library"
        self.evidence = b"libc++ is dual licensed under NCSA OR MIT"
        with zipfile.ZipFile(self.archive_path, "w") as archive:
            archive.writestr(self.binary_path, self.binary)
            archive.writestr(self.evidence_path, self.evidence)
        self.archive_hash = GENERATOR.sha256_file(self.archive_path)
        self.inventory = {
            "format": "aggregate-nodeprobe-binary-license-inventory-v1",
            "archive": {
                "sha256": self.archive_hash,
                "sizeBytes": self.archive_path.stat().st_size,
            },
            "binaries": [
                {
                    "archivePath": self.binary_path,
                    "sha256": GENERATOR.sha256(self.binary),
                    "licenseCandidate": {
                        "status": "candidate",
                        "expression": "NCSA OR MIT",
                    },
                    "evidence": [
                        {
                            "path": self.evidence_path,
                            "sha256": GENERATOR.sha256(self.evidence),
                        }
                    ],
                    "provenance": {
                        "status": "reproduced-transform",
                        "source": "NDK arm64 sysroot libc++_shared.so",
                        "sourceSha256": "a" * 64,
                        "transform": "llvm-strip --strip-unneeded",
                        "outputSha256": GENERATOR.sha256(self.binary),
                    },
                }
            ],
        }

    def validate(
        self,
        inventory: dict[str, object] | None = None,
        names: list[str] | None = None,
    ):
        with zipfile.ZipFile(self.archive_path) as archive:
            return GENERATOR.validate_binary_license_inventory(
                inventory if inventory is not None else self.inventory,
                names if names is not None else archive.namelist(),
                archive,
                self.archive_hash,
                self.archive_path.stat().st_size,
                ("lib/", "base/lib/"),
            )

    def test_binds_license_candidate_to_archive_binary_and_notice(self) -> None:
        mappings = self.validate()
        mapping = mappings[self.binary_path]
        self.assertEqual(mapping["_licenseEntries"], [{"expression": "NCSA OR MIT"}])
        self.assertIn(
            {
                "name": "aggregate:license-candidate-status",
                "value": "candidate; legal review pending",
            },
            mapping["_licenseProperties"],
        )
        self.assertEqual(
            mapping["evidence"],
            [{"path": self.evidence_path, "sha256": GENERATOR.sha256(self.evidence)}],
        )

    def test_rejects_wrong_archive_identity(self) -> None:
        inventory = dict(self.inventory)
        inventory["archive"] = {
            "sha256": "0" * 64,
            "sizeBytes": self.archive_path.stat().st_size,
        }
        with self.assertRaisesRegex(ValueError, "archive SHA-256"):
            self.validate(inventory)

    def test_rejects_wrong_packaged_binary_hash(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["binaries"][0]["sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "packaged binary hash"):
            self.validate(inventory)

    def test_rejects_wrong_embedded_notice_hash(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["binaries"][0]["evidence"][0]["sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "license evidence hash"):
            self.validate(inventory)

    def test_rejects_unsafe_archive_paths_and_duplicate_mappings(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["binaries"][0]["archivePath"] = "lib/../lib/arm64-v8a/libc++_shared.so"
        with self.assertRaisesRegex(ValueError, "safe archive-relative path"):
            self.validate(inventory)

        inventory = json.loads(json.dumps(self.inventory))
        inventory["binaries"].append(dict(inventory["binaries"][0]))
        with self.assertRaisesRegex(ValueError, "duplicate binary-license mapping"):
            self.validate(inventory)

    def test_rejects_provenance_output_that_does_not_match_binary(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["binaries"][0]["provenance"]["outputSha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "output hash"):
            self.validate(inventory)

    def test_accepts_unresolved_license_without_evidence(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        mapping = inventory["binaries"][0]
        mapping["licenseCandidate"] = {
            "status": "unresolved",
            "reason": "Static-link and applicable grant evidence are incomplete.",
        }
        mapping.pop("evidence")
        mapping["provenance"]["status"] = "source-identified-build-unverified"

        result = self.validate(inventory)[self.binary_path]

        self.assertEqual(result["_licenseEntries"], None)
        self.assertEqual(result["evidence"], [])
        self.assertIn(
            {
                "name": "aggregate:license-candidate-status",
                "value": "unresolved",
            },
            result["_licenseProperties"],
        )
        self.assertIn(
            {
                "name": "aggregate:binary-provenance-status",
                "value": "source-identified-build-unverified",
            },
            result["_provenanceProperties"],
        )

    def test_candidate_license_still_requires_packaged_evidence(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["binaries"][0]["evidence"] = []
        with self.assertRaisesRegex(ValueError, "packaged license evidence"):
            self.validate(inventory)

    def test_complete_coverage_accepts_all_packaged_native_libraries(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["coverage"] = "all-packaged-native-libraries"
        result = self.validate(inventory)
        self.assertEqual(set(result), {self.binary_path})

    def test_complete_coverage_rejects_an_unmapped_native_library(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["coverage"] = "all-packaged-native-libraries"
        with zipfile.ZipFile(self.archive_path) as archive:
            names = archive.namelist()
        names.append("lib/arm64-v8a/libnode.so")
        with self.assertRaisesRegex(ValueError, "unmapped=.*libnode.so"):
            self.validate(inventory, names)

    def test_rejects_unsupported_coverage(self) -> None:
        for coverage in ("all-libraries-maybe", ["partial"]):
            with self.subTest(coverage=coverage):
                inventory = json.loads(json.dumps(self.inventory))
                inventory["coverage"] = coverage
                path = self.root / "invalid-inventory.json"
                path.write_text(json.dumps(inventory), encoding="utf-8")
                with self.assertRaisesRegex(
                    ValueError, "unsupported binary-license inventory coverage"
                ):
                    GENERATOR.load_binary_license_inventory(path)

    def test_requires_provenance_status(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["binaries"][0]["provenance"].pop("status")
        with self.assertRaisesRegex(ValueError, "provenance status"):
            self.validate(inventory)


class ResolvedGradleComponentTest(unittest.TestCase):
    def setUp(self):
        self.manifest = {
            "apkSha256": "a" * 64,
            "configuration": "debugRuntimeClasspath",
            "components": [
                {"kind": "project", "coordinate": "project::nodebridge", "name": ":nodebridge"},
                {"kind": "maven", "coordinate": "org.example:library:2", "group": "org.example",
                 "name": "library", "version": "2",
                 "artifacts": [{"name": "library.aar", "sha256": "b" * 64}]},
            ],
        }

    def test_imports_exact_apk_graph_without_asserting_licenses(self):
        components, refs = GENERATOR.resolved_gradle_components(self.manifest, "a" * 64)
        self.assertEqual(len(components), 2)
        self.assertNotIn("licenses", components[1])
        self.assertEqual(refs["org.example:library:2"], "pkg:maven/org.example/library@2")
        self.assertTrue(refs["project::nodebridge"].startswith("urn:aggregate:gradle-project:"))

    def test_records_pom_declaration_as_evidence_without_emitting_a_license(self):
        row = self.manifest["components"][1]
        row["pomLicenseEvidence"] = {
            "status": "direct-declarations",
            "queryOutcome": "component-unresolved",
            "source": "single-coordinate-cache-pom",
            "sha256": "c" * 64,
            "declarations": [{"name": "Example License", "url": ""}],
        }
        components, _ = GENERATOR.resolved_gradle_components(self.manifest, "a" * 64)
        self.assertNotIn("licenses", components[1])
        properties = {p["name"]: p["value"] for p in components[1]["properties"]}
        self.assertEqual(json.loads(properties["aggregate:pom-license-evidence"]), row["pomLicenseEvidence"])
        row["pomLicenseEvidence"]["declarations"] = []
        with self.assertRaisesRegex(ValueError, "POM license declaration list"):
            GENERATOR.resolved_gradle_components(self.manifest, "a" * 64)

    def test_verification_failure_cannot_claim_pom_bytes(self):
        row = self.manifest["components"][1]
        evidence = {"status": "query-verification-failed", "queryOutcome": "verification-failed"}
        row["pomLicenseEvidence"] = evidence
        components, _ = GENERATOR.resolved_gradle_components(self.manifest, "a" * 64)
        properties = {p["name"]: p["value"] for p in components[1]["properties"]}
        self.assertEqual(json.loads(properties["aggregate:pom-license-evidence"]), evidence)
        evidence["source"] = "single-coordinate-cache-pom"
        with self.assertRaisesRegex(ValueError, "after verification failure"):
            GENERATOR.resolved_gradle_components(self.manifest, "a" * 64)

    def test_rejects_mismatched_apk_and_invalid_artifact_hash(self):
        with self.assertRaisesRegex(ValueError, "APK SHA-256"):
            GENERATOR.resolved_gradle_components(self.manifest, "c" * 64)
        self.manifest["components"][1]["artifacts"][0]["sha256"] = "invalid"
        with self.assertRaisesRegex(ValueError, "source artifact"):
            GENERATOR.resolved_gradle_components(self.manifest, "a" * 64)


class Node26ArchiveBindingTest(unittest.TestCase):
    def test_bundle_requires_opt_in_and_one_exact_base_library(self):
        library = b"candidate library bytes"
        candidate = {
            "apkSha256": "a" * 64,
            "androidAbi": "arm64-v8a",
            "packagedLibnodeSha256": hashlib.sha256(library).hexdigest(),
        }
        base = "base/lib/arm64-v8a/libnode.so"
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / "fixture.aab"
            for entries, error in (
                ({base: library}, None),
                ({base: b"wrong bytes"}, "SHA-256"),
                ({base.removeprefix("base/"): library}, "exactly one"),
                ({base: library, f"feature/{base.removeprefix('base/')}": library}, "exactly one"),
            ):
                with zipfile.ZipFile(bundle, "w") as archive:
                    for path, data in entries.items():
                        archive.writestr(path, data)
                with zipfile.ZipFile(bundle) as archive:
                    with self.assertRaisesRegex(ValueError, "explicit"):
                        GENERATOR.validate_node26_archive_binding(
                            archive, candidate, "a" * 64,
                            allow_repackaged=False, artifact_kind="aab",
                        )
                    if error is None:
                        self.assertEqual(
                            GENERATOR.validate_node26_archive_binding(
                                archive, candidate, "a" * 64,
                                allow_repackaged=True, artifact_kind="aab",
                            ),
                            "exact-libnode-only",
                        )
                    else:
                        with self.assertRaisesRegex(ValueError, error):
                            GENERATOR.validate_node26_archive_binding(
                                archive, candidate, "a" * 64,
                                allow_repackaged=True, artifact_kind="aab",
                            )

    def test_repacked_apk_requires_opt_in_and_exact_library(self):
        library = b"candidate library bytes"
        candidate = {
            "apkSha256": "a" * 64,
            "androidAbi": "arm64-v8a",
            "packagedLibnodeSha256": hashlib.sha256(library).hexdigest(),
        }
        path = "lib/arm64-v8a/libnode.so"
        with tempfile.TemporaryDirectory() as tmp:
            apk = Path(tmp) / "fixture.apk"
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr(path, library)
            with zipfile.ZipFile(apk) as archive:
                self.assertEqual(
                    GENERATOR.validate_node26_archive_binding(
                        archive, candidate, "a" * 64, allow_repackaged=False,
                    ),
                    "exact-apk",
                )
                with self.assertRaisesRegex(ValueError, "APK SHA-256"):
                    GENERATOR.validate_node26_archive_binding(
                        archive, candidate, "b" * 64, allow_repackaged=False,
                    )
                self.assertEqual(
                    GENERATOR.validate_node26_archive_binding(
                        archive, candidate, "b" * 64, allow_repackaged=True,
                    ),
                    "exact-libnode-only",
                )
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr(path, b"other library bytes")
            with zipfile.ZipFile(apk) as archive, self.assertRaisesRegex(ValueError, "libnode.so SHA-256"):
                GENERATOR.validate_node26_archive_binding(
                    archive, candidate, "b" * 64, allow_repackaged=True,
                )
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr("assets/arm64-v8a/libnode.so", library)
            with zipfile.ZipFile(apk) as archive, self.assertRaisesRegex(ValueError, "exactly one"):
                GENERATOR.validate_node26_archive_binding(
                    archive, candidate, "b" * 64, allow_repackaged=True,
                )


class Node26StaticLinkInventoryTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp_dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp_dir.cleanup)
        self.root = Path(self.temp_dir.name)
        self.inventory_path = self.root / "inventory.json"
        self.rows = [
            self.object_row("libnode_base.a", 1, "node"),
            self.object_row("libzlib.a", 1, "zlib"),
            self.object_row("libzlib.a", 2, "ndk_cpufeatures"),
        ]
        sidecar_bytes = "".join(json.dumps(row) + "\n" for row in self.rows).encode()
        (self.root / "objects.jsonl").write_bytes(sidecar_bytes)
        evidence = [{"path": "LICENSE", "sha256": "b" * 64, "note": "license text hash"}]
        self.inventory = {
            "format": "aggregate-node26.13.1-static-link-inventory-v1",
            "candidate": {
                "nodeVersion": "26.13.1",
                "androidAbi": "arm64-v8a",
                "androidApi": 24,
                "ndkRevision": "30.0.16248370",
                "sourceArchiveSha256": "a" * 64,
                "packagedLibnodeSha256": "c" * 64,
                "unstrippedLibnodeSha256": "2" * 64,
                "apkSha256": "d" * 64,
                "linkMapSha256": "3" * 64,
                "linkMapSizeBytes": 987,
                "buildScriptSha256": "4" * 64,
                "buildPatchScriptSha256": "5" * 64,
            },
            "coverage": {
                "explicitArchiveCount": 2,
                "explicitArchiveMemberEntries": 3,
                "explicitObjectEntryCount": 3,
                "sourceComponentCount": 4,
            },
            "archiveObjectEntriesFile": {
                "path": "objects.jsonl",
                "format": "JSON Lines; one self-describing object-source record per line",
                "entryCount": 3,
                "sizeBytes": len(sidecar_bytes),
                "sha256": GENERATOR.sha256(sidecar_bytes),
            },
            "sourceComponents": [
                {"id": "node", "name": "Node.js", "sourceRoot": ".", "licenseEvidence": evidence},
                {"id": "zlib", "name": "Node.js zlib fork", "sourceRoot": "deps/zlib", "licenseEvidence": evidence},
                {
                    "id": "ndk_cpufeatures",
                    "name": "Android NDK cpufeatures",
                    "sourceRoot": "NDK 30.0.16248370/sources/android/cpufeatures",
                    "licenseEvidence": evidence,
                },
                {
                    "id": "ndk_libunwind",
                    "name": "Android NDK libunwind",
                    "sourceRoot": "NDK 30.0.16248370/toolchains/llvm/lib/linux/aarch64",
                    "licenseEvidence": evidence,
                },
            ],
            "explicitWholeArchiveInputs": [
                self.archive_row("libnode_base.a", {"node": 1}, 1),
                self.archive_row("libzlib.a", {"zlib": 1, "ndk_cpufeatures": 1}, 2),
            ],
            "implicitNdkArchives": [
                {
                    "name": "libunwind.a",
                    "path": "toolchains/llvm/lib/linux/aarch64/libunwind.a",
                    "sha256": "e" * 64,
                    "sizeBytes": 123,
                    "archiveMemberEntries": 1,
                    "memberNamesWithLinkerMapOutputSections": ["unwind.o"],
                    "memberNamesWithLinkerMapOutputSectionCount": 1,
                    "linkerMapOutputSectionRowsForMappedNames": 2,
                    "sourceObjectMapping": "NDK archive only; member source list unavailable",
                }
            ],
            "directObjectInputs": [
                {
                    "objectPath": "out/Release/node_snapshot_stub.o",
                    "objectSha256": "f" * 64,
                    "sourcePaths": ["src/node_snapshot_stub.cc"],
                    "sourceSha256": "1" * 64,
                    "sourceComponentId": "node",
                    "linkerMapSectionRows": 1,
                }
            ],
        }
        self.inventory_path.write_text(json.dumps(self.inventory), encoding="utf-8")

    @staticmethod
    def object_row(archive: str, ordinal: int, source_id: str) -> dict[str, object]:
        member = f"member-{ordinal}.o"
        return {
            "archive": archive,
            "archiveOrdinal": ordinal,
            "memberName": member,
            "mapMemberLabel": f"{archive}({member})",
            "mapOutputSectionRowsForLabel": 1,
            "mapLabelSharedBySameNameEntries": False,
            "objectPath": f"out/{archive}/{member}",
            "objectSha256": str(ordinal) * 64,
            "archiveMemberPayloadEqualsObjectBytes": True,
            "sourcePaths": [f"src/{source_id}.cc"],
            "sourceSha256": str(ordinal + 1) * 64,
            "sourceComponentId": source_id,
        }

    @staticmethod
    def archive_row(name: str, source_counts: dict[str, int], members: int) -> dict[str, object]:
        return {
            "name": name,
            "path": f"out/{name}",
            "sha256": "2" * 64,
            "sizeBytes": 300,
            "archiveMemberEntries": members,
            "archiveMemberNamesInOrderMatchObjectFileList": True,
            "allArchiveMemberPayloadsByteMatchListedObjectFiles": True,
            "sourceComponentEntryCounts": source_counts,
            "uniqueArchiveMemberNames": members,
            "uniqueMemberNamesWithLinkerMapOutputSections": members,
            "linkerMapOutputSectionRows": members,
        }

    def test_builds_source_archive_and_direct_object_edges_with_unresolved_licenses(self) -> None:
        inventory = GENERATOR.load_static_link_inventory(self.inventory_path)
        components, dependency_nodes, archive_refs, direct_refs, stats = (
            GENERATOR.node26_static_link_components(inventory, self.inventory_path)
        )

        self.assertEqual(len(archive_refs), 3)
        self.assertEqual(len(direct_refs), 1)
        self.assertEqual(stats["sourceComponents"], 4)
        self.assertEqual(stats["explicitArchiveMembers"], 3)
        self.assertEqual(stats["retainedArchiveEdges"], 3)
        by_ref = {component["bom-ref"]: component for component in components}
        node_source_ref = next(
            ref for ref, component in by_ref.items()
            if component["name"] == "Node.js" and "node26-source" in ref
        )
        self.assertNotIn("licenses", by_ref[node_source_ref])
        self.assertIn(
            {"name": "aggregate:license-candidate-status", "value": "unresolved"},
            by_ref[node_source_ref]["properties"],
        )
        dependencies = {entry["ref"]: entry["dependsOn"] for entry in dependency_nodes}
        self.assertEqual(dependencies[archive_refs[0]], [node_source_ref])
        self.assertEqual(
            set(dependencies[archive_refs[1]]),
            {
                ref for ref, component in by_ref.items()
                if component["name"] in {"Node.js zlib fork", "Android NDK cpufeatures"}
            },
        )
        self.assertEqual(dependencies[direct_refs[0]], [node_source_ref])

    def test_keeps_node_and_ndk_source_attribution_separate(self) -> None:
        ndk_digest = "e" * 64
        self.inventory["candidate"]["ndkSourcePropertiesSha256"] = ndk_digest
        components, _, _, _, _ = GENERATOR.node26_static_link_components(
            self.inventory, self.inventory_path
        )
        sources = {}
        for item in components:
            properties = {prop["name"]: prop["value"] for prop in item["properties"]}
            component_id = properties.get("aggregate:static-link-source-component-id")
            if component_id is not None:
                sources[component_id] = (item["bom-ref"], properties)
        for component_id in ("node", "zlib"):
            ref, properties = sources[component_id]
            self.assertEqual(ref, f"urn:aggregate:node26-source:{component_id}:" + "a" * 64)
            self.assertEqual(properties["aggregate:containing-source-archive-sha256"], "a" * 64)
        for component_id in ("ndk_cpufeatures", "ndk_libunwind"):
            ref, properties = sources[component_id]
            self.assertEqual(ref, f"urn:aggregate:ndk-source:{component_id}:30.0.16248370")
            self.assertNotIn("aggregate:containing-source-archive-sha256", properties)
            self.assertEqual(properties["aggregate:ndk-source-properties-sha256"], ndk_digest)

    def test_accepts_generic_node26_inventory_without_unrecorded_build_script_hashes(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["format"] = "aggregate-node26-static-link-inventory-v1"
        inventory["candidate"]["nodeVersion"] = "26.14.0"
        inventory["candidate"].pop("buildScriptSha256")
        inventory["candidate"].pop("buildPatchScriptSha256")
        self.inventory_path.write_text(json.dumps(inventory), encoding="utf-8")

        loaded = GENERATOR.load_static_link_inventory(self.inventory_path)
        components, dependency_nodes, archive_refs, direct_refs, stats = (
            GENERATOR.node26_static_link_components(loaded, self.inventory_path)
        )

        self.assertEqual(loaded["format"], "aggregate-node26-static-link-inventory-v1")
        self.assertEqual(stats["explicitArchiveMembers"], 3)
        self.assertEqual(len(archive_refs), 3)
        self.assertEqual(len(direct_refs), 1)

    def test_rejects_a_sidecar_hash_mismatch(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["archiveObjectEntriesFile"]["sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "sidecar SHA-256"):
            GENERATOR.node26_static_link_components(inventory, self.inventory_path)

    def test_rejects_sidecar_source_counts_that_do_not_match_the_archive(self) -> None:
        inventory = json.loads(json.dumps(self.inventory))
        inventory["explicitWholeArchiveInputs"][1]["sourceComponentEntryCounts"] = {
            "zlib": 2
        }
        with self.assertRaisesRegex(ValueError, "source component counts"):
            GENERATOR.node26_static_link_components(inventory, self.inventory_path)


if __name__ == "__main__":
    unittest.main()
