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
