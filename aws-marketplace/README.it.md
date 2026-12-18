<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-1d40bc?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Guida alla pacchettizzazione per AWS Marketplace e AWS Service Catalog

Definisce la strategia di distribuzione di Mailwoman su AWS Marketplace, AWS Service Catalog e future offerte private enterprise basate sulla domanda, mantenendo l'immagine container sovrana offline `mwl1` priva di SDK di metering e dipendenze di rete in uscita.

## 1. Offerta container gratuita AGPL per EKS e ECS

Il prodotto container di base su AWS Marketplace distribuisce l'immagine ufficiale `ghcr.io/sister-software/mailwoman` (promossa tramite digest immutabile in AWS Marketplace ECR con [`ecr-promote.yml`](./ecr-promote.yml)) sotto **AGPL-3.0-only** come offerta container **gratuita** destinata sia ad Amazon ECS Fargate sia ad Amazon EKS.

Due regole della piattaforma AWS Marketplace determinano questa architettura:

- **Nessun EKS Quick Launch (dismesso il 1° marzo 2026)**: AWS ha dismesso Quick Launch per i prodotti basati su chart Helm EKS il 1° marzo 2026. Le istruzioni di distribuzione EKS indirizzano quindi gli operatori allo standard `helm install` (`oci://ghcr.io/mailwoman/charts/mailwoman`) o al modulo Terraform EKS in [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm).
- **Evita l'obbligo di offerta a pagamento associata entro 90 giorni per BYOL**: AWS Marketplace richiede alle offerte esclusivamente BYOL di pubblicare un'offerta Marketplace a pagamento associata entro 90 giorni dal lancio. Pubblicare l'offerta container pubblica come prodotto **gratuito AGPL-3.0-only** soddisfa a tempo indeterminato la policy di AWS Marketplace senza imporre prematuramente un'infrastruttura di metering a pagamento. Le organizzazioni che richiedono termini commerciali al di fuori di AGPL-3.0-only stipulano un contratto commerciale con Sister Software e iniettano una chiave `MAILWOMAN_LICENSE_KEY` Ed25519 `mwl1` offline tramite AWS Secrets Manager o un `Secret` Kubernetes.

### Percorsi di distribuzione supportati per l'offerta gratuita

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — supporta `X86_64` e `ARM64` Graviton, `ReadonlyRootFilesystem: true`, volume effimero `/tmp`, modalità predefinita solo analisi, EFS `/data` opzionale in sola lettura e `MAILWOMAN_LICENSE_KEY` opzionale in Secrets Manager.
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — rispecchia l'architettura CloudFormation rafforzata per Terraform e i portfolio AWS Service Catalog `TERRAFORM_OPEN_SOURCE`.
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — installa `oci://ghcr.io/mailwoman/charts/mailwoman` con PVC `/data` opzionale in sola lettura via EFS CSI e IRSA per External Secrets Operator.

## 2. AWS Service Catalog ("Copy to Service Catalog" e Private Marketplace)

I team di piattaforma enterprise che usano AWS Control Tower o AWS Organizations possono distribuire Mailwoman internamente con zero esposizione su internet pubblico:

1. **Copy to Service Catalog**: da AWS Marketplace (o direttamente da questo repository), importa [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) come prodotto `CLOUD_FORMATION_TEMPLATE` oppure pacchettizza [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) come prodotto `TERRAFORM_OPEN_SOURCE` all'interno di un portfolio AWS Service Catalog interno.
2. **Governance tramite Private Marketplace**: limita l'approvvigionamento degli account alle versioni approvate tramite AWS Private Marketplace, fissando `ImageUri` a un URI digest di Amazon ECR controllato dall'organizzazione (o al digest di AWS Marketplace ECR) tramite i Template Constraints di Service Catalog.
3. **Distribuzione senza traffico in uscita**: abbina il prodotto Service Catalog a endpoint VPC privati (`ecr.api`, `ecr.dkr`, `s3`, `logs` e opzionalmente `secretsmanager`) e a un ALB interno (`AlbScheme: internal`). Mailwoman verifica le chiavi `mwl1` offline all'interno del processo e non effettua alcuna connessione di rete in uscita.

## 3. Fase 5c: architettura per offerte private a pagamento basate sulla domanda

Le offerte private a pagamento nei marketplace cloud vengono introdotte solo a fronte di una concreta domanda di acquisto da parte dei clienti anziché in modo speculativo, e seguono rigorosamente l'economia degli impegni cloud:

1. **AWS Marketplace Private Offers (AWS EDP — commissione di listing del 3%)**: prima priorità quando un cliente enterprise richiede di scalare un impegno esistente di AWS Enterprise Discount Program (EDP) tramite un'Annual Contract Private Offer pluriennale a canone fisso.
2. **Google Cloud Marketplace Private Offers**: seconda priorità per i clienti con spesa impegnata su GCP, estendendo il blueprint GKE in [`../gcp-marketplace`](../gcp-marketplace).
3. **Azure Marketplace Private Offers (soglia MACC di \$100K)**: attivata solo dopo aver superato la soglia Microsoft di \$100,000 di vendite fatturate sul Marketplace negli ultimi 12 mesi (o l'idoneità IP Co-sell) necessaria per la riduzione di Microsoft Azure Consumption Commitment (MACC).

### Isolamento rigoroso dall'immagine sovrana air-gap `mwl1`

Qualsiasi futura offerta a pagamento su AWS/GCP/Azure Marketplace che richieda controlli nativi di titolarità della licenza nel cloud (ad esempio `aws-marketplace:ResolveCustomer` o integrazione con AWS License Manager) **deve** essere distribuita come repository container o artefatto wrapper separato, mai integrata nell'immagine principale `ghcr.io/sister-software/mailwoman`:

- L'immagine principale `ghcr.io/sister-software/mailwoman` resta permanentemente sovrana: zero SDK di metering cloud, zero chiamate esterne per la licenza e verifica Ed25519 `mwl1` puramente offline.
- Le offerte private a canone fisso su AWS/GCP/Azure possono essere gestite commercialmente con un contratto annuale standard continuando a consegnare l'identico token `mwl1` offline fuori banda (oppure tramite una build con verificatore di titolarità rigorosamente separata solo laddove un livello di marketplace imponga il metering a runtime).

## Workflow di promozione dell'immagine

[`ecr-promote.yml`](./ecr-promote.yml) fornisce un template di workflow GitHub Actions pronto da adattare (con OIDC e azioni bloccate tramite SHA) che copia un digest immutabile di `ghcr.io/sister-software/mailwoman` in AWS Marketplace ECR senza ricostruire i layer. L'invio del digest promosso nel portale AWS Marketplace Management Portal rimane un passaggio di approvazione esplicito da parte dell'operatore.
