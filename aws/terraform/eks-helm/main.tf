data "aws_region" "current" {}

locals {
  use_efs      = var.efs_file_system_id != null && var.efs_file_system_id != ""
  use_efs_ap   = local.use_efs && var.efs_access_point_id != null && var.efs_access_point_id != ""
  efs_handle   = local.use_efs_ap ? "${var.efs_file_system_id}::${var.efs_access_point_id}" : var.efs_file_system_id
  efs_pvc_name = "${var.release_name}-gazetteer-ro"
  efs_pv_name  = "${var.namespace}-${var.release_name}-gazetteer-ro"

  create_eso_irsa = (
    var.license_key_secret_arn != null && var.license_key_secret_arn != "" &&
    var.eks_oidc_provider_arn != null && var.eks_oidc_provider_arn != "" &&
    var.eks_oidc_provider_url != null && var.eks_oidc_provider_url != ""
  )
  has_license_kms      = local.create_eso_irsa && var.license_key_kms_key_arn != null && var.license_key_kms_key_arn != ""
  resolved_secret_name = var.license_key_k8s_secret_name != null && var.license_key_k8s_secret_name != "" ? var.license_key_k8s_secret_name : (local.create_eso_irsa ? "${var.release_name}-license" : null)

  common_tags = merge(
    {
      "app.kubernetes.io/name"    = "mailwoman"
      "app.kubernetes.io/part-of" = "mailwoman"
      "ManagedBy"                 = "terraform"
    },
    var.tags
  )

  helm_values = {
    replicaCount = var.replica_count

    image = merge(
      {
        repository = var.image_repository
        tag        = var.image_tag
        pullPolicy = "IfNotPresent"
      },
      var.image_digest != null && var.image_digest != "" ? { digest = var.image_digest } : {}
    )

    service = {
      type = var.service_type
      port = 9895
    }

    podSecurityContext = {
      runAsNonRoot = true
      runAsUser    = 1000
      runAsGroup   = 1000
      fsGroup      = 1000
      seccompProfile = {
        type = "RuntimeDefault"
      }
    }

    securityContext = {
      allowPrivilegeEscalation = false
      readOnlyRootFilesystem   = true
      capabilities = {
        drop = ["ALL"]
      }
    }

    env = merge(
      {
        NODE_ENV            = "production"
        MAILWOMAN_DATA_ROOT = "/data"
        MAILWOMAN_BATCH_MAX = tostring(var.batch_max)
      },
      local.use_efs ? {
        MAILWOMAN_CANDIDATE_DB = var.candidate_db_path
      } : {}
    )

    gazetteer = {
      enabled       = local.use_efs
      existingClaim = local.use_efs ? kubernetes_persistent_volume_claim_v1.gazetteer[0].metadata[0].name : ""
      mountPath     = "/data"
      readOnly      = true
    }

    license = local.resolved_secret_name != null ? {
      existingSecret = local.resolved_secret_name
      secretKey      = var.license_key_k8s_secret_key
    } : {}
  }

  external_secret_manifest = local.create_eso_irsa ? yamlencode({
    apiVersion = "external-secrets.io/v1beta1"
    kind       = "SecretStore"
    metadata = {
      name      = "${var.release_name}-aws-secretsmanager"
      namespace = var.namespace
    }
    spec = {
      provider = {
        aws = {
          service = "SecretsManager"
          region  = data.aws_region.current.region
          auth = {
            jwt = {
              serviceAccountRef = {
                name = var.external_secrets_service_account_name
              }
            }
          }
        }
      }
    }
  }) : null
}

resource "kubernetes_namespace_v1" "this" {
  count = var.create_namespace ? 1 : 0

  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/part-of"          = "mailwoman"
      "pod-security.kubernetes.io/enforce" = "restricted"
    }
  }
}

resource "kubernetes_persistent_volume_v1" "gazetteer" {
  count = local.use_efs ? 1 : 0

  metadata {
    name = local.efs_pv_name
    labels = {
      "app.kubernetes.io/name"      = "mailwoman"
      "app.kubernetes.io/component" = "gazetteer"
    }
  }

  spec {
    capacity = {
      storage = var.efs_storage_capacity
    }

    volume_mode                      = "Filesystem"
    access_modes                     = ["ReadOnlyMany"]
    persistent_volume_reclaim_policy = "Retain"
    storage_class_name               = var.efs_storage_class_name

    persistent_volume_source {
      csi {
        driver        = "efs.csi.aws.com"
        volume_handle = local.efs_handle
        read_only     = true
      }
    }
  }
}

resource "kubernetes_persistent_volume_claim_v1" "gazetteer" {
  count = local.use_efs ? 1 : 0

  metadata {
    name      = local.efs_pvc_name
    namespace = var.namespace
    labels = {
      "app.kubernetes.io/name"      = "mailwoman"
      "app.kubernetes.io/component" = "gazetteer"
    }
  }

  spec {
    access_modes       = ["ReadOnlyMany"]
    storage_class_name = var.efs_storage_class_name
    volume_name        = kubernetes_persistent_volume_v1.gazetteer[0].metadata[0].name

    resources {
      requests = {
        storage = var.efs_storage_capacity
      }
    }
  }

  depends_on = [kubernetes_namespace_v1.this]
}

data "aws_iam_policy_document" "external_secrets_assume" {
  count = local.create_eso_irsa ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.eks_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.eks_oidc_provider_url}:sub"
      values   = ["system:serviceaccount:${var.namespace}:${var.external_secrets_service_account_name}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.eks_oidc_provider_url}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "external_secrets" {
  count = local.create_eso_irsa ? 1 : 0

  name_prefix        = "${var.release_name}-eso-"
  assume_role_policy = data.aws_iam_policy_document.external_secrets_assume[0].json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "external_secrets_read" {
  count = local.create_eso_irsa ? 1 : 0

  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.license_key_secret_arn]
  }

  dynamic "statement" {
    for_each = local.has_license_kms ? [1] : []
    content {
      effect    = "Allow"
      actions   = ["kms:Decrypt"]
      resources = [var.license_key_kms_key_arn]
    }
  }
}

resource "aws_iam_role_policy" "external_secrets_read" {
  count = local.create_eso_irsa ? 1 : 0

  name   = "mailwoman-license-secret-read"
  role   = aws_iam_role.external_secrets[0].id
  policy = data.aws_iam_policy_document.external_secrets_read[0].json
}

resource "kubernetes_service_account_v1" "external_secrets" {
  count = local.create_eso_irsa ? 1 : 0

  metadata {
    name      = var.external_secrets_service_account_name
    namespace = var.namespace
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.external_secrets[0].arn
    }
  }

  depends_on = [kubernetes_namespace_v1.this]
}

resource "helm_release" "mailwoman" {
  name             = var.release_name
  repository       = var.chart_repository
  chart            = var.chart_name
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 300

  values = concat(
    [yamlencode(local.helm_values)],
    var.extra_values
  )

  depends_on = [
    kubernetes_namespace_v1.this,
    kubernetes_persistent_volume_claim_v1.gazetteer
  ]
}
