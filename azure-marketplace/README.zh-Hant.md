<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-1d40bc?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Azure Marketplace (AKS BYOL) 封裝藍圖

使用 CNAB 套件（`cpa buildbundle`）、ARM 部署範本（[`mainTemplate.json`](./mainTemplate.json)）以及 Azure 入口網站精靈（[`createUIDefinition.json`](./createUIDefinition.json)），將 Mailwoman 封裝為 Azure Marketplace Kubernetes Application（AKS 叢集擴充功能）。

## 授權與主權模型

- **離線 `mwl1` Ed25519 金鑰 BYOL**：商業部署參照包含 `MAILWOMAN_LICENSE_KEY` 的既有 Kubernetes `Secret`（或由 Azure Key Vault Provider for Secrets Store CSI Driver 同步的 Secret）。原始權杖絕不出現在 ARM 範本參數或 Azure Activity Logs 中。
- **零計量 SDK**：由於本商品採 BYOL 模式（未參照授權 Secret 時依 AGPL-3.0-only 免費提供），容器映像不包含任何 Azure Marketplace Metering Service SDK 呼叫，亦不需要任何對外網際網路流量。
- **預設僅解析模式**：以 `enableGazetteerPvc: false` 乾淨啟動（`/health` 回傳 `200`，`/parse` 提供內建權重）。啟用可選的唯讀 `/data` PVC（`Azure Files` NFS 或 `ReadOnlyMany` 磁碟區）即可啟用 `/geocode` 與 `/batch`。

## 步驟 1：於 Azure Container Registry (ACR) 暫存已驗證產物

直接以不可變摘要將上游容器映像匯入您的 Partner Center ACR 而無須重建，並拉取相符的 OCI Helm Chart 壓縮檔：

```sh
export ACR_NAME="mailwomanmarketplace"
export VERSION="13.0.0"

# Resolve upstream linux/amd64 digest
DIGEST=$(crane digest --platform linux/amd64 "ghcr.io/sister-software/mailwoman:${VERSION}")

# Import directly into ACR by digest
az acr import \
  --name "${ACR_NAME}" \
  --source "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  --image "mailwoman/mailwoman:${VERSION}"

# Pull the matching OCI Helm chart locally for CNAB bundling
mkdir -p azure-marketplace/charts
helm pull oci://ghcr.io/mailwoman/charts/mailwoman \
  --version "${VERSION}" \
  --destination azure-marketplace/charts
```

## 步驟 2：Microsoft Defender for Containers 漏洞關卡（CVSS >= 7.0）

Azure Marketplace Partner Center 認證會拒絕存在未解決 High 或 Critical 漏洞（`CVSS >= 7.0`）的容器映像。建置 CNAB 套件前，請先驗證暫存於 ACR 的摘要：

1. 確認託管 `${ACR_NAME}` 的訂用帳戶已啟用 **Microsoft Defender for Containers**。
2. 查詢 Defender / Azure Resource Graph 以檢視 `mailwoman/mailwoman@${DIGEST}` 的結果：

```sh
az graph query -q "
securityresources
| where type == 'microsoft.security/assessments/subassessments'
| where properties.additionalData.repositoryName == 'mailwoman/mailwoman'
| extend cvss = todouble(properties.additionalData.cvss['3.0'].base)
| where cvss >= 7.0 and properties.status.code == 'Unhealthy'
| project id, severity=properties.status.severity, cvss, cve=properties.id
"
```

3. 輔以本機 `trivy image --severity HIGH,CRITICAL --exit-code 1` 檢查同一摘要。若有任何可修補且 `CVSS >= 7.0` 的發現項目，請阻擋升級。

## 步驟 3：使用 `cpa` 建置並驗證 CNAB 套件

使用 Microsoft 的 Container Packaging App (`cpa`) CLI（`mcr.microsoft.com/container-package-app:latest`）：

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## 步驟 4：測試 ARM 範本驗證與 Partner Center 提交（維運核准關卡）

在上傳至 Partner Center 前，先針對測試 AKS 資源群組驗證 ARM 範本：

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

提交至 Azure Partner Center（Technical Configuration -> CNAB bundle reference -> Review and Publish）屬於維運人員核准關卡，刻意未在 CI 中自動化。
