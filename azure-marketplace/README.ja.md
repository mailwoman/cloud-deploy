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

# Azure Marketplace (AKS BYOL) パッケージングブループリント

CNAB バンドル（`cpa buildbundle`）、ARM デプロイテンプレート（[`mainTemplate.json`](./mainTemplate.json)）、および Azure Portal ウィザード（[`createUIDefinition.json`](./createUIDefinition.json)）を使用して、Mailwoman を Azure Marketplace Kubernetes Application（AKS クラスター拡張機能）としてパッケージ化します。

## ライセンスとソブリン性モデル

- **オフライン `mwl1` Ed25519 キーによる BYOL**: 商用デプロイでは、`MAILWOMAN_LICENSE_KEY` を含む既存の Kubernetes `Secret`（または Azure Key Vault Provider for Secrets Store CSI Driver により同期された Secret）を参照します。生のトークンが ARM テンプレートパラメーターや Azure Activity Logs に現れることはありません。
- **課金計測 SDK ゼロ**: 本オファーは BYOL（ライセンス Secret を参照しない場合は AGPL-3.0-only の下で無料）であるため、コンテナイメージには Azure Marketplace Metering Service SDK 呼び出しが一切含まれず、インターネットへのアウトバウンド通信も不要です。
- **デフォルトでパース専用動作**: `enableGazetteerPvc: false` でクリーンに起動します（`/health` は `200` を返し、`/parse` は同梱の重みを提供します）。`/geocode` と `/batch` を有効にするには、オプションの読み取り専用 `/data` PVC（`Azure Files` NFS または `ReadOnlyMany` ボリューム）を有効にしてください。

## ステップ 1: 検証済み成果物を Azure Container Registry (ACR) にステージングする

アップストリームのコンテナイメージを再ビルドせずイミュータブルなダイジェストで Partner Center 用 ACR にインポートし、対応する OCI Helm チャートアーカイブを取得します。

```sh
export ACR_NAME="mailwomanmarketplace"
export VERSION="13.0.0"

# Resolve upstream linux/amd64 digest
DIGEST=$(crane digest --platform linux/amd64 "ghcr.io/sister-software/mailwoman:${VERSION}")

# Import directly into ACR by digest
az acr import \
  --name "${ACR_NAME}" \
  --source "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  --image "mailwoman/mailwoman:${VERSION}"

# Pull the matching OCI Helm chart locally for CNAB bundling
mkdir -p azure-marketplace/charts
helm pull oci://ghcr.io/mailwoman/charts/mailwoman \
  --version "${VERSION}" \
  --destination azure-marketplace/charts
```

## ステップ 2: Microsoft Defender for Containers 脆弱性ゲート（CVSS >= 7.0）

Azure Marketplace Partner Center 認定では、未解決の High または Critical 脆弱性（`CVSS >= 7.0`）を持つコンテナイメージが拒否されます。CNAB バンドルをビルドする前に、ステージングした ACR ダイジェストを検証します。

1. `${ACR_NAME}` をホストするサブスクリプションで **Microsoft Defender for Containers** が有効であることを確認します。
2. `mailwoman/mailwoman@${DIGEST}` の検出結果を Defender / Azure Resource Graph で照会します。

```sh
az graph query -q "
securityresources
| where type == 'microsoft.security/assessments/subassessments'
| where properties.additionalData.repositoryName == 'mailwoman/mailwoman'
| extend cvss = todouble(properties.additionalData.cvss['3.0'].base)
| where cvss >= 7.0 and properties.status.code == 'Unhealthy'
| project id, severity=properties.status.severity, cvss, cve=properties.id
"
```

3. 同一のダイジェストに対してローカルで `trivy image --severity HIGH,CRITICAL --exit-code 1` を補完実行します。修正可能な検出項目に `CVSS >= 7.0` が含まれる場合は昇格をブロックします。

## ステップ 3: `cpa` で CNAB バンドルをビルド・検証する

Microsoft の Container Packaging App (`cpa`) CLI（`mcr.microsoft.com/container-package-app:latest`）を使用します。

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## ステップ 4: ARM テンプレート検証のテストと Partner Center への提出（オペレーターゲート）

Partner Center にアップロードする前に、テスト用 AKS リソースグループに対して ARM テンプレートを検証します。

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

Azure Partner Center への提出（Technical Configuration -> CNAB bundle reference -> Review and Publish）はオペレーター承認が必要なゲートであり、意図的に CI では自動化していません。
