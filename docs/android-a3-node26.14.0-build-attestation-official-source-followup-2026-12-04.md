# Node v26.14.0 official release-signature and build-attestation follow-up

核验时间：2026-12-04 03:11–03:16 Asia/Shanghai（UTC 2026-12-03 19:11–19:16）。基线：Aggregate `main` HEAD `e38e73ce498999174953d3ebf82306501f0f10ea`。本报告仅核对官方 Node.js 与 GitHub 页面、源码、API 规范及公开 endpoint；只新增本文件。

固定对象是 Node v26.14.0 官方源码归档 `node-v26.14.0.tar.xz`，SHA-256 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`。本机保留归档重算得同一值；另一个 `.tar.gz` 发布物的官方哈希是 `1e922b2dfe8f04a58e8af7c1f77caf0e346a5095a9f84a928c8a10cbfcb91c0e`，不能与本次 `.tar.xz` 混用。

## Signed checksum 与源码归档

Node v26.14.0 的[官方发布归档页](https://nodejs.org/en/download/archive/v26.14.0)将该版本标为官方发行版，并链接到“Signed SHASUMS”与该版本源码 tarball。直接读取的官方 [`SHASUMS256.txt.asc`](https://nodejs.org/download/release/v26.14.0/SHASUMS256.txt.asc) 是 OpenPGP clear-signed 文本：包含 `BEGIN PGP SIGNED MESSAGE`、`BEGIN PGP SIGNATURE`，并列出 `.tar.xz` 的上述 SHA-256。Node 发布博客也嵌入同一带签名的 SHASUMS 内容。对本机固定 `.tar.xz` 重算 SHA-256 与该行完全一致。

因此证据链是：验证发布者对 SHASUMS 清单的 OpenPGP 签名，再验证归档字节匹配清单里的 `.tar.xz` SHA-256。Node 项目 README 的[官方二进制验证步骤](https://github.com/nodejs/node/blob/v26.14.0/README.md#verifying-binaries)明确区分 `gpgv` 验签与 `shasum --check`。签名对象是清单，不是单独对 tarball 做的 OpenPGP 签名；清单哈希也不单独说明文件由哪个构建器、环境或输入构成。

本次读取官方 clear-signed 文本并复算归档哈希，没有重新执行公钥导入/验签。仓库既有[签名密钥研究](android-a3-node26.14.0-signing-key-status-research.md#密码学验证与限制)记录了 PGPy 0.6.0 和 OpenPGP.js 6.3.3 对同一官方签名清单的验证、签名者 key ID `20B1A390B168D356` 及归档哈希匹配；该既有记录的限定仍适用：这不是完整 OpenPGP 信任链、发布者身份的第三方认证或外部吊销状态审计。

## Git tag / GitHub release verification

GitHub 的 [Node v26.14.0 release 页面](https://github.com/nodejs/node/releases/tag/v26.14.0)在本次读取时显示 tag `v26.14.0` 为已验证签名（GPG key ID `20B1A390B168D356`），并显示 release commit `193c052` 的签名也为 Verified。Node v26.14.0 固定版本的[发布流程文档](https://github.com/nodejs/node/blob/v26.14.0/doc/contributing/releases.md#11-tag-and-sign-the-release-commit)要求使用发布者 GPG key 对 release tag 签名；其[发布构建与签名步骤](https://github.com/nodejs/node/blob/v26.14.0/doc/contributing/releases.md#9-produce-release-builds)记载 release artifacts 由 Jenkins release job 生成、worker artifacts 上传到 Jenkins；[签名发布步骤](https://github.com/nodejs/node/blob/v26.14.0/doc/contributing/releases.md#15-promote-and-sign-the-release-builds)要求同一发布者在晋升构建产物时签署 SHASUMS。

这些材料各自支持 tag/commit 的签名验证及发布清单的签名关系。GitHub 的 Verified tag 不等于二进制/源码 tarball 的 builder attestation；签名 tag 确认的是 Git 对象及其 signer 验证结果，不能单独证明发布 tarball 是如何由该源码构建出来的。发布流程文档是通用流程说明，不是 v26.14.0 某次 Jenkins 执行的 build log 或可验证的输入—输出声明。

## 官方 release workflow 与 build attestation

固定 v26.14.0 源码中的 [`post-release.yml`](https://github.com/nodejs/node/blob/v26.14.0/.github/workflows/post-release.yml)只显示 GitHub Actions 在发布后触发 `nodejs/release-cloudflare-worker` 的链接更新和 `nodejs/nodejs.org` 的发布博客生成；其权限是 `contents: read`，文件中没有构建 release archive 或生成 artifact attestation 的步骤。另有 [`build-tarball.yml`](https://github.com/nodejs/node/blob/v26.14.0/.github/workflows/build-tarball.yml)：它在 pull request 和 `main`/staging/release 分支 push 时运行，显式设置 `DISTTYPE=nightly`，以 `SKIP_XZ=1` 生成 `.tar.gz` 并用 `actions/upload-artifact` 上传；顶层权限为 `contents: read`。这说明 Node 仓库有 GitHub Actions CI tarball 路径，但文件没有 `actions/attest` 或构建 provenance 步骤，上传普通 workflow artifact 也不等同于 artifact attestation。该 CI `.tar.gz` 流程不是发布文档所述、生成 `.tar.xz` 正式发布物的 Jenkins release-build/手动晋升路径。

GitHub 官方[构建 provenance 的 artifact-attestation 指南](https://docs.github.com/en/actions/how-tos/secure-your-work/use-artifact-attestations/use-artifact-attestations#generating-build-provenance-for-binaries)说明，GitHub Actions 需配置 `id-token: write`、`contents: read`、`attestations: write` 并运行 `actions/attest` 等步骤，才会生成对应的 artifact attestation。此次检查的 Node 固定版本 release 流程文档和上述 post-release workflow 没有记载这类步骤或附带的 attestation bundle/predicate。

这个有限检查只说明：核对的官方 release 流程资料未展示为该源码 tarball 生成并发布 build attestation 的机制或记录。它不能证明 Node 的 Jenkins、内部系统、其他 GitHub workflow、非公开记录或其他服务绝无 provenance，也没有取得这次发布的 Jenkins job、builder 身份、完整 source/material 声明或签名 attestation。**Node v26.14.0 源码 tarball 的 original builder provenance 因而仍 unresolved。**

## GitHub repository-attestation endpoint 与 404

GitHub 当前[repository attestations REST 文档](https://docs.github.com/en/rest/repos/attestations#list-attestations)将查询定义为按 repository 与 subject digest 列出 attestations，digest 格式为 `sha256:HEX_DIGEST`，并说明仅请求公开资源时可匿名访问。该文档在“HTTP response status codes”中只列出 `200 OK`，没有为此查询定义 `404` 的含义。

GitHub 的[版本化 OpenAPI 描述](https://github.com/github/rest-api-description/blob/main/descriptions/api.github.com/api.github.com.2026-03-10.yaml#L57432-L57473)中，`operationId: repos/list-attestations` 的 path 参数同样要求 `sha256:HEX_DIGEST`，`responses` 只定义 `200`。因此 404 不能按当前公开规范直接解读为“没有匹配 attestation”。这只是规范未说明该状态语义，不证明服务端的所有内部行为未知，也不证明查询一定失败或隐藏记录存在。

仓库已有[2026-12-03 的匿名查询记录](android-a3-node26.14.0-github-attestation-lookup-2026-12-03.md)：对精确 URL [`GET /repos/nodejs/node/attestations/sha256:41986f2c…`](https://api.github.com/repos/nodejs/node/attestations/sha256%3A41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622) 观察到 HTTP 404 和 `{"message":"Not Found","status":"404"}`。本次于 2026-12-04 03:10:57 Asia/Shanghai 对相同公开 GET 做独立刷新时，GitHub 返回 HTTP 403，响应说明匿名 API rate limit 已耗尽（`x-ratelimit-remaining: 0`）；这不是 404，也不提供该 digest 的 attestation 结论。故此前的 404 仍是一个带时间戳的观察，API 规范不赋予其“无 attestation”语义，而本次没有获得新的 endpoint 查询结果。

与既有 12/03 查询记录相比，本次实质增量是固定 v26.14.0 的 Node release 文档明确记录 Jenkins release-build 路径、手动晋升，以及 tag 与 SHASUMS 同一发布者签名；另外检查了同 tag 的 CI tarball 和 post-release GitHub Actions workflows。它增加的是“官方公开流程如何描述发布”的证据，不是该次 Jenkins job 的执行记录，也没有改变 digest 404 的含义或证明不存在其他 build attestation。

## Node CI Jenkins 匿名 job API 检查

2026-12-04 03:47:14 Asia/Shanghai 对 Node 官方 CI `https://ci.nodejs.org/api/json?tree=jobs%5Bname%2Curl%5D` 发起只读 GET。Jenkins 返回 HTTP 403；响应头标示 `X-Jenkins: 2.580.2`、`X-You-Are-Authenticated-As: anonymous` 和 `X-Required-Permission: hudson.model.Hudson.Read`，响应正文为 `Authentication required`。因此本轮无法匿名读取该 CI job 列表，也未能查到或排除 v26.14.0 对应的 Jenkins release job 记录。此权限拒绝不表示记录不存在，未尝试使用凭据登录。

该观察只收窄了公开匿名查询的可访问范围；没有改变构建来源结论。Node v26.14.0 tarball 的具体 Jenkins 执行、builder 身份、输入/material 声明、命令和输出绑定仍未得到可验证记录，original builder provenance 继续 unresolved。

## 结论与范围

- **Signed checksum：**官方 clear-signed SHASUMS 把固定 `.tar.xz` 文件名映射到 SHA-256；本地归档复算吻合。已有项目记录验证过该 manifest 签名。本身不提供完整原始构建 provenance。
- **Tag/release verification：**GitHub release 页面显示 release tag 与 commit 签名 Verified；这是 Git 对象的签名验证信号，和 tarball 的 checksum signature 是不同对象/关系。
- **Build attestation：**在检查的 Node release 文档、固定版本 CI tarball/post-release workflows、GitHub digest endpoint 与 Node CI 匿名 Jenkins API 查询中，没有取得可验证的此 tarball attestation bundle/predicate。GitHub API 的先前 404 不可解释为不存在；匿名刷新被 rate limited。Node CI job-list API 要求 `Hudson.Read`，匿名请求被拒；这不表示记录不存在。
- **Original builder provenance：**仍 unresolved。现有 Jenkins 流程说明和本地候选重放/输入哈希不能替代该官方发布归档对应的可验证 builder、source/material、build invocation 与输出绑定证明。

本次只读访问 Node.js、GitHub 与 `ci.nodejs.org` 官方页面/API，读取本机已存在源码归档并复算 SHA-256；未运行构建/测试、未做 Git 写入、未访问设备/ADB、Host、LAN、Keychain 或 Keystore。仅本文件为本报告新增内容。
