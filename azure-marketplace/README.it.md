<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-active.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Blueprint di pacchettizzazione per Azure Marketplace (AKS BYOL)

Pacchettizza Mailwoman come Azure Marketplace Kubernetes Application (estensione di cluster AKS) usando un bundle CNAB (`cpa buildbundle`), un template di distribuzione ARM ([`mainTemplate.json`](./mainTemplate.json)) e una procedura guidata del portale Azure ([`createUIDefinition.json`](./createUIDefinition.json)).

## Modello di licenza e sovranità

- **BYOL con chiavi Ed25519 `mwl1` offline**: le distribuzioni commerciali fanno riferimento a un `Secret` Kubernetes esistente (o a un Secret sincronizzato da Azure Key Vault Provider for Secrets Store CSI Driver) contenente `MAILWOMAN_LICENSE_KEY`. I token in chiaro non compaiono mai nei parametri del template ARM né negli Azure Activity Logs.
- **Nessun SDK di metering**: poiché questa offerta è BYOL (e gratuita sotto AGPL-3.0-only quando non viene referenziato alcun Secret di licenza), l'immagine container non include alcuna chiamata all'Azure Marketplace Metering Service SDK e non richiede traffico internet in uscita.
- **Solo analisi come impostazione predefinita**: si avvia in modo pulito con `enableGazetteerPvc: false` (`/health` restituisce `200`, `/parse` serve i pesi inclusi). Abilita il PVC `/data` opzionale in sola lettura (`Azure Files` NFS o volume `ReadOnlyMany`) per attivare `/geocode` e `/batch`.

## Passaggio 1: preparare gli artefatti verificati in Azure Container Registry (ACR)

Importa l'immagine container upstream tramite digest immutabile nel tuo ACR di Partner Center senza ricostruirla e scarica il tarball del chart Helm OCI corrispondente:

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

## Passaggio 2: gate sulle vulnerabilità di Microsoft Defender for Containers (CVSS >= 7.0)

La certificazione di Azure Marketplace Partner Center respinge le immagini container con vulnerabilità High o Critical irrisolte (`CVSS >= 7.0`). Verifica il digest preparato in ACR prima di creare il bundle CNAB:

1. Assicurati che **Microsoft Defender for Containers** sia abilitato nella sottoscrizione che ospita `${ACR_NAME}`.
2. Interroga Defender / Azure Resource Graph per verificare eventuali rilevamenti su `mailwoman/mailwoman@${DIGEST}`:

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

3. Integra la verifica con un controllo locale `trivy image --severity HIGH,CRITICAL --exit-code 1` sullo stesso digest. Blocca la promozione se qualsiasi vulnerabilità correggibile ha `CVSS >= 7.0`.

## Passaggio 3: creare e verificare il bundle CNAB con `cpa`

Usa la CLI Container Packaging App (`cpa`) di Microsoft (`mcr.microsoft.com/container-package-app:latest`):

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## Passaggio 4: testare la validazione del template ARM e inviare in Partner Center (gate operatore)

Valida il template ARM su un gruppo di risorse AKS di test prima del caricamento in Partner Center:

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

L'invio ad Azure Partner Center (Technical Configuration -> CNAB bundle reference -> Review and Publish) è un gate approvato dall'operatore e non è intenzionalmente automatizzato in CI.
