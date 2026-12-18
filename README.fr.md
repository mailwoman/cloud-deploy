<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-active.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Déploiement cloud et empaquetage Marketplace pour Mailwoman

Modules officiels d'infrastructure en tant que code, modèles AWS Service Catalog et plans d'empaquetage BYOL pour AWS, GCP et Azure Cloud Marketplace permettant de déployer le conteneur HTTP et OGC API de Mailwoman (`ghcr.io/sister-software/mailwoman`).

## Principes de conception à l'exécution

Chaque artefact de déploiement de ce dépôt applique les mêmes valeurs par défaut durcies :

- **Analyse seule par défaut** : démarre proprement sans répertoire géographique externe (`/health` renvoie `200`, `/parse` et `/parse/batch` servent les poids neuronaux embarqués sur le port `9895` ; `/geocode` et `/batch` renvoient `503` tant qu'un volume de répertoire géographique n'est pas monté).
- **Conteneur immuable non root** : s'exécute sous UID/GID `1000:1000` (`node`), supprime `ALL` les capacités Linux, active `readOnlyRootFilesystem: true` et monte un volume éphémère accessible en écriture sur `/tmp`.
- **Répertoire géographique `/data` optionnel en lecture seule** : monte Amazon EFS, Filestore ou un PVC `ReadOnlyMany` en lecture seule sur `/data` et définit `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` uniquement lorsque le stockage est activé.
- **Licence hors ligne `mwl1` et aucun trafic sortant** : les licences commerciales utilisent des jetons Ed25519 `mwl1` hors ligne injectés depuis AWS Secrets Manager ou un `Secret` Kubernetes (`MAILWOMAN_LICENSE_KEY`). Aucun SDK de mesure cloud, aucun appel distant de licence et aucune connexion réseau sortante à l'exécution.

## Structure du dépôt

| Chemin | Plateforme cible | Format | Rôle |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | Fargate durci (`X86_64` / `ARM64`), ALB `/health`, journaux CloudWatch, EFS `/data:ro` optionnel, `MAILWOMAN_LICENSE_KEY` optionnel dans Secrets Manager. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | Module Terraform reproduisant la pile ECS Fargate avec guide de déploiement par points de terminaison VPC sans sortie internet. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | Déploie `oci://ghcr.io/mailwoman/charts/mailwoman` avec PVC `/data` en lecture seule optionnel via EFS CSI et IRSA pour External Secrets Operator. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace & Service Catalog | Guide opérationnel + workflow OIDC de promotion ECR | Architecture d'offre gratuite AGPL pour EKS/ECS (tenant compte de l'arrêt d'EKS Quick Launch le 1er mars 2026 et de la règle BYOL de 90 jours), intégration Service Catalog et séparation des offres privées payantes en Phase 5c. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Dockerfile du déployeur Helm | Empaquetage BYOL hors ligne (vérification `mpdev`, annotations `com.googleapis.cloudmarketplace.product.service.name`, promotion par digest dans Artifact Registry, sans `ubbagent`). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + interface Portail | Empaquetage en tant qu'extension de cluster AKS (`cpa buildbundle`, référence de licence via `Secret`, PVC `/data` optionnel, préparation dans ACR, porte d'analyse Defender `CVSS >= 7.0`). |

## Validation (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) valide chaque commit et pull request à l'aide de GitHub Actions épinglées par SHA :

- **CloudFormation** : `cfn-lint` sur `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform** : `terraform fmt -check -recursive`, `terraform init -backend=false` et `terraform validate` sur `aws/terraform/ecs-fargate` et `aws/terraform/eks-helm`.
- **JSON** : syntaxe `jq` et contrôles structurels ARM / CreateUiDefinition sur `azure-marketplace/mainTemplate.json` et `azure-marketplace/createUIDefinition.json`.
- **YAML** : analyse YAML stricte sur `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml` (avec balises intrinsèques CloudFormation), `aws-marketplace/ecr-promote.yml` et `.github/workflows/ci.yml`.

## Licence

Sous double licence `AGPL-3.0-only OR LicenseRef-Commercial`. Voir [`LICENSE`](./LICENSE) pour l'intégralité des conditions open source et les coordonnées pour les licences commerciales (`hello@sister.software`).
