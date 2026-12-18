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

# دليل الحزم لـ AWS Marketplace وAWS Service Catalog

يحدّد استراتيجية توزيع Mailwoman عبر AWS Marketplace وAWS Service Catalog والعروض الخاصة المؤسسية المستقبلية القائمة على الطلب، مع إبقاء صورة الحاوية السيادية غير المتصلة بالإنترنت `mwl1` خالية من حزم SDK للقياس ومن التبعيات الشبكية الصادرة.

## 1. عرض حاوية AGPL مجاني لـ EKS وECS

يوزّع منتج الحاوية الأساسي في AWS Marketplace الصورة الرسمية `ghcr.io/sister-software/mailwoman` (التي تُرقّى بملخص غير قابل للتعديل إلى AWS Marketplace ECR عبر [`ecr-promote.yml`](./ecr-promote.yml)) بموجب **AGPL-3.0-only** كعرض حاوية **مجاني** يستهدف كلاً من Amazon ECS Fargate وAmazon EKS.

تحكم هذه البنية قاعدتان من قواعد منصة AWS Marketplace:

- **عدم وجود EKS Quick Launch (أُوقف في 1 مارس 2026)**: أوقفت AWS خدمة Quick Launch لمنتجات مخططات EKS Helm في 1 مارس 2026. لذلك توجّه تعليمات النشر على EKS المشغّلين إلى الأمر القياسي `helm install` (`oci://ghcr.io/mailwoman/charts/mailwoman`) أو إلى وحدة Terraform الخاصة بـ EKS في [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm).
- **تجنّب إلزامية العرض المدفوع المرافق لـ BYOL خلال 90 يومًا**: يتطلب AWS Marketplace من العروض المقتصرة على BYOL نشر عرض Marketplace مدفوع مرافق خلال 90 يومًا من الإطلاق. نشر عرض الحاوية العام كمنتج **مجاني بترخيص AGPL-3.0-only** يستوفي سياسة الإدراج في AWS Marketplace إلى أجل غير مسمى دون فرض بناء بنية قياس مدفوعة قبل أوانها. تُبرم المؤسسات التي تحتاج إلى شروط تجارية خارج AGPL-3.0-only اتفاقية تجارية مع Sister Software وتحقن مفتاح `MAILWOMAN_LICENSE_KEY` من نوع Ed25519 `mwl1` غير متصل بالإنترنت عبر AWS Secrets Manager أو Kubernetes `Secret`.

### مسارات النشر المدعومة للعرض المجاني

- **Amazon ECS Fargate (CloudFormation)**: [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) — يدعم `X86_64` و`ARM64` Graviton، و`ReadonlyRootFilesystem: true`، ووحدة التخزين المؤقتة `/tmp`، ووضع التحليل فقط افتراضيًا، وEFS `/data` اختياري للقراءة فقط، و`MAILWOMAN_LICENSE_KEY` اختياري من Secrets Manager.
- **Amazon ECS Fargate (Terraform)**: [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) — يطابق بنية CloudFormation المعززة لـ Terraform ومحافظ `TERRAFORM_OPEN_SOURCE` في AWS Service Catalog.
- **Amazon EKS (Terraform + OCI Helm)**: [`../aws/terraform/eks-helm`](../aws/terraform/eks-helm) — يثبّت `oci://ghcr.io/mailwoman/charts/mailwoman` مع PVC اختياري للقراءة فقط على `/data` عبر EFS CSI وIRSA لـ External Secrets Operator.

## 2. AWS Service Catalog ("Copy to Service Catalog" وPrivate Marketplace)

يمكن لفرق المنصات المؤسسية التي تستخدم AWS Control Tower أو AWS Organizations توزيع Mailwoman داخليًا دون أي انكشاف على الإنترنت العام:

1. **Copy to Service Catalog**: من AWS Marketplace (أو مباشرةً من هذا المستودع)، استورد [`../aws/cloudformation/mailwoman-ecs-fargate.yaml`](../aws/cloudformation/mailwoman-ecs-fargate.yaml) كمنتج `CLOUD_FORMATION_TEMPLATE` أو احزم [`../aws/terraform/ecs-fargate`](../aws/terraform/ecs-fargate) كمنتج `TERRAFORM_OPEN_SOURCE` داخل محفظة AWS Service Catalog داخلية.
2. **حوكمة Private Marketplace**: قصر مشتريات الحسابات على الإصدارات المعتمدة عبر AWS Private Marketplace، مع تثبيت `ImageUri` على معرّف ملخص Amazon ECR تتحكم به المؤسسة (أو ملخص AWS Marketplace ECR) عبر قيود قوالب Service Catalog (Template Constraints).
3. **نشر دون حركة مرور صادرة**: اجمع منتج Service Catalog مع نقاط نهاية VPC خاصة (`ecr.api` و`ecr.dkr` و`s3` و`logs` و`secretsmanager` اختياريًا) وموازن أحمال ALB داخلي (`AlbScheme: internal`). يتحقق Mailwoman من مفاتيح `mwl1` غير المتصلة بالإنترنت داخل العملية نفسها ولا يجري أي اتصالات شبكية صادرة.

## 3. المرحلة 5c: بنية العروض الخاصة المدفوعة القائمة على الطلب

تُفعّل العروض الخاصة المدفوعة في الأسواق السحابية بناءً على طلب شراء فعلي من العملاء بدلاً من بنائها على نحو استباقي، وتتبع اقتصاديات الالتزامات السحابية بترتيب صارم:

1. **AWS Marketplace Private Offers (AWS EDP — رسوم إدراج 3%)**: الأولوية الأولى عندما يطلب مشترٍ مؤسسي الاستفادة من التزام قائم ضمن AWS Enterprise Discount Program (EDP) عبر عرض خاص بعقد سنوي متعدد السنوات برسوم ثابتة.
2. **Google Cloud Marketplace Private Offers**: الأولوية الثانية لمشتري الالتزامات المالية على GCP، عبر توسيع مخطط GKE في [`../gcp-marketplace`](../gcp-marketplace).
3. **Azure Marketplace Private Offers (بوابة MACC بقيمة \$100K)**: تُفعّل فقط بعد تجاوز عتبة Microsoft البالغة \$100,000 من المبيعات المفوترة في Marketplace خلال الأشهر الـ 12 السابقة (أو أهلية IP Co-sell) اللازمة لخصم Microsoft Azure Consumption Commitment (MACC).

### عزل صارم عن الصورة السيادية المعزولة عن الشبكة `mwl1`

أي عرض مدفوع مستقبلي في AWS أو GCP أو Azure Marketplace يتطلب فحوصات استحقاق ترخيص أصلية في السحابة (مثل `aws-marketplace:ResolveCustomer` أو التكامل مع AWS License Manager) **يجب** أن يُشحن كمستودع حاوية أو عنصر غلاف منفصل تمامًا، وألا يُدمج أبدًا في الصورة الأساسية `ghcr.io/sister-software/mailwoman`:

- تظل الصورة الأساسية `ghcr.io/sister-software/mailwoman` سيادية على الدوام: صفر حزم SDK للقياس السحابي، وصفر اتصالات خارجية للترخيص، وتحقق Ed25519 `mwl1` غير متصل بالإنترنت بالكامل.
- يمكن تنفيذ العروض الخاصة ذات الرسوم الثابتة على AWS/GCP/Azure تجاريًا بموجب عقد سنوي قياسي مع الاستمرار في تسليم رمز `mwl1` غير المتصل بالإنترنت خارج النطاق (أو عبر بناء منفصل تمامًا للتحقق من الاستحقاق فقط حين يفرض مستوى معين في السوق القياس في وقت التشغيل).

## سير عمل ترقية الصورة

يوفّر [`ecr-promote.yml`](./ecr-promote.yml) قالب سير عمل GitHub Actions جاهزًا للتخصيص (باستخدام OIDC وإجراءات مثبّتة بـ SHA) ينسخ ملخصًا غير قابل للتعديل من `ghcr.io/sister-software/mailwoman` إلى AWS Marketplace ECR دون إعادة بناء الطبقات. ويبقى إرسال الملخص المرقّى في AWS Marketplace Management Portal خطوة موافقة صريحة من المشغّل.

</div>
