from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from prepare_node26_android_source import (
    PatchError,
    patch_libuv_android_host_platform,
    patch_v8_android_host_platform,
)


ORIGINAL_BLOCK = '''          'target_conditions': [
            ['_toolset=="host"', {
              'sources': [
                '<(V8_ROOT)/src/base/debug/stack_trace_posix.cc',
                '<(V8_ROOT)/src/base/platform/platform-linux.cc',
              ],
            }, {
              'sources': [
                '<(V8_ROOT)/src/base/debug/stack_trace_android.cc',
                '<(V8_ROOT)/src/base/platform/platform-linux.cc',
              ],
            }],
          ],
'''

ORIGINAL_UV_ANDROID_BLOCK = '''        [ 'OS=="android"', {
          'defines': [
            '_GNU_SOURCE',
          ],
          'sources': [
            '<@(uv_sources_android)',
          ],
          'link_settings': {
            'libraries': [ '-ldl' ],
          },
        }],
'''

OLD_PATCHED_UV_HOST_BLOCK = '''# Aggregate Android target and macOS host libuv sources are split.
        [ '_toolset=="host" and host_os=="mac"', {
          'sources': [
            '<@(uv_sources_apple)',
          ],
          'defines': [
            '_DARWIN_USE_64_BIT_INODE=1',
            '_DARWIN_UNLIMITED_SELECT=1',
          ],
        }],
'''


class PatchV8AndroidHostPlatformTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.gyp = self.root / "tools" / "v8_gypfiles" / "v8.gyp"
        self.gyp.parent.mkdir(parents=True)
        self.gyp.write_text(ORIGINAL_BLOCK, encoding="utf-8")

    def tearDown(self) -> None:
        self.temp.cleanup()

    def test_splits_linux_host_from_android_target_sources(self) -> None:
        patch_v8_android_host_platform(self.root)

        updated = self.gyp.read_text(encoding="utf-8")
        self.assertIn('_toolset=="host" and host_os=="linux"', updated)
        self.assertIn('_toolset=="target"', updated)
        self.assertNotIn("_toolset==\"host\"', {", updated)
        self.assertIn("Aggregate macOS host and Android target", updated)

    def test_patch_is_idempotent(self) -> None:
        patch_v8_android_host_platform(self.root)
        first = self.gyp.read_bytes()

        patch_v8_android_host_platform(self.root)

        self.assertEqual(self.gyp.read_bytes(), first)

    def test_unrecognized_source_block_fails_closed(self) -> None:
        self.gyp.write_text("unrecognized", encoding="utf-8")

        with self.assertRaises(PatchError):
            patch_v8_android_host_platform(self.root)


class PatchLibuvAndroidHostPlatformTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.gyp = self.root / "deps" / "uv" / "uv.gyp"
        self.gyp.parent.mkdir(parents=True)
        self.gyp.write_text(ORIGINAL_UV_ANDROID_BLOCK, encoding="utf-8")

    def tearDown(self) -> None:
        self.temp.cleanup()

    def test_android_sources_apply_only_to_target_and_host_gets_apple_sources(self) -> None:
        patch_libuv_android_host_platform(self.root)

        updated = self.gyp.read_text(encoding="utf-8")
        self.assertIn('_toolset=="target" and OS=="android"', updated)
        self.assertIn('_toolset=="host" and host_os=="mac"', updated)
        self.assertIn("<@(uv_sources_apple)", updated)
        self.assertIn("<@(uv_sources_bsd_common)", updated)
        self.assertNotIn("[ 'OS==\"android\"'", updated)

    def test_patch_is_idempotent(self) -> None:
        patch_libuv_android_host_platform(self.root)
        first = self.gyp.read_bytes()

        patch_libuv_android_host_platform(self.root)

        self.assertEqual(self.gyp.read_bytes(), first)

    def test_upgrades_existing_host_split_to_include_bsd_common(self) -> None:
        self.gyp.write_text(OLD_PATCHED_UV_HOST_BLOCK, encoding="utf-8")

        patch_libuv_android_host_platform(self.root)

        updated = self.gyp.read_text(encoding="utf-8")
        self.assertIn("<@(uv_sources_bsd_common)", updated)

    def test_unrecognized_android_source_block_fails_closed(self) -> None:
        self.gyp.write_text("unrecognized", encoding="utf-8")

        with self.assertRaises(PatchError):
            patch_libuv_android_host_platform(self.root)


if __name__ == "__main__":
    unittest.main()
