# Node v26.14.0 GitHub attestation lookup

核验时间：2026-12-03 03:34:55 Asia/Shanghai（UTC `2026-12-02T19:34:55Z`）。范围仅为公开 GitHub 仓库 `nodejs/node` 中，是否能按已核验 Node 源码归档 SHA-256 解析到 repository artifact attestation。

## 查询

Node 官方 `SHASUMS256.txt.asc` 中 `node-v26.14.0.tar.xz` 的 SHA-256 为 `41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622`；其 OpenPGP 签名与签名者资料已由既有记录验证。本次对 GitHub 官方 [`List attestations`](https://docs.github.com/en/rest/repos/attestations#list-attestations) endpoint 执行匿名只读 GET：

```text
GET https://api.github.com/repos/nodejs/node/attestations/sha256:41986f2c0cca26730f1861865b4f2ef51b15abc16865f564ca20f87010aad622
Accept: application/vnd.github+json
X-GitHub-Api-Version: 2022-11-28
Authorization: (not sent)
```

GitHub API 文档规定 `subject_digest` 使用 `sha256:HEX_DIGEST` 形式；文档也说明只查询公开资源时可不认证。该 endpoint 的文档列出 HTTP 200 为成功响应。

## 结果

匿名 GET 返回 HTTP 404，响应体为：

```json
{
  "message": "Not Found",
  "documentation_url": "https://docs.github.com/rest/repos/attestations#list-attestations",
  "status": "404"
}
```

后续对同一精确 digest 发出的 GET 同样返回 404。该请求尝试发送 `X-GitHub-Api-Version: 2026-03-10`，但响应头 `x-github-api-version-selected` 仍为 `2022-11-28`；因此把首次请求的明确 2022-11-28 版本结果作为可复现记录，不将后续请求视为不同 API 版本的独立验证。

## 解释边界

本次查询只说明：在该时间点，GitHub 公开的 `nodejs/node` repository-attestation digest endpoint 没有返回这份源码归档的 attestation。官方 API 成功码文档未说明本次 404 的具体语义；单一 repo/digest endpoint 的 404 不能证明其他服务、未公开记录或 Node.js 侧构建系统完全没有 provenance。没有取得可核验的签名 bundle、predicate 或 builder/source material，因此 Node 原始构建证明仍未闭合。

已验证的 OpenPGP 签名清单、源码归档哈希和 Git tag 签名是各自独立的发布身份/完整性证据，不能替代从源码到归档的构建 attestation。A3.6/A4.7、完整许可/NOTICE 法律复核、产品集成与正式签名、16 KB 真机验收继续开放。

本次只访问公开 GitHub REST API 与 GitHub 文档；未使用 GitHub CLI 或认证凭据，未访问 Keychain、设备/ADB、Host、LAN 或 UI，未运行构建或测试。
