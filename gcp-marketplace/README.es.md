<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-active.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Plano de empaquetado para Google Cloud Marketplace (GKE BYOL)

Empaqueta Mailwoman para Google Cloud Marketplace Kubernetes Applications (GKE) bajo una oferta **BYOL (Bring Your Own License)** que utiliza tokens Ed25519 `mwl1` sin conexión, con **cero SDK de medición** y **cero tráfico de red saliente**.

## Arquitectura

- **Imagen de aplicación**: `ghcr.io/sister-software/mailwoman:13.1.0-distroless`, promovida por digest SHA-256 inmutable al repositorio de Artifact Registry del socio.
- **Imagen deployer**: Construida a partir de [`deployer/Dockerfile`](./deployer/Dockerfile), incorporando el chart Helm OCI (`oci://ghcr.io/mailwoman/charts/mailwoman`) y [`schema.yaml`](./schema.yaml).
- **Licenciamiento**: Gratuito bajo AGPL-3.0-only de forma predeterminada, o licencia comercial BYOL mediante un `Secret` de Kubernetes existente referenciado con `license.existingSecret`. Sin `ubbagent`, sin llamadas a Google Service Control API y sin telemetría.
- **Almacenamiento**: Arranca en modo de solo análisis por defecto (`/health` devuelve `200`, `/parse` utiliza los pesos integrados). Establezca `data.enabled=true` y `data.existingClaim` para montar un PVC de Filestore o `ReadOnlyMany` de solo lectura en `/data`.

## Paso 1: Promover la imagen de aplicación por digest a Artifact Registry

Nunca reconstruya la imagen de aplicación para GCP Marketplace; copie directamente el digest multiarquitectura o `linux/amd64` verificado para que la procedencia de SBOM y Cosign sea idéntica a la imagen original:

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

Confirme que Artifact Analysis informe cero CVE Critical/High corregibles antes de continuar.

## Paso 2: Construir y publicar la imagen deployer de Marketplace

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=0.2.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0"
```

## Paso 3: Verificar con `mpdev`

Ejecute la herramienta de verificación de Google Cloud Marketplace (`mpdev`) en un clúster GKE de prueba limpio con la Application CRD instalada:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

Para probar una instalación completa con un secreto de licencia BYOL `mwl1` sin conexión:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

Verifique la disponibilidad en modo de solo análisis dentro del clúster:

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## Paso 4: Envío en Partner Portal (puerta del operador)

Una vez que `mpdev verify` finalice correctamente y Artifact Analysis informe imágenes limpias, envíe en Google Cloud Producer Portal las referencias fijadas por digest de las imágenes deployer y de aplicación. Consulte [`manifest-annotations.md`](./manifest-annotations.md) para ver la asignación exacta de la anotación `com.googleapis.cloudmarketplace.product.service.name`.
