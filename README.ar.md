<p align="center">
  <a href="./README.md"><img src="https://img.shields.io/badge/lang-English-334155?style=flat-square" alt="English"></a>
  <a href="./README.de.md"><img src="https://img.shields.io/badge/lang-Deutsch-334155?style=flat-square" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://img.shields.io/badge/lang-Espa%C3%B1ol-334155?style=flat-square" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://img.shields.io/badge/lang-Fran%C3%A7ais-334155?style=flat-square" alt="Français"></a>
  <a href="./README.it.md"><img src="https://img.shields.io/badge/lang-Italiano-334155?style=flat-square" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://img.shields.io/badge/lang-Portugu%C3%AAs%20(BR)-334155?style=flat-square" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://img.shields.io/badge/lang-%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-1d40bc?style=flat-square" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://img.shields.io/badge/lang-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://img.shields.io/badge/lang-%E7%B9%81%E9%AB%94%E4%B8%AD%E6%96%87-334155?style=flat-square" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://img.shields.io/badge/lang-%E6%97%A5%E6%9C%AC%E8%AA%9E-334155?style=flat-square" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://img.shields.io/badge/lang-%ED%95%9C%EA%B5%AD%EC%96%B4-334155?style=flat-square" alt="한국어"></a>
</p>

<div dir="rtl">

# النشر السحابي وحزم الأسواق السحابية لـ Mailwoman

وحدات رسمية للبنية التحتية كشيفرة (Infrastructure-as-Code)، وقوالب AWS Service Catalog، ومخططات حزم BYOL لأسواق AWS وGCP وAzure Cloud Marketplace لنشر حاوية Mailwoman لواجهات HTTP وOGC API (`ghcr.io/sister-software/mailwoman`).

## مبادئ التصميم في وقت التشغيل

يفرض كل عنصر نشر في هذا المستودع الإعدادات الافتراضية المعززة نفسها:

- **وضع التحليل فقط افتراضيًا**: يعمل بسلاسة دون دليل جغرافي خارجي (تُرجع `/health` الرمز `200`، وتخدم `/parse` و`/parse/batch` الأوزان العصبية المضمّنة على المنفذ `9895`؛ بينما تُرجع `/geocode` و`/batch` الرمز `503` حتى يتم إرفاق وحدة تخزين للدليل الجغرافي).
- **حاوية غير قابلة للتعديل دون صلاحيات الجذر (non-root)**: تعمل بمعرّف UID/GID `1000:1000` (`node`)، وتُسقط `ALL` من قدرات Linux، وتُفعّل `readOnlyRootFilesystem: true`، وتربط وحدة تخزين مؤقتة قابلة للكتابة في `/tmp`.
- **دليل جغرافي اختياري للقراءة فقط في `/data`**: يربط Amazon EFS أو Filestore أو PVC من نوع `ReadOnlyMany` للقراءة فقط في `/data` ويضبط `MAILWOMAN_CANDIDATE_DB=/data/wof/candidate.db` فقط عند تفعيل التخزين.
- **ترخيص `mwl1` غير متصل بالإنترنت ودون أي حركة مرور صادرة**: تستخدم التراخيص التجارية رموز Ed25519 `mwl1` غير متصلة بالإنترنت يتم حقنها من AWS Secrets Manager أو Kubernetes `Secret` (`MAILWOMAN_LICENSE_KEY`). لا يوجد SDK للقياس السحابي، ولا اتصال خارجي للتحقق من الترخيص، ولا أي اتصالات شبكية صادرة في وقت التشغيل.

## بنية المستودع

| المسار | المنصة المستهدفة | التنسيق | الغرض |
| --- | --- | --- | --- |
| [`aws/cloudformation/mailwoman-ecs-fargate.yaml`](./aws/cloudformation/mailwoman-ecs-fargate.yaml) | Amazon ECS Fargate / AWS Service Catalog | CloudFormation (`CLOUD_FORMATION_TEMPLATE`) | Fargate معزز (`X86_64` / `ARM64`)، وALB `/health`، وسجلات CloudWatch، وEFS `/data:ro` اختياري، و`MAILWOMAN_LICENSE_KEY` اختياري من Secrets Manager. |
| [`aws/terraform/ecs-fargate/`](./aws/terraform/ecs-fargate) | Amazon ECS Fargate / AWS Service Catalog | Terraform (`TERRAFORM_OPEN_SOURCE`) | وحدة Terraform تطابق حزمة ECS Fargate مع إرشادات النشر عبر نقاط نهاية VPC دون خروج للإنترنت. |
| [`aws/terraform/eks-helm/`](./aws/terraform/eks-helm) | Amazon EKS | Terraform + OCI Helm | تنشر `oci://ghcr.io/mailwoman/charts/mailwoman` مع PVC اختياري للقراءة فقط على `/data` عبر EFS CSI وIRSA لـ External Secrets Operator. |
| [`aws-marketplace/`](./aws-marketplace) | AWS Marketplace وService Catalog | دليل تشغيل + سير عمل ترقية ECR عبر OIDC | بنية عرض مجاني بترخيص AGPL لـ EKS/ECS (مع مراعاة إيقاف EKS Quick Launch في 1 مارس 2026 وقاعدة BYOL لمدة 90 يومًا)، وتكامل Service Catalog، وفصل العروض الخاصة المدفوعة في المرحلة 5c. |
| [`gcp-marketplace/`](./gcp-marketplace) | Google Cloud Marketplace (GKE BYOL) | `schema.yaml` + Dockerfile لنشر Helm | حزم BYOL غير متصلة بالإنترنت (التحقق بـ `mpdev`، وتعليقات `com.googleapis.cloudmarketplace.product.service.name`، والترقية حسب الملخص في Artifact Registry، ودون `ubbagent`). |
| [`azure-marketplace/`](./azure-marketplace) | Azure Marketplace (AKS BYOL) | CNAB `manifest.yaml` + ARM + واجهة البوابة | حزم امتداد عنقود AKS (`cpa buildbundle`، ومرجع ترخيص عبر `Secret`، وPVC اختياري لـ `/data`، وتجهيز في ACR، وبوابة فحص Defender لـ `CVSS >= 7.0`). |

## التحقق (CI)

يتحقق [`.github/workflows/ci.yml`](./.github/workflows/ci.yml) من كل commit وطلب سحب باستخدام إجراءات GitHub Actions مثبّتة بمعرّف SHA:

- **CloudFormation**: تشغيل `cfn-lint` على `aws/cloudformation/mailwoman-ecs-fargate.yaml`.
- **Terraform**: تشغيل `terraform fmt -check -recursive` و`terraform init -backend=false` و`terraform validate` على كل من `aws/terraform/ecs-fargate` و`aws/terraform/eks-helm`.
- **JSON**: التحقق من صياغة `jq` والفحوصات البنيوية لـ ARM / CreateUiDefinition على `azure-marketplace/mainTemplate.json` و`azure-marketplace/createUIDefinition.json`.
- **YAML**: تحليل YAML صارم لكل من `gcp-marketplace/schema.yaml` و`azure-marketplace/manifest.yaml` و`aws/cloudformation/mailwoman-ecs-fargate.yaml` (مع وسوم CloudFormation الجوهرية) و`aws-marketplace/ecr-promote.yml` و`.github/workflows/ci.yml`.

## الترخيص

مرخّص ترخيصًا مزدوجًا بموجب `AGPL-3.0-only OR LicenseRef-Commercial`. راجع [`LICENSE`](./LICENSE) للاطلاع على شروط المصدر المفتوح الكاملة ومعلومات الاتصال للترخيص التجاري (`hello@sister.software`).

</div>
