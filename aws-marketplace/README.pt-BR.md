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

# Guia de empacotamento para AWS Marketplace e AWS Service Catalog

Define a estratégia de distribuição do Mailwoman no AWS Marketplace, no AWS Service Catalog e em futuras ofertas privadas corporativas sob demanda, mantendo a imagem de contêiner soberana offline `mwl1` livre de SDKs de medição e dependências de rede de saída.

## 1. Oferta gratuita de contêiner AGPL para EKS e ECS

O produto base de contêiner no AWS Marketplace distribui a imagem oficial `ghcr.io/sister-software/mailwoman` (promovida por digest imutável para o AWS Marketplace ECR via [`ecr-promote.yml`](./ecr-promote.yml)) sob **AGPL-3.0-only** como uma oferta de contêiner **gratuita** voltada tanto ao Amazon ECS Fargate quanto ao Amazon EKS.

Duas regras da plataforma AWS Marketplace moldam esta arquitetura:

- **Sem EKS Quick Launch (descontinuado em 1º de março de 2026)**: a AWS descontinuou o Quick Launch para produtos de charts Helm do EKS em 1º de março de 2026. As instruções de implantação no EKS, portanto, direcionam os operadores ao comando padrão `helm install` (`oci://ghcr.io/mailwoman/charts/mailwoman`) ou ao módulo Terraform para EKS em [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm).
- **Evita a exigência de oferta paga complementar de BYOL em 90 dias**: o AWS Marketplace exige que ofertas exclusivamente BYOL publiquem uma oferta paga complementar no Marketplace em até 90 dias após o lançamento. Publicar a oferta pública de contêiner como um produto **gratuito AGPL-3.0-only** atende à política de listagem do AWS Marketplace indefinidamente, sem forçar prematuramente uma infraestrutura de medição paga. Organizações que precisam de termos comerciais fora da AGPL-3.0-only firmam um contrato comercial com a Sister Software e injetam uma chave `MAILWOMAN_LICENSE_KEY` Ed25519 `mwl1` offline via AWS Secrets Manager ou um `Secret` do Kubernetes.

### Caminhos de implantação suportados para a oferta gratuita

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — suporta `X86_64` e `ARM64` Graviton, `ReadonlyRootFilesystem: true`, volume efêmero `/tmp`, padrão somente análise, EFS `/data` opcional somente leitura e `MAILWOMAN_LICENSE_KEY` opcional no Secrets Manager.
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — espelha a arquitetura reforçada do CloudFormation para Terraform e portfólios `TERRAFORM_OPEN_SOURCE` do AWS Service Catalog.
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — instala `oci://ghcr.io/mailwoman/charts/mailwoman` com PVC `/data` opcional somente leitura via EFS CSI e IRSA do External Secrets Operator.

## 2. AWS Service Catalog ("Copy to Service Catalog" e Private Marketplace)

Equipes de plataforma corporativa que usam AWS Control Tower ou AWS Organizations podem distribuir o Mailwoman internamente sem nenhuma exposição à internet pública:

1. **Copy to Service Catalog**: a partir do AWS Marketplace (ou diretamente deste repositório), importe [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) como um produto `CLOUD_FORMATION_TEMPLATE` ou empacote [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) como um produto `TERRAFORM_OPEN_SOURCE` dentro de um portfólio interno do AWS Service Catalog.
2. **Governança com Private Marketplace**: restrinja a aquisição nas contas às versões aprovadas por meio do AWS Private Marketplace, fixando `ImageUri` em um URI de digest do Amazon ECR controlado pela organização (ou no digest do AWS Marketplace ECR) usando Template Constraints do Service Catalog.
3. **Implantação sem tráfego de saída**: combine o produto do Service Catalog com endpoints de VPC privados (`ecr.api`, `ecr.dkr`, `s3`, `logs` e opcionalmente `secretsmanager`) e um ALB interno (`AlbScheme: internal`). O Mailwoman verifica chaves `mwl1` offline no próprio processo e não realiza nenhuma conexão de rede de saída.

## 3. Fase 5c: arquitetura de ofertas privadas pagas sob demanda

Ofertas privadas pagas em marketplaces de nuvem são acionadas apenas por demanda concreta de aquisição de clientes, e não construídas de forma especulativa, seguindo em ordem estrita a economia de compromissos em nuvem:

1. **AWS Marketplace Private Offers (AWS EDP — taxa de listagem de 3%)**: primeira prioridade quando um comprador corporativo solicita abater um compromisso existente do AWS Enterprise Discount Program (EDP) por meio de uma Annual Contract Private Offer plurianual de valor fixo.
2. **Google Cloud Marketplace Private Offers**: segunda prioridade para compradores com compromisso de gastos no GCP, estendendo o blueprint de GKE em [`../gcp-marketplace`](../gcp-marketplace).
3. **Azure Marketplace Private Offers (patamar MACC de \$100K)**: acionada apenas após ultrapassar o limite da Microsoft de \$100,000 em vendas faturadas no Marketplace nos últimos 12 meses (ou elegibilidade de IP Co-sell) necessário para abatimento no Microsoft Azure Consumption Commitment (MACC).

### Isolamento estrito em relação à imagem soberana air-gap `mwl1`

Qualquer futura oferta paga no AWS/GCP/Azure Marketplace que exija verificações nativas de direito de licença em nuvem (por exemplo `aws-marketplace:ResolveCustomer` ou integração com o AWS License Manager) **deve** ser entregue como um repositório de contêiner ou artefato wrapper separado, nunca mesclada à imagem principal `ghcr.io/sister-software/mailwoman`:

- A imagem principal `ghcr.io/sister-software/mailwoman` permanece permanentemente soberana: zero SDKs de medição em nuvem, zero verificações remotas de licença e validação Ed25519 `mwl1` puramente offline.
- Ofertas privadas de valor fixo na AWS/GCP/Azure podem ser transacionadas comercialmente sob um contrato anual padrão, continuando a entregar exatamente o token `mwl1` offline fora de banda (ou por meio de uma compilação estritamente separada com verificador de direitos apenas quando um nível de marketplace exigir medição em tempo de execução).

## Workflow de promoção de imagem

[`ecr-promote.yml`](./ecr-promote.yml) fornece um modelo de workflow do GitHub Actions pronto para adaptação (usando OIDC e actions fixadas por SHA) que copia um digest imutável de `ghcr.io/sister-software/mailwoman` para o AWS Marketplace ECR sem reconstruir camadas. O envio do digest promovido no AWS Marketplace Management Portal continua sendo uma etapa explícita de aprovação pelo operador.
