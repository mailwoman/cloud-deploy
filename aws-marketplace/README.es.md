<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-1d40bc?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Guía de empaquetado para AWS Marketplace y AWS Service Catalog

Define la estrategia de distribución de Mailwoman en AWS Marketplace, AWS Service Catalog y futuras ofertas privadas empresariales bajo demanda, manteniendo la imagen de contenedor soberana sin conexión `mwl1` libre de SDK de medición y de dependencias de red salientes.

## 1. Oferta gratuita de contenedor AGPL para EKS y ECS

El producto base de contenedor en AWS Marketplace distribuye la imagen oficial `ghcr.io/sister-software/mailwoman` (promovida por digest inmutable a AWS Marketplace ECR mediante [`ecr-promote.yml`](./ecr-promote.yml)) bajo **AGPL-3.0-only** como una oferta de contenedor **gratuita** dirigida tanto a Amazon ECS Fargate como a Amazon EKS.

Dos reglas de la plataforma AWS Marketplace definen esta arquitectura:

- **Sin EKS Quick Launch (retirado el 1 de marzo de 2026)**: AWS retiró Quick Launch para productos de charts Helm de EKS el 1 de marzo de 2026. Por ello, las instrucciones de despliegue en EKS dirigen a los operadores al comando estándar `helm install` (`oci://ghcr.io/mailwoman/charts/mailwoman`) o al módulo de Terraform para EKS en [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm).
- **Evita la obligación de oferta complementaria de pago BYOL a los 90 días**: AWS Marketplace exige que las ofertas exclusivamente BYOL publiquen una oferta complementaria de pago en Marketplace en un plazo de 90 días tras el lanzamiento. Publicar la oferta pública de contenedor como un producto **gratuito AGPL-3.0-only** cumple la política de AWS Marketplace de forma indefinida sin obligar a crear prematuramente infraestructura de medición de pago. Las organizaciones que requieren términos comerciales fuera de AGPL-3.0-only firman un acuerdo comercial con Sister Software e inyectan una clave `MAILWOMAN_LICENSE_KEY` Ed25519 `mwl1` sin conexión mediante AWS Secrets Manager o un `Secret` de Kubernetes.

### Rutas de despliegue admitidas para la oferta gratuita

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — admite `X86_64` y `ARM64` Graviton, `ReadonlyRootFilesystem: true`, volumen efímero `/tmp`, modo de solo análisis por defecto, EFS `/data` opcional de solo lectura y `MAILWOMAN_LICENSE_KEY` opcional en Secrets Manager.
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — refleja la arquitectura reforzada de CloudFormation para Terraform y carteras `TERRAFORM_OPEN_SOURCE` de AWS Service Catalog.
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — instala `oci://ghcr.io/mailwoman/charts/mailwoman` con PVC opcional de solo lectura en `/data` mediante EFS CSI e IRSA para External Secrets Operator.

## 2. AWS Service Catalog ("Copy to Service Catalog" y Private Marketplace)

Los equipos de plataforma empresariales que utilizan AWS Control Tower o AWS Organizations pueden distribuir Mailwoman internamente sin exposición a la internet pública:

1. **Copy to Service Catalog**: Desde AWS Marketplace (o directamente desde este repositorio), importe [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) como un producto `CLOUD_FORMATION_TEMPLATE` o empaquete [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) como un producto `TERRAFORM_OPEN_SOURCE` dentro de una cartera interna de AWS Service Catalog.
2. **Gobernanza con Private Marketplace**: Restrinja la adquisición por cuenta a versiones aprobadas mediante AWS Private Marketplace, fijando `ImageUri` a un URI de digest de Amazon ECR controlado por la organización (o al digest de AWS Marketplace ECR) mediante Template Constraints de Service Catalog.
3. **Despliegue sin tráfico saliente**: Combine el producto de Service Catalog con puntos de enlace VPC privados (`ecr.api`, `ecr.dkr`, `s3`, `logs` y opcionalmente `secretsmanager`) y un ALB interno (`AlbScheme: internal`). Mailwoman verifica las claves `mwl1` sin conexión dentro del propio proceso y no realiza ninguna conexión de red saliente.

## 3. Fase 5c: Arquitectura de ofertas privadas de pago bajo demanda

Las ofertas privadas de pago en los mercados en la nube se activan únicamente ante una demanda concreta de adquisición por parte de clientes y no de forma especulativa, siguiendo un orden estricto según la economía de compromisos en la nube:

1. **AWS Marketplace Private Offers (AWS EDP — tarifa de listado del 3 %)**: Primera prioridad cuando un comprador empresarial solicita descontar un compromiso existente de AWS Enterprise Discount Program (EDP) mediante una Annual Contract Private Offer multianual de tarifa fija.
2. **Google Cloud Marketplace Private Offers**: Segunda prioridad para compradores con compromiso de gasto en GCP, ampliando el plano GKE de [`../gcp-marketplace`](../gcp-marketplace).
3. **Azure Marketplace Private Offers (umbral MACC de \$100K)**: Se activa únicamente después de superar el umbral de \$100,000 en ventas facturadas en Marketplace de Microsoft durante los últimos 12 meses (o la elegibilidad de IP Co-sell) necesario para descontar de Microsoft Azure Consumption Commitment (MACC).

### Aislamiento estricto respecto a la imagen soberana sin conexión `mwl1`

Cualquier oferta de pago futura en AWS/GCP/Azure Marketplace que requiera comprobaciones nativas de derechos de licencia en la nube (por ejemplo, `aws-marketplace:ResolveCustomer` o integración con AWS License Manager) **debe** distribuirse como un repositorio de contenedor o artefacto envoltorio independiente, nunca fusionado en la imagen principal `ghcr.io/sister-software/mailwoman`:

- La imagen principal `ghcr.io/sister-software/mailwoman` permanece permanentemente soberana: cero SDK de medición en la nube, cero llamadas externas de licencia y verificación Ed25519 `mwl1` puramente sin conexión.
- Las ofertas privadas de tarifa fija en AWS/GCP/Azure pueden formalizarse comercialmente bajo un contrato anual estándar y seguir entregando exactamente el mismo token `mwl1` sin conexión fuera de banda (o mediante una compilación estrictamente separada con verificador de derechos solo cuando un nivel del marketplace exija medición en tiempo de ejecución).

## Flujo de promoción de imágenes

[`ecr-promote.yml`](./ecr-promote.yml) proporciona una plantilla de flujo de trabajo de GitHub Actions lista para adaptar (con OIDC y acciones fijadas por SHA) que copia un digest inmutable de `ghcr.io/sister-software/mailwoman` a AWS Marketplace ECR sin reconstruir capas. El envío del digest promovido en AWS Marketplace Management Portal sigue siendo un paso explícito de aprobación por parte del operador.
