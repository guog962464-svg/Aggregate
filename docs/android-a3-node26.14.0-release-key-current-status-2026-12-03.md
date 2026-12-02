# Node v26.14.0 发布密钥：公开状态补充核验

核验时间：2026-12-03 01:23（Asia/Shanghai，UTC+08；公开目录响应时间 2026-12-02 17:23 UTC）。

对象为 Node v26.14.0 发布签名的 signer key ID `20B1A390B168D356`，primary fingerprint `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356`。本文只补充检查时点的官方 active/retired 公告状态、一个公开 OpenPGP 目录返回的材料及其证据边界；不重做既有发布签名和证书自签名验证。

## Node 官方状态

只读 `git ls-remote` 在本次核验时显示 [`nodejs/release-keys` 的 `main`](https://github.com/nodejs/release-keys) 仍指向 `481637f813e912c4aa3622d7964ab426c97b8e8d`，与 2026-12-02 既有核验的提交相同。该固定提交的 [README active releasers 区段](https://github.com/nodejs/release-keys/blob/481637f813e912c4aa3622d7964ab426c97b8e8d/README.md#L1-L30)继续将目标 fingerprint 列在当前 Node.js releaser keys 下；`Retired keys` 区段列出历史发布密钥，未列出目标 fingerprint。固定提交中的[官方公钥文件](https://github.com/nodejs/release-keys/blob/481637f813e912c4aa3622d7964ab426c97b8e8d/keys/5BE8A3F6C8A5C01D106C0AD820B1A390B168D356.asc)本次读取为 924 字节，SHA-256 `5115095e2f8010c75da052ecb1cfb3af630e084f0f8daa93a863557b01b0f90a`，与既有记录一致。

Node v26.14.0 tag 下的 [README Release keys 段](https://github.com/nodejs/node/blob/v26.14.0/README.md#L784-L832)也列出此 fingerprint，并将先前发布密钥单独列出；[`v26.14.0` release 页面](https://github.com/nodejs/node/releases/tag/v26.14.0)记录 tag signer 为同一 key ID。它们支持“Node 官方在所查发布资料中仍把该密钥作为 releaser key 公布”，不证明所有外部渠道的密钥状态。

## 公开目录查询

在 2026-12-03 01:23:12 Asia/Shanghai（服务器 `Date` 响应为 `Wed, 02 Dec 2026 17:23:12 GMT`），向 [`keys.openpgp.org` 按 fingerprint 查询接口](https://keys.openpgp.org/vks/v1/by-fingerprint/5BE8A3F6C8A5C01D106C0AD820B1A390B168D356)发出一次只读 GET，得到 HTTP 200 和 `application/pgp-keys`。该服务的 [API 说明](https://keys.openpgp.org/about/api/)定义该接口为按 fingerprint 返回 ASCII-armored 公钥；它不是 Node 项目运营的状态公告。

该响应为 1,410 字节、SHA-256 `3adca70e0239a43803df385987be8303ed9abb3c2fb203feeda31dc6a5256731`，与 Node 固定提交中的 924 字节公钥文件不相同。对两份 armored 数据做了只读 packet 结构扫描，没有验证其中签名：目录响应中观察到的 signature type 为 `0x13` 与 `0x18`，没有观察到 OpenPGP 定义的 key revocation `0x20`、subkey revocation `0x28` 或 certification revocation `0x30` packet。RFC 9580 定义了这些类型：[signature types](https://www.rfc-editor.org/rfc/rfc9580.html#section-5.2.1)。

因此，这次目录查询没有提供可读的撤销证据；它只描述该目录此刻返回的这一份、且与 Node 官方材料字节不同的公钥数据。HTTP 200 不是目录颁发的 `not revoked` 状态，也不能证明目录数据完整或全球无撤销信息。没有据此把目录材料等同于 Node 官方公钥或重新断言其证书有效。

## 本机 GnuPG 状态与边界

本机 PATH 中未找到 `gpg`、`gpg2` 或 `sq`，所以没有读取本地 GnuPG keyring，也没有核实该 fingerprint 是否存在或被本机标记为 disabled。此项状态保持未知。GnuPG 文档把 `disable`/`enable` 描述为对整个 key 的本地控制，并单独描述了将撤销证书合并进公钥、再发布更新公钥的流程；据此，本机 disabled 标记不能替代对已发布撤销数据的检查。[GnuPG key management](https://gnupg.org/documentation/manuals/gnupg-devel/OpenPGP-Key-Management.html)；[GnuPG keyserver 选项](https://gnupg.org/documentation/manuals/gnupg/GPG-Configuration-Options.html)；[GnuPG `--refresh-keys` 文档](https://gnupg.org/documentation/manuals/gnupg26/gpg.1.html)。

## 结论

截至 2026-12-03 01:23 Asia/Shanghai，Node 官方公开源继续将 fingerprint `5BE8A3F6C8A5C01D106C0AD820B1A390B168D356` 列为 active releaser key，未将其列入所查固定提交的 retired keys。一次 `keys.openpgp.org` 目录查询返回了对应 fingerprint 的公钥材料；该返回材料的 packet 扫描未发现撤销类 signature packet。当前证据支持“所查 Node 官方源仍公布为 active；该目录返回副本未见撤销类 packet”，不支持“全球不存在公开或未公开撤销”这一更强结论。本机 GnuPG disabled 状态未知。

本核验只访问公开 GitHub、Node 官方源码文件、`keys.openpgp.org` 和官方 GnuPG/IETF 文档；未访问 Keychain、手机/ADB、Mac Host、LAN 或 UI。未修改既有研究报告，未导入/刷新任何 keyring，未提交或推送。
