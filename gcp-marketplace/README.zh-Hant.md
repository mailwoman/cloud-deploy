<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-active.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Google Cloud Marketplace (GKE BYOL) 封裝藍圖

將 Mailwoman 封裝為 Google Cloud Marketplace Kubernetes Applications (GKE) 的 **BYOL (Bring Your Own License)** 商品，採用離線 Ed25519 `mwl1` 權杖，具備**零計量 SDK** 與**零對外網路流量**。

## 架構

- **應用程式映像**：`ghcr.io/sister-software/mailwoman:13.1.0-distroless`，以不可變 SHA-256 摘要升級至合作夥伴的 Artifact Registry 儲存庫。
- **部署器映像**：由 [`deployer/Dockerfile`](./deployer/Dockerfile) 建置，內嵌 OCI Helm Chart（`oci://ghcr.io/mailwoman/charts/mailwoman`）與 [`schema.yaml`](./schema.yaml)。
- **授權模式**：預設以 AGPL-3.0-only 免費提供，或透過 `license.existingSecret` 參照既有的 Kubernetes `Secret` 啟用 BYOL 商業授權。不含 `ubbagent`、不呼叫 Google Service Control API、亦無任何遙測。
- **儲存空間**：預設以僅解析模式啟動（`/health` 回傳 `200`，`/parse` 使用內建權重）。設定 `data.enabled=true` 與 `data.existingClaim` 可於 `/data` 掛載唯讀 Filestore 或 `ReadOnlyMany` PVC。

## 步驟 1：依摘要將應用程式映像升級至 Artifact Registry

切勿為 GCP Marketplace 重建應用程式映像；請直接複製已驗證的多架構或 `linux/amd64` 摘要，確保 SBOM 與 Cosign 來源證明與上游完全一致：

```sh
export PARTNER_REGISTRY="us-docker.pkg.dev/<partner-project>/mailwoman-marketplace"
export UPSTREAM_IMAGE="ghcr.io/sister-software/mailwoman:13.1.0-distroless"

# Resolve the immutable digest
DIGEST=$(crane digest --platform linux/amd64 "${UPSTREAM_IMAGE}")

# Copy by digest into Artifact Registry
crane copy "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  "${PARTNER_REGISTRY}/mailwoman:13.1.0-distroless"

# Confirm digest parity and Container Analysis scan status
gcloud artifacts docker images describe \
  "${PARTNER_REGISTRY}/mailwoman@${DIGEST}" \
  --show-package-vulnerability
```

繼續前請確認 Artifact Analysis 中無任何可修補的 Critical/High CVE。

## 步驟 2：建置並推送 Marketplace 部署器映像

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=0.2.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0"
```

## 步驟 3：使用 `mpdev` 驗證

針對已安裝 Application CRD 的乾淨測試 GKE 叢集執行 Google Cloud 的 Marketplace 驗證工具（`mpdev`）：

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

若要測試搭配離線 BYOL `mwl1` 授權 Secret 的完整安裝：

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

於叢集內驗證僅解析模式就緒狀態：

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## 步驟 4：Partner Portal 提交（維運核准關卡）

在 `mpdev verify` 通過且 Artifact Analysis 回報映像乾淨後，於 Google Cloud Producer Portal 提交以摘要釘選的部署器與應用程式映像參照。關於 `com.googleapis.cloudmarketplace.product.service.name` 註釋的確切對應方式，請參閱 [`manifest-annotations.md`](./manifest-annotations.md)。
