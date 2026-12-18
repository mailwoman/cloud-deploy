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

# Google Cloud Marketplace (GKE BYOL) パッケージングブループリント

オフライン Ed25519 `mwl1` トークンを用い、**課金計測 SDK ゼロ**かつ**アウトバウンドネットワーク通信ゼロ**の **BYOL（Bring Your Own License）** 出品として、Google Cloud Marketplace Kubernetes Applications (GKE) 向けに Mailwoman をパッケージ化します。

## アーキテクチャ

- **アプリケーションイメージ**: `ghcr.io/sister-software/mailwoman:13.0.0` をイミュータブルな SHA-256 ダイジェストでパートナーの Artifact Registry リポジトリへ昇格します。
- **デプロイヤーイメージ**: [`deployer/Dockerfile`](./deployer/Dockerfile) からビルドし、OCI Helm チャート（`oci://ghcr.io/mailwoman/charts/mailwoman`）と [`schema.yaml`](./schema.yaml) を同梱します。
- **ライセンス**: デフォルトでは AGPL-3.0-only の下で無料、または `license.existingSecret` で参照する既存の Kubernetes `Secret` 経由で BYOL 商用ライセンスを適用します。`ubbagent`、Google Service Control API 呼び出し、テレメトリはいずれも含みません。
- **ストレージ**: デフォルトでパース専用モードとして起動します（`/health` は `200` を返し、`/parse` は同梱の重みを使用します）。`/data` に読み取り専用の Filestore または `ReadOnlyMany` PVC をマウントするには、`gazetteer.enabled=true` と `gazetteer.existingClaim` を設定します。

## ステップ 1: アプリケーションイメージをダイジェストで Artifact Registry に昇格する

GCP Marketplace 向けにアプリケーションイメージを再ビルドしてはいけません。SBOM と Cosign のプロベナンスをアップストリームと完全に一致させるため、検証済みのマルチアーキテクチャまたは `linux/amd64` ダイジェストを直接コピーします。

```sh
export PARTNER_REGISTRY="us-docker.pkg.dev/<partner-project>/mailwoman-marketplace"
export UPSTREAM_IMAGE="ghcr.io/sister-software/mailwoman:13.0.0"

# Resolve the immutable digest
DIGEST=$(crane digest --platform linux/amd64 "${UPSTREAM_IMAGE}")

# Copy by digest into Artifact Registry
crane copy "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  "${PARTNER_REGISTRY}/mailwoman:13.0.0"

# Confirm digest parity and Container Analysis scan status
gcloud artifacts docker images describe \
  "${PARTNER_REGISTRY}/mailwoman@${DIGEST}" \
  --show-package-vulnerability
```

続行する前に、Artifact Analysis で修正可能な Critical/High CVE がゼロであることを確認してください。

## ステップ 2: Marketplace デプロイヤーイメージのビルドとプッシュ

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## ステップ 3: `mpdev` による検証

Application CRD がインストールされたクリーンなテスト用 GKE クラスターに対して、Google Cloud の Marketplace 検証ツール（`mpdev`）を実行します。

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

オフライン BYOL `mwl1` ライセンス Secret を用いた完全インストールをテストするには以下を実行します。

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

クラスター内でパース専用の準備完了状態を確認します。

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## ステップ 4: Partner Portal への提出（オペレーターゲート）

`mpdev verify` が成功し、Artifact Analysis でクリーンなイメージと報告された後、Google Cloud Producer Portal でダイジェスト固定されたデプロイヤーイメージおよびアプリケーションイメージの参照を提出します。`com.googleapis.cloudmarketplace.product.service.name` アノテーションの正確なマッピングは [`manifest-annotations.md`](./manifest-annotations.md) を参照してください。
