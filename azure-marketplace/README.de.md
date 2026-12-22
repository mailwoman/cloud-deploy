<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-active.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Azure Marketplace (AKS BYOL) Paketierungs-Blueprint

Paketiert Mailwoman als Azure Marketplace Kubernetes Application (AKS Cluster Extension) mithilfe eines CNAB-Bundles (`cpa buildbundle`), einer ARM-Bereitstellungsvorlage ([`mainTemplate.json`](./mainTemplate.json)) und eines Azure-Portal-Assistenten ([`createUIDefinition.json`](./createUIDefinition.json)).

## Lizenz- und Souveränitätsmodell

- **BYOL mit Offline-Ed25519-`mwl1`-Schlüsseln**: Kommerzielle Bereitstellungen verweisen auf ein bestehendes Kubernetes `Secret` (oder ein über den Azure Key Vault Provider for Secrets Store CSI Driver synchronisiertes Secret), das `MAILWOMAN_LICENSE_KEY` enthält. Roh-Token erscheinen niemals in ARM-Vorlagenparametern oder Azure Activity Logs.
- **Kein Metering-SDK**: Da dieses Angebot BYOL ist (und unter AGPL-3.0-only kostenlos, wenn kein Lizenz-Secret referenziert wird), enthält das Containerimage keinerlei Aufrufe des Azure Marketplace Metering Service SDK und benötigt keinen ausgehenden Internetzugriff.
- **Standardmäßig reiner Parse-Modus**: Startet sauber mit `enableGazetteerPvc: false` (`/health` liefert `200`, `/parse` bedient gebündelte Gewichte). Aktivieren Sie das optionale schreibgeschützte `/data`-PVC (`Azure Files` NFS oder `ReadOnlyMany`-Volume), um `/geocode` und `/batch` zu aktivieren.

## Schritt 1: Verifizierte Artefakte in Azure Container Registry (ACR) bereitstellen

Importieren Sie das Upstream-Containerimage per unveränderlichem Digest ohne Neubau in Ihre Partner-Center-ACR und laden Sie das zugehörige OCI-Helm-Chart-Tarball herunter:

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

## Schritt 2: Microsoft Defender for Containers Schwachstellen-Gate (CVSS >= 7.0)

Die Zertifizierung im Azure Marketplace Partner Center lehnt Containerimages mit ungelösten High- oder Critical-Schwachstellen (`CVSS >= 7.0`) ab. Prüfen Sie den bereitgestellten ACR-Digest, bevor Sie das CNAB-Bundle erstellen:

1. Stellen Sie sicher, dass **Microsoft Defender for Containers** für das Abonnement aktiviert ist, das `${ACR_NAME}` hostet.
2. Fragen Sie Defender / Azure Resource Graph nach Befunden zu `mailwoman/mailwoman@${DIGEST}` ab:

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

3. Ergänzen Sie dies durch eine lokale Prüfung mit `trivy image --severity HIGH,CRITICAL --exit-code 1` auf denselben Digest. Blockieren Sie die Promotion, wenn ein behebbarer Befund `CVSS >= 7.0` aufweist.

## Schritt 3: CNAB-Bundle mit `cpa` erstellen und verifizieren

Verwenden Sie Microsofts Container Packaging App (`cpa`) CLI (`mcr.microsoft.com/container-package-app:latest`):

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## Schritt 4: ARM-Vorlagenvalidierung testen und im Partner Center einreichen (Betreiber-Gate)

Validieren Sie die ARM-Vorlage vor dem Upload im Partner Center gegen eine AKS-Testressourcengruppe:

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

Die Einreichung im Azure Partner Center (Technical Configuration -> CNAB bundle reference -> Review and Publish) ist ein vom Betreiber freigegebenes Gate und wird bewusst nicht in der CI automatisiert.
