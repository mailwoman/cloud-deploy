<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-active.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Distribuzione cloud e pacchettizzazione Marketplace per Mailwoman

Moduli ufficiali di Infrastructure-as-Code, template AWS Service Catalog e blueprint di pacchettizzazione BYOL per AWS, GCP e Azure Cloud Marketplace per distribuire il container HTTP e OGC API di Mailwoman (`ghcr.io/sister-software/mailwoman`).

## Principi di progettazione a runtime

Ogni artefatto di distribuzione in questo repository applica le stesse impostazioni predefinite rafforzate:

- **Solo analisi come impostazione predefinita**: si avvia in modo pulito senza gazetteer esterno (`/health` restituisce `200`, `/parse` e `/parse/batch` servono i pesi neurali inclusi sulla porta `9895`; `/geocode` e `/batch` restituiscono `503` finché non viene collegato un volume gazetteer).
- **Container immutabile non-root**: gira con UID/GID `1000:1000` (`node`), rimuove `ALL` le Linux capabilities, abilita `readOnlyRootFilesystem: true` e monta un volume effimero scrivibile su `/tmp`.
- **Gazetteer `/data` opzionale in sola lettura**: monta Amazon EFS, Filestore o un PVC `ReadOnlyMany` in sola lettura su `/data` e imposta `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` solo quando lo storage è abilitato.
- **Licenza offline `mwl1` e zero traffico in uscita**: le licenze commerciali utilizzano token Ed25519 `mwl1` offline iniettati da AWS Secrets Manager o da un `Secret` Kubernetes (`MAILWOMAN_LICENSE_KEY`). Nessun SDK di metering cloud, nessuna chiamata esterna per la licenza e zero connessioni di rete in uscita a runtime.

## Struttura del repository

| Percorso | Piattaforma di destinazione | Formato | Scopo |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | Fargate rafforzato (`X86_64` / `ARM64`), ALB `/health`, log CloudWatch, EFS `/data:ro` opzionale, `MAILWOMAN_LICENSE_KEY` opzionale in Secrets Manager. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | Modulo Terraform che rispecchia lo stack ECS Fargate con indicazioni per la distribuzione tramite endpoint VPC senza traffico in uscita. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | Distribuisce `oci://ghcr.io/mailwoman/charts/mailwoman` con PVC `/data` opzionale in sola lettura via EFS CSI e IRSA per External Secrets Operator. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace & Service Catalog | Runbook + workflow OIDC di promozione ECR | Architettura di offerta gratuita AGPL per EKS/ECS (considerando la dismissione di EKS Quick Launch il 1° marzo 2026 e la regola BYOL di 90 giorni), integrazione Service Catalog e separazione delle offerte private a pagamento della Fase 5c. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Dockerfile del deployer Helm | Pacchettizzazione BYOL offline (verifica `mpdev`, annotazioni `com.googleapis.cloudmarketplace.product.service.name`, promozione per digest in Artifact Registry, senza `ubbagent`). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + UI del portale | Pacchettizzazione come estensione di cluster AKS (`cpa buildbundle`, riferimento licenza via `Secret`, PVC `/data` opzionale, staging in ACR, gate di scansione Defender `CVSS >= 7.0`). |

## Validazione (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) valida ogni commit e pull request usando GitHub Actions bloccate tramite SHA:

- **CloudFormation**: `cfn-lint` su `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform**: `terraform fmt -check -recursive`, `terraform init -backend=false` e `terraform validate` sia su `aws/terraform/ecs-fargate` sia su `aws/terraform/eks-helm`.
- **JSON**: sintassi `jq` e verifiche strutturali ARM / CreateUiDefinition su `azure-marketplace/mainTemplate.json` e `azure-marketplace/createUIDefinition.json`.
- **YAML**: parsing YAML rigoroso su `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml` (con tag intrinseci CloudFormation), `aws-marketplace/ecr-promote.yml` e `.github/workflows/ci.yml`.

## Licenza

Doppia licenza `AGPL-3.0-only OR LicenseRef-Commercial`. Consulta [`LICENSE`](./LICENSE) per i termini open-source completi e i contatti per le licenze commerciali (`hello@sister.software`).
