<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-active.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Blueprint de empacotamento para Azure Marketplace (AKS BYOL)

Empacota o Mailwoman como uma Azure Marketplace Kubernetes Application (extensão de cluster AKS) usando um pacote CNAB (`cpa buildbundle`), um template de implantação ARM ([`mainTemplate.json`](./mainTemplate.json)) e um assistente do Portal do Azure ([`createUIDefinition.json`](./createUIDefinition.json)).

## Modelo de licenciamento e soberania

- **BYOL com chaves Ed25519 `mwl1` offline**: implantações comerciais referenciam um `Secret` existente no Kubernetes (ou um Secret sincronizado pelo Azure Key Vault Provider for Secrets Store CSI Driver) contendo `MAILWOMAN_LICENSE_KEY`. Tokens brutos nunca aparecem nos parâmetros do template ARM nem nos Azure Activity Logs.
- **Zero SDK de medição**: como esta oferta é BYOL (e gratuita sob AGPL-3.0-only quando nenhum Secret de licença é referenciado), a imagem de contêiner não inclui nenhuma chamada ao Azure Marketplace Metering Service SDK e não requer tráfego de saída para a internet.
- **Padrão somente análise (parse-only)**: inicia de forma limpa com `enableGazetteerPvc: false` (`/health` retorna `200`, `/parse` serve os pesos embutidos). Habilite o PVC `/data` opcional somente leitura (`Azure Files` NFS ou volume `ReadOnlyMany`) para ativar `/geocode` e `/batch`.

## Etapa 1: preparar artefatos verificados no Azure Container Registry (ACR)

Importe a imagem de contêiner upstream por digest imutável para o seu ACR do Partner Center sem reconstruí-la e baixe o tarball do chart Helm OCI correspondente:

```sh
export ACR_NAME="mailwomanmarketplace"
export VERSION="13.1.0-distroless"
export CHART_VERSION="0.2.0"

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
  --version "${CHART_VERSION}" \
  --destination azure-marketplace/charts
```

## Etapa 2: portão de vulnerabilidades do Microsoft Defender for Containers (CVSS >= 7.0)

A certificação do Azure Marketplace Partner Center rejeita imagens de contêiner com vulnerabilidades High ou Critical não resolvidas (`CVSS >= 7.0`). Verifique o digest preparado no ACR antes de gerar o pacote CNAB:

1. Garanta que o **Microsoft Defender for Containers** esteja habilitado na assinatura que hospeda `${ACR_NAME}`.
2. Consulte o Defender / Azure Resource Graph quanto a achados em `mailwoman/mailwoman@${DIGEST}`:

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

3. Complemente com uma verificação local `trivy image --severity HIGH,CRITICAL --exit-code 1` no mesmo digest. Bloqueie a promoção se qualquer achado corrigível tiver `CVSS >= 7.0`.

## Etapa 3: criar e verificar o pacote CNAB com `cpa`

Use a CLI Container Packaging App (`cpa`) da Microsoft (`mcr.microsoft.com/container-package-app:latest`):

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## Etapa 4: testar a validação do template ARM e enviar ao Partner Center (portão do operador)

Valide o template ARM em um grupo de recursos AKS de teste antes do envio ao Partner Center:

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

O envio ao Azure Partner Center (Technical Configuration -> CNAB bundle reference -> Review and Publish) é um portão aprovado pelo operador e intencionalmente não é automatizado em CI.
