<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-1d40bc?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# AWS Marketplace 与 AWS Service Catalog 打包指南

本指南定义了 Mailwoman 在 AWS Marketplace、AWS Service Catalog 以及未来按需推出的企业私有报价中的分发策略，同时保持主权离线 `mwl1` 容器镜像不含任何计量 SDK 与出站网络依赖。

## 1. 免费 AGPL EKS 与 ECS 容器上架方案

AWS Marketplace 上的基础容器产品将官方 `ghcr.io/sister-software/mailwoman` 镜像（通过 [`ecr-promote.yml`](./ecr-promote.yml) 按不可变摘要提升至 AWS Marketplace ECR）以 **AGPL-3.0-only** 许可作为**免费**容器产品进行分发，同时面向 Amazon ECS Fargate 和 Amazon EKS。

两项 AWS Marketplace 平台规则决定了此架构：

- **无 EKS Quick Launch（2026 年 3 月 1 日停用）**：AWS 已于 2026 年 3 月 1 日停止对 EKS Helm Chart 产品的 Quick Launch 支持。因此，EKS 部署说明引导运维人员使用标准的 `helm install`（`oci://ghcr.io/mailwoman/charts/mailwoman`）或 [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) 中的 Terraform EKS 模块。
- **规避 90 天 BYOL 付费配套商品强制要求**：AWS Marketplace 要求纯 BYOL 商品在上线后 90 天内发布付费 Marketplace 配套商品。将公开容器商品作为**免费 AGPL-3.0-only** 产品发布，可在不提前引入付费计量基础设施的情况下长期满足 AWS Marketplace 上架政策。需要 AGPL-3.0-only 以外商业条款的组织，可与 Sister Software 签署商业协议，并通过 AWS Secrets Manager 或 Kubernetes `Secret` 注入离线 Ed25519 `mwl1` `MAILWOMAN_LICENSE_KEY`。

### 免费商品支持的部署路径

- **Amazon ECS Fargate (CloudFormation)**：[`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — 支持 `X86_64` 与 `ARM64` Graviton、`ReadonlyRootFilesystem: true`、`/tmp` 临时卷、默认仅解析模式、可选只读 EFS `/data` 以及可选的 Secrets Manager `MAILWOMAN_LICENSE_KEY`。
- **Amazon ECS Fargate (Terraform)**：[`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — 镜像加固版 CloudFormation 架构，适用于 Terraform 及 AWS Service Catalog `TERRAFORM_OPEN_SOURCE` 产品组合。
- **Amazon EKS (Terraform + OCI Helm)**：[`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — 安装 `oci://ghcr.io/mailwoman/charts/mailwoman`，支持可选的 EFS CSI `/data` 只读 PVC 和 External Secrets Operator IRSA。

## 2. AWS Service Catalog（“Copy to Service Catalog”与 Private Marketplace）

使用 AWS Control Tower 或 AWS Organizations 的企业平台团队可在零公网暴露的情况下在内部全面分发 Mailwoman：

1. **Copy to Service Catalog**：从 AWS Marketplace（或直接从本仓库）将 [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) 作为 `CLOUD_FORMATION_TEMPLATE` 产品导入，或将 [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) 作为 `TERRAFORM_OPEN_SOURCE` 产品打包至内部 AWS Service Catalog 产品组合。
2. **Private Marketplace 治理**：通过 AWS Private Marketplace 将账户采购限制为已批准版本，并通过 Service Catalog Template Constraints 将 `ImageUri` 固定到组织自控的 Amazon ECR 摘要 URI（或 AWS Marketplace ECR 摘要）。
3. **零出站部署**：将 Service Catalog 产品与私有 VPC 端点（`ecr.api`、`ecr.dkr`、`s3`、`logs` 以及可选的 `secretsmanager`）和内部 ALB（`AlbScheme: internal`）配合使用。Mailwoman 在进程内离线验证 `mwl1` 密钥，不发起任何出站网络连接。

## 3. Phase 5c：按需驱动的付费私有报价架构

云市场付费私有报价仅在出现明确的客户采购需求时才启动，而非提前盲目构建，并严格按照云消费承诺的经济优先级推进：

1. **AWS Marketplace Private Offers（AWS EDP — 3% 上架费）**：第一优先级，适用于企业买家希望通过多年固定费用 Annual Contract Private Offer 抵扣现有 AWS Enterprise Discount Program (EDP) 承诺额度。
2. **Google Cloud Marketplace Private Offers**：第二优先级，面向具有 GCP 消费承诺的买家，基于 [`../gcp-marketplace`](../gcp-marketplace) 中的 GKE 蓝图扩展。
3. **Azure Marketplace Private Offers（MACC \$100K 门槛）**：仅在超过 Microsoft 过去 12 个月 \$100,000 Marketplace 结算销售额门槛（或获得 IP Co-sell 资格）以满足 Microsoft Azure Consumption Commitment (MACC) 抵扣要求后触发。

### 与主权离线隔离 `mwl1` 镜像的严格分离

任何未来需要云原生许可授权检查（例如 `aws-marketplace:ResolveCustomer` 或 AWS License Manager 集成）的付费 AWS/GCP/Azure Marketplace 商品，**必须**作为独立的容器仓库或封装产物发布，绝不能合并到核心 `ghcr.io/sister-software/mailwoman` 镜像中：

- 核心 `ghcr.io/sister-software/mailwoman` 镜像永久保持主权属性：零云计量 SDK、零许可证回连，以及纯离线 Ed25519 `mwl1` 验证。
- AWS/GCP/Azure 上的固定费用私有报价可按标准年度合同完成商业交易，同时仍通过带外方式交付完全相同的离线 `mwl1` 令牌（仅当某市场层级强制要求运行时计量时，才通过严格隔离的授权检查构建版本提供）。

## 镜像提升工作流

[`ecr-promote.yml`](./ecr-promote.yml) 提供了一个可直接调整使用的 GitHub Actions 工作流模板（采用 OIDC 与 SHA 固定的 Action），无需重新构建镜像层即可将 `ghcr.io/sister-software/mailwoman` 的不可变摘要复制到 AWS Marketplace ECR。在 AWS Marketplace Management Portal 中提交已提升的摘要仍为明确的运维人员审批步骤。
