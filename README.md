<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-1d40bc?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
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

## Validation (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) validates every commit and pull request using SHA-pinned GitHub Actions:

- **CloudFormation**: `cfn-lint` over `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform**: `terraform fmt -check -recursive`, `terraform init -backend=false`, and `terraform validate` on both `aws/terraform/ecs-fargate` and `aws/terraform/eks-helm`.
- **JSON**: `jq` syntax and ARM / CreateUiDefinition structural checks on `azure-marketplace/mainTemplate.json` and `azure-marketplace/createUIDefinition.json`.
- **YAML**: Strict YAML parsing across `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml` (with CloudFormation intrinsic tags), `aws-marketplace/ecr-promote.yml`, and `.github/workflows/ci.yml`.

## License

Dual-licensed under `AGPL-3.0-only OR LicenseRef-Commercial`. See [`LICENSE`](./LICENSE) for full open-source terms and commercial licensing contact information (`hello@sister.software`).
