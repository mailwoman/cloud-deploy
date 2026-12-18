<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-1d40bc?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Google Cloud Marketplace (GKE BYOL) 打包蓝图

将 Mailwoman 打包为 Google Cloud Marketplace Kubernetes Applications (GKE) 的 **BYOL (Bring Your Own License)** 商品，使用离线 Ed25519 `mwl1` 令牌，**零计量 SDK** 且 **零出站网络流量**。

## 架构

- **应用镜像**：`ghcr.io/sister-software/mailwoman:13.0.0`，通过不可变 SHA-256 摘要提升至合作伙伴的 Artifact Registry 仓库。
- **部署器镜像**：由 [`deployer/Dockerfile`](./deployer/Dockerfile) 构建，内置 OCI Helm Chart（`oci://ghcr.io/mailwoman/charts/mailwoman`）和 [`schema.yaml`](./schema.yaml)。
- **许可模式**：默认免费遵循 AGPL-3.0-only，或通过 `license.existingSecret` 引用的现有 Kubernetes `Secret` 启用 BYOL 商业许可。不含 `ubbagent`、不调用 Google Service Control API、无遥测数据上报。
- **存储**：默认以仅解析模式启动（`/health` 返回 `200`，`/parse` 使用内置权重）。设置 `gazetteer.enabled=true` 和 `gazetteer.existingClaim` 可在 `/data` 挂载只读 Filestore 或 `ReadOnlyMany` PVC。

## 步骤 1：按摘要将应用镜像提升至 Artifact Registry

切勿为 GCP Marketplace 重新构建应用镜像；直接复制已验证的多架构或 `linux/amd64` 摘要，以确保 SBOM 和 Cosign 溯源与上游完全一致：

```sh
export PARTNER_REGISTRY="us-docker.pkg.dev/<partner-project>/mailwoman-marketplace"
export UPSTREAM_IMAGE="ghcr.io/sister-software/mailwoman:13.0.0"

# Resolve the immutable digest
DIGEST=$(crane digest --platform linux/amd64 "${UPSTREAM_IMAGE}")

# Copy by digest into Artifact Registry
crane copy "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  "${PARTNER_REGISTRY}/mailwoman:13.0.0"

# Confirm digest parity and Container Analysis scan status
gcloud artifacts docker images describe \
  "${PARTNER_REGISTRY}/mailwoman@${DIGEST}" \
  --show-package-vulnerability
```

在继续操作前，确认 Artifact Analysis 中不存在可修复的 Critical/High CVE。

## 步骤 2：构建并推送 Marketplace 部署器镜像

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## 步骤 3：使用 `mpdev` 验证

在已安装 Application CRD 的干净测试 GKE 集群上运行 Google Cloud 的 Marketplace 验证工具（`mpdev`）：

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

如需测试带离线 BYOL `mwl1` 许可 Secret 的完整安装：

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

在集群内验证仅解析模式就绪状态：

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## 步骤 4：在 Partner Portal 提交（运维审批关卡）

在 `mpdev verify` 通过且 Artifact Analysis 报告镜像无漏洞后，在 Google Cloud Producer Portal 中提交按摘要固定的部署器镜像和应用镜像引用。关于 `com.googleapis.cloudmarketplace.product.service.name` 注解的精确映射，请参阅 [`manifest-annotations.md`](./manifest-annotations.md)。
