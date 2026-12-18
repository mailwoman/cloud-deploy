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

# Mailwoman 클라우드 배포 및 마켓플레이스 패키징

Mailwoman HTTP 및 OGC API 컨테이너(`ghcr.io/sister-software/mailwoman`)를 배포하기 위한 공식 Infrastructure-as-Code 모듈, AWS Service Catalog 템플릿, AWS/GCP/Azure Cloud Marketplace BYOL 패키징 청사진입니다.

## 런타임 설계 원칙

이 저장소의 모든 배포 아티팩트는 동일한 보안 강화 기본값을 적용합니다.

- **파싱 전용 기본값**: 외부 지명 사전 없이 깔끔하게 기동합니다(`/health`는 `200`을 반환하고, `/parse` 및 `/parse/batch`는 포트 `9895`에서 내장 신경망 가중치를 제공합니다. `/geocode`와 `/batch`는 지명 사전 볼륨이 연결될 때까지 `503`을 반환합니다).
- **불변 비루트(non-root) 컨테이너**: UID/GID `1000:1000`(`node`)으로 실행되며 `ALL` Linux 권한을 제거하고 `readOnlyRootFilesystem: true`를 활성화하며 `/tmp`에 임시 쓰기 가능 볼륨을 마운트합니다.
- **선택적 읽기 전용 `/data` 지명 사전**: Amazon EFS, Filestore 또는 `ReadOnlyMany` PVC를 `/data`에 읽기 전용으로 마운트하고 스토리지가 활성화된 경우에만 `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db`를 설정합니다.
- **오프라인 `mwl1` 라이선스 및 아웃바운드 트래픽 제로**: 상용 라이선스는 AWS Secrets Manager 또는 Kubernetes `Secret`(`MAILWOMAN_LICENSE_KEY`)을 통해 주입되는 오프라인 Ed25519 `mwl1` 토큰을 사용합니다. 클라우드 미터링 SDK나 라이선스 외부 통신이 없으며 런타임에 아웃바운드 네트워크 호출이 전혀 발생하지 않습니다.

## 저장소 구조

| 경로 | 대상 플랫폼 | 형식 | 목적 |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | 보안 강화 Fargate(`X86_64` / `ARM64`), ALB `/health`, CloudWatch 로그, 선택적 EFS `/data:ro`, 선택적 Secrets Manager `MAILWOMAN_LICENSE_KEY`. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | 아웃바운드 트래픽 제로 VPC 엔드포인트 배포 지침과 함께 ECS Fargate 스택을 반영한 Terraform 모듈. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | 선택적 EFS CSI 읽기 전용 `/data` PVC 및 External Secrets Operator IRSA와 함께 `oci://ghcr.io/mailwoman/charts/mailwoman`을 배포. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace 및 Service Catalog | 운영 가이드 + OIDC ECR 승격 워크플로 | 무료 AGPL EKS/ECS 리스팅 아키텍처(2026년 3월 1일 EKS Quick Launch 중단 및 90일 BYOL 규칙 반영), Service Catalog 통합, Phase 5c 유료 프라이빗 오퍼 분리 구조. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Helm 배포기 Dockerfile | 오프라인 BYOL 패키징(`mpdev` 검증, `com.googleapis.cloudmarketplace.product.service.name` 어노테이션, Artifact Registry 다이제스트 승격, `ubbagent` 없음). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + 포털 UI | AKS 클러스터 확장 패키징(`cpa buildbundle`, `Secret` 라이선스 참조, 선택적 `/data` PVC, ACR 스테이징, Defender `CVSS >= 7.0` 스캔 게이트). |

## 검증 (CI)

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml)은 SHA로 고정된 GitHub Actions를 사용하여 모든 커밋과 풀 리퀘스트를 검증합니다.

- **CloudFormation**: `aws/cloudformation/mailwoman-ecs-fargate.yaml`에 대해 `cfn-lint` 실행.
- **Terraform**: `aws/terraform/ecs-fargate` 및 `aws/terraform/eks-helm` 모두에 대해 `terraform fmt -check -recursive`, `terraform init -backend=false`, `terraform validate` 실행.
- **JSON**: `azure-marketplace/mainTemplate.json` 및 `azure-marketplace/createUIDefinition.json`에 대해 `jq` 구문 및 ARM / CreateUiDefinition 구조 검사 실행.
- **YAML**: `gcp-marketplace/schema.yaml`, `azure-marketplace/manifest.yaml`, `aws/cloudformation/mailwoman-ecs-fargate.yaml`(CloudFormation 내장 태그 포함), `aws-marketplace/ecr-promote.yml`, `.github/workflows/ci.yml`에 대해 엄격한 YAML 파싱 검증.

## 라이선스

`AGPL-3.0-only OR LicenseRef-Commercial` 이중 라이선스입니다. 전체 오픈소스 약관과 상용 라이선스 문의처(`hello@sister.software`)는 [`LICENSE`](./LICENSE)를 참고하세요.
