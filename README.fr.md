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
