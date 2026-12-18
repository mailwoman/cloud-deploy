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

# مخطط الحزم لـ Google Cloud Marketplace (GKE BYOL)

يحزم Mailwoman لـ Google Cloud Marketplace Kubernetes Applications (GKE) ضمن عرض **BYOL (Bring Your Own License)** باستخدام رموز Ed25519 `mwl1` غير المتصلة بالإنترنت، مع **صفر حزم SDK للقياس** و**صفر حركة مرور شبكية صادرة**.

## البنية المعمارية

- **صورة التطبيق**: `ghcr.io/sister-software/mailwoman:13.0.0`، مُرقّاة بملخص SHA-256 غير قابل للتعديل إلى مستودع Artifact Registry الخاص بالشريك.
- **صورة النشر (Deployer)**: مبنية من [`deployer/Dockerfile`](./deployer/Dockerfile)، وتضمّن مخطط OCI Helm (`oci://ghcr.io/mailwoman/charts/mailwoman`) و[`schema.yaml`](./schema.yaml).
- **الترخيص**: مجاني بترخيص AGPL-3.0-only افتراضيًا، أو ترخيص تجاري BYOL عبر Kubernetes `Secret` قائم يُشار إليه بواسطة `license.existingSecret`. لا يوجد `ubbagent`، ولا استدعاءات لـ Google Service Control API، ولا أي قياس عن بُعد (telemetry).
- **التخزين**: يعمل بوضع التحليل فقط افتراضيًا (تُرجع `/health` الرمز `200`، وتستخدم `/parse` الأوزان المضمّنة). اضبط `gazetteer.enabled=true` و`gazetteer.existingClaim` لربط Filestore أو PVC من نوع `ReadOnlyMany` للقراءة فقط في `/data`.

## الخطوة 1: ترقية صورة التطبيق حسب الملخص إلى Artifact Registry

لا تُعد بناء صورة التطبيق أبدًا لـ GCP Marketplace؛ انسخ الملخص متعدد المعماريات أو ملخص `linux/amd64` المتحقّق منه مباشرةً حتى تظل سلسلة provenance الخاصة بـ SBOM وCosign مطابقة للأصل:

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

تأكد من عدم وجود أي ثغرات CVE من مستوى Critical/High قابلة للإصلاح في Artifact Analysis قبل المتابعة.

## الخطوة 2: بناء صورة Deployer للسوق ودفعها

```sh
docker build \
  --platform linux/amd64 \
  --build-arg CHART_VERSION=13.0.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0"
```

## الخطوة 3: التحقق باستخدام `mpdev`

شغّل أداة التحقق الخاصة بـ Google Cloud Marketplace (`mpdev`) على عنقود GKE تجريبي نظيف مثبّت عليه Application CRD:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

لاختبار تثبيت كامل مع سر ترخيص BYOL `mwl1` غير متصل بالإنترنت:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.0.0" \
  --parameters='{"name":"mailwoman-byol","namespace":"mailwoman-test","license.existingSecret":"mailwoman-license"}'
```

تحقّق من جاهزية وضع التحليل فقط داخل العنقود:

```sh
kubectl -n mailwoman-test port-forward svc/mailwoman-byol 9895:9895 &
curl -sf http://127.0.0.1:9895/health
curl -sf -X POST http://127.0.0.1:9895/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## الخطوة 4: الإرسال عبر Partner Portal (بوابة المشغّل)

بعد نجاح `mpdev verify` وتأكيد Artifact Analysis نظافة الصور، أرسل مراجع صورتي deployer والتطبيق المثبّتتين بالملخص في Google Cloud Producer Portal. راجع [`manifest-annotations.md`](./manifest-annotations.md) للاطلاع على التعيين الدقيق لتعليق `com.googleapis.cloudmarketplace.product.service.name`.

</div>
