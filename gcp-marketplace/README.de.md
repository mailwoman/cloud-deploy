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

# Google Cloud Marketplace (GKE BYOL) Paketierungs-Blueprint

Paketiert Mailwoman für Google Cloud Marketplace Kubernetes Applications (GKE) als **BYOL-Angebot (Bring Your Own License)** mit Offline-Ed25519-`mwl1`-Token, **ohne Metering-SDK** und **ohne ausgehenden Netzwerkverkehr**.

## Architektur

- **Anwendungsimage**: `ghcr.io/sister-software/mailwoman:13.1.0-distroless`, per unveränderlichem SHA-256-Digest in das Partner-Repository in Artifact Registry übernommen.
- **Deployer-Image**: Erstellt aus [`deployer/Dockerfile`](./deployer/Dockerfile), mit eingebettetem OCI-Helm-Chart (`oci://ghcr.io/mailwoman/charts/mailwoman`) und [`schema.yaml`](./schema.yaml).
- **Lizenzierung**: Standardmäßig kostenlos unter AGPL-3.0-only oder kommerzielle BYOL-Lizenz über ein bestehendes Kubernetes `Secret`, das über `license.existingSecret` referenziert wird. Kein `ubbagent`, keine Google-Service-Control-API-Aufrufe und keine Telemetrie.
- **Speicher**: Startet standardmäßig im Parse-only-Modus (`/health` liefert `200`, `/parse` verwendet gebündelte Gewichte). Setzen Sie `data.enabled=true` und `data.existingClaim`, um ein schreibgeschütztes Filestore- oder `ReadOnlyMany`-PVC unter `/data` einzubinden.

## Schritt 1: Anwendungsimage per Digest in Artifact Registry übernehmen

Bauen Sie das Anwendungsimage für GCP Marketplace niemals neu; kopieren Sie den verifizierten Multi-Arch- oder `linux/amd64`-Digest direkt, damit SBOM- und Cosign-Provenienz identisch zum Upstream bleiben:

```sh
export PARTNER_REGISTRY="us-docker.pkg.dev/<partner-project>/mailwoman-marketplace"
export UPSTREAM_IMAGE="ghcr.io/sister-software/mailwoman:13.1.0-distroless"

# Resolve the immutable digest
DIGEST=$(crane digest --platform linux/amd64 "${UPSTREAM_IMAGE}")

# Copy by digest into Artifact Registry
crane copy "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  "${PARTNER_REGISTRY}/mailwoman:13.1.0-distroless"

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
  --build-arg CHART_VERSION=0.2.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0"
```

## Schritt 3: Verifizierung mit `mpdev`

Führen Sie Googles Cloud-Marketplace-Verifizierungswerkzeug (`mpdev`) gegen einen sauberen GKE-Testcluster mit installierter Application CRD aus:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

So testen Sie eine vollständige Installation mit einem Offline-BYOL-`mwl1`-Lizenz-Secret:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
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
