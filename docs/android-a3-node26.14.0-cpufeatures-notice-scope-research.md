# Android NDK r30 cpufeatures NOTICE 范围核验

> 核验日期：2026-12-02（Asia/Shanghai）。本文记录官方源文本、版本身份和可访问的 Git 历史证据；不构成法律意见。

## 问题与结论

问题是 `sources/android/cpufeatures/NOTICE` 是否明确只适用于同目录的 `cpu-features.c` 与 `cpu-features.h`，以及 Apache-2.0 NOTICE 与这两个文件头部的 BSD-2-Clause 风格条款之间的范围关系是否已经消除歧义。

**目前没有证据表明 NOTICE 明确只限定于这两个文件。** r30 同目录 NOTICE 的正文没有列出适用文件、目录或组件；C 源与头文件分别带有 BSD-2-Clause 风格的两项再分发条件。README 和已检查的 NDK 文档没有说明两类文本之间的关系。因此，当前 Apache-2.0 NOTICE 与文件头部文本之间的适用范围仍未确定，应继续标记为 unresolved；这不判断任何许可文本的法律效力或分发义务。

## 官方 NDK r30 快照与文件身份

Android NDK 官方下载页列出 r30 版本 `30.0.16248370`。本机安装目录的 `source.properties` 也记录该版本及 `r30` 发布名。2026-12-02 查询官方 r30 Gitiles `refs/heads/androidx-main` 得到 tip commit `92537cd408ece74f1a3d0fe608932c14221e796e`；该提交中 cpufeatures 目录的 Git tree ID 是 `f14fd2e573a54b575e5a0867fab032249557ca4e`。

下表的 Git blob ID 来自该固定 commit 的官方目录树；本机安装文件的 SHA-256 与此前记录的 NDK r30 文件身份一致。对四个 cpufeatures 文件，本次还用本机 Git 对象 ID 与官方 blob ID 作了逐项比较，四项均一致。

| 官方 r30 路径 | Git blob ID | 本机安装文件 SHA-256 |
| --- | --- | --- |
| `sources/android/cpufeatures/NOTICE` | `d6c092292c614ce80204df312cfb89cdbb946035` | `c870d52f42a8f93023b99a85fe68d02637d6b04e5f35bbcd7f98759adb4e4d49` |
| `sources/android/cpufeatures/cpu-features.c` | `7fce22c5f77d1163c7a424aa977d78adfbc1dfbd` | `1b8a88eb7d3a5437d17e12475539398d3e1c5eef13d85941679841254af0a8f5` |
| `sources/android/cpufeatures/cpu-features.h` | `695e913040c781d26c9a12a10ec798227dc8810c` | `f4989fabece7ea538e3c1272dca47f8a9a4423a87c79a1344a2611e884cb7319` |
| `sources/android/cpufeatures/README.md` | `b31cc4ca25eb56dceb80c43034fa9b7e54bb5982` | `b5f1cbbc92710740bd61658270da781446add4dbadf07c5a9a25b1a2b297a751` |

这些是当前快照的 Git 对象身份，不单独证明许可范围。固定版本文件：[NOTICE](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/NOTICE)、[cpu-features.c](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/cpu-features.c)、[cpu-features.h](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/cpu-features.h)、[README.md](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/README.md)。

## 文件文本观察

- **目录 NOTICE：**正文以 2016 年 Android Open Source Project 版权声明开头，随后是 Apache License 2.0 文本。该文件没有提到 `cpufeatures`、`cpu-features.c`、`cpu-features.h` 或文件适用清单，也没有描述其相对同目录源码头部条款的关系。[固定 r30 NOTICE](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/NOTICE)
- **C 源与头文件：**两者开头均含 2010 年 Android Open Source Project 版权声明、源码再分发条件、二进制再分发条件和免责声明。可观察到两项条件；头部未出现第三项禁止以贡献者或版权所有人名义背书的条件。这里仅描述文本结构，使用“BSD-2-Clause 风格”作为观察，不把它提升为法律定性。[C 源](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/cpu-features.c)、[头文件](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/cpu-features.h)
- **README：**官方 r30 README 只称该库用于 legacy support，并建议迁移到 `google/cpu_features`；它没有声明许可类型或 NOTICE 范围。[固定 r30 README](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/README.md)
- **NDK 根 NOTICE 文件：**固定 r30 根目录 `NOTICE` 与 `NOTICE.toolchain` 的 Git blob ID 分别为 `a87b322c3b959e6e2529d6ef9fce2af6b78cd73a`、`3607cce2af4b4ff3190aeea8d6aad13ffa8c0dec`，且与本机安装文件的 Git blob ID 相同。对这两个文件的字面搜索未发现 `cpufeatures` 或 `cpu-features`；根 `NOTICE` 中另有未标注文件路径的 2016 年 AOSP Apache 文本块。这些根文件没有给出本目录 NOTICE 的逐文件映射。[NDK 根 NOTICE](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/NOTICE)、[NDK NOTICE.toolchain](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/NOTICE.toolchain)

## NDK 官方文档

- [NDK CPU features 指南](https://developer.android.com/ndk/guides/cpu-features) 将 NDK `cpufeatures` 标为 deprecated，并说明未来 NDK 版本会移除它。该页谈的是维护状态，没有说明 Apache NOTICE 与 C/H 头部的许可范围关系。
- [NDK 下载页](https://developer.android.com/ndk/downloads) 当前列出 r30 版本 `30.0.16248370`，并提供 NDK 下载的通用 SDK License Agreement。该页没有列出 cpufeatures 文件或把特定许可文本映射到该库中的文件。

上述文档可确认版本和维护状态，但没有提供本问题所需的逐文件范围声明。

## Git 历史可见范围

本次记录了官方 r30 分支 tip、固定提交中的目录 tree ID 和文件 blob ID，可复核当前快照。对官方 Gitiles 的文件级 `+log` 请求（r30 NOTICE、README、C、H，以及 `platform/ndk` 中对应文件）均收到 HTTP 401，未取得这些文件的提交时间线或引入提交。因此，不能据本次记录判断历史版本是否曾有额外范围说明，也不能把当前快照的文字缺失外推为历史结论。代表性请求：[r30 NOTICE 文件历史查询](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+log/refs/heads/androidx-main/sources/android/cpufeatures/NOTICE?format=JSON)。

## Follow-up (2026-12-02)：官方模块打包与许可元数据

本补充检查官方 Android NDK 构建/打包元数据，确认了 NOTICE 与组件目录之间的**模块级关联**，但没有得到逐文件许可范围。

- **精确 r30 包内元数据：**对固定 r30 提交 `92537cd408ece74f1a3d0fe608932c14221e796e` 的官方 raw bytes 重新下载，`source.properties`（SHA-256 `e73b7dc557cea2da9212c09ee1795434957d62e63b7550eef69fd1887a355d94`）、`Android.mk`（`31b87682821005b53361aefcf5523ddc2eadf2263ac1e68f5809168b8068ae3b`）、NOTICE、README、C、H 六项均与本机 NDK r30 文件逐字节一致。r30 的 [`Android.mk`](https://android.googlesource.com/toolchain/prebuilts/ndk/r30/+/92537cd408ece74f1a3d0fe608932c14221e796e/sources/android/cpufeatures/Android.mk) 只列 `cpu-features.c` 为源码并导出同目录 include；没有 `LOCAL_LICENSE_KINDS`、`LOCAL_LICENSE_CONDITIONS` 或 `LOCAL_NOTICE_FILE`。
- **NDK 自身打包规则：**固定的 [NDK 源码仓库提交 `c4bdd155116a9b42767534b35e93f83a91e4a06f`](https://android.googlesource.com/platform/ndk/+/c4bdd155116a9b42767534b35e93f83a91e4a06f/) 的 [`ndk/checkbuild.py`](https://android.googlesource.com/platform/ndk/+/c4bdd155116a9b42767534b35e93f83a91e4a06f/ndk/checkbuild.py) 将 `cpufeatures` 定义为 `PackageModule`，来源为 `sources/android/cpufeatures`（约 1090–1094 行）。同提交的 [`ndk/builds.py`](https://android.googlesource.com/platform/ndk/+/c4bdd155116a9b42767534b35e93f83a91e4a06f/ndk/builds.py) 规定 `PackageModule` 默认 notice 为 `src/NOTICE`，且目录不经转换安装（约 369–386 行；基础 `Module` 会收集其 notice）。因此，NDK 构建模型确实把同目录 NOTICE 关联到 cpufeatures 模块/包；此模型没有把该 notice 的具体许可条款逐项映射到 C/H 文件。
- **历史 Android.mk 登记：**[NDK r23 更新到 r25 的官方预编译差异](https://android.googlesource.com/platform/prebuilts/ndk/+/3313fbb9d1c99bcb0366559cbda205842b50bcf3%5E1..3313fbb9d1c99bcb0366559cbda205842b50bcf3/) 显示旧版 `cpufeatures/Android.mk` 曾为模块列出 Apache-2.0 和 BSD license kinds、`notice` condition、同目录 `NOTICE`，同时列 `cpu-features.c` 为源码、导出本目录 include；该更新将这些 Android.mk 字段删除。它提供了历史模块级声明，不能当成精确 r30 的文件级声明，也没有规定 Apache 与 BSD 条目的组合运算符或每个文件的适用边界。
- **平台 Soong 元数据：**固定的 [`platform/prebuilts/ndk` 提交 `e0e58e67cd11713799cdf6b50ba5843d62881660` Android.bp](https://android.googlesource.com/platform/prebuilts/ndk/+/e0e58e67cd11713799cdf6b50ba5843d62881660/Android.bp) 为包设置一个 Apache-2.0、BSD、ISC、MIT、NCSA license 列表和顶层 `NOTICE`；它的 `cpufeatures` target 编译 `cpu-features.c` 并导出该目录 include。该文件明确警告“apply every license found to every target”可能不准确。这是 `platform/prebuilts/ndk` main 分支在固定提交 `e0e58e67...` 的快照，不是 NDK r30 预编译提交本身；它支持包级归档方式，却不提供可信的文件级划分。

**补充结论：**官方构建元数据比单纯共置更进一步，确认 NOTICE 会随 cpufeatures 模块/目录被处理；历史模块登记也曾列 Apache-2.0 与 BSD 两种 license kinds。它们都没有说明 NOTICE 的 Apache 文本是否适用于 `cpu-features.c/.h`，或这两种文本如何并存/组合。因此，原文件级边界继续 unresolved，不作 SPDX 表达式或法律结论。

## Follow-up (2026-12-03)：NDK 根 NOTICE 聚合语义

此前已在较早构建源码快照中核对 NOTICE 聚合模型。本次进一步解析官方 `ndk-r30` Git tag：`git ls-remote` 返回 tag object `20b998816b3103ec8a2b0cd00191b8ff40cfa9bb`，peeled commit 为 `c0a0a3e6712eeb645090766058cda091da0fdf70`。该精确 tag 快照给出更强的 r30 来源线索：

- [`ndk/checkbuild.py`](https://android.googlesource.com/platform/ndk/+/c0a0a3e6712eeb645090766058cda091da0fdf70/ndk/checkbuild.py#L1132-L1137) 将 `CpuFeatures` 定义为 `PackageModule`，`src` 是 `sources/android/cpufeatures`，类中没有覆盖 notice 属性。文件 SHA-256 为 `aaf08dbbd9e9c84f7cad94600de5993011f1cac8982ead4fdc77a00e1e49dc1a`。
- [`ndk/builds.py`](https://android.googlesource.com/platform/ndk/+/c0a0a3e6712eeb645090766058cda091da0fdf70/ndk/builds.py#L89-L124) 显示默认 `no_notice=False`、`notice_group=BASE`，初始化时从 `default_notice_path()` 填入 notice；`PackageModule.default_notice_path()` 返回 `src/NOTICE`，目录原样安装（同文件 [365–382 行](https://android.googlesource.com/platform/ndk/+/c0a0a3e6712eeb645090766058cda091da0fdf70/ndk/builds.py#L365-L382)）。文件 SHA-256 为 `fb14f509d97d8b8b3cbefc9e34c999369aa26377b5eb56ae22691a6e07546991`。
- [`create_notice_file`](https://android.googlesource.com/platform/ndk/+/c0a0a3e6712eeb645090766058cda091da0fdf70/ndk/checkbuild.py#L2036-L2055) 收集同组模块 notice；构建流程把 `NoticeGroup.BASE` 写到 `$NDK/NOTICE`（同文件 [2412–2415 行](https://android.googlesource.com/platform/ndk/+/c0a0a3e6712eeb645090766058cda091da0fdf70/ndk/checkbuild.py#L2412-L2415)）。
- `ndk-r30` tag 下的 `sources/android/cpufeatures/NOTICE`、`cpu-features.c`、`cpu-features.h` SHA-256 分别为 `c870d52f42a8f93023b99a85fe68d02637d6b04e5f35bbcd7f98759adb4e4d49`、`1b8a88eb7d3a5437d17e12475539398d3e1c5eef13d85941679841254af0a8f5`、`f4989fabece7ea538e3c1272dca47f8a9a4423a87c79a1344a2611e884cb7319`，均与本机 NDK `30.0.16248370` 文件逐字节相同。本机 `$NDK/NOTICE` SHA-256 为 `a3c12eee897f63991da71464b690433a15d0d74a508ce0e275436279bdcaff58`，并包含这份 577 字节目录 NOTICE 的完整原文。

这将结论从旧构建快照推进到官方 `ndk-r30` 源标签，并确认三项组件文件与安装版完全相同、安装包根 NOTICE 实际包含该文本。它仍不是 NDK 30.0.16248370 发布构建的 provenance/attestation；根 NOTICE 汇集也不说明 Apache 文本如何适用于 C/H 或与文件头部并存。C/H 仍带 BSD-2-Clause 风格头部，文件级表达式继续 unresolved；不分配 SPDX、不更改 BOM。

**2026-12-02 retrieval_feedback：**查询 Aggregate 项目知识索引与 2026-12-02 项目 note 中的 `A3.6`、`cpufeatures`、`NOTICE`；采用当天 note 中 A3.6 来源/许可门槛仍开放的总体状态，没有找到 cpufeatures 范围裁定。通过官方 Gitiles 固定 r30 raw endpoint 比较六项本机/官方 NDK 文件字节；另核对上述固定 `platform/ndk` 和 `platform/prebuilts/ndk` 提交以及 r23→r25 更新 diff。此前 `+log` 文件级历史请求仍为 HTTP 401；此次找到的旧构建差异仅补充模块级线索，不等同于 r30 文件历史。

**2026-12-03 retrieval_feedback：**回读当前 A3.6 cpufeatures 记录，解析官方 `ndk-r30` tag peeled commit，并从固定 Gitiles 内容复核模块 notice 默认值、聚合组、根 NOTICE 输出路径和三个组件文件哈希；与本机 NDK 30.0.16248370 逐字节比较。没有把 tag/本地文件匹配夸大为发布构建 attestation，也没有改变 unresolved 状态或 BOM。

## 证据与解释边界

**源文本事实：**固定 r30 的同目录 NOTICE 没有声明覆盖对象；C/H 各自带有 BSD-2-Clause 风格条款；README 和已检查的 NDK 官方页面没有解释这两组文本的关系。

**解释：**现有证据不能支持“Apache-2.0 NOTICE 明确仅适用于 `cpu-features.c` 与 `cpu-features.h`”这一说法。与此同时，当前 NOTICE 的存在和位置也不足以判定它是附加许可、对整个库的声明，还是发行包层面的文本。两者关系保持 unresolved；本记录不提供法律意见或组合 SPDX 表达式。

## retrieval_feedback

`partly adopted`：按 Aggregate 项目知识索引检索 `cpufeatures`、`cpu-features`、NOTICE 和 BSD-2-Clause，阅读匹配的当前项目记录 `2026-12-01/aggregate/01a1c4f2-53d2-7c80-889d-ea988fc30461__daily-task.md`。沿用其中的官方文件路径与待解问题作为检索线索；范围结论和文件身份均重新对照官方固定 r30 Gitiles 快照与 NDK 文档，未把旧记录本身作为许可范围证据。官方文件历史入口返回 HTTP 401，因此历史提交范围未验证。
