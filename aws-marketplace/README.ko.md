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

# AWS Marketplace 및 AWS Service Catalog 패키징 가이드

주권형 오프라인 `mwl1` 컨테이너 이미지에서 미터링 SDK와 아웃바운드 네트워크 의존성을 완전히 배제한 채, AWS Marketplace, AWS Service Catalog, 그리고 향후 수요 기반 엔터프라이즈 프라이빗 오퍼 전반에 걸친 Mailwoman 배포 전략을 정의합니다.

## 1. 무료 AGPL EKS 및 ECS 컨테이너 리스팅

기본 AWS Marketplace 컨테이너 제품은 공식 `ghcr.io/sister-software/mailwoman` 이미지([`ecr-promote.yml`](./ecr-promote.yml)을 통해 불변 다이제스트로 AWS Marketplace ECR에 승격)를 **AGPL-3.0-only** 하에서 Amazon ECS Fargate와 Amazon EKS 모두를 대상으로 하는 **무료** 컨테이너 리스팅으로 배포합니다.

두 가지 AWS Marketplace 플랫폼 규칙이 이 아키텍처를 결정합니다.

- **EKS Quick Launch 미사용(2026년 3월 1일 중단)**: AWS는 2026년 3월 1일 EKS Helm 차트 제품에 대한 Quick Launch를 중단했습니다. 따라서 EKS 배포 안내에서는 운영자가 표준 `helm install`(`oci://ghcr.io/mailwoman/charts/mailwoman`) 또는 [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm)의 Terraform EKS 모듈을 사용하도록 안내합니다.
- **90일 BYOL 유료 동반 리스팅 의무 회피**: AWS Marketplace는 BYOL 전용 리스팅이 출시 후 90일 이내에 유료 Marketplace 동반 리스팅을 게시하도록 요구합니다. 공개 컨테이너 오퍼를 **무료 AGPL-3.0-only** 제품으로 게시하면 유료 미터링 인프라를 조기에 강제 도입하지 않고도 AWS Marketplace 리스팅 정책을 무기한 충족할 수 있습니다. AGPL-3.0-only 이외의 상용 조건이 필요한 조직은 Sister Software와 상용 계약을 체결하고 AWS Secrets Manager 또는 Kubernetes `Secret`을 통해 오프라인 Ed25519 `mwl1` `MAILWOMAN_LICENSE_KEY`를 주입합니다.

### 무료 리스팅에서 지원하는 배포 경로

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — `X86_64` 및 `ARM64` Graviton, `ReadonlyRootFilesystem: true`, `/tmp` 임시 볼륨, 파싱 전용 기본값, 선택적 읽기 전용 EFS `/data`, 선택적 Secrets Manager `MAILWOMAN_LICENSE_KEY`를 지원합니다.
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — Terraform 및 AWS Service Catalog `TERRAFORM_OPEN_SOURCE` 포트폴리오를 위해 보안 강화 CloudFormation 아키텍처를 그대로 반영합니다.
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — 선택적 EFS CSI `/data` 읽기 전용 PVC 및 External Secrets Operator IRSA와 함께 `oci://ghcr.io/mailwoman/charts/mailwoman`을 설치합니다.

## 2. AWS Service Catalog("Copy to Service Catalog" 및 Private Marketplace)

AWS Control Tower 또는 AWS Organizations를 사용하는 엔터프라이즈 플랫폼 팀은 퍼블릭 인터넷 노출 없이 사내에 Mailwoman을 배포할 수 있습니다.

1. **Copy to Service Catalog**: AWS Marketplace(또는 이 저장소에서 직접) [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml)을 `CLOUD_FORMATION_TEMPLATE` 제품으로 가져오거나 [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate)를 `TERRAFORM_OPEN_SOURCE` 제품으로 패키징하여 내부 AWS Service Catalog 포트폴리오에 등록합니다.
2. **Private Marketplace 거버넌스**: AWS Private Marketplace를 통해 계정 조달을 승인된 버전으로 제한하고, Service Catalog Template Constraints로 `ImageUri`를 조직이 제어하는 Amazon ECR 다이제스트 URI(또는 AWS Marketplace ECR 다이제스트)에 고정합니다.
3. **아웃바운드 제로 배포**: Service Catalog 제품을 프라이빗 VPC 엔드포인트(`ecr.api`, `ecr.dkr`, `s3`, `logs`, 선택적 `secretsmanager`) 및 내부 ALB(`AlbScheme: internal`)와 결합합니다. Mailwoman은 오프라인 `mwl1` 키를 프로세스 내에서 검증하며 아웃바운드 네트워크 연결을 전혀 수행하지 않습니다.

## 3. Phase 5c: 수요 기반 유료 프라이빗 오퍼 아키텍처

유료 클라우드 마켓플레이스 프라이빗 오퍼는 선제적으로 구축하지 않고 구체적인 고객 조달 수요가 발생할 때만 진행하며, 클라우드 약정 경제성에 따라 엄격한 우선순위를 따릅니다.

1. **AWS Marketplace Private Offers (AWS EDP — 3% 리스팅 수수료)**: 엔터프라이즈 구매자가 다년 고정 요금 Annual Contract Private Offer를 통해 기존 AWS Enterprise Discount Program (EDP) 약정을 소진하고자 할 때 최우선 순위로 추진합니다.
2. **Google Cloud Marketplace Private Offers**: GCP 약정 지출 구매자를 위한 2순위로, [`../gcp-marketplace`](../gcp-marketplace)의 GKE 청사진을 확장합니다.
3. **Azure Marketplace Private Offers (MACC \$100K 관문)**: Microsoft Azure Consumption Commitment (MACC) 차감에 필요한 Microsoft의 최근 12개월 Marketplace 청구 매출 \$100,000 기준(또는 IP Co-sell 자격)을 충족한 이후에만 시작합니다.

### 주권형 에어갭 `mwl1` 이미지와의 엄격한 격리

클라우드 네이티브 라이선스 권한 검사(예: `aws-marketplace:ResolveCustomer` 또는 AWS License Manager 연동)가 필요한 향후 유료 AWS/GCP/Azure Marketplace 오퍼는 **반드시** 별도의 컨테이너 저장소 또는 래퍼 아티팩트로 제공되어야 하며 핵심 `ghcr.io/sister-software/mailwoman` 이미지에 병합되어서는 안 됩니다.

- 핵심 `ghcr.io/sister-software/mailwoman` 이미지는 영구적으로 주권형으로 유지됩니다. 클라우드 미터링 SDK 제로, 라이선스 외부 통신 제로, 순수 오프라인 Ed25519 `mwl1` 검증만 수행합니다.
- AWS/GCP/Azure의 고정 요금 프라이빗 오퍼는 표준 연간 계약으로 상용 거래를 진행하면서도 동일한 오프라인 `mwl1` 토큰을 대역 외(out-of-band)로 전달할 수 있습니다(마켓플레이스 등급에서 런타임 미터링을 의무화하는 경우에 한해 엄격히 분리된 권한 검사 빌드를 통해 제공).

## 이미지 승격 워크플로

[`ecr-promote.yml`](./ecr-promote.yml)은 레이어를 다시 빌드하지 않고 `ghcr.io/sister-software/mailwoman`의 불변 다이제스트를 AWS Marketplace ECR로 복사하는 바로 활용 가능한 GitHub Actions 워크플로 템플릿(OIDC 및 SHA 고정 액션 사용)을 제공합니다. 승격된 다이제스트를 AWS Marketplace Management Portal에 제출하는 과정은 운영자의 명시적인 승인 단계로 유지됩니다.
