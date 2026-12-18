<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-1d40bc?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Plan d'empaquetage Google Cloud Marketplace (GKE BYOL)

Empaquette Mailwoman pour Google Cloud Marketplace Kubernetes Applications (GKE) sous forme d'offre **BYOL (Bring Your Own License)** utilisant des jetons Ed25519 `mwl1` hors ligne, avec **zéro SDK de mesure** et **zéro trafic réseau sortant**.

## Architecture

- **Image applicative** : `ghcr.io/sister-software/mailwoman:13.0.0`, promue par digest SHA-256 immuable dans le dépôt Artifact Registry partenaire.
- **Image deployer** : construite depuis [`deployer/Dockerfile`](./deployer/Dockerfile), embarquant le chart Helm OCI (`oci://ghcr.io/mailwoman/charts/mailwoman`) et [`schema.yaml`](./schema.yaml).
- **Licences** : gratuite par défaut sous AGPL-3.0-only, ou licence commerciale BYOL via un `Secret` Kubernetes existant référencé par `license.existingSecret`. Aucun `ubbagent`, aucun appel à Google Service Control API et aucune télémétrie.
- **Stockage** : démarre en mode analyse seule par défaut (`/health` renvoie `200`, `/parse` utilise les poids embarqués). Définissez `gazetteer.enabled=true` et `gazetteer.existingClaim` pour monter un PVC Filestore ou `ReadOnlyMany` en lecture seule sur `/data`.

## Étape 1 : Promouvoir l'image applicative par digest dans Artifact Registry

Ne reconstruisez jamais l'image applicative pour GCP Marketplace ; copiez directement le digest multi-architecture ou `linux/amd64` vérifié afin que la provenance SBOM et Cosign reste identique à l'amont :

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

Vérifiez qu'Artifact Analysis ne signale aucune CVE Critical/High corrigeable avant de poursuivre.

## Étape 2 : Construire et pousser l'image deployer Marketplace

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## Étape 3 : Vérifier avec `mpdev`

Exécutez l'outil de vérification Google Cloud Marketplace (`mpdev`) sur un cluster GKE de test propre disposant de l'Application CRD installée :

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

Pour tester une installation complète avec un secret de licence BYOL `mwl1` hors ligne :

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

Vérifiez la disponibilité en mode analyse seule dans le cluster :

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## Étape 4 : Soumission dans Partner Portal (porte opérateur)

Une fois `mpdev verify` réussi et les images jugées propres par Artifact Analysis, soumettez les références épinglées par digest des images deployer et applicative dans Google Cloud Producer Portal. Consultez [`manifest-annotations.md`](./manifest-annotations.md) pour la correspondance exacte de l'annotation `com.googleapis.cloudmarketplace.product.service.name`.
