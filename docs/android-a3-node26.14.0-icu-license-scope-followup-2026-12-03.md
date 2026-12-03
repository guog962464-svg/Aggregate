# Node 26.14.0 ICU4C small-icu 直接源码来源与许可补核

基线 Aggregate `cfee1e0548b8f612bb5da2880bdba8da0d561b2b`，以 `git archive` 导出隔离快照。本报告限于既有 Android arm64 API 24 静态链接清单所标 `sourceComponentId=icu` 的 457 条对象对应直接源及其文本线索；不判定完整 ICU、最终二进制 SPDX、NOTICE 完整性或法律批准。

## 输入与固定版本

- [Node v26.14.0 `tools/icu/current_ver.dep`](https://github.com/nodejs/node/blob/v26.14.0/tools/icu/current_ver.dep) 指向 [ICU4C 78.3 官方发布源归档](https://github.com/unicode-org/icu/releases/download/release-78.3/icu4c-78.3-sources.tgz)，记录 SHA-256 `3a2e7a47604ba702f345878308e6fefeca612ee895cf4a5f222e7955fabfe0c0`。构建树 `uvernum.h` 记 78.3；Node 的 [shrink-icu-src.py](https://github.com/nodejs/node/blob/v26.14.0/tools/icu/shrink-icu-src.py) 说明存在裁剪流程。未下载、重算上游归档或逐项与其比较，不能把 URL/hash 声明当作本轮验证的上游字节对应；Node 的 patch 也须单独考虑。
- 现存 Node 源归档 `/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0.tar.xz` SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；`deps/icu-small/LICENSE` SHA-256 `e55522d81edc687a341a4411e0776e54ca654e90147f354a90458aaced4116af`；`tools/icu/current_ver.dep` `73cdc3d4b3eb4ee85714d34f0891b3e807519a3a2513b8eeb36ec961a9c0a42c`；`uvernum.h` `13cd24940babf5c6c1016131c9917742fc6cf198228689904d88116bb7d04118`。三文件均逐字匹配 Node tar 成员。
- 固定基线的 `docs/android-a3-node26.14.0-static-link-objects.jsonl` SHA-256 `26659430a7ea0e0808d4b1af44b2202ef7e875806800642c1c90c8df1f25b88d`。依该文件逐行核 457 条直接源 SHA-256：457/457 与现存构建树匹配，456/456 个 `deps/icu-small` 路径同时与 Node tar 成员逐字匹配；剩余 1 个生成源 `out/Release/obj/gen/icusmdt78_dat.c` SHA-256 `139a222388fd4e0057a25090232db886eca4e2bccbacfdf96af231588fdcf9da`，不在源 tar 内。路径、源和对象哈希的完整逐项表以该固定侧车为准。
- 按清单归档分布：`libicui18n.a` 253、`libicuucx.a` 202、`libicudata.a` 1、`libicustubdata.a` 1；该清单用 `libicuucx.a` 名称。`libicui18n.a` 还有一条标为 `node` 的 `tools/icu/patches/78/source/i18n/dtfmtsym.cpp`，源 SHA-256 `0dbfde78628cac0b60fe13023d45ce4ae7ce722fff9237ad03ea4db3867e8794`，也与 Node tar 成员相同，未混入 457 条。源哈希确认不等于本轮重新枚举实际 archive、复核对象 payload、链接保留范围或生成数据来源闭包。

## 直接源中的许可与归属

[Node 所带 LICENSE](https://github.com/nodejs/node/blob/v26.14.0/deps/icu-small/LICENSE) 41 行给 Unicode-3.0 标识，45–49 行说明后续为第三方 notices 或附加条款。它是 Unicode 部分的来源候选，不能自动外推给全部源或生成数据。

| 清单直接源 / 对象 | 观察与工作边界 |
|---|---|
| `i18n/double-conversion-{bignum-dtoa,bignum,cached-powers,double-to-string,fast-dtoa,string-to-double,strtod}.cpp`，对应同名七个 `libicui18n.a` 对象 | 七份均在第 4 行起注明来自 double-conversion，并附各自原始 V8 作者版权和三条 BSD 风格许可。各文件实际版权年份不完全相同，不能只转录根 LICENSE 405–432 行的汇总文字而忽略文件自身 notice；此七个直接源为 `BSD-3-Clause` 文字候选。七项源/对象映射及源哈希均可在固定侧车按文件名查到；共享 double-conversion 头与其他非同名源码是否含继承代码尚未全面验证。 |
| `common/punycode.cpp` → `libicuucx.a(punycode.o)` | 文件第 20–38 行称源自 Adam M. Costello 的 `punycode.c 0.4.0`，并含独立的不可撤销许可、禁止误导作者/版本信息等条件；文件同时有 Unicode/IBM 头。见 [Node 固定源](https://github.com/nodejs/node/blob/v26.14.0/deps/icu-small/source/common/punycode.cpp) 和 [ICU 78.3 固定源](https://github.com/unicode-org/icu/blob/release-78.3/icu4c/source/common/punycode.cpp)。这是具体文件的独立授权线索，未确认 SPDX 映射、原始代码完整演变及最终分发材料；`uidna.cpp`、`uts46.cpp` 引用接口并不证明它们同样复制原始实现。`#if !UCONFIG_NO_IDNA` 使编译和保留范围仍需核。 |
| `i18n/decContext.cpp`、`i18n/decNumber.cpp` | 两文件头均写 IBM decNumber 及“ICU 1.8.1 and later”许可；根 LICENSE 53–86 行提供旧 ICU 条款。新 Unicode 头与旧条款关系、各自适用方式未解决，不能仅按时间或根标识假定替换、OR 或 AND。 |
| `common/stringpiece.cpp`、`i18n/selfmt.cpp` | 分别有 Google 2004 onward 和 Yahoo 2010 版权归属，同时有 Unicode 许可指针；本轮未发现文件中独立授予文本或确立独立许可，来源/NOTICE 映射待核，不能仅凭作者名称添加 SPDX。 |
| `common/uloc_tag.cpp` | 多处记载由 IANA language-subtag registry 生成的表；具体输入快照、生成过程及适用权利状态未核。归档源字节匹配不解决数据祖先许可。 |
| `i18n/calendar.cpp` 等时区相关代码 | 引用 tz database 的行为/事实不单独证明具体第三方代码或数据纳入；实际时区数据和生成输入另查。 |

对 456 个固定直接源执行关键词检索（copyright、license、permission、derived from、public domain、redistribution、IANA 等），人工查看上述非普通 Unicode 头线索。关键词不能证明无未标注来源，也不能证明被预处理或最终保留。七项 double-conversion 和 punycode 已覆盖清单中按对应直接文件命名的全部对象；不声称涵盖相关头、间接复制或其他归档。

## LICENSE 其余条款的范围

- 53–86 行旧 ICU 许可与上述两个 decNumber 源有明确文字线索；适用关系未闭合。
- 90–293 行中日字典及 Google、Libtabe、IPADIC/ICOT 条款，296–334 行老挝字典，338–376 行缅甸字典均指向字典数据。它们不以该文件名直接出现在 457 条对象源路径；生成数据 C 文件和输入尚未逐项追踪，因此不能断言这些数据或通知未进入产品。
- 380–401 行描述时区数据库数据和代码；相关时间处理源存在，但是否包含具体第三方 TZ 数据/代码未确认。
- 436–460 行指 `vendor/json/upstream/single_include/nlohmann/json.hpp`；464–495 行 `aclocal.m4`、499–525 行 `config.guess`、529–542 行 `install-sh` 为各自构建文件及不同条款/例外；546–568 行 `sorttable.js` 标 ICU4J。它们均不是 457 条直接源路径；未核共享头、生成器和构建工具依赖，不能据此推断它们不存在于其他闭包。

## 复现与限制

macOS 本地 Python `3.15.2`。从基线用 `git archive cfee1e0548b8f612bb5da2880bdba8da0d561b2b | tar -xf - -C <隔离目录>` 获取侧车；如下只读方法按 `sourceComponentId` 核现存构建树，并单向顺序读取压缩 tar 避免随机解压：

```python
import hashlib, json, pathlib, tarfile
root = pathlib.Path('/private/tmp/aggregate-node-26.14.0-static-2026-12-01/node-v26.14.0')
sidecar = pathlib.Path('<隔离目录>/docs/android-a3-node26.14.0-static-link-objects.jsonl')
rows = [json.loads(s) for s in sidecar.open()]
rows = [x for x in rows if x.get('sourceComponentId') == 'icu']
assert len(rows) == 457 and all(len(x['sourcePaths']) == 1 for x in rows)
for x in rows:
    assert hashlib.sha256((root / x['sourcePaths'][0]).read_bytes()).hexdigest() == x['sourceSha256']
want = {x['sourcePaths'][0]: x for x in rows if x['sourcePaths'][0].startswith('deps/icu-small/')}
seen = set()
with tarfile.open(str(root) + '.tar.xz', 'r|xz') as tar:
    for member in tar:
        path = member.name.removeprefix('node-v26.14.0/')
        if path in want:
            b = tar.extractfile(member).read()
            assert b == (root / path).read_bytes()
            assert hashlib.sha256(b).hexdigest() == want[path]['sourceSha256']
            seen.add(path)
assert len(want) == 456 and seen == set(want)
print('457 tree hashes; 456 Node tar bytes matched')
```

这次未重新构建或测试、复核 457 个实际归档成员/对象和最终保留段，也未完整审计共享头、条件编译、上游发布源字节、生成数据和 generator、NOTICE 或产品分发材料。已有清单的 map/成员记录只作为历史证据。未修改共享工作树、知识索引、Git index/refs，未提交推送或操作设备、Host、Keychain。项目知识检索没有找到针对 ICU 例外的独立结论；部分采用基线候选报告中的 457 数量和 double-conversion/punycode 线索，本轮重新核对固定源。遵照隔离写入边界，知识归档由主任务处理。
