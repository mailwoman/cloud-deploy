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

# Guide d'empaquetage AWS Marketplace & AWS Service Catalog

Définit la stratégie de distribution de Mailwoman sur AWS Marketplace, AWS Service Catalog et les futures offres privées d'entreprise à la demande, tout en conservant l'image conteneur souveraine hors ligne `mwl1` exempte de SDK de mesure et de dépendances réseau sortantes.

## 1. Offre conteneur gratuite AGPL pour EKS & ECS

Le produit conteneur de base sur AWS Marketplace distribue l'image officielle `ghcr.io/sister-software/mailwoman` (promue par digest immuable dans AWS Marketplace ECR via [`ecr-promote.yml`](./ecr-promote.yml)) sous licence **AGPL-3.0-only** en tant qu'offre conteneur **gratuite** ciblant à la fois Amazon ECS Fargate et Amazon EKS.

Deux règles de la plateforme AWS Marketplace façonnent cette architecture :

- **Absence d'EKS Quick Launch (arrêté le 1er mars 2026)** : AWS a supprimé Quick Launch pour les produits de charts Helm EKS le 1er mars 2026. Les instructions de déploiement EKS orientent donc les opérateurs vers la commande standard `helm install` (`oci://ghcr.io/mailwoman/charts/mailwoman`) ou vers le module Terraform EKS dans [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm).
- **Évite l'obligation d'offre payante associée sous 90 jours pour BYOL** : AWS Marketplace impose aux offres exclusivement BYOL de publier une offre Marketplace payante associée dans les 90 jours suivant le lancement. Publier l'offre conteneur publique en tant que produit **gratuit AGPL-3.0-only** satisfait durablement les règles d'AWS Marketplace sans imposer prématurément une infrastructure de facturation mesurée. Les organisations nécessitant des conditions commerciales en dehors d'AGPL-3.0-only concluent un contrat commercial avec Sister Software et injectent une clé `MAILWOMAN_LICENSE_KEY` Ed25519 `mwl1` hors ligne via AWS Secrets Manager ou un `Secret` Kubernetes.

### Voies de déploiement prises en charge pour l'offre gratuite

- **Amazon ECS Fargate (CloudFormation)** : [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — prend en charge `X86_64` et `ARM64` Graviton, `ReadonlyRootFilesystem: true`, le volume éphémère `/tmp`, le mode analyse seule par défaut, un montage EFS `/data` optionnel en lecture seule et `MAILWOMAN_LICENSE_KEY` optionnel dans Secrets Manager.
- **Amazon ECS Fargate (Terraform)** : [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — reproduit l'architecture durcie CloudFormation pour Terraform et les portefeuilles AWS Service Catalog `TERRAFORM_OPEN_SOURCE`.
- **Amazon EKS (Terraform + OCI Helm)** : [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — installe `oci://ghcr.io/mailwoman/charts/mailwoman` avec PVC `/data` en lecture seule optionnel via EFS CSI et IRSA pour External Secrets Operator.

## 2. AWS Service Catalog (« Copy to Service Catalog » & Private Marketplace)

Les équipes plateforme d'entreprise utilisant AWS Control Tower ou AWS Organizations peuvent distribuer Mailwoman en interne sans aucune exposition à l'internet public :

1. **Copy to Service Catalog** : depuis AWS Marketplace (ou directement depuis ce dépôt), importez [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) comme produit `CLOUD_FORMATION_TEMPLATE` ou empaquetez [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) comme produit `TERRAFORM_OPEN_SOURCE` dans un portefeuille AWS Service Catalog interne.
2. **Gouvernance Private Marketplace** : limitez l'approvisionnement des comptes aux versions approuvées via AWS Private Marketplace, en épinglant `ImageUri` sur un URI de digest Amazon ECR contrôlé par l'organisation (ou le digest AWS Marketplace ECR) grâce aux contraintes de modèle (Template Constraints) Service Catalog.
3. **Déploiement sans trafic sortant** : associez le produit Service Catalog à des points de terminaison VPC privés (`ecr.api`, `ecr.dkr`, `s3`, `logs` et optionnellement `secretsmanager`) ainsi qu'à un ALB interne (`AlbScheme: internal`). Mailwoman vérifie les clés `mwl1` hors ligne dans le processus même et n'établit aucune connexion réseau sortante.

## 3. Phase 5c : architecture d'offres privées payantes à la demande

Les offres privées payantes sur les places de marché cloud sont déclenchées par une demande d'achat client concrète plutôt que construites de manière spéculative, et suivent strictement l'économie des engagements cloud :

1. **AWS Marketplace Private Offers (AWS EDP — frais de référencement de 3 %)** : première priorité lorsqu'un acheteur entreprise demande à consommer un engagement existant AWS Enterprise Discount Program (EDP) via une offre privée à contrat annuel pluriannuel à tarif fixe.
2. **Google Cloud Marketplace Private Offers** : deuxième priorité pour les acheteurs disposant d'un engagement de dépense GCP, en étendant le plan GKE dans [`../gcp-marketplace`](../gcp-marketplace).
3. **Azure Marketplace Private Offers (seuil MACC de \$100K)** : déclenchée uniquement après avoir franchi le seuil Microsoft de \$100,000 de ventes facturées sur Marketplace sur les 12 derniers mois (ou l'éligibilité IP Co-sell) requis pour l'imputation sur Microsoft Azure Consumption Commitment (MACC).

### Isolation stricte vis-à-vis de l'image souveraine air-gap `mwl1`

Toute future offre payante AWS/GCP/Azure Marketplace nécessitant des vérifications natives de droits de licence dans le cloud (par exemple `aws-marketplace:ResolveCustomer` ou une intégration AWS License Manager) **doit** être livrée sous forme d'un dépôt de conteneur ou d'un artefact d'enrobage distinct, jamais fusionné dans l'image principale `ghcr.io/sister-software/mailwoman` :

- L'image principale `ghcr.io/sister-software/mailwoman` reste définitivement souveraine : zéro SDK de mesure cloud, zéro appel distant de licence et vérification Ed25519 `mwl1` purement hors ligne.
- Les offres privées à tarif fixe sur AWS/GCP/Azure peuvent faire l'objet d'une transaction commerciale via un contrat annuel standard tout en continuant de fournir exactement le jeton hors ligne `mwl1` hors bande (ou via une variante de vérification des droits strictement séparée uniquement lorsqu'un palier Marketplace impose une mesure à l'exécution).

## Workflow de promotion d'image

[`ecr-promote.yml`](./ecr-promote.yml) fournit un modèle de workflow GitHub Actions prêt à adapter (utilisant OIDC et des actions épinglées par SHA) qui copie un digest immuable de `ghcr.io/sister-software/mailwoman` dans AWS Marketplace ECR sans reconstruire les couches. La soumission du digest promu dans AWS Marketplace Management Portal demeure une étape d'approbation explicite par un opérateur.
