<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-1d40bc?style=flat-square" alt="한국어"></a>
</p>

# Azure Marketplace (AKS BYOL) 패키징 청사진

CNAB 번들(`cpa buildbundle`), ARM 배포 템플릿([`mainTemplate.json`](./mainTemplate.json)), Azure Portal 마법사([`createUIDefinition.json`](./createUIDefinition.json))를 사용하여 Mailwoman을 Azure Marketplace Kubernetes Application(AKS 클러스터 확장)으로 패키징합니다.

## 라이선스 및 주권 모델

- **오프라인 `mwl1` Ed25519 키 기반 BYOL**: 상용 배포는 `MAILWOMAN_LICENSE_KEY`를 포함하는 기존 Kubernetes `Secret`(또는 Azure Key Vault Provider for Secrets Store CSI Driver로 동기화된 Secret)을 참조합니다. 원본 토큰은 ARM 템플릿 매개변수나 Azure Activity Logs에 절대 노출되지 않습니다.
- **미터링 SDK 제로**: 이 오퍼는 BYOL(라이선스 Secret을 참조하지 않을 경우 AGPL-3.0-only 하에서 무료)이므로 컨테이너 이미지에 Azure Marketplace Metering Service SDK 호출이 전혀 포함되어 있지 않으며 아웃바운드 인터넷 연결이 필요하지 않습니다.
- **파싱 전용 기본값**: `enableGazetteerPvc: false` 상태로 깔끔하게 기동합니다(`/health`는 `200`을 반환하고 `/parse`는 내장 가중치를 제공합니다). `/geocode`와 `/batch`를 활성화하려면 선택적 읽기 전용 `/data` PVC(`Azure Files` NFS 또는 `ReadOnlyMany` 볼륨)를 활성화하세요.

## 1단계: Azure Container Registry (ACR)에 검증된 아티팩트 스테이징

업스트림 컨테이너 이미지를 다시 빌드하지 않고 불변 다이제스트로 Partner Center ACR에 가져오고, 일치하는 OCI Helm 차트 아카이브를 받아옵니다.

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

## 2단계: Microsoft Defender for Containers 취약점 게이트 (CVSS >= 7.0)

Azure Marketplace Partner Center 인증은 해결되지 않은 High 또는 Critical 취약점(`CVSS >= 7.0`)이 있는 컨테이너 이미지를 거부합니다. CNAB 번들을 빌드하기 전에 스테이징된 ACR 다이제스트를 검증하세요.

1. `${ACR_NAME}`을 호스팅하는 구독에서 **Microsoft Defender for Containers**가 활성화되어 있는지 확인합니다.
2. Defender / Azure Resource Graph에서 `mailwoman/mailwoman@${DIGEST}`의 탐지 결과를 조회합니다.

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

3. 동일한 다이제스트에 대해 로컬 `trivy image --severity HIGH,CRITICAL --exit-code 1` 검사로 보완합니다. 수정 가능한 취약점 중 `CVSS >= 7.0`인 항목이 있으면 승격을 차단합니다.

## 3단계: `cpa`로 CNAB 번들 빌드 및 검증

Microsoft의 Container Packaging App (`cpa`) CLI(`mcr.microsoft.com/container-package-app:latest`)를 사용합니다.

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## 4단계: ARM 템플릿 검증 테스트 및 Partner Center 제출 (운영자 게이트)

Partner Center에 업로드하기 전에 테스트 AKS 리소스 그룹에 대해 ARM 템플릿을 검증합니다.

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

Azure Partner Center 제출(Technical Configuration -> CNAB bundle reference -> Review and Publish)은 운영자 승인 게이트이며 의도적으로 CI에서 자동화하지 않습니다.
