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

# AWS Marketplace & AWS Service Catalog Packaging Guide

Defines the Mailwoman distribution strategy across AWS Marketplace, AWS Service Catalog, and future demand-driven enterprise private offers while keeping the sovereign offline `mwl1` container image free of metering SDKs and outbound network dependencies.

## 1. Free AGPL EKS & ECS Container Listing

The baseline AWS Marketplace container product distributes the official `ghcr.io/sister-software/mailwoman` image (promoted by immutable digest into AWS Marketplace ECR via [`ecr-promote.yml`](./ecr-promote.yml)) under **AGPL-3.0-only** as a **Free** container listing targeting both Amazon ECS Fargate and Amazon EKS.

Two AWS Marketplace platform rules shape this architecture:

- **No EKS Quick Launch (discontinued March 1, 2026)**: AWS discontinued Quick Launch for EKS Helm chart products on March 1, 2026. EKS deployment instructions therefore direct operators to standard `helm install` (`oci://ghcr.io/mailwoman/charts/mailwoman`) or the Terraform EKS module in [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm).
- **Avoids the 90-day BYOL paid-companion mandate**: AWS Marketplace requires BYOL-only listings to publish a paid Marketplace companion listing within 90 days of launch. Publishing the public container offer as a **Free AGPL-3.0-only** product satisfies AWS Marketplace listing policy indefinitely without forcing premature paid-metering infrastructure. Organizations requiring commercial terms outside AGPL-3.0-only execute a commercial agreement with Sister Software and inject an offline Ed25519 `mwl1` `MAILWOMAN_LICENSE_KEY` via AWS Secrets Manager or a Kubernetes `Secret`.

### Supported Deployment Paths for the Free Listing

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — supports `X86_64` and `ARM64` Graviton, `ReadonlyRootFilesystem: true`, `/tmp` ephemeral volume, parse-only default, optional read-only EFS `/data`, and optional Secrets Manager `MAILWOMAN_LICENSE_KEY`.
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — mirrors the hardened CloudFormation architecture for Terraform and AWS Service Catalog `TERRAFORM_OPEN_SOURCE` portfolios.
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — installs `oci://ghcr.io/mailwoman/charts/mailwoman` with optional EFS CSI `/data` read-only PVC and External Secrets Operator IRSA.

## 2. AWS Service Catalog ("Copy to Service Catalog" & Private Marketplace)

Enterprise platform teams using AWS Control Tower or AWS Organizations can distribute Mailwoman internally with zero public internet exposure:

1. **Copy to Service Catalog**: From AWS Marketplace (or directly from this repository), import [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) as a `CLOUD_FORMATION_TEMPLATE` product or package [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) as a `TERRAFORM_OPEN_SOURCE` product inside an internal AWS Service Catalog portfolio.
2. **Private Marketplace governance**: Restrict account procurement to approved versions via AWS Private Marketplace, pinning `ImageUri` to an organization-controlled Amazon ECR digest URI (or the AWS Marketplace ECR digest) via Service Catalog Template Constraints.
3. **Zero-egress deployment**: Pair the Service Catalog product with private VPC endpoints (`ecr.api`, `ecr.dkr`, `s3`, `logs`, and optional `secretsmanager`) and an internal ALB (`AlbScheme: internal`). Mailwoman verifies offline `mwl1` keys in-process and makes zero outbound network connections.

## 3. Phase 5c: Demand-Driven Paid Private Offers Architecture

Paid cloud marketplace private offers are gated on concrete customer procurement demand rather than built speculatively, and follow cloud-commit economics in strict order:

1. **AWS Marketplace Private Offers (AWS EDP — 3% listing fee)**: First priority when an enterprise buyer requests drawing down an existing AWS Enterprise Discount Program (EDP) commitment via a multi-year fixed-fee Annual Contract Private Offer.
2. **Google Cloud Marketplace Private Offers**: Second priority for GCP committed-spend buyers, extending the GKE blueprint in [`../gcp-marketplace`](../gcp-marketplace).
3. **Azure Marketplace Private Offers (MACC \$100K gate)**: Triggered only after crossing Microsoft's \$100,000 trailing-12-month Marketplace billed-sales threshold (or IP Co-sell eligibility) required for Microsoft Azure Consumption Commitment (MACC) decrement.

### Strict Isolation From the Sovereign Air-Gap `mwl1` Image

Any future paid AWS/GCP/Azure Marketplace offer that requires cloud-native license entitlement checks (for example `aws-marketplace:ResolveCustomer` or AWS License Manager integration) **must** ship as a separate container repository/wrapper artifact, never merged into the core `ghcr.io/sister-software/mailwoman` image:

- The core `ghcr.io/sister-software/mailwoman` image remains permanently sovereign: zero cloud metering SDKs, zero license phone-home, and pure offline Ed25519 `mwl1` verification.
- Fixed-fee Private Offers on AWS/GCP/Azure can transact commercially under a standard annual contract while still delivering the exact offline `mwl1` token out-of-band (or via a strictly separated entitlement-checker build only where a marketplace tier mandates runtime metering).

## Image Promotion Workflow

[`.github/workflows/ecr-promote.yml`](../.github/workflows/ecr-promote.yml) (mirrored as a reference template in [`ecr-promote.yml`](./ecr-promote.yml)) provides a runnable GitHub Actions `workflow_dispatch` workflow (using OIDC and SHA-pinned actions) that copies an immutable digest of `ghcr.io/sister-software/mailwoman` into AWS Marketplace ECR without rebuilding layers. Submitting the promoted digest in AWS Marketplace Management Portal remains an explicit operator approval step.
