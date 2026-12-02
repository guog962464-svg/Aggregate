# Node v26.14.0 签名密钥状态研究

核验日期：2026-12-02。对象是验证 Node v26.14.0 上游 `SHASUMS256.txt.asc` 时记录的 signer Key ID `20B1A390B168D356`，对应 primary fingerprint `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356`。本报告只说明 Node 官方公布的密钥授权状态及现有验证能证明的范围，不替代完整 OpenPGP 密钥状态或信任链审计。

## 官方公布的状态

[Node v26.14.0 README 的 Release keys 段](https://github.com/nodejs/node/blob/v26.14.0/README.md#release-keys)列出 Antoine du Hamel 的上述完整 fingerprint，并链接 Node 项目维护的 active-key keyring。[`nodejs/release-keys` README](https://github.com/nodejs/release-keys/blob/481637f813e912c4aa3622d7964ab426c97b8e8d/README.md#L1-L24)在 `Active releasers keys` 区段列出同一密钥；随后将其他旧密钥单列为曾用于历史版本的密钥。本次通过 `git ls-remote` 回读，该仓库 `main` 在核验日指向 commit `481637f813e912c4aa3622d7964ab426c97b8e8d`；该 pinned README SHA-256 为 `caee8c460eee4240f17e11290032b71ee1a5ba06fdbc106db4b77d097b5cca49`。

同一 commit 的[密钥库生成脚本](https://github.com/nodejs/release-keys/blob/481637f813e912c4aa3622d7964ab426c97b8e8d/generate-gpg-dir.sh#L262-L273)从 README 的 active 区段导入密钥并复制出 `gpg-only-active-keys`，再把 retired 区段导入完整 keyring。README 说明 active-only keyring 用于验证未来发布签名。当前 Node 官方原始公钥文件 SHA-256 为 `5115095e2f8010c75da052ecb1cfb3af630e084f0f8daa93a863557b01b0f90a`；active-only `pubring.kbx` SHA-256 为 `140f2ad5260fd62773b6243ce8e1d3009645d558f121b8262c55e383dc285932`。原始公钥和该 keyring 均来自上述固定 commit：[公钥文件](https://github.com/nodejs/release-keys/blob/481637f813e912c4aa3622d7964ab426c97b8e8d/keys/5BE8A3F6C8A5C01D106C0AD820B1A390B168D356.asc)、[active-only keyring](https://github.com/nodejs/release-keys/blob/481637f813e912c4aa3622d7964ab426c97b8e8d/gpg-only-active-keys/pubring.kbx)。

因此，可以确认截至核验日，**Node 官方发布流程把该 fingerprint 列为 active releaser key**。单独出现在仓库的 `keys.list` 只能确认它在密钥集合中，不能表示 active 状态；这里的状态结论依据 README 的 active/retired 分区及生成脚本，而非只看该清单。

## 密码学验证与限制

既有[发布签名验证记录](android-a3-node26.14.0-release-signature-verification.json)记载：隔离环境中的 PGPy 0.6.0 对 Node 官方 [`v26.14.0/SHASUMS256.txt.asc`](https://nodejs.org/dist/v26.14.0/SHASUMS256.txt.asc) cleartext 签名验证成功，签名 Key ID 为 `20B1A390B168D356`，其 fingerprint 与 Node 官方列表相符；清单内源码 tarball 的 SHA-256 也与本机归档一致。此次研究从固定 commit 重新取得的公钥文件哈希与该验证记录一致。

PGPy 0.6.0 **本身**不验证 key self-signatures、revocations 或 disabled-key flags；本报告最初写入时，本机也没有 `gpg`/`gpg2`。后续于 2026-12-02 使用第二个实现 OpenPGP.js 6.3.3 复核同一固定公钥：primary self-signature、2 个 UID self-certifications 与检查时点的证书有效性/证书内 revocation 检查均通过，细节见下方[独立复核](#2026-12-02-openpgpjs-独立复核)。这补足了公钥文件自签名与当时证书状态的独立证据，仍不证明完整 OpenPGP 信任链。Node 官方 active 列表是 Node 对发布授权状态的声明；它不单独证明密钥在所有外部渠道均未被吊销。将密钥归属于特定个人及 Node 发布权限，仍依赖 Node 官方对 fingerprint 的发布和信任。

更早的 packet 结构解析未在该固定 ASCII-armored 公钥文件中观察到 revocation-class signature packet；它只能描述文件内包含的 packets。OpenPGP.js 检查的是该文件在 `2026-12-02T10:59:51.583Z` 的密码学状态，没有查询 keyserver、后续吊销发布渠道、ownertrust/web-of-trust 或第三方身份认证，也没有检查本机 GPG keyring 的 disabled 状态。未访问 Keychain、密码、手机/ADB、Host、LAN 或 UI。

## 检索反馈

查询了当前 Aggregate 的 26.14.0 签名验证记录与项目索引；沿用的既有结论是“PGPy 验证了发行清单签名，但未检查自签名、吊销或禁用状态”。本报告把这项边界与 Node 官方 active-key 声明分开表述；没有从官方清单推导完整信任链有效。

## 2026-12-02 OpenPGP.js 独立复核

为补足上述 PGPy 0.6.0 的 self-signature 限制，在 `/private/tmp/aggregate-openpgp-tool-2026-12-02` 使用 Node v24.14.1 隔离安装 OpenPGP.js 6.3.3；npm lifecycle scripts 禁用，包 integrity 为 `sha512-W0foQI+Zb7/TCy7Z50gqZejYe3oJkiZJ9OSV4ImuRT8MmoKOJhtAMvRm6w9STlyYluLiuezG7+0Qdqbcmmx7ig==`。未安装系统软件，未访问 Keychain。

- 复核对象仍是 `/private/tmp/node26-release-key-5BE8A3F6C8A5C01D106C0AD820B1A390B168D356.asc`，SHA-256 `5115095e2f8010c75da052ecb1cfb3af630e084f0f8daa93a863557b01b0f90a`。计算出的 fingerprint 为 `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356`。
- OpenPGP.js `verifyPrimaryKey` 在 `2026-12-02T10:59:51.583Z` 接受此 primary certificate；`getExpirationTime()` 返回 `Infinity`。`verifyAllUsers()` 对 2 个 user ID self-certification 全部返回有效。`getSigningKey(20B1A390B168D356)` 在该时点解析到有效 primary signing key。
- 使用同一实现验证 Node 官方 `SHASUMS256.txt.asc` cleartext signature，结果有效且 signer 为 `20B1A390B168D356`。签名清单中的 `node-v26.14.0.tar.xz` SHA-256 与本地 63,487,460-byte 归档一致：`41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。
- OpenPGP.js 官方 `Key` API 文档说明 `verifyPrimaryKey` 检查 revocation signatures、expiration 和 valid self-signature，`verifyAllUsers` 检查 user self-certifications；工具版本来源为 [OpenPGP.js v6.3.3 release](https://github.com/openpgpjs/openpgpjs/releases/tag/v6.3.3)，包来源与 integrity 可由 [npm package](https://www.npmjs.com/package/openpgp/v/6.3.3) 回读。本次运行的逐项输入/输出见[独立复核 JSON](android-a3-node26.14.0-openpgpjs-cross-verification.json)。
- 结论限于该固定公钥文件和检查时点：该证书的 self-signatures、过期及证书内 revocation 检查由第二个实现通过；没有查询额外 keyserver/撤销发布渠道，没有验证 ownertrust、第三方身份认证或本机 GPG keyring disabled 状态。Node 官方 active-key 列表仍是该 fingerprint 获得 Node 发布授权的依据，而不是本地密码学运行本身。OpenPGP.js npm 包与源码的发布构建对应关系也未独立证明。

这一复核补足了公钥自签名和证书内吊销状态的第二实现证据，但不改变 Node Android 候选的 SPDX/NOTICE unresolved、法律复核、正式构建证明、产品 Release 集成/签名及 4 KB/16 KB 设备门槛；A3.6/A4.7 和产品 npm/CLI gate 继续开放。

## 2026-12-02 官方发布页面现行状态回查

- 当日再次查看 [Node.js v26.14.0 release 页面](https://github.com/nodejs/node/releases/tag/v26.14.0)，页面记录该版本 tag 的签名状态为 Verified，签名 key ID 为 `20B1A390B168D356`。此页面记录的是 Git tag 的 verified signature，不替代本报告对 `SHASUMS256.txt.asc` 和源码归档的独立校验。
- [Node.js release-keys 当前 README](https://github.com/nodejs/release-keys/blob/main/README.md)仍将对应 primary fingerprint `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356` 列在 Node.js releaser keys 中。它支持 Node 项目公开的发布授权状态；不能证明外部撤销渠道、ownertrust 或第三方身份认证。
- **verified_scope：**本次查询两份官方 GitHub 页面（2026-12-02）；没有固定其当前 `main` 的 commit SHA。OpenPGP.js 6.3.3 对提供公钥材料的 self-signature 与证书内 revocation 检查结果按 18:59 时点记录；没有查询 keyserver 或后续撤销信息，本机 GPG disabled-key 状态仍未知。GnuPG 未在本机找到，因此没有执行本地 GPG keyring 验证。

## 2026-12-03 外部公钥目录与官方列表复核

- `nodejs/release-keys` 固定提交 `481637f813e912c4aa3622d7964ab426c97b8e8d` 的 README 以 `Active releasers keys` 与 `Retired keys` 注释分区；目标 fingerprint `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356` 位于 active 区。Node v26.14.0 release 页面继续显示 tag 签名 Verified、Key ID `20B1A390B168D356`。本轮浏览器现行页面也仍列出该指纹；公开资料只支持 Node 项目公布的发布授权状态。
- 2026-12-03 01:23:12 Asia/Shanghai 对 `keys.openpgp.org` fingerprint endpoint 做一次只读 GET，HTTP 200 返回 1,410 字节材料，SHA-256 `3adca70e0239a43803df385987be8303ed9abb3c2fb203feeda31dc6a5256731`；其字节与 Node 固定提交中的 924 字节官方 key 文件不同。packet 类型扫描观察到 `0x13` 与 `0x18`，没有观察到 RFC 9580 定义的 key/subkey/certification revocation signature types `0x20`、`0x28`、`0x30`；没有对该目录响应的签名做密码学验证。依据 [keys.openpgp.org API](https://keys.openpgp.org/about/api/)，该 endpoint 是按 fingerprint 取回公钥材料的接口，不是 `not revoked` 状态服务。因此结果仅限一次目录响应，不说明完整性、全球状态或未公开撤销。
- 当时本机 PATH 未找到 `gpg`、`gpg2` 或 `sq`，未读取 GnuPG keyring；本机 disabled 标记、ownertrust 与第三方身份认证状态保持未知。
- 完整时间、哈希和扫描限制见[本次补充核验报告](android-a3-node26.14.0-release-key-current-status-2026-12-03.md)。综合现有 PGPy 与 OpenPGP.js 对固定 Node key 的签名、自签名及证书内 revocation 检查，可确认这些特定材料/时点的验证结果；外部后续撤销渠道及本机 GPG 状态仍不完整。此项不构成完整信任链或上游构建 attestation，也不改变 A3.6/A4.7 的许可、正式来源、产品签名及设备验收门槛。
