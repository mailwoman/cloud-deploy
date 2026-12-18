<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-1d40bc?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# AWS Marketplace 與 AWS Service Catalog 封裝指南

定義 Mailwoman 在 AWS Marketplace、AWS Service Catalog 以及未來依需求驅動的企業私人報價上的分發策略，同時維持主權離線 `mwl1` 容器映像不含計量 SDK 與對外網路相依性。

## 1. 免費 AGPL EKS 與 ECS 容器上架方案

AWS Marketplace 上的基礎容器產品將官方 `ghcr.io/sister-software/mailwoman` 映像（透過 [`ecr-promote.yml`](./ecr-promote.yml) 以不可變摘要升級至 AWS Marketplace ECR）以 **AGPL-3.0-only** 授權作為**免費**容器產品發行，同時涵蓋 Amazon ECS Fargate 與 Amazon EKS。

兩項 AWS Marketplace 平台規則塑造了此架構：

- **無 EKS Quick Launch（於 2026 年 3 月 1 日停用）**：AWS 已於 2026 年 3 月 1 日停止 EKS Helm Chart 產品的 Quick Launch。因此 EKS 部署指引將維運人員導向標準的 `helm install`（`oci://ghcr.io/mailwoman/charts/mailwoman`）或 [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) 中的 Terraform EKS 模組。
- **避免 90 天 BYOL 付費配套商品強制規定**：AWS Marketplace 要求純 BYOL 商品須於上線後 90 天內發布付費 Marketplace 配套商品。將公開容器商品以**免費 AGPL-3.0-only** 產品形式發布，可長期符合 AWS Marketplace 上架政策，而無須過早建置付費計量基礎設施。需要 AGPL-3.0-only 以外商業條款的組織，與 Sister Software 簽訂商業合約後，透過 AWS Secrets Manager 或 Kubernetes `Secret` 注入離線 Ed25519 `mwl1` `MAILWOMAN_LICENSE_KEY`。

### 免費商品支援的部署路徑

- **Amazon ECS Fargate (CloudFormation)**：[`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — 支援 `X86_64` 與 `ARM64` Graviton、`ReadonlyRootFilesystem: true`、`/tmp` 暫存磁碟區、預設僅解析模式、可選唯讀 EFS `/data`，以及可選的 Secrets Manager `MAILWOMAN_LICENSE_KEY`。
- **Amazon ECS Fargate (Terraform)**：[`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — 對應強化版 CloudFormation 架構，適用於 Terraform 與 AWS Service Catalog `TERRAFORM_OPEN_SOURCE` 產品組合。
- **Amazon EKS (Terraform + OCI Helm)**：[`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — 安裝 `oci://ghcr.io/mailwoman/charts/mailwoman`，並支援可選的 EFS CSI `/data` 唯讀 PVC 與 External Secrets Operator IRSA。

## 2. AWS Service Catalog（「Copy to Service Catalog」與 Private Marketplace）

採用 AWS Control Tower 或 AWS Organizations 的企業平台團隊，可在完全不暴露於公網的情況下於內部分發 Mailwoman：

1. **Copy to Service Catalog**：從 AWS Marketplace（或直接從本儲存庫）將 [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) 匯入為 `CLOUD_FORMATION_TEMPLATE` 產品，或將 [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) 封裝為 `TERRAFORM_OPEN_SOURCE` 產品並置入內部 AWS Service Catalog 產品組合。
2. **Private Marketplace 治理**：透過 AWS Private Marketplace 將帳號採購限制於已核准版本，並藉由 Service Catalog Template Constraints 將 `ImageUri` 固定為組織控管的 Amazon ECR 摘要 URI（或 AWS Marketplace ECR 摘要）。
3. **零對外流量部署**：將 Service Catalog 產品搭配私有 VPC 端點（`ecr.api`、`ecr.dkr`、`s3`、`logs` 及可選的 `secretsmanager`）與內部 ALB（`AlbScheme: internal`）。Mailwoman 於處理程序內離線驗證 `mwl1` 金鑰，不建立任何對外網路連線。

## 3. Phase 5c：依需求驅動的付費私人報價架構

雲端市集的付費私人報價僅在出現具體客戶採購需求時才啟用，而非預先推測建置，並嚴格遵循雲端承諾支出的經濟順序：

1. **AWS Marketplace Private Offers（AWS EDP — 3% 上架費）**：第一優先，當企業買方希望透過多年期固定費用的 Annual Contract Private Offer 折抵既有的 AWS Enterprise Discount Program (EDP) 承諾額度時啟動。
2. **Google Cloud Marketplace Private Offers**：第二優先，面向具 GCP 支出承諾的買方，延伸 [`../gcp-marketplace`](../gcp-marketplace) 中的 GKE 藍圖。
3. **Azure Marketplace Private Offers（MACC \$100K 門檻）**：僅於突破 Microsoft 過去 12 個月 \$100,000 的 Marketplace 帳單銷售門檻（或取得 IP Co-sell 資格）以符合 Microsoft Azure Consumption Commitment (MACC) 扣減條件後啟動。

### 與主權離線隔離 `mwl1` 映像嚴格分離

未來任何需要雲端原生授權資格檢查（例如 `aws-marketplace:ResolveCustomer` 或 AWS License Manager 整合）的付費 AWS/GCP/Azure Marketplace 商品，**必須**作為獨立的容器儲存庫或包裝產物發行，絕不可併入核心 `ghcr.io/sister-software/mailwoman` 映像：

- 核心 `ghcr.io/sister-software/mailwoman` 映像永久保持主權特性：零雲端計量 SDK、零授權回報連線，以及純離線 Ed25519 `mwl1` 驗證。
- AWS/GCP/Azure 上的固定費用私人報價可透過標準年度合約進行商業交易，同時仍以帶外方式交付完全相同的離線 `mwl1` 權杖（僅當特定市集方案強制要求執行時期計量時，才透過嚴格隔離的資格檢查建置版本提供）。

## 映像升級工作流程

[`ecr-promote.yml`](./ecr-promote.yml) 提供可直接套用的 GitHub Actions 工作流程範本（採用 OIDC 與以 SHA 釘選的 Action），無須重建映像層即可將 `ghcr.io/sister-software/mailwoman` 的不可變摘要複製至 AWS Marketplace ECR。在 AWS Marketplace Management Portal 中提交已升級的摘要仍為明確的維運人員核准步驟。
