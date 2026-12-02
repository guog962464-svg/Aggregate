import importlib.util
import json
import tempfile
import unittest
from pathlib import Path


MODULE_PATH = Path(__file__).with_name("generate_node_generator_tool_source_map.py")
SPEC = importlib.util.spec_from_file_location("generate_node_generator_tool_source_map", MODULE_PATH)
assert SPEC is not None and SPEC.loader is not None
GENERATOR = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(GENERATOR)


class HostToolMakefileTest(unittest.TestCase):
    def test_parses_host_objects_and_archive_link_inputs(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "node"
            release = root / "out/Release"
            makefile = root / "out/tools/test.host.mk"
            object_path = release / "obj.host/test/src/main.o"
            archive_path = release / "obj.host/lib/libtest.a"
            binary_path = release / "test"
            for path in (object_path, archive_path, binary_path):
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b"fixture")
            makefile.parent.mkdir(parents=True, exist_ok=True)
            makefile.write_text(
                "TOOLSET := host\n"
                "TARGET := test\n"
                "OBJS := \\\n"
                "  $(obj).host/$(TARGET)/src/main.o\n"
                "$(builddir)/test: LD_INPUTS := $(OBJS) $(obj).host/lib/libtest.a\n"
            )

            parsed = GENERATOR.parse_tool_makefile(makefile, root)

        self.assertEqual(parsed["name"], "test")
        self.assertEqual(parsed["objectPaths"], [object_path.resolve()])
        self.assertEqual(parsed["linkInputs"], [object_path.resolve(), archive_path.resolve()])
        self.assertEqual(parsed["binaryPath"], binary_path.resolve())


class ArchiveMemberParserTest(unittest.TestCase):
    def test_reads_bsd_extended_member_name_and_payload(self) -> None:
        name = b"long-object-name.o"
        payload = b"object bytes"
        body = name + payload
        raw_name = f"#1/{len(name)}".encode().ljust(16)
        header = (
            raw_name
            + b"0".ljust(12)
            + b"0".ljust(6)
            + b"0".ljust(6)
            + b"100644".ljust(8)
            + str(len(body)).encode().ljust(10)
            + b"`\n"
        )

        members = GENERATOR.parse_archive_members(b"!<arch>\n" + header + body)

        self.assertEqual(members, [("long-object-name.o", payload)])


class CompilerInputCommandTest(unittest.TestCase):
    def test_replaces_recorded_compile_outputs_with_dependency_mode(self) -> None:
        argv = GENERATOR.preprocessing_argv(
            "/toolchain/clang++ -o out/main.o -DHOST -MMD -MF out/main.o.d -c src/main.cc"
        )

        self.assertEqual(argv, ["/toolchain/clang++", "-DHOST", "src/main.cc", "-M"])

    def test_parses_escaped_space_dependencies(self) -> None:
        output = "main.o: src/main.cc include/My\\ Header.h /sdk/stdio.h\n"

        self.assertEqual(
            GENERATOR.dependencies_from_make_output(output),
            ["src/main.cc", "include/My Header.h", "/sdk/stdio.h"],
        )

    def test_source_operand_ignores_include_and_output_option_values(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "node"
            source = root / "out/src/main.cc"
            source.parent.mkdir(parents=True)
            source.write_text("int main() {}\n")
            command = (
                "/usr/bin/clang++ -o out/result.cc -include include/forced.cc "
                "-I include/path.cc -D GENERATED=macro.cc -MMD -MF deps/result.cc.d "
                "-c src/main.cc"
            )

            actual = GENERATOR.source_operand_from_command(command, root)

        self.assertEqual(actual, source.resolve())

    def test_source_operand_rejects_multiple_translation_units(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "node"
            for relative in ("src/first.cc", "src/second.cc"):
                source = root / "out" / relative
                source.parent.mkdir(parents=True, exist_ok=True)
                source.write_text("int value;\n")
            command = "/usr/bin/clang++ -c src/first.cc src/second.cc"

            with self.assertRaisesRegex(ValueError, "expected one compiler source operand"):
                GENERATOR.source_operand_from_command(command, root)

    def test_v1_source_path_is_preserved_as_first_dependency_during_upgrade(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "node"
            source = root / "out/src/main.cc"
            first_dependency = root / "include/forced.cc"
            object_path = root / "out/Release/obj.host/test/src/main.o"
            for path, content in (
                (source, b"int main() {}\n"),
                (first_dependency, b"inline int forced;\n"),
                (object_path, b"object bytes"),
            ):
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
            absolute_object = object_path.resolve()
            depfile = GENERATOR.depfile_for_object(root, absolute_object)
            command = (
                f"/usr/bin/clang++ -o {absolute_object} -include ../include/forced.cc "
                "-MMD -MF deps/main.o.d -c src/main.cc"
            )
            depfile_text = f"{absolute_object}: src/main.cc ../include/forced.cc\ncmd_test := {command}\n"
            depfile.parent.mkdir(parents=True, exist_ok=True)
            depfile.write_text(depfile_text)
            source_map_path = Path(directory) / "source-map-v1.json"
            source_map_path.write_text(
                json.dumps(
                    {
                        "format": "aggregate-node-generator-tool-source-map-v1",
                        "buildTree": {"sourceRootAtObservation": str(root)},
                        "coverage": {},
                        "hostObjects": [
                            {
                                "objectPath": "build/out/Release/obj.host/test/src/main.o",
                                "objectSha256": GENERATOR.sha256_file(object_path),
                                "sourcePath": "source/include/forced.cc",
                                "sourceSha256": GENERATOR.sha256_file(first_dependency),
                                "depfileSha256": GENERATOR.sha256_bytes(depfile_text.encode()),
                                "compilerCommandSha256": GENERATOR.sha256_bytes(command.encode()),
                            }
                        ],
                    }
                )
            )

            upgraded = GENERATOR.refresh_compile_source_paths(source_map_path, root)

        row = upgraded["hostObjects"][0]
        self.assertEqual(upgraded["format"], "aggregate-node-generator-tool-source-map-v2")
        self.assertEqual(row["sourcePath"], "build/out/src/main.cc")
        self.assertEqual(row["firstPreprocessorDependencyPath"], "source/include/forced.cc")
        self.assertEqual(row["sourceSha256"], GENERATOR.sha256_bytes(b"int main() {}\n"))
        self.assertEqual(upgraded["coverage"]["sourcePathRowsRevalidatedFromRecordedCommands"], 1)


if __name__ == "__main__":
    unittest.main()
