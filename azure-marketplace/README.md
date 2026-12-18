<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-1d40bc?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Azure Marketplace (AKS BYOL) Packaging Blueprint

Packages Mailwoman as an Azure Marketplace Kubernetes Application (AKS Cluster Extension) using a CNAB bundle (`cpa buildbundle`), an ARM deployment template ([`mainTemplate.json`](./mainTemplate.json)), and an Azure Portal wizard ([`createUIDefinition.json`](./createUIDefinition.json)).

## Licensing and Sovereignty Model

- **BYOL with offline `mwl1` Ed25519 keys**: Commercial deployments reference an existing Kubernetes `Secret` (or a Secret synchronized by the Azure Key Vault Provider for Secrets Store CSI Driver) containing `MAILWOMAN_LICENSE_KEY`. Raw tokens never appear in ARM template parameters or Azure Activity Logs.
- **Zero metering SDK**: Because this offer is BYOL (and free under AGPL-3.0-only when no license Secret is referenced), the container image includes zero Azure Marketplace Metering Service SDK calls and requires zero outbound internet egress.
- **Parse-only default**: Boots cleanly with `enableGazetteerPvc: false` (`/health` returns `200`, `/parse` serves bundled weights). Enable the optional read-only `/data` PVC (`Azure Files` NFS or `ReadOnlyMany` volume) to activate `/geocode` and `/batch`.

## Step 1: Stage Verified Artifacts in Azure Container Registry (ACR)

Import the upstream container image by immutable digest into your Partner Center ACR without rebuilding, and pull the matching OCI Helm chart tarball:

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

## Step 2: Microsoft Defender for Containers Vulnerability Gate (CVSS >= 7.0)

Azure Marketplace Partner Center certification rejects container images with unresolved High or Critical vulnerabilities (`CVSS >= 7.0`). Verify the staged ACR digest before building the CNAB bundle:

1. Ensure **Microsoft Defender for Containers** is enabled on the subscription hosting `${ACR_NAME}`.
2. Query Defender / Azure Resource Graph for findings on `mailwoman/mailwoman@${DIGEST}`:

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

3. Supplement with a local `trivy image --severity HIGH,CRITICAL --exit-code 1` check on the same digest. Block promotion if any fixable finding has `CVSS >= 7.0`.

## Step 3: Build and Verify the CNAB Bundle with `cpa`

Use Microsoft's Container Packaging App (`cpa`) CLI (`mcr.microsoft.com/container-package-app:latest`):

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## Step 4: Test ARM Template Validation and Partner Center Submission (Operator Gate)

Validate the ARM template against a test AKS resource group before Partner Center upload:

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

Submission to Azure Partner Center (Technical Configuration -> CNAB bundle reference -> Review and Publish) is an operator-approved gate and is intentionally not automated in CI.
