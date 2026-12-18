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

# مخطط الحزم لـ Azure Marketplace (AKS BYOL)

يحزم Mailwoman كتطبيق Kubernetes لـ Azure Marketplace (امتداد عنقود AKS) باستخدام حزمة CNAB (`cpa buildbundle`)، وقالب نشر ARM ([`mainTemplate.json`](./mainTemplate.json))، ومعالج بوابة Azure ([`createUIDefinition.json`](./createUIDefinition.json)).

## نموذج الترخيص والسيادة

- **BYOL بمفاتيح Ed25519 `mwl1` غير متصلة بالإنترنت**: تشير عمليات النشر التجارية إلى Kubernetes `Secret` قائم (أو Secret متزامن عبر Azure Key Vault Provider for Secrets Store CSI Driver) يحتوي على `MAILWOMAN_LICENSE_KEY`. لا تظهر الرموز الخام أبدًا في معلمات قالب ARM أو في Azure Activity Logs.
- **صفر حزم SDK للقياس**: نظرًا لأن هذا العرض بنموذج BYOL (ومجاني بموجب AGPL-3.0-only عند عدم الإشارة إلى أي Secret للترخيص)، فإن صورة الحاوية لا تتضمن أي استدعاءات لـ Azure Marketplace Metering Service SDK ولا تتطلب أي خروج إلى الإنترنت.
- **وضع التحليل فقط افتراضيًا**: يعمل بسلاسة عند ضبط `enableGazetteerPvc: false` (تُرجع `/health` الرمز `200`، وتخدم `/parse` الأوزان المضمّنة). فعّل PVC `/data` الاختياري للقراءة فقط (`Azure Files` NFS أو وحدة تخزين `ReadOnlyMany`) لتفعيل `/geocode` و`/batch`.

## الخطوة 1: تجهيز العناصر المتحقّق منها في Azure Container Registry (ACR)

استورد صورة الحاوية الأصلية بملخص غير قابل للتعديل إلى سجل ACR الخاص بـ Partner Center دون إعادة بنائها، واسحب أرشيف مخطط OCI Helm المطابق:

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

## الخطوة 2: بوابة الثغرات الأمنية في Microsoft Defender for Containers (CVSS >= 7.0)

يرفض اعتماد Azure Marketplace Partner Center صور الحاويات التي تحتوي على ثغرات High أو Critical غير محلولة (`CVSS >= 7.0`). تحقّق من الملخص المجهّز في ACR قبل بناء حزمة CNAB:

1. تأكد من تفعيل **Microsoft Defender for Containers** في الاشتراك الذي يستضيف `${ACR_NAME}`.
2. استعلم عبر Defender / Azure Resource Graph عن النتائج الخاصة بـ `mailwoman/mailwoman@${DIGEST}`:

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

3. استكمل الفحص بأمر محلي `trivy image --severity HIGH,CRITICAL --exit-code 1` على الملخص نفسه. أوقف الترقية إذا وُجد أي اكتشاف قابل للإصلاح بتقييم `CVSS >= 7.0`.

## الخطوة 3: بناء حزمة CNAB والتحقق منها باستخدام `cpa`

استخدم أداة سطر الأوامر Container Packaging App (`cpa`) من Microsoft (`mcr.microsoft.com/container-package-app:latest`):

```sh
az acr login --name "${ACR_NAME}"

# Validate manifest.yaml, mainTemplate.json, createUIDefinition.json, and Helm chart
cpa verify \
  --directory azure-marketplace

# Build and push the CNAB bundle to ACR
cpa buildbundle \
  --directory azure-marketplace
```

## الخطوة 4: اختبار التحقق من قالب ARM والإرسال إلى Partner Center (بوابة المشغّل)

تحقّق من صحة قالب ARM مقابل مجموعة موارد AKS تجريبية قبل الرفع إلى Partner Center:

```sh
az deployment group validate \
  --resource-group "<test-aks-rg>" \
  --template-file azure-marketplace/mainTemplate.json \
  --parameters clusterName="<test-aks-cluster>" releaseNamespace="mailwoman-test"
```

يُعدّ الإرسال إلى Azure Partner Center (`Technical Configuration -> CNAB bundle reference -> Review and Publish`) بوابة تعتمد على موافقة المشغّل ولا تجري أتمتتها عمدًا في CI.

</div>
