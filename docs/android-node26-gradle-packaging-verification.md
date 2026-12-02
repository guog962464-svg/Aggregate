# Node 26.14.0 Gradle NodeProbe 打包验证

## 验证范围

在 `/private/tmp/aggregate-node26-gradle-probe-2026-12-02` 建立隔离 Gradle 工程，复制项目的 `:nodeprobe` 与 `:nodebridge` 模块。源代码基线为 `e7a20099210c9858ef67fb275a15fc2cfab4f50b`；其后 `d44d989` 只改动 Android 文档和来源清单，未改这两个模块。

临时工程使用 Gradle 9.3.1、AGP 9.1.0、compileSdk 36、minSdk 24 和 NDK `30.0.16248370`。JNI 编译头文件来自 Node 26.14.0 源码树的 `src`、`deps/v8/include` 和 `deps/uv/include`；导入 Node 26 候选 `libnode.so`，并配套 NDK r30 的 `libc++_shared.so`。临时副本移除了原 NodeBridge `assets`、Node 24 的 vendor headers 和 `libnode_cli.so`，所以产物只验证 JNI/Gradle native packaging，不代表可运行的完整 Node/npm 探针，也不携带旧版本许可证资产。

离线构建命令：

```sh
./gradlew --offline --no-daemon --console=plain :nodeprobe:assembleDebug
```

结果：`BUILD SUCCESSFUL`，56 项任务完成，耗时 14 秒。未安装或启动 APK。

## APK 与 native libraries

- APK：`nodeprobe/build/outputs/apk/debug/nodeprobe-debug.apk`
- APK SHA-256：`3826e00c0988750bddff3a184fcdfc9a9cea2e27d1a0e498453b068b23b26acf`
- 包名 `io.github.guog962464.aggregate.nodeprobe`；minSdk 24、targetSdk 36。
- 只包含 `arm64-v8a` 的 `libaggregate_node_probe.so`、`libnode.so` 和 `libc++_shared.so`。
- APK v2 **debug** 签名验证通过；这不是产品签名验证。

| APK 条目 | 大小 | SHA-256 | ELF `PT_LOAD` 对齐 |
| --- | ---: | --- | --- |
| `lib/arm64-v8a/libaggregate_node_probe.so` | 1,173,616 | `fa43825ff6151bdabb3d42d72913f2dc6ab068624d4e551ffee625b474527449` | 全部 `0x4000` |
| `lib/arm64-v8a/libnode.so` | 87,183,792 | `c5635305e151db5e7bf215782a9d934325e5dbeff681a9bb8820ec49e13615a5` | 全部 `0x4000` |
| `lib/arm64-v8a/libc++_shared.so` | 1,423,696 | `b5d97c38a728afe28d341cda3369f512d35eaf9c680c1b0563cd6a63e395230f` | 全部 `0x4000` |

`libnode.so` 对 `_ZNSt6__ndk113__hash_memoryEPKvm` 有未定义引用；包内 `libc++_shared.so` 导出该符号。包内 libc++ 的 ELF Build ID `48896bc02543d915439f872cc76d2a751e62fd98` 与 NDK r30 输入文件一致。Node 26 输入 `libnode.so` 的 SHA-256 是 `5400c783147db73b59a2ed392a82d472a8ae36cedaf8f5e3c5751c72d6b692f8`；Gradle strip 后的 APK 版本与此前 package-only Node 26 APK 中的 DSO 字节一致。JNI shim 的 `DT_NEEDED` 包含 `libnode.so`，`libnode.so` 的 `DT_NEEDED` 包含 `libc++_shared.so`。

此探针设置 `useLegacyPackaging = true`，因此三个 `.so` 在 APK 内为压缩条目，安装时会提取到文件系统。Android 官方 16 KB 指南将压缩 native libraries 列为兼容方案，并说明安装时会额外复制到磁盘；本次结果只确认 ELF `PT_LOAD` 对齐，不声称这些压缩条目具有 ZIP 原位 16 KB 对齐，也不把 `zipalign -c` 的零退出码当作该项证据。[Android 16 KB page-size guide](https://developer.android.com/guide/practices/page-sizes)

## 未覆盖项

本次只证明隔离 Debug NodeProbe 的 JNI 编译与 APK 打包。没有执行动态加载、Node 启动、npm/CLI、AAB 或 Release 构建；没有运行 4 KB/16 KB 真机或模拟器测试；没有验证产品签名、运行时许可证闭包或正式发布 APK。Node 26 的完整 A3.6 许可来源核验仍按主 `android` 对话的工作继续。
