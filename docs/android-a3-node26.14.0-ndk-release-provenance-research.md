# A3.6：NDK r30 Linux 归档发布溯源核验

> 核验日期：2026-12-02。对象为 NDK `Pkg.Revision 30.0.16248370` 中用于 Node 26.14.0 arm64/API 24 静态链接的 `libclang_rt.builtins-aarch64-android.a` 与 `libunwind.a`。只检查 Google/Android 官方网页、Gitiles 源码及现有本机两个归档；未下载 738 MB Linux NDK ZIP，未使用凭据。

## 结论

公开证据把缺口缩小了：Google 的 NDK r30 Linux-host Clang 预置仓库包含这两个精确归档，本机 Darwin-host NDK 中对应文件与其逐字节相同；同一公开源码树还留有 Linux LLVM build ID、源码 manifest、Docker 镜像摘要和实际 dispatch 命令。不过这属于**LLVM Linux prebuilt**的构建记录，不是最终 `android-ndk-r30-linux.zip` 的构建证明。`BUILD_INFO` 列出 `multiple.intoto.jsonl` 与 `logs/build.log`，但未取得其内容；尚不能核验 attestation 的 subject 是否覆盖这两个归档或 NDK ZIP。因此 A3.6 发布门槛仍开放。

## 归档身份

[Android Developers NDK Downloads](https://developer.android.com/ndk/downloads) 将 r30 对应的 NDK 版本列为 `30.0.16248370`，并给出 Linux ZIP 大小 `738633529` bytes、SHA-1 `5107f898313790e449e87eee2183d9a20602dee9`；[NDK r30 GitHub 发布页](https://github.com/android/ndk/releases)也列出相同 package revision、大小和校验值。这是完整 ZIP 的发布校验信息，不是归档级构建证明。

Google Gitiles 的 [`platform/prebuilts/clang/host/linux-x86` `refs/tags/ndk-r30`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/) 指向 tag object `e1763bffbc44f7eed52a882939bbf15dc0154065`、[commit `b726ba7eb54b490467464bd4a02427b7b956f9ff`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/b726ba7eb54b490467464bd4a02427b7b956f9ff/)。commit subject 中的构建号为 `16248506`，与下载页 revision suffix `16248370` 不同；这里将 `ndk-r30` 视为版本线标签，不把两个数字等同。该 tag 的 `clang-r574158c` 目录中，Gitiles 显示以下文件大小与 Git blob SHA-1；本机现存 Darwin-host NDK 文件按 Git blob 规则重算后与两者匹配，支持内容逐字节一致：

| 本机相对路径（NDK 根：`/Users/guo/Library/Android/sdk/ndk/30.0.16248370/toolchains/llvm/prebuilt/darwin-x86_64`） | 字节数 / SHA-256 | Google Linux-host r30 文件与 Git blob SHA-1 |
|---|---|---|
| `lib/clang/21/lib/linux/libclang_rt.builtins-aarch64-android.a` | 517438 / `7e900bcdd0bb6f05824fd7e96c9309ee9c47c22751a1b3c98242d1f4902e4632` | [文件](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/lib/clang/21/lib/linux/libclang_rt.builtins-aarch64-android.a) · `e99c33e8785c9fef39391b8e413d64d364b84b44` |
| `lib/clang/21/lib/linux/aarch64/libunwind.a` | 92456 / `bfbe474acf75b59fd2f19f0b7210588aa662410d5d8d0996812fe50e9e0143ab` | [文件](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/lib/clang/21/lib/linux/aarch64/libunwind.a) · `4632b174e9b3c25c40ca099aa060c5c523446eb1` |

这证实本机候选与官方 r30 Linux-host Clang prebuilt 的 Git blob 内容标识相同；它没有单独证明整个 Linux ZIP 的组成或校验值。

## Linux 构建记录与 attestation 边界

NDK 官方 [`docs/Toolchains.md`](https://android.googlesource.com/platform/ndk/+/mirror-goog-main-ndk/docs/Toolchains.md)（通用构建说明）记录 LLVM toolchain 在 NDK 构建外单独构建、以 prebuilt 检入，再由 `checkbuild.py toolchain` 重新打包进 NDK；[LLVM 官方 BUILD.md](https://android.googlesource.com/toolchain/llvm_android/+/mirror-goog-main-llvm-toolchain-source/BUILD.md)提供通用构建步骤及通过 `manifest_<build>.xml` 重建特定版本的流程。这些说明不是 r30 Linux ZIP 的专属构建日志。

更具体的记录是 r30 tag 下的 [`clang-r574158c/BUILD_INFO`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO)：

- [`bid`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L8) 为 LLVM build ID `16134705`；[`branch`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L9) 为 `git_llvm-r574158-release`；[`platform`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L348) 为 `linux`。[`docker_image`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L16) 带摘要 `sha256:84e96344ba21d8975e3eb1ae87d913729f2e0734d6a0f26c367b6f4ced3c086d`。该 ID 是 LLVM/Clang build ID，不是 NDK `Pkg.Revision`。
- [`parsed_manifest`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L25) 与 [`manifest_16134705.xml`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/manifest_16134705.xml) 固定 `toolchain/llvm-project` commit `9f872551d3c681d06fd303b36f16ed5c274735eb`、`toolchain/llvm_android` commit `9e20ac0b949feedcfe3da791189310f6ebcbc7a8` 等输入。
- [`rules` 命令](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L421)以及 [`workParameters.target.buildCommands`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L511) 记录：`DIST_DIR=%dist_dir% OUT_DIR=out BUILD_NAME=%bid% prebuilts/python/linux-x86/bin/python3 toolchain/llvm_android/dispatch.py git_main-llvm-toolchain llvm_linux`。这公开了 toolchain dispatch 命令，不是两个静态归档的原始逐对象编译命令。
- [`proof_build`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L349) 为 `false`。[`target.dir_list`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L386) 包括 `clang-16134705-linux-x86.tar.xz`、[`multiple.intoto.jsonl`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L394) 和 [`logs/build.log`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L405)；[`last_logfile`](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/tags/ndk-r30/clang-r574158c/BUILD_INFO#L23) 为 `null`。清单列出了文件名，Gitiles 中的 `BUILD_INFO` 未给出这两个文件的内容链接。

Google 的 [`tools/fetch_artifact`](https://android.googlesource.com/tools/fetch_artifact/+/refs/heads/main/fetch_artifact.go) 源码说明了 CI artifact API 的取件方式；[另一项 Google 内核构建提交](https://android.googlesource.com/kernel/build/+/21dcbc018c47583b51aec9f03b58fdd2b500d5cc)将同名 `multiple.intoto.jsonl` 称为 BCID provenance attestation，并用于 SLSA Policy Verifier。后者只能说明该格式在另一条构建流程中的用途，不能证明本次 Clang build 的文件内容或 subject。

本次未授权任何 OAuth，也未获得 CI 文件内容。对 `16134705/llvm_linux` 的 `multiple.intoto.jsonl`、`build.log` artifact URL API 请求，以及 `ci.android.com/builds/submitted/16134705/llvm_linux/latest` 对应的文件 URL 探测均返回 HTTP 404；因此这些已检查入口没有形成可读链接。该结果只限定于这些无凭据请求和路径，不能据此断言文件不存在或任何其他入口均不可访问。当前没有可核验的签名、attestation subject/hash 或 build-log 内容，无法判断记录是否绑定两份归档或最终 NDK Linux ZIP。

## 与本机独立重建的区分

现有 [NDK archive 独立重建证据](android-a3-node26.14.0-ndk-archive-rebuild-evidence.json)使用 macOS arm64 host、Darwin-host NDK compiler 与本机 sysroot；300 行命令证据中的 296 条本机编译输入、命令和对象关系可复核，但重建成员与候选字节完全相同的仅为 compiler-rt `126/287`、libunwind `2/9`。候选 Clang 显示 `+bolt/+mlgo`，本机重建所用 compiler 显示 `-bolt/-mlgo`。这张图证明的是本机独立重建过程，不是原始 Linux-host 执行日志；与上节 Gitiles 中已公开的 Linux prebuilt 文件身份分别记录。

## 尚未关闭的发布门槛

仍需取得并核验 `multiple.intoto.jsonl` 与原始 `build.log`（若公开可取），确认 attestation 的签名、source/material 与 subject 是否明确覆盖这两个归档；还需确认最终 `android-ndk-r30-linux.zip` 的打包记录及其与归档文件的绑定。官方 ZIP SHA-1 页面、Linux-host Git blob 身份、本机独立重建命令各自提供不同层次的证据，不能相互替代。

## 检索反馈

`partly adopted`：检索 `Aggregate / A3.6 / NDK r30 / 16134705 / compiler-rt / libunwind / attestation`；采用 `/Users/guo/Projects/Codex/2026-12-01/aggregate/01a1c4f2-53d2-7c80-889d-ea988fc30461__daily-task.md` 中 2026-12-02 NDK 独立重建的路径、SHA-256 与边界作为本机对照；再以官方 Gitiles 文件 blob 身份与 BUILD_INFO 独立核验。既有结论“本机重建不能补成原始 Linux provenance”保留。
