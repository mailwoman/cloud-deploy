<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-1d40bc?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Plano de empaquetado para Azure Marketplace (AKS BYOL)

Empaqueta Mailwoman como una Azure Marketplace Kubernetes Application (extensión de clúster AKS) utilizando un paquete CNAB (`cpa buildbundle`), una plantilla de despliegue ARM ([`mainTemplate.json`](./mainTemplate.json)) y un asistente de Azure Portal ([`createUIDefinition.json`](./createUIDefinition.json)).

## Modelo de licenciamiento y soberanía

- **BYOL con claves Ed25519 `mwl1` sin conexión**: Los despliegues comerciales hacen referencia a un `Secret` de Kubernetes existente (o a un Secret sincronizado por Azure Key Vault Provider for Secrets Store CSI Driver) que contiene `MAILWOMAN_LICENSE_KEY`. Los tokens sin procesar nunca aparecen en los parámetros de la plantilla ARM ni en los Azure Activity Logs.
- **Sin SDK de medición**: Como esta oferta es BYOL (y gratuita bajo AGPL-3.0-only cuando no se referencia ningún Secret de licencia), la imagen de contenedor no incluye ninguna llamada al Azure Marketplace Metering Service SDK y no requiere salida a internet.
- **Solo análisis por defecto**: Arranca limpiamente con `enableGazetteerPvc: false` (`/health` devuelve `200`, `/parse` sirve los pesos integrados). Habilite el PVC `/data` opcional de solo lectura (`Azure Files` NFS o volumen `ReadOnlyMany`) para activar `/geocode` y `/batch`.

## Paso 1: Preparar artefactos verificados en Azure Container Registry (ACR)

Importe la imagen de contenedor original por digest inmutable a su ACR de Partner Center sin reconstruirla y descargue el archivo tar del chart Helm OCI correspondiente:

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

## Paso 2: Puerta de vulnerabilidades de Microsoft Defender for Containers (CVSS >= 7.0)

La certificación de Azure Marketplace Partner Center rechaza imágenes de contenedor con vulnerabilidades High o Critical sin resolver (`CVSS >= 7.0`). Verifique el digest preparado en ACR antes de construir el paquete CNAB:

1. Asegúrese de que **Microsoft Defender for Containers** esté habilitado en la suscripción que aloja `${ACR_NAME}`.
2. Consulte Defender / Azure Resource Graph para ver los hallazgos en `mailwoman/mailwoman@${DIGEST}`:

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

3. Complemente la verificación con una comprobación local `trivy image --severity HIGH,CRITICAL --exit-code 1` sobre el mismo digest. Bloquee la promoción si algún hallazgo corregible tiene `CVSS >= 7.0`.

## Paso 3: Construir y verificar el paquete CNAB con `cpa`

Utilice la CLI Container Packaging App (`cpa`) de Microsoft (`mcr.microsoft.com/container-package-app:latest`):

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## Paso 4: Probar la validación de la plantilla ARM y enviarla en Partner Center (puerta del operador)

Valide la plantilla ARM en un grupo de recursos AKS de prueba antes de cargarla en Partner Center:

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

El envío a Azure Partner Center (Technical Configuration -> CNAB bundle reference -> Review and Publish) es una puerta aprobada por el operador y deliberadamente no está automatizada en CI.
