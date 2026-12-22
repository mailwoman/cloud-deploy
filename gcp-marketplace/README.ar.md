<p align="center">
  <a href="./README.md"><img src="https://mailwoman.post/img/badges/lang-en-inactive.svg" alt="English"></a>
  <a href="./README.de.md"><img src="https://mailwoman.post/img/badges/lang-de-inactive.svg" alt="Deutsch"></a>
  <a href="./README.es.md"><img src="https://mailwoman.post/img/badges/lang-es-inactive.svg" alt="Español"></a>
  <a href="./README.fr.md"><img src="https://mailwoman.post/img/badges/lang-fr-inactive.svg" alt="Français"></a>
  <a href="./README.it.md"><img src="https://mailwoman.post/img/badges/lang-it-inactive.svg" alt="Italiano"></a>
  <a href="./README.pt-BR.md"><img src="https://mailwoman.post/img/badges/lang-pt-BR-inactive.svg" alt="Português (Brasil)"></a>
  <a href="./README.ar.md"><img src="https://mailwoman.post/img/badges/lang-ar-active.svg" alt="العربية"></a>
  <a href="./README.zh-Hans.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hans-inactive.svg" alt="简体中文"></a>
  <a href="./README.zh-Hant.md"><img src="https://mailwoman.post/img/badges/lang-zh-Hant-inactive.svg" alt="繁體中文"></a>
  <a href="./README.ja.md"><img src="https://mailwoman.post/img/badges/lang-ja-inactive.svg" alt="日本語"></a>
  <a href="./README.ko.md"><img src="https://mailwoman.post/img/badges/lang-ko-inactive.svg" alt="한국어"></a>
</p>

<div dir="rtl">

# مخطط الحزم لـ Google Cloud Marketplace (GKE BYOL)

يحزم Mailwoman لـ Google Cloud Marketplace Kubernetes Applications (GKE) ضمن عرض **BYOL (Bring Your Own License)** باستخدام رموز Ed25519 `mwl1` غير المتصلة بالإنترنت، مع **صفر حزم SDK للقياس** و**صفر حركة مرور شبكية صادرة**.

## البنية المعمارية

- **صورة التطبيق**: `ghcr.io/sister-software/mailwoman:13.1.0-distroless`، مُرقّاة بملخص SHA-256 غير قابل للتعديل إلى مستودع Artifact Registry الخاص بالشريك.
- **صورة النشر (Deployer)**: مبنية من [`deployer/Dockerfile`](./deployer/Dockerfile)، وتضمّن مخطط OCI Helm (`oci://ghcr.io/mailwoman/charts/mailwoman`) و[`schema.yaml`](./schema.yaml).
- **الترخيص**: مجاني بترخيص AGPL-3.0-only افتراضيًا، أو ترخيص تجاري BYOL عبر Kubernetes `Secret` قائم يُشار إليه بواسطة `license.existingSecret`. لا يوجد `ubbagent`، ولا استدعاءات لـ Google Service Control API، ولا أي قياس عن بُعد (telemetry).
- **التخزين**: يعمل بوضع التحليل فقط افتراضيًا (تُرجع `/health` الرمز `200`، وتستخدم `/parse` الأوزان المضمّنة). اضبط `data.enabled=true` و`data.existingClaim` لربط Filestore أو PVC من نوع `ReadOnlyMany` للقراءة فقط في `/data`.

## الخطوة 1: ترقية صورة التطبيق حسب الملخص إلى Artifact Registry

لا تُعد بناء صورة التطبيق أبدًا لـ GCP Marketplace؛ انسخ الملخص متعدد المعماريات أو ملخص `linux/amd64` المتحقّق منه مباشرةً حتى تظل سلسلة provenance الخاصة بـ SBOM وCosign مطابقة للأصل:

```sh
export PARTNER_REGISTRY="us-docker.pkg.dev/<partner-project>/mailwoman-marketplace"
export UPSTREAM_IMAGE="ghcr.io/sister-software/mailwoman:13.1.0-distroless"

# Resolve the immutable digest
DIGEST=$(crane digest --platform linux/amd64 "${UPSTREAM_IMAGE}")

# Copy by digest into Artifact Registry
crane copy "ghcr.io/sister-software/mailwoman@${DIGEST}" \
  "${PARTNER_REGISTRY}/mailwoman:13.1.0-distroless"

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
  --build-arg CHART_VERSION=0.2.0 \
  -f gcp-marketplace/deployer/Dockerfile \
  -t "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  gcp-marketplace

docker push "${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0"
```

## الخطوة 3: التحقق باستخدام `mpdev`

شغّل أداة التحقق الخاصة بـ Google Cloud Marketplace (`mpdev`) على عنقود GKE تجريبي نظيف مثبّت عليه Application CRD:

```sh
# Validate schema.yaml, annotations, and end-to-end deployment lifecycle
mpdev verify \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
  --parameters='{"name":"mailwoman-verify","namespace":"mailwoman-test","replicaCount":1}'
```

لاختبار تثبيت كامل مع سر ترخيص BYOL `mwl1` غير متصل بالإنترنت:

```sh
kubectl create namespace mailwoman-test
kubectl -n mailwoman-test create secret generic mailwoman-license \
  --from-literal=MAILWOMAN_LICENSE_KEY='mwl1.<payload>.<signature>'

mpdev install \
  --deployer="${PARTNER_REGISTRY}/mailwoman/deployer:13.1.0" \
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
