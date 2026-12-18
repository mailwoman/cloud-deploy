<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-1d40bc?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Blueprint di pacchettizzazione per Google Cloud Marketplace (GKE BYOL)

Pacchettizza Mailwoman per Google Cloud Marketplace Kubernetes Applications (GKE) come offerta **BYOL (Bring Your Own License)** con token Ed25519 `mwl1` offline, **zero SDK di metering** e **zero traffico di rete in uscita**.

## Architettura

- **Immagine applicativa**: `ghcr.io/sister-software/mailwoman:13.0.0`, promossa tramite digest SHA-256 immutabile nel repository Artifact Registry del partner.
- **Immagine deployer**: compilata da [`deployer/Dockerfile`](./deployer/Dockerfile), con inclusi il chart Helm OCI (`oci://ghcr.io/mailwoman/charts/mailwoman`) e [`schema.yaml`](./schema.yaml).
- **Licenza**: gratuita sotto AGPL-3.0-only per impostazione predefinita, oppure licenza commerciale BYOL tramite un `Secret` Kubernetes esistente referenziato da `license.existingSecret`. Nessun `ubbagent`, nessuna chiamata a Google Service Control API e nessuna telemetria.
- **Storage**: si avvia in modalità solo analisi per impostazione predefinita (`/health` restituisce `200`, `/parse` utilizza i pesi inclusi). Imposta `gazetteer.enabled=true` e `gazetteer.existingClaim` per montare un PVC Filestore o `ReadOnlyMany` in sola lettura su `/data`.

## Passaggio 1: promuovere l'immagine applicativa per digest in Artifact Registry

Non ricostruire mai l'immagine applicativa per GCP Marketplace; copia direttamente il digest multi-architettura o `linux/amd64` verificato in modo che la provenienza SBOM e Cosign resti identica all'upstream:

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

Conferma che Artifact Analysis segnali zero CVE Critical/High correggibili prima di procedere.

## Passaggio 2: compilare e pubblicare l'immagine deployer di Marketplace

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## Passaggio 3: verificare con `mpdev`

Esegui lo strumento di verifica di Google Cloud Marketplace (`mpdev`) su un cluster GKE di test pulito con l'Application CRD installata:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

Per testare un'installazione completa con un secret di licenza BYOL `mwl1` offline:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

Verifica la prontezza in modalità solo analisi all'interno del cluster:

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## Passaggio 4: invio in Partner Portal (gate operatore)

Dopo il superamento di `mpdev verify` e la conferma di immagini pulite da Artifact Analysis, invia nel Google Cloud Producer Portal i riferimenti fissati tramite digest dell'immagine deployer e dell'immagine applicativa. Consulta [`manifest-annotations.md`](./manifest-annotations.md) per la mappatura esatta dell'annotazione `com.googleapis.cloudmarketplace.product.service.name`.
