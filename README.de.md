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

# Mailwoman Cloud-Bereitstellung & Marketplace-Paketierung

Offizielle Infrastructure-as-Code-Module, AWS-Service-Catalog-Vorlagen sowie BYOL-Paketierungsvorlagen für AWS, GCP und Azure Cloud Marketplace zur Bereitstellung des Mailwoman HTTP- und OGC-API-Containers (`ghcr.io/sister-software/mailwoman`).

## Grundprinzipien der Laufzeitumgebung

Jedes Bereitstellungsartefakt in diesem Repository erzwingt dieselben gehärteten Standardeinstellungen:

- **Standardmäßig reiner Parse-Modus**: Startet sauber ohne externen Gazetteer (`/health` liefert `200`, `/parse` und `/parse/batch` bedienen gebündelte neuronale Gewichte auf Port `9895`; `/geocode` und `/batch` liefern `503`, bis ein Gazetteer-Volume eingebunden ist).
- **Unveränderlicher Non-Root-Container**: Läuft unter UID/GID `1000:1000` (`node`), entfernt `ALL` Linux-Capabilities, aktiviert `readOnlyRootFilesystem: true` und bindet ein flüchtiges beschreibbares Volume unter `/tmp` ein.
- **Optionales schreibgeschütztes `/data`-Gazetteer-Volume**: Bindet Amazon EFS, Filestore oder einen `ReadOnlyMany`-PVC schreibgeschützt unter `/data` ein und setzt `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` nur, wenn der Speicher aktiviert ist.
- **Offline-Lizenzierung mit `mwl1` & kein ausgehender Netzwerkverkehr**: Kommerzielle Lizenzen verwenden Offline-Ed25519-`mwl1`-Token, die über AWS Secrets Manager oder ein Kubernetes `Secret` (`MAILWOMAN_LICENSE_KEY`) injiziert werden. Kein Cloud-Metering-SDK, kein Lizenz-Phone-Home und keinerlei ausgehende Netzwerkaufrufe zur Laufzeit.

## Repository-Struktur

| Pfad | Zielplattform | Format | Zweck |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | Gehärtetes Fargate (`X86_64` / `ARM64`), ALB `/health`, CloudWatch-Logs, optionales EFS `/data:ro`, optionales Secrets Manager `MAILWOMAN_LICENSE_KEY`. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | Terraform-Modul, das den ECS-Fargate-Stack mit Leitfaden für Zero-Egress-VPC-Endpunkte widerspiegelt. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | Stellt `oci://ghcr.io/mailwoman/charts/mailwoman` mit optionalem schreibgeschütztem EFS-CSI-`/data`-PVC und External Secrets Operator IRSA bereit. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace & Service Catalog | Runbook + OIDC-ECR-Promotion-Workflow | Kostenlose AGPL-EKS/ECS-Angebotsarchitektur (unter Berücksichtigung der Einstellung von EKS Quick Launch am 1. März 2026 und der 90-Tage-BYOL-Regel), Service-Catalog-Integration sowie Trennung für kostenpflichtige Private Offers in Phase 5c. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Helm-Deployer-Dockerfile | Offline-BYOL-Paketierung (`mpdev`-Verifizierung, `com.googleapis.cloudmarketplace.product.service.name`-Annotationen, Artifact-Registry-Digest-Promotion, ohne `ubbagent`). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + Portal-UI | Paketierung als AKS-Clustererweiterung (`cpa buildbundle`, `Secret`-Lizenzreferenz, optionales `/data`-PVC, ACR-Staging, Defender-Scan-Gate mit `CVSS >= 7.0`). |

## Validierung (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) validiert jeden Commit und Pull Request mithilfe von SHA-gepinnten GitHub Actions:

- **CloudFormation**: `cfn-lint` über `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform**: `terraform fmt -check -recursive`, `terraform init -backend=false` und `terraform validate` für `aws/terraform/ecs-fargate` und `aws/terraform/eks-helm`.
- **JSON**: `jq`-Syntax- sowie ARM-/CreateUiDefinition-Strukturprüfungen für `azure-marketplace/mainTemplate.json` und `azure-marketplace/createUIDefinition.json`.
- **YAML**: Strenge YAML-Prüfung für `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml` (mit intrinsischen CloudFormation-Tags), `aws-marketplace/ecr-promote.yml` und `.github/workflows/ci.yml`.

## Lizenz

Doppelt lizenziert unter `AGPL-3.0-only OR LicenseRef-Commercial`. Siehe [`LICENSE`](./LICENSE) für die vollständigen Open-Source-Bedingungen und Kontaktinformationen für kommerzielle Lizenzen (`hello@sister.software`).
