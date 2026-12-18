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

# Paketierungsleitfaden für AWS Marketplace & AWS Service Catalog

Definiert die Verteilungsstrategie von Mailwoman über AWS Marketplace, AWS Service Catalog und künftige bedarfsgetriebene Enterprise Private Offers, während das souveräne Offline-Containerimage `mwl1` frei von Metering-SDKs und ausgehenden Netzwerkabhängigkeiten bleibt.

## 1. Kostenloses AGPL-Containerangebot für EKS & ECS

Das Basis-Containerprodukt im AWS Marketplace verteilt das offizielle Image `ghcr.io/sister-software/mailwoman` (per unveränderlichem Digest über [`ecr-promote.yml`](./ecr-promote.yml) in die AWS Marketplace ECR übernommen) unter **AGPL-3.0-only** als **kostenloses** Containerangebot sowohl für Amazon ECS Fargate als auch für Amazon EKS.

Zwei Plattformregeln von AWS Marketplace prägen diese Architektur:

- **Kein EKS Quick Launch (eingestellt am 1. März 2026)**: AWS hat Quick Launch für EKS-Helm-Chart-Produkte am 1. März 2026 eingestellt. Die EKS-Bereitstellungsanweisungen verweisen Betreiber daher auf das reguläre `helm install` (`oci://ghcr.io/mailwoman/charts/mailwoman`) oder das Terraform-EKS-Modul unter [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm).
- **Vermeidet die 90-Tage-Pflicht für ein kostenpflichtiges BYOL-Begleitangebot**: AWS Marketplace verlangt von reinen BYOL-Angeboten, innerhalb von 90 Tagen nach Veröffentlichung ein kostenpflichtiges Marketplace-Begleitangebot bereitzustellen. Die Veröffentlichung des öffentlichen Containerangebots als **kostenloses AGPL-3.0-only**-Produkt erfüllt die Richtlinien von AWS Marketplace dauerhaft, ohne vorzeitig eine kostenpflichtige Metering-Infrastruktur zu erzwingen. Organisationen, die kommerzielle Bedingungen außerhalb von AGPL-3.0-only benötigen, schließen eine kommerzielle Vereinbarung mit Sister Software ab und injizieren einen Offline-Ed25519-`mwl1`-`MAILWOMAN_LICENSE_KEY` über AWS Secrets Manager oder ein Kubernetes `Secret`.

### Unterstützte Bereitstellungspfade für das kostenlose Angebot

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — unterstützt `X86_64` und `ARM64` Graviton, `ReadonlyRootFilesystem: true`, flüchtiges `/tmp`-Volume, Standard-Parse-only-Modus, optionales schreibgeschütztes EFS `/data` und optionales Secrets Manager `MAILWOMAN_LICENSE_KEY`.
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — spiegelt die gehärtete CloudFormation-Architektur für Terraform und AWS-Service-Catalog-Portfolios vom Typ `TERRAFORM_OPEN_SOURCE` wider.
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — installiert `oci://ghcr.io/mailwoman/charts/mailwoman` mit optionalem schreibgeschütztem EFS-CSI-`/data`-PVC und External Secrets Operator IRSA.

## 2. AWS Service Catalog („Copy to Service Catalog“ & Private Marketplace)

Enterprise-Plattformteams mit AWS Control Tower oder AWS Organizations können Mailwoman intern ohne öffentliche Internet-Exposition verteilen:

1. **Copy to Service Catalog**: Importieren Sie über AWS Marketplace (oder direkt aus diesem Repository) [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) als `CLOUD_FORMATION_TEMPLATE`-Produkt oder paketieren Sie [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) als `TERRAFORM_OPEN_SOURCE`-Produkt in einem internen AWS-Service-Catalog-Portfolio.
2. **Governance über Private Marketplace**: Beschränken Sie die Kontobeschaffung über AWS Private Marketplace auf freigegebene Versionen, indem Sie `ImageUri` per Service-Catalog-Template-Constraints auf einen von der Organisation kontrollierten Amazon-ECR-Digest-URI (oder den AWS-Marketplace-ECR-Digest) festpinnen.
3. **Zero-Egress-Bereitstellung**: Kombinieren Sie das Service-Catalog-Produkt mit privaten VPC-Endpunkten (`ecr.api`, `ecr.dkr`, `s3`, `logs` und optional `secretsmanager`) sowie einem internen ALB (`AlbScheme: internal`). Mailwoman prüft Offline-`mwl1`-Schlüssel prozessintern und baut keinerlei ausgehende Netzwerkverbindungen auf.

## 3. Phase 5c: Bedarfsgetriebene Architektur für kostenpflichtige Private Offers

Kostenpflichtige Private Offers in Cloud Marketplaces werden erst bei konkretem Kundenbedarf in der Beschaffung eingeführt und nicht spekulativ aufgebaut; sie folgen strikt der Ökonomie von Cloud-Verpflichtungen:

1. **AWS Marketplace Private Offers (AWS EDP — 3 % Listing-Gebühr)**: Erste Priorität, wenn ein Unternehmenskunde eine bestehende AWS-Enterprise-Discount-Program-(EDP)-Verpflichtung über ein mehrjähriges Festpreis-Annual-Contract-Private-Offer abbauen möchte.
2. **Google Cloud Marketplace Private Offers**: Zweite Priorität für GCP-Kunden mit Ausgabenverpflichtung, aufbauend auf dem GKE-Blueprint unter [`../gcp-marketplace`](../gcp-marketplace).
3. **Azure Marketplace Private Offers (MACC-Schwelle \$100K)**: Wird erst ausgelöst, nachdem Microsofts Schwelle von \$100,000 an abgerechneten Marketplace-Umsätzen der letzten 12 Monate (oder die IP-Co-sell-Berechtigung) für die Anrechnung auf Microsoft Azure Consumption Commitment (MACC) überschritten wurde.

### Strikte Isolation vom souveränen Air-Gap-Image `mwl1`

Jedes künftige kostenpflichtige AWS-/GCP-/Azure-Marketplace-Angebot, das cloudnative Lizenzberechtigungsprüfungen erfordert (zum Beispiel `aws-marketplace:ResolveCustomer` oder AWS License Manager Integration), **muss** als separates Container-Repository bzw. Wrapper-Artefakt ausgeliefert werden und darf niemals in das Kernimage `ghcr.io/sister-software/mailwoman` integriert werden:

- Das Kernimage `ghcr.io/sister-software/mailwoman` bleibt dauerhaft souverän: keine Cloud-Metering-SDKs, kein Lizenz-Phone-Home und rein lokale Offline-Ed25519-`mwl1`-Prüfung.
- Festpreis-Private-Offers auf AWS/GCP/Azure können kommerziell über einen regulären Jahresvertrag abgewickelt werden und dennoch exakt das Offline-`mwl1`-Token außerhalb des Bandes bereitstellen (oder über einen strikt getrennten Entitlement-Checker-Build nur dort, wo eine Marketplace-Stufe Laufzeit-Metering vorschreibt).

## Image-Promotion-Workflow

[`ecr-promote.yml`](./ecr-promote.yml) stellt eine direkt anpassbare GitHub-Actions-Workflow-Vorlage bereit (mit OIDC und SHA-gepinnten Actions), die einen unveränderlichen Digest von `ghcr.io/sister-software/mailwoman` ohne Layer-Neubau in die AWS Marketplace ECR kopiert. Die Einreichung des übernommenen Digests im AWS Marketplace Management Portal bleibt ein expliziter Freigabeschritt durch den Betreiber.
