#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
sdk_root="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
ndk_root="${ANDROID_NDK_HOME:-}"
if [[ -z "$ndk_root" ]]; then
  if [[ -z "$sdk_root" ]]; then
    echo "Set ANDROID_NDK_HOME or ANDROID_HOME/ANDROID_SDK_ROOT" >&2
    exit 1
  fi
  ndk_root="$sdk_root/ndk/30.0.16248370"
fi

: "${NODE26_HEADERS:?Set NODE26_HEADERS to the pinned Node 26.14.0 headers directory}"
: "${NODE26_LIBNODE_SO:?Set NODE26_LIBNODE_SO to the exact Node 26.14.0 arm64 libnode.so}"
: "${SIGCHAIN_ADDON_OUT:?Set SIGCHAIN_ADDON_OUT to the isolated probe assets output path}"

case "$(uname -s)" in
  Darwin) host_tag="darwin-x86_64" ;;
  Linux) host_tag="linux-x86_64" ;;
  *) echo "Unsupported NDK host: $(uname -s)" >&2; exit 1 ;;
esac

toolchain="$ndk_root/toolchains/llvm/prebuilt/$host_tag/bin"
compiler="$toolchain/aarch64-linux-android24-clang"
readelf="$toolchain/llvm-readelf"
if [[ ! -x "$compiler" || ! -x "$readelf" ]]; then
  echo "NDK r30 arm64 API 24 compiler/readelf not found under $toolchain" >&2
  exit 1
fi
if [[ ! -f "$NODE26_HEADERS/node_api.h" || ! -f "$NODE26_LIBNODE_SO" ]]; then
  echo "Node 26.14.0 headers or libnode.so were not found" >&2
  exit 1
fi

mkdir -p "$(dirname "$SIGCHAIN_ADDON_OUT")"
"$compiler" -shared -fPIC -O2 -DNAPI_VERSION=8 \
  -I "$NODE26_HEADERS" -L "$(dirname "$NODE26_LIBNODE_SO")" \
  -Wl,--no-as-needed -l:libnode.so -Wl,-z,max-page-size=16384 \
  -o "$SIGCHAIN_ADDON_OUT" "$script_dir/android_node26_sigchain_probe_addon.c"
"$readelf" -h "$SIGCHAIN_ADDON_OUT" | rg -q 'Machine:.*AArch64'
"$readelf" -lW "$SIGCHAIN_ADDON_OUT" | rg -q 'LOAD.*0x4000'

echo "Prepared an arm64 Node 26.14.0 SIGCHAIN probe addon at $SIGCHAIN_ADDON_OUT"
