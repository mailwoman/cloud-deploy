<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-active.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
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

# Mailwoman Cloud Deployment & Marketplace Packaging

Official Infrastructure-as-Code modules, AWS Service Catalog templates, and AWS/GCP/Azure Cloud Marketplace BYOL packaging blueprints for deploying the Mailwoman HTTP and OGC API container (`ghcr.io/sister-software/mailwoman`).

## Runtime Design Principles

Every deployment artifact in this repository enforces the same hardened defaults:

- **Parse-only default**: Boots cleanly with zero external gazetteer (`/health` returns `200`, `/parse` and `/parse/batch` serve bundled neural weights on port `9895`; `/geocode` and `/batch` return `503` until a gazetteer volume is attached).
- **Immutable non-root container**: Runs as UID/GID `1000:1000` (`node`), drops `ALL` Linux capabilities, enables `readOnlyRootFilesystem: true`, and mounts an ephemeral writable volume at `/tmp`.
- **Optional read-only `/data` gazetteer**: Mounts Amazon EFS, Filestore, or a `ReadOnlyMany` PVC read-only at `/data` and sets `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` only when storage is enabled.
- **Offline `mwl1` licensing & zero egress**: Commercial licenses use offline Ed25519 `mwl1` tokens injected from AWS Secrets Manager or a Kubernetes `Secret` (`MAILWOMAN_LICENSE_KEY`). No cloud metering SDK, no license phone-home, and zero outbound network calls at runtime.

## Repository Layout

| Path | Target Platform | Format | Purpose |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | Hardened Fargate (`X86_64` / `ARM64`), ALB `/health`, CloudWatch logs, optional EFS `/data:ro`, optional Secrets Manager `MAILWOMAN_LICENSE_KEY`. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | Terraform module mirroring the ECS Fargate stack with zero-egress VPC endpoint deployment guidance. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | Deploys `oci://ghcr.io/mailwoman/charts/mailwoman` with optional EFS CSI read-only `/data` PVC and External Secrets Operator IRSA. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace & Service Catalog | Runbook + OIDC ECR Promotion Workflow | Free AGPL EKS/ECS listing architecture (noting March 1, 2026 EKS Quick Launch discontinuation and 90-day BYOL rule), Service Catalog integration, and Phase 5c paid private-offer separation. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Helm Deployer Dockerfile | Offline BYOL packaging (`mpdev` verification, `com.googleapis.cloudmarketplace.product.service.name` annotations, Artifact Registry digest promotion, zero `ubbagent`). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + Portal UI | AKS cluster extension packaging (`cpa buildbundle`, `Secret` license reference, optional `/data` PVC, ACR staging, Defender `CVSS >= 7.0` scan gate). |
| [`render.yaml`](./render.yaml) | Render | Render Blueprint (`runtime: image`) | 1-click web service deploying `ghcr.io/sister-software/mailwoman:13.1.0-distroless` on port `9895` with `/health` check and optional `/data` persistent disk. |
| [`fly/`](./fly) | Fly.io | `fly.toml` + Launch Guide | Fly Machines template deploying `ghcr.io/sister-software/mailwoman:13.1.0-distroless` on internal port `9895` with `/health` checks and `/data` volume mount. |
| [`portainer/templates.json`](./portainer/templates.json) | Portainer | App Templates v3 JSON | Single-container Portainer App Template deploying `ghcr.io/sister-software/mailwoman:13.1.0-distroless` on port `9895` with `/data` volume and runtime env vars. |
| [`.github/workflows/ecr-promote.yml`](./.github/workflows/ecr-promote.yml) | GitHub Actions -> Amazon ECR | `workflow_dispatch` + OIDC + `crane` | Active manual workflow that resolves and copies an immutable GHCR digest to AWS Marketplace or private ECR without rebuilding layers. |

## 1-Click Cloud Deployments

### Render

[![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/mailwoman/cloud-deploy)

Deploys [`render.yaml`](./render.yaml) directly from this repository using `ghcr.io/sister-software/mailwoman:13.1.0-distroless` on port `9895` with `/health` verification.

### Fly.io

Follow [`fly/README.md`](./fly/README.md) to launch [`fly/fly.toml`](./fly/fly.toml) with `fly launch --copy-config --no-deploy`, a `/data` volume, and `fly deploy`.

### Portainer

In Portainer, open **Settings -> App Templates** and point the custom template URL to:

```text
https://raw.githubusercontent.com/mailwoman/cloud-deploy/main/portainer/templates.json
```

## Validation (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) validates every commit and pull request using SHA-pinned GitHub Actions:

- **CloudFormation**: `cfn-lint` over `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform**: `terraform fmt -check -recursive`, `terraform init -backend=false`, and `terraform validate` on both `aws/terraform/ecs-fargate` and `aws/terraform/eks-helm`.
- **JSON**: `jq` syntax and structural checks on `azure-marketplace/mainTemplate.json`, `azure-marketplace/createUIDefinition.json`, and `portainer/templates.json` (Portainer v3 schema).
- **YAML & TOML**: Strict YAML parsing across `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml` (with CloudFormation intrinsic tags), `aws-marketplace/ecr-promote.yml`, `.github/workflows/ecr-promote.yml`, `.github/workflows/ci.yml`, and `render.yaml`, plus TOML validation on `fly/fly.toml`.

## License

Dual-licensed under `AGPL-3.0-only OR LicenseRef-Commercial`. See [`LICENSE`](./LICENSE) for full open-source terms and commercial licensing contact information (`hello@sister.software`).
