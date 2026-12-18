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

# Azure Marketplace (AKS BYOL) 打包蓝图

使用 CNAB 包（`cpa buildbundle`）、ARM 部署模板（[`mainTemplate.json`](./mainTemplate.json)）和 Azure 门户向导（[`createUIDefinition.json`](./createUIDefinition.json)）将 Mailwoman 打包为 Azure Marketplace Kubernetes Application（AKS 集群扩展）。

## 许可与主权模型

- **基于离线 `mwl1` Ed25519 密钥的 BYOL**：商业部署引用包含 `MAILWOMAN_LICENSE_KEY` 的现有 Kubernetes `Secret`（或由 Azure Key Vault Provider for Secrets Store CSI Driver 同步的 Secret）。原始令牌绝不会出现在 ARM 模板参数或 Azure Activity Logs 中。
- **零计量 SDK**：由于此商品采用 BYOL 模式（在未引用许可 Secret 时按 AGPL-3.0-only 免费使用），容器镜像不含任何 Azure Marketplace Metering Service SDK 调用，且不需要出站互联网访问。
- **默认仅解析模式**：在 `enableGazetteerPvc: false` 时干净启动（`/health` 返回 `200`，`/parse` 使用内置权重）。启用可选的只读 `/data` PVC（`Azure Files` NFS 或 `ReadOnlyMany` 卷）即可激活 `/geocode` 和 `/batch`。

## 步骤 1：在 Azure Container Registry (ACR) 中暂存已验证的产物

按不可变摘要将上游容器镜像直接导入您的 Partner Center ACR 而无需重新构建，并拉取对应的 OCI Helm Chart 压缩包：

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

## 步骤 2：Microsoft Defender for Containers 漏洞关卡（CVSS >= 7.0）

Azure Marketplace Partner Center 认证会拒绝存在未解决 High 或 Critical 漏洞（`CVSS >= 7.0`）的容器镜像。在构建 CNAB 包之前，请验证已暂存的 ACR 摘要：

1. 确保承载 `${ACR_NAME}` 的订阅已启用 **Microsoft Defender for Containers**。
2. 查询 Defender / Azure Resource Graph 以检查 `mailwoman/mailwoman@${DIGEST}` 的扫描结果：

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

3. 补充对同一摘要执行本地 `trivy image --severity HIGH,CRITICAL --exit-code 1` 检查。若存在任何可修复且 `CVSS >= 7.0` 的漏洞，请阻止提升。

## 步骤 3：使用 `cpa` 构建并验证 CNAB 包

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

## 步骤 4：测试 ARM 模板验证并提交至 Partner Center（运维审批关卡）

在上传至 Partner Center 之前，先针对测试 AKS 资源组验证 ARM 模板：

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

提交至 Azure Partner Center（Technical Configuration -> CNAB bundle reference -> Review and Publish）属于由运维人员审批的关卡，有意未在 CI 中自动化。
