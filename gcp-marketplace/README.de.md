<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-1d40bc?style=flat-square" alt="Deutsch"></a>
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

# Google Cloud Marketplace (GKE BYOL) Paketierungs-Blueprint

Paketiert Mailwoman für Google Cloud Marketplace Kubernetes Applications (GKE) als **BYOL-Angebot (Bring Your Own License)** mit Offline-Ed25519-`mwl1`-Token, **ohne Metering-SDK** und **ohne ausgehenden Netzwerkverkehr**.

## Architektur

- **Anwendungsimage**: `ghcr.io/sister-software/mailwoman:13.0.0`, per unveränderlichem SHA-256-Digest in das Partner-Repository in Artifact Registry übernommen.
- **Deployer-Image**: Erstellt aus [`deployer/Dockerfile`](./deployer/Dockerfile), mit eingebettetem OCI-Helm-Chart (`oci://ghcr.io/mailwoman/charts/mailwoman`) und [`schema.yaml`](./schema.yaml).
- **Lizenzierung**: Standardmäßig kostenlos unter AGPL-3.0-only oder kommerzielle BYOL-Lizenz über ein bestehendes Kubernetes `Secret`, das über `license.existingSecret` referenziert wird. Kein `ubbagent`, keine Google-Service-Control-API-Aufrufe und keine Telemetrie.
- **Speicher**: Startet standardmäßig im Parse-only-Modus (`/health` liefert `200`, `/parse` verwendet gebündelte Gewichte). Setzen Sie `gazetteer.enabled=true` und `gazetteer.existingClaim`, um ein schreibgeschütztes Filestore- oder `ReadOnlyMany`-PVC unter `/data` einzubinden.

## Schritt 1: Anwendungsimage per Digest in Artifact Registry übernehmen

Bauen Sie das Anwendungsimage für GCP Marketplace niemals neu; kopieren Sie den verifizierten Multi-Arch- oder `linux/amd64`-Digest direkt, damit SBOM- und Cosign-Provenienz identisch zum Upstream bleiben:

```sh
export PARTNER_REGISTRY="us-docker.pkg.dev/<partner-project>/mailwoman-marketplace"
export UPSTREAM_IMAGE="ghcr.io/sister-software/mailwoman:13.0.0"

# Resolve the immutable digest
DIGEST=$(crane digest --platform linux/amd64 "${UPSTREAM_IMAGE}")

# Copy by digest into Artifact Registry
crane copy "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  "${PARTNER_REGISTRY}/mailwoman:13.0.0"

# Confirm digest parity and Container Analysis scan status
gcloud artifacts docker images describe \
  "${PARTNER_REGISTRY}/mailwoman@${DIGEST}" \
  --show-package-vulnerability
```

Vergewissern Sie sich vor dem Fortfahren, dass Artifact Analysis null behebbare Critical-/High-CVEs meldet.

## Schritt 2: Marketplace-Deployer-Image erstellen und pushen

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## Schritt 3: Verifizierung mit `mpdev`

Führen Sie Googles Cloud-Marketplace-Verifizierungswerkzeug (`mpdev`) gegen einen sauberen GKE-Testcluster mit installierter Application CRD aus:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

So testen Sie eine vollständige Installation mit einem Offline-BYOL-`mwl1`-Lizenz-Secret:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

Prüfen Sie die Parse-only-Bereitschaft im Cluster:

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## Schritt 4: Einreichung im Partner Portal (Betreiber-Gate)

Sobald `mpdev verify` erfolgreich durchläuft und Artifact Analysis saubere Images meldet, reichen Sie die digest-gepinnten Referenzen für Deployer- und Anwendungsimage im Google Cloud Producer Portal ein. Die exakte Zuordnung der Annotation `com.googleapis.cloudmarketplace.product.service.name` finden Sie in [`manifest-annotations.md`](./manifest-annotations.md).
