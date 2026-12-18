<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-inactive.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-active.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

# Mailwoman 雲端部署與雲端市集封裝

官方基礎架構即程式碼（IaC）模組、AWS Service Catalog 範本，以及適用於 AWS、GCP 與 Azure Cloud Marketplace 的 BYOL 封裝藍圖，用於部署 Mailwoman HTTP 與 OGC API 容器（`ghcr.io/sister-software/mailwoman`）。

## 執行時期設計原則

本儲存庫中的每項部署產物都強制套用相同的強化預設設定：

- **預設僅解析模式**：無須外部地名庫即可乾淨啟動（`/health` 回傳 `200`，`/parse` 與 `/parse/batch` 在埠 `9895` 上提供內建神經權重服務；在掛載地名庫磁碟區前，`/geocode` 與 `/batch` 回傳 `503`）。
- **不可變非 root 容器**：以 UID/GID `1000:1000`（`node`）執行，移除 `ALL` Linux 權限能力，啟用 `readOnlyRootFilesystem: true`，並於 `/tmp` 掛載暫存可寫磁碟區。
- **可選的唯讀 `/data` 地名庫**：將 Amazon EFS、Filestore 或 `ReadOnlyMany` PVC 以唯讀模式掛載至 `/data`，僅於啟用儲存空間時設定 `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db`。
- **離線 `mwl1` 授權與零對外流量**：商業授權使用離線 Ed25519 `mwl1` 權杖，透過 AWS Secrets Manager 或 Kubernetes `Secret`（`MAILWOMAN_LICENSE_KEY`）注入。不含雲端計量 SDK、無授權回報連線，且執行時期零對外網路呼叫。

## 儲存庫架構

| 路徑 | 目標平台 | 格式 | 用途 |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | 強化 Fargate（`X86_64` / `ARM64`）、ALB `/health`、CloudWatch 日誌、可選 EFS `/data:ro`、可選 Secrets Manager `MAILWOMAN_LICENSE_KEY`。 |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | 對應 ECS Fargate 堆疊的 Terraform 模組，並附零對外流量 VPC 端點部署指南。 |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | 部署 `oci://ghcr.io/mailwoman/charts/mailwoman`，支援可選的 EFS CSI 唯讀 `/data` PVC 與 External Secrets Operator IRSA。 |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace 與 Service Catalog | 操作手冊 + OIDC ECR 升級工作流程 | 免費 AGPL EKS/ECS 上架架構（涵蓋 2026 年 3 月 1 日 EKS Quick Launch 停用與 90 天 BYOL 規則）、Service Catalog 整合，以及 Phase 5c 付費私人報價分離架構。 |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Helm 部署器 Dockerfile | 離線 BYOL 封裝（`mpdev` 驗證、`com.googleapis.cloudmarketplace.product.service.name` 註釋、Artifact Registry 摘要升級、無 `ubbagent`）。 |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + 入口網站 UI | AKS 叢集擴充功能封裝（`cpa buildbundle`、`Secret` 授權參照、可選 `/data` PVC、ACR 暫存、Defender `CVSS >= 7.0` 掃描關卡）。 |

## 驗證（CI）

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) 使用以 SHA 釘選的 GitHub Actions 驗證每次提交與合併請求：

- **CloudFormation**：對 `aws/cloudformation/mailwoman-ecs-fargate.yaml` 執行 `cfn-lint`。
- **Terraform**：對 `aws/terraform/ecs-fargate` 與 `aws/terraform/eks-helm` 執行 `terraform fmt -check -recursive`、`terraform init -backend=false` 與 `terraform validate`。
- **JSON**：對 `azure-marketplace/mainTemplate.json` 與 `azure-marketplace/createUIDefinition.json` 執行 `jq` 語法與 ARM / CreateUiDefinition 結構檢查。
- **YAML**：對 `gcp-marketplace/schema.yaml`、`azure-marketplace/manifest.yaml`、`aws/cloudformation/mailwoman-ecs-fargate.yaml`（含 CloudFormation 內建標籤）、`aws-marketplace/ecr-promote.yml` 與 `.github/workflows/ci.yml` 執行嚴格 YAML 解析。

## 授權條款

採用 `AGPL-3.0-only OR LicenseRef-Commercial` 雙重授權。完整開源條款與商業授權聯絡資訊（`hello@sister.software`）請參閱 [`LICENSE`](./LICENSE)。
