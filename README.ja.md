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

# Mailwoman クラウドデプロイ・マーケットプレイスパッケージング

Mailwoman の HTTP および OGC API コンテナ（`ghcr.io/sister-software/mailwoman`）をデプロイするための公式 Infrastructure-as-Code モジュール、AWS Service Catalog テンプレート、および AWS / GCP / Azure Cloud Marketplace 向け BYOL パッケージングブループリントです。

## ランタイム設計原則

このリポジトリのすべてのデプロイ成果物は、同一の強化されたデフォルト設定を適用します。

- **デフォルトでパース専用動作**: 外部ガゼティアなしでクリーンに起動します（`/health` は `200` を返し、`/parse` と `/parse/batch` はポート `9895` で同梱ニューラル重みを提供します。`/geocode` と `/batch` はガゼティアボリュームがアタッチされるまで `503` を返します）。
- **イミュータブルな非 root コンテナ**: UID/GID `1000:1000`（`node`）で実行し、`ALL` Linux ケイパビリティを削除して `readOnlyRootFilesystem: true` を有効化し、`/tmp` に一時的な書き込み可能ボリュームをマウントします。
- **オプションの読み取り専用 `/data` ガゼティア**: Amazon EFS、Filestore、または `ReadOnlyMany` PVC を `/data` に読み取り専用でマウントし、ストレージが有効な場合にのみ `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` を設定します。
- **オフライン `mwl1` ライセンスとゼロ外部通信**: 商用ライセンスは AWS Secrets Manager または Kubernetes `Secret`（`MAILWOMAN_LICENSE_KEY`）から注入されるオフライン Ed25519 `mwl1` トークンを使用します。クラウド課金計測 SDK もライセンスの外部通信も一切含まれず、実行時のアウトバウンドネットワーク呼び出しはゼロです。

## リポジトリ構成

| パス | 対象プラットフォーム | 形式 | 用途 |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | 強化 Fargate（`X86_64` / `ARM64`）、ALB `/health`、CloudWatch Logs、オプションの EFS `/data:ro`、オプションの Secrets Manager `MAILWOMAN_LICENSE_KEY`。 |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | ECS Fargate スタックを再現し、ゼロ外部通信 VPC エンドポイント構成ガイドを備えた Terraform モジュール。 |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | オプションの EFS CSI 読み取り専用 `/data` PVC および External Secrets Operator IRSA とともに `oci://ghcr.io/mailwoman/charts/mailwoman` をデプロイ。 |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace & Service Catalog | 運用手順書 + OIDC ECR プロモーションワークフロー | 無料 AGPL EKS/ECS 出品アーキテクチャ（2026年3月1日の EKS Quick Launch 終了および 90 日 BYOL ルールを考慮）、Service Catalog 統合、および Phase 5c の有料プライベートオファー分離設計。 |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Helm デプロイヤー Dockerfile | オフライン BYOL パッケージング（`mpdev` 検証、`com.googleapis.cloudmarketplace.product.service.name` アノテーション、Artifact Registry ダイジェスト昇格、`ubbagent` なし）。 |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + ポータル UI | AKS クラスター拡張機能パッケージング（`cpa buildbundle`、`Secret` ライセンス参照、オプション `/data` PVC、ACR ステージング、Defender `CVSS >= 7.0` スキャンゲート）。 |

## 検証（CI）

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) は、SHA 固定された GitHub Actions を用いてすべてのコミットとプルリクエストを検証します。

- **CloudFormation**: `aws/cloudformation/mailwoman-ecs-fargate.yaml` に対する `cfn-lint`。
- **Terraform**: `aws/terraform/ecs-fargate` および `aws/terraform/eks-helm` に対する `terraform fmt -check -recursive`、`terraform init -backend=false`、`terraform validate`。
- **JSON**: `azure-marketplace/mainTemplate.json` および `azure-marketplace/createUIDefinition.json` に対する `jq` 構文チェックと ARM / CreateUiDefinition 構造チェック。
- **YAML**: `gcp-marketplace/schema.yaml`、`azure-marketplace/manifest.yaml`、`aws/cloudformation/mailwoman-ecs-fargate.yaml`（CloudFormation 組み込みタグ対応）、`aws-marketplace/ecr-promote.yml`、および `.github/workflows/ci.yml` に対する厳格な YAML パース検証。

## ライセンス

`AGPL-3.0-only OR LicenseRef-Commercial` のデュアルライセンスです。オープンソース条項の全文および商用ライセンスのお問い合わせ先（`hello@sister.software`）は [`LICENSE`](./LICENSE) を参照してください。
