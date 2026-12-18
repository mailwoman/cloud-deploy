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
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-1d40bc?style=flat-square" alt="한국어"></a>
</p>

# Google Cloud Marketplace (GKE BYOL) 패키징 청사진

오프라인 Ed25519 `mwl1` 토큰을 사용하여 **미터링 SDK 제로** 및 **아웃바운드 네트워크 트래픽 제로**의 **BYOL (Bring Your Own License)** 리스팅으로 Google Cloud Marketplace Kubernetes Applications (GKE)용 Mailwoman을 패키징합니다.

## 아키텍처

- **애플리케이션 이미지**: `ghcr.io/sister-software/mailwoman:13.0.0`을 불변 SHA-256 다이제스트로 파트너 Artifact Registry 저장소에 승격합니다.
- **배포기(Deployer) 이미지**: [`deployer/Dockerfile`](./deployer/Dockerfile)에서 빌드하며 OCI Helm 차트(`oci://ghcr.io/mailwoman/charts/mailwoman`)와 [`schema.yaml`](./schema.yaml)을 내장합니다.
- **라이선스**: 기본적으로 AGPL-3.0-only 하에서 무료이며, `license.existingSecret`으로 참조되는 기존 Kubernetes `Secret`을 통해 BYOL 상용 라이선스를 적용합니다. `ubbagent`, Google Service Control API 호출, 원격 측정(telemetry)이 전혀 없습니다.
- **스토리지**: 기본적으로 파싱 전용 모드로 기동합니다(`/health`는 `200`을 반환하고 `/parse`는 내장 가중치를 사용합니다). `/data`에 읽기 전용 Filestore 또는 `ReadOnlyMany` PVC를 마운트하려면 `gazetteer.enabled=true`와 `gazetteer.existingClaim`을 설정하세요.

## 1단계: 다이제스트로 애플리케이션 이미지를 Artifact Registry에 승격

GCP Marketplace용으로 애플리케이션 이미지를 절대 다시 빌드하지 마세요. SBOM과 Cosign 출처 증명이 업스트림과 동일하게 유지되도록 검증된 멀티 아키텍처 또는 `linux/amd64` 다이제스트를 직접 복사합니다.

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

계속하기 전에 Artifact Analysis에서 수정 가능한 Critical/High CVE가 0건인지 확인하세요.

## 2단계: Marketplace 배포기 이미지 빌드 및 푸시

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## 3단계: `mpdev`로 검증

Application CRD가 설치된 깨끗한 테스트 GKE 클러스터에 대해 Google Cloud의 Marketplace 검증 도구(`mpdev`)를 실행합니다.

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

오프라인 BYOL `mwl1` 라이선스 Secret을 포함한 전체 설치를 테스트하려면 다음을 실행합니다.

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

클러스터 내에서 파싱 전용 준비 상태를 확인합니다.

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## 4단계: Partner Portal 제출 (운영자 게이트)

`mpdev verify`를 통과하고 Artifact Analysis에서 이미지가 깨끗한 것으로 보고되면, Google Cloud Producer Portal에 다이제스트로 고정된 배포기 및 애플리케이션 이미지 참조를 제출합니다. `com.googleapis.cloudmarketplace.product.service.name` 어노테이션의 정확한 매핑은 [`manifest-annotations.md`](./manifest-annotations.md)를 참고하세요.
