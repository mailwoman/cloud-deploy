<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-334155?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-1d40bc?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

# AWS Marketplace & AWS Service Catalog パッケージングガイド

ソブリンなオフライン `mwl1` コンテナイメージから課金計測 SDK およびアウトバウンドネットワーク依存関係を排除したまま、AWS Marketplace、AWS Service Catalog、そして将来の需要主導型エンタープライズ向けプライベートオファーにわたる Mailwoman の配布戦略を定義します。

## 1. EKS & ECS 向け無料 AGPL コンテナ出品

AWS Marketplace の基準となるコンテナ製品は、公式の `ghcr.io/sister-software/mailwoman` イメージ（[`ecr-promote.yml`](./ecr-promote.yml) によりイミュータブルなダイジェストで AWS Marketplace ECR に昇格）を **AGPL-3.0-only** の下で Amazon ECS Fargate と Amazon EKS の双方を対象とした**無料**コンテナ出品として配布します。

このアーキテクチャは AWS Marketplace の 2 つのプラットフォーム規則に基づいています。

- **EKS Quick Launch 非対応（2026年3月1日終了）**: AWS は 2026年3月1日をもって EKS Helm チャート製品の Quick Launch を終了しました。そのため、EKS のデプロイ手順では標準的な `helm install`（`oci://ghcr.io/mailwoman/charts/mailwoman`）または [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) の Terraform EKS モジュールを案内します。
- **BYOL 90 日有料コンパニオン出品義務の回避**: AWS Marketplace では、BYOL 専用出品に対して公開から 90 日以内に有料の Marketplace コンパニオン出品を公開することが義務付けられています。公開コンテナオファーを**無料 AGPL-3.0-only** 製品として公開することで、有料課金計測インフラを前倒しで構築することなく AWS Marketplace の出品ポリシーを無期限に満たせます。AGPL-3.0-only 以外の商用条件を必要とする組織は、Sister Software と商用契約を締結し、AWS Secrets Manager または Kubernetes `Secret` 経由でオフライン Ed25519 `mwl1` `MAILWOMAN_LICENSE_KEY` を注入します。

### 無料出品でサポートされるデプロイパス

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — `X86_64` および `ARM64` Graviton、`ReadonlyRootFilesystem: true`、`/tmp` 一時ボリューム、デフォルトのパース専用動作、オプションの読み取り専用 EFS `/data`、オプションの Secrets Manager `MAILWOMAN_LICENSE_KEY` に対応します。
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — Terraform および AWS Service Catalog `TERRAFORM_OPEN_SOURCE` ポートフォリオ向けに強化版 CloudFormation アーキテクチャを再現します。
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — オプションの EFS CSI `/data` 読み取り専用 PVC および External Secrets Operator IRSA とともに `oci://ghcr.io/mailwoman/charts/mailwoman` をインストールします。

## 2. AWS Service Catalog（「Copy to Service Catalog」および Private Marketplace）

AWS Control Tower や AWS Organizations を利用するエンタープライズのプラットフォームチームは、パブリックインターネットに一切公開せず Mailwoman を社内に配布できます。

1. **Copy to Service Catalog**: AWS Marketplace（または本リポジトリから直接）[`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) を `CLOUD_FORMATION_TEMPLATE` 製品としてインポートするか、[`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) を `TERRAFORM_OPEN_SOURCE` 製品として社内 AWS Service Catalog ポートフォリオにパッケージ化します。
2. **Private Marketplace ガバナンス**: AWS Private Marketplace によりアカウントの調達を承認済みバージョンに制限し、Service Catalog Template Constraints を使って `ImageUri` を組織管理下の Amazon ECR ダイジェスト URI（または AWS Marketplace ECR ダイジェスト）に固定します。
3. **ゼロ外部通信デプロイ**: Service Catalog 製品をプライベート VPC エンドポイント（`ecr.api`、`ecr.dkr`、`s3`、`logs`、およびオプションの `secretsmanager`）と内部 ALB（`AlbScheme: internal`）と組み合わせます。Mailwoman はオフライン `mwl1` キーをプロセス内で検証し、アウトバウンドネットワーク接続を一切行いません。

## 3. Phase 5c: 需要主導型の有料プライベートオファー設計

クラウドマーケットプレイスの有料プライベートオファーは先行投資で構築するのではなく、具体的な顧客調達ニーズが発生した段階でクラウド利用コミットメントの経済性に沿って厳密な優先順で展開します。

1. **AWS Marketplace Private Offers（AWS EDP — 出品手数料 3%）**: エンタープライズ顧客が複数年の固定料金 Annual Contract Private Offer を通じて既存の AWS Enterprise Discount Program (EDP) コミットメントを消化したい場合の最優先事項です。
2. **Google Cloud Marketplace Private Offers**: GCP コミット利用顧客向けの第 2 優先事項であり、[`../gcp-marketplace`](../gcp-marketplace) の GKE ブループリントを拡張します。
3. **Azure Marketplace Private Offers（MACC \$100K ゲート）**: Microsoft Azure Consumption Commitment (MACC) の消化対象となるために必要な、直近 12 か月の Microsoft Marketplace 請求売上 \$100,000 のしきい値（または IP Co-sell 資格）を超えた後にのみ開始します。

### ソブリンなエアギャップ `mwl1` イメージからの厳格な分離

クラウドネイティブなライセンス権限チェック（例: `aws-marketplace:ResolveCustomer` や AWS License Manager 連携）を必要とする将来の有料 AWS/GCP/Azure Marketplace オファーは、**必ず**別のコンテナリポジトリまたはラッパー成果物として出荷しなければならず、中核の `ghcr.io/sister-software/mailwoman` イメージには決して統合しません。

- 中核の `ghcr.io/sister-software/mailwoman` イメージは恒久的にソブリンな状態を維持します。クラウド課金計測 SDK ゼロ、ライセンスの外部通信ゼロ、純粋なオフライン Ed25519 `mwl1` 検証のみを行います。
- AWS/GCP/Azure 上の固定料金プライベートオファーは、標準的な年間契約で商用取引を行いつつ、まったく同一のオフライン `mwl1` トークンを帯域外で提供できます（ランタイム計測がマーケットプレイス階層で必須となる場合に限り、厳格に分離された権限チェック用ビルド経由で提供します）。

## イメージ昇格ワークフロー

[`ecr-promote.yml`](./ecr-promote.yml) は、レイヤーを再ビルドすることなく `ghcr.io/sister-software/mailwoman` のイミュータブルなダイジェストを AWS Marketplace ECR へコピーする、カスタマイズ可能な GitHub Actions ワークフローテンプレート（OIDC と SHA 固定 Action を使用）を提供します。昇格したダイジェストを AWS Marketplace Management Portal に提出する操作は、引き続きオペレーターによる明示的な承認ステップとなります。
