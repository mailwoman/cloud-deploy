<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-active.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Despliegue en la nube y empaquetado para Marketplace de Mailwoman

Módulos oficiales de Infraestructura como Código, plantillas de AWS Service Catalog y planos de empaquetado BYOL para AWS, GCP y Azure Cloud Marketplace destinados al despliegue del contenedor HTTP y OGC API de Mailwoman (`ghcr.io/sister-software/mailwoman`).

## Principios de diseño en tiempo de ejecución

Todos los artefactos de despliegue de este repositorio aplican los mismos valores predeterminados reforzados:

- **Solo análisis por defecto**: Arranca limpiamente sin nomenclátor externo (`/health` devuelve `200`, `/parse` y `/parse/batch` sirven los pesos neuronales integrados en el puerto `9895`; `/geocode` y `/batch` devuelven `503` hasta que se adjunta un volumen de nomenclátor).
- **Contenedor inmutable sin privilegios de root**: Se ejecuta con UID/GID `1000:1000` (`node`), descarta `ALL` las capacidades de Linux, habilita `readOnlyRootFilesystem: true` y monta un volumen efímero con permiso de escritura en `/tmp`.
- **Nomenclátor opcional de solo lectura en `/data`**: Monta Amazon EFS, Filestore o un PVC `ReadOnlyMany` en modo de solo lectura en `/data` y establece `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` únicamente cuando el almacenamiento está habilitado.
- **Licenciamiento sin conexión `mwl1` y cero tráfico saliente**: Las licencias comerciales utilizan tokens Ed25519 `mwl1` sin conexión inyectados desde AWS Secrets Manager o un `Secret` de Kubernetes (`MAILWOMAN_LICENSE_KEY`). Sin SDK de medición en la nube, sin llamadas externas de licencia y sin conexiones de red salientes en tiempo de ejecución.

## Estructura del repositorio

| Ruta | Plataforma de destino | Formato | Propósito |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | Fargate reforzado (`X86_64` / `ARM64`), ALB `/health`, registros en CloudWatch, EFS opcional `/data:ro`, `MAILWOMAN_LICENSE_KEY` opcional en Secrets Manager. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | Módulo de Terraform que refleja la pila ECS Fargate con guía de despliegue mediante puntos de enlace VPC sin salida a internet. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | Despliega `oci://ghcr.io/mailwoman/charts/mailwoman` con PVC opcional de solo lectura en `/data` mediante EFS CSI e IRSA para External Secrets Operator. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace y Service Catalog | Guía operativa + flujo OIDC de promoción en ECR | Arquitectura de oferta gratuita AGPL para EKS/ECS (considerando la retirada de EKS Quick Launch el 1 de marzo de 2026 y la regla BYOL de 90 días), integración con Service Catalog y separación de ofertas privadas de pago en la Fase 5c. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Dockerfile del deployer de Helm | Empaquetado BYOL sin conexión (verificación con `mpdev`, anotaciones `com.googleapis.cloudmarketplace.product.service.name`, promoción por digest en Artifact Registry, sin `ubbagent`). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + UI del portal | Empaquetado como extensión de clúster AKS (`cpa buildbundle`, referencia a licencia en `Secret`, PVC opcional `/data`, preparación en ACR y puerta de análisis Defender `CVSS >= 7.0`). |

## Validación (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) valida cada commit y pull request usando GitHub Actions fijadas por SHA:

- **CloudFormation**: `cfn-lint` sobre `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform**: `terraform fmt -check -recursive`, `terraform init -backend=false` y `terraform validate` tanto en `aws/terraform/ecs-fargate` como en `aws/terraform/eks-helm`.
- **JSON**: Sintaxis con `jq` y comprobaciones estructurales de ARM / CreateUiDefinition en `azure-marketplace/mainTemplate.json` y `azure-marketplace/createUIDefinition.json`.
- **YAML**: Análisis YAML estricto en `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml` (con etiquetas intrínsecas de CloudFormation), `aws-marketplace/ecr-promote.yml` y `.github/workflows/ci.yml`.

## Licencia

Con doble licencia bajo `AGPL-3.0-only OR LicenseRef-Commercial`. Consulta [`LICENSE`](./LICENSE) para los términos completos de código abierto y la información de contacto para licencias comerciales (`hello@sister.software`).
