# Google Cloud Marketplace (GKE BYOL) Packaging Blueprint

Packages Mailwoman for Google Cloud Marketplace Kubernetes Applications (GKE) under a **BYOL (Bring Your Own License)** listing using offline Ed25519 `mwl1` tokens, with **zero metering SDK** and **zero outbound network egress**.

## Architecture

- **Application image**: `ghcr.io/sister-software/mailwoman:13.0.0` promoted by immutable SHA-256 digest into the partner Artifact Registry repository.
- **Deployer image**: Built from [`deployer/Dockerfile`](./deployer/Dockerfile), embedding the OCI Helm chart (`oci://ghcr.io/mailwoman/charts/mailwoman`) and [`schema.yaml`](./schema.yaml).
- **Licensing**: Free AGPL-3.0-only out of the box, or BYOL commercial license via an existing Kubernetes `Secret` referenced by `license.existingSecret`. No `ubbagent`, no Google Service Control API calls, and no telemetry.
- **Storage**: Boots parse-only by default (`/health` returns `200`, `/parse` uses bundled weights). Set `gazetteer.enabled=true` and `gazetteer.existingClaim` to mount a read-only Filestore or `ReadOnlyMany` PVC at `/data`.

## Step 1: Promote the Application Image by Digest to Artifact Registry

Never rebuild the application image for GCP Marketplace; copy the verified multi-arch or `linux/amd64` digest directly so SBOM and Cosign provenance remain identical to upstream:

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

Confirm zero Critical/High fixable CVEs in Artifact Analysis before proceeding.

## Step 2: Build and Push the Marketplace Deployer Image

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## Step 3: Verify with `mpdev`

Run Google Cloud's Marketplace verification tool (`mpdev`) against a clean test GKE cluster with the Application CRD installed:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

To test a full install with an offline BYOL `mwl1` license secret:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

Verify parse-only readiness inside the cluster:

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## Step 4: Partner Portal Submission (Operator Gate)

After `mpdev verify` passes and Artifact Analysis reports clean images, submit the digest-pinned deployer and application image references in Google Cloud Producer Portal. See [`manifest-annotations.md`](./manifest-annotations.md) for the exact `com.googleapis.cloudmarketplace.product.service.name` annotation mapping.
