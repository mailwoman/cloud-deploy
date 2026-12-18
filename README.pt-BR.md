<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-1d40bc?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# Implantação em nuvem e empacotamento de Marketplace do Mailwoman

Módulos oficiais de Infraestrutura como Código, templates do AWS Service Catalog e blueprints de empacotamento BYOL para AWS, GCP e Azure Cloud Marketplace para implantar o contêiner HTTP e OGC API do Mailwoman (`ghcr.io/sister-software/mailwoman`).

## Princípios de design em tempo de execução

Todos os artefatos de implantação neste repositório aplicam os mesmos padrões reforçados:

- **Padrão somente análise (parse-only)**: inicia de forma limpa sem gazetteer externo (`/health` retorna `200`, `/parse` e `/parse/batch` atendem com pesos neurais embutidos na porta `9895`; `/geocode` e `/batch` retornam `503` até que um volume de gazetteer seja anexado).
- **Contêiner imutável sem root**: executa com UID/GID `1000:1000` (`node`), descarta `ALL` as capabilities do Linux, ativa `readOnlyRootFilesystem: true` e monta um volume efêmero gravável em `/tmp`.
- **Gazetteer opcional `/data` somente leitura**: monta Amazon EFS, Filestore ou um PVC `ReadOnlyMany` em modo somente leitura em `/data` e define `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` apenas quando o armazenamento está habilitado.
- **Licenciamento offline `mwl1` e zero tráfego de saída**: licenças comerciais usam tokens Ed25519 `mwl1` offline injetados via AWS Secrets Manager ou um `Secret` do Kubernetes (`MAILWOMAN_LICENSE_KEY`). Nenhum SDK de medição em nuvem, nenhuma verificação remota de licença e zero chamadas de rede de saída em tempo de execução.

## Estrutura do repositório

| Caminho | Plataforma-alvo | Formato | Finalidade |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | Fargate reforçado (`X86_64` / `ARM64`), ALB `/health`, logs no CloudWatch, EFS `/data:ro` opcional e `MAILWOMAN_LICENSE_KEY` opcional no Secrets Manager. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | Módulo Terraform que espelha a stack ECS Fargate com orientações de implantação por endpoints de VPC sem tráfego de saída. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | Implanta `oci://ghcr.io/mailwoman/charts/mailwoman` com PVC `/data` opcional somente leitura via EFS CSI e IRSA do External Secrets Operator. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace & Service Catalog | Runbook + workflow OIDC de promoção no ECR | Arquitetura de oferta gratuita AGPL para EKS/ECS (observando a descontinuação do EKS Quick Launch em 1º de março de 2026 e a regra BYOL de 90 dias), integração com Service Catalog e separação de ofertas privadas pagas da Fase 5c. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Dockerfile do deployer Helm | Empacotamento BYOL offline (verificação `mpdev`, anotações `com.googleapis.cloudmarketplace.product.service.name`, promoção por digest no Artifact Registry, sem `ubbagent`). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + UI do Portal | Empacotamento de extensão de cluster AKS (`cpa buildbundle`, referência de licença via `Secret`, PVC `/data` opcional, staging no ACR e portão de verificação Defender `CVSS >= 7.0`). |

## Validação (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) valida cada commit e pull request usando GitHub Actions fixadas por SHA:

- **CloudFormation**: `cfn-lint` em `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform**: `terraform fmt -check -recursive`, `terraform init -backend=false` e `terraform validate` em `aws/terraform/ecs-fargate` e `aws/terraform/eks-helm`.
- **JSON**: validação de sintaxe com `jq` e verificações estruturais de ARM / CreateUiDefinition em `azure-marketplace/mainTemplate.json` e `azure-marketplace/createUIDefinition.json`.
- **YAML**: análise YAML estrita em `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml` (com tags intrínsecas do CloudFormation), `aws-marketplace/ecr-promote.yml` e `.github/workflows/ci.yml`.

## Licença

Licenciamento duplo sob `AGPL-3.0-only OR LicenseRef-Commercial`. Consulte [`LICENSE`](./LICENSE) para os termos completos de código aberto e informações de contato para licenciamento comercial (`hello@sister.software`).
