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

# Mailwoman 云端部署与云市场打包

官方基础设施即代码（IaC）模块、AWS Service Catalog 模板以及 AWS、GCP 和 Azure Cloud Marketplace 的 BYOL 打包蓝图，用于部署 Mailwoman HTTP 和 OGC API 容器（`ghcr.io/sister-software/mailwoman`）。

## 运行时设计原则

本仓库中的每个部署产物均强制执行相同的安全加固默认配置：

- **默认仅解析模式**：无需外部地名库即可干净启动（`/health` 返回 `200`，`/parse` 和 `/parse/batch` 在端口 `9895` 上使用内置神经权重提供服务；在挂载地名库卷之前，`/geocode` 和 `/batch` 返回 `503`）。
- **不可变非 root 容器**：以 UID/GID `1000:1000`（`node`）运行，移除 `ALL` Linux 权限能力，启用 `readOnlyRootFilesystem: true`，并在 `/tmp` 挂载临时可写卷。
- **可选的只读 `/data` 地名库**：将 Amazon EFS、Filestore 或 `ReadOnlyMany` PVC 以只读方式挂载到 `/data`，并仅在启用存储时设置 `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db`。
- **离线 `mwl1` 许可与零出站流量**：商业许可证使用离线 Ed25519 `mwl1` 令牌，通过 AWS Secrets Manager 或 Kubernetes `Secret`（`MAILWOMAN_LICENSE_KEY`）注入。不含云计量 SDK、无许可证回连，且运行时零出站网络调用。

## 仓库结构

| 路径 | 目标平台 | 格式 | 用途 |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | 加固 Fargate（`X86_64` / `ARM64`）、ALB `/health`、CloudWatch 日志、可选 EFS `/data:ro`、可选 Secrets Manager `MAILWOMAN_LICENSE_KEY`。 |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | 与 ECS Fargate 栈对等的 Terraform 模块，附带零出站 VPC 端点部署指南。 |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | 部署 `oci://ghcr.io/mailwoman/charts/mailwoman`，支持可选的 EFS CSI 只读 `/data` PVC 和 External Secrets Operator IRSA。 |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace 与 Service Catalog | 操作手册 + OIDC ECR 提升工作流 | 免费 AGPL EKS/ECS 上架架构（涵盖 2026 年 3 月 1 日 EKS Quick Launch 停用和 90 天 BYOL 规则）、Service Catalog 集成以及 Phase 5c 付费私有报价分离方案。 |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Helm 部署器 Dockerfile | 离线 BYOL 打包（`mpdev` 验证、`com.googleapis.cloudmarketplace.product.service.name` 注解、Artifact Registry 摘要提升、无 `ubbagent`）。 |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + 门户 UI | AKS 集群扩展打包（`cpa buildbundle`、`Secret` 许可引用、可选 `/data` PVC、ACR 暂存、Defender `CVSS >= 7.0` 扫描关卡）。 |

## 验证（CI）

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) 使用按 SHA 固定的 GitHub Actions 验证每次提交和拉取请求：

- **CloudFormation**：对 `aws/cloudformation/mailwoman-ecs-fargate.yaml` 运行 `cfn-lint`。
- **Terraform**：对 `aws/terraform/ecs-fargate` 和 `aws/terraform/eks-helm` 运行 `terraform fmt -check -recursive`、`terraform init -backend=false` 和 `terraform validate`。
- **JSON**：对 `azure-marketplace/mainTemplate.json` 和 `azure-marketplace/createUIDefinition.json` 运行 `jq` 语法检查及 ARM / CreateUiDefinition 结构校验。
- **YAML**：对 `gcp-marketplace/schema.yaml`、`azure-marketplace/manifest.yaml`、`aws/cloudformation/mailwoman-ecs-fargate.yaml`（含 CloudFormation 内置标签）、`aws-marketplace/ecr-promote.yml` 和 `.github/workflows/ci.yml` 执行严格 YAML 解析。

## 许可证

采用 `AGPL-3.0-only OR LicenseRef-Commercial` 双重许可。完整开源条款及商业许可联系信息（`hello@sister.software`）请参阅 [`LICENSE`](./LICENSE)。
