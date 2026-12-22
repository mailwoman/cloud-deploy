<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-active.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Plan d'empaquetage Azure Marketplace (AKS BYOL)

Empaquette Mailwoman en tant qu'Azure Marketplace Kubernetes Application (extension de cluster AKS) à l'aide d'un bundle CNAB (`cpa buildbundle`), d'un modèle de déploiement ARM ([`mainTemplate.json`](./mainTemplate.json)) et d'un assistant du portail Azure ([`createUIDefinition.json`](./createUIDefinition.json)).

## Modèle de licence et de souveraineté

- **BYOL avec clés Ed25519 `mwl1` hors ligne** : les déploiements commerciaux référencent un `Secret` Kubernetes existant (ou un Secret synchronisé par Azure Key Vault Provider for Secrets Store CSI Driver) contenant `MAILWOMAN_LICENSE_KEY`. Les jetons bruts n'apparaissent jamais dans les paramètres du modèle ARM ni dans les Azure Activity Logs.
- **Zéro SDK de mesure** : comme cette offre est en mode BYOL (et gratuite sous AGPL-3.0-only lorsqu'aucun Secret de licence n'est référencé), l'image conteneur n'inclut aucun appel au SDK Azure Marketplace Metering Service et ne nécessite aucune sortie vers internet.
- **Analyse seule par défaut** : démarre proprement avec `enableGazetteerPvc: false` (`/health` renvoie `200`, `/parse` sert les poids embarqués). Activez le PVC `/data` optionnel en lecture seule (`Azure Files` NFS ou volume `ReadOnlyMany`) pour activer `/geocode` et `/batch`.

## Étape 1 : Préparer les artefacts vérifiés dans Azure Container Registry (ACR)

Importez l'image conteneur amont par digest immuable dans votre ACR Partner Center sans la reconstruire, et récupérez l'archive du chart Helm OCI correspondant :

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

## Étape 2 : Porte de vulnérabilités Microsoft Defender for Containers (CVSS >= 7.0)

La certification Azure Marketplace Partner Center rejette les images conteneurs comportant des vulnérabilités High ou Critical non résolues (`CVSS >= 7.0`). Vérifiez le digest préparé dans ACR avant de construire le bundle CNAB :

1. Vérifiez que **Microsoft Defender for Containers** est activé sur l'abonnement hébergeant `${ACR_NAME}`.
2. Interrogez Defender / Azure Resource Graph pour les résultats sur `mailwoman/mailwoman@${DIGEST}` :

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

3. Complétez avec une vérification locale `trivy image --severity HIGH,CRITICAL --exit-code 1` sur le même digest. Bloquez la promotion si une vulnérabilité corrigeable présente `CVSS >= 7.0`.

## Étape 3 : Construire et vérifier le bundle CNAB avec `cpa`

Utilisez l'interface CLI Container Packaging App (`cpa`) de Microsoft (`mcr.microsoft.com/container-package-app:latest`) :

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## Étape 4 : Tester la validation du modèle ARM et soumettre dans Partner Center (porte opérateur)

Validez le modèle ARM sur un groupe de ressources AKS de test avant le téléversement dans Partner Center :

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

La soumission à Azure Partner Center (Technical Configuration -> CNAB bundle reference -> Review and Publish) constitue une porte approuvée par un opérateur et n'est volontairement pas automatisée en CI.
