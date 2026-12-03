# A3.6 Node 26.14.0 libffi 直接源码与生成头范围补核

本记录绑定固定 Node v26.14.0 arm64-v8a/API 24 候选中的 `deps/libffi` `libffi.a`。它细化已登记的 MIT 源码候选，不赋予最终 SPDX，也不是法律批准。

## 归档与编译输入

- 固定源码 tar SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。候选编译清单记录的 `libffi.a` 是 3,240 字节 thin archive，SHA-256 `2133bd98e9997fd1bb3255b59f7f8f00d4b89537283c4f5160a0b27b8d2fcb46`，含 9 个有序成员。9/9 对象与 compile-input/static-link 清单哈希匹配；重新读取归档成员 payload 后，9/9 字节与对象相同；9/9 `.o.d` sidecar 哈希与 compile-input 清单相符。对象清单将这 9 个唯一 member label 对应到 23 条 map section 记录。
- compile-input 清单记录 16 个本地 libffi 编译输入：13 个源码/头文件及 3 个生成头。13 个源码输入 SHA-256 均同时匹配固定候选树、compile-input 清单和 Node 源 tar 成员。输入/对象/归档的逐项绑定见[机器清单](android-a3-node26.14.0-libffi-source-scope-followup-2026-12-04.json)，SHA-256 `2a10430c6f5f23726f54a745041a14154b5c77b9d9ca5cf0cdc60cf13b4836d9`。

## MIT 源码范围和生成头

- 13 个实际源码/头文件都含 libffi `LICENSE` 中同一段 MIT grant/免责声明；仅归一化空白后的正文 SHA-256 为 `deb14771bb9ecc2c160a342accbad0d4a9865c4031f94ffbb43fa21a2ae1ac99`。这些文件没有 SPDX 标识；各文件不同的版权/作者行仍需在适用 NOTICE 中保留和复核。
- `libffi.gyp` 声明 `generate_libffi_headers` 动作，输入包括 `generate-headers.py`、`include/ffi.h.in` 和七个架构 `ffitarget.h`。对 arm64，生成脚本的目标选择为 `AARCH64`/`aarch64`。原始 GYP 调用的 `--os` 参数未留存；我在内存中分别调用固定脚本的 Android 与 Linux 参数分支，两个分支均复现候选树中三个输出的精确字节：`ffi.h` SHA `3e34056b78377d1e2331a15b3758ad790dd2c9a06d1d5ca63fa98a9d33ba06b7`，`fficonfig.h` SHA `bd92c120e484cecee925728a38312f48af2bd5f6818814672eed522a235b0747`，`ffitarget.h` SHA `ca1c2f5b66fac019373a031b4c47acd67f508ac43a0f18fe620bb5890a26d50e`。`ffi.h` 来自 MIT 标记模板，`ffitarget.h` 是 AArch64 输入头的文本副本。
- 生成的 `fficonfig.h` 没有 SPDX/许可头；生成脚本本身也没有 SPDX 或显式许可头。`LICENSE-BUILDTOOLS` 的特别说明提及构建/测试工具及 GPL-2.0 范围，但这份文字没有在本次证据中明确给上述生成器或生成配置文件分配许可。这里保留为归属未知，不推导新的许可表达式。
- `deps/libffi/LICENSE` SHA-256 为 `17b64dc60f3b6897a60f971e288b973f655c2edcdf08b25f3c3dd5549857881c`。`LICENSE-BUILDTOOLS` SHA-256 为 `e67978cd18816c0cb7d29aaaacde7b7447402c2fb321a051698890a8eaedda94`；其单独工具/测试范围不在这 9 个归档成员或 16 个本地编译输入中。该分离不等于对生成器许可作出判断。

## 结论边界

- 现有 `MIT` 候选有了 9 个归档成员、13 个直接源码/头文件及生成路径的更精确证据；它仍只是受限的源码范围候选。生成器/`fficonfig.h` 归属、`-MMD` 未覆盖的系统头、干净构建来源、最终 `libnode.so` 保留范围、NOTICE 适用和法律复核均未闭合。
- 本轮未重建、测试或操作设备、ADB、Host、LAN、Keychain/Keystore 或 UI。CycloneDX/BOM 未改；A3.6 与正式签名、16 KB 真机及其他发布门槛继续开放。
