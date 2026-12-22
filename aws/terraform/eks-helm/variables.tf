variable "release_name" {
  type        = string
  default     = "mailwoman"
  description = "Helm release name."
}

variable "namespace" {
  type        = string
  default     = "mailwoman"
  description = "Kubernetes namespace for the Mailwoman release and optional EFS PVC."
}

variable "create_namespace" {
  type        = bool
  default     = true
  description = "Create the target Kubernetes namespace if it does not already exist."
}

variable "chart_repository" {
  type        = string
  default     = "oci://ghcr.io/mailwoman/charts"
  description = "OCI registry prefix hosting the Mailwoman Helm chart. Override with an Amazon ECR OCI URI for air-gapped EKS clusters."
}

variable "chart_name" {
  type        = string
  default     = "mailwoman"
  description = "Helm chart name under chart_repository."
}

variable "chart_version" {
  type        = string
  default     = "0.2.0"
  description = "Mailwoman Helm chart version to install."
}

variable "image_repository" {
  type        = string
  default     = "ghcr.io/sister-software/mailwoman"
  description = "Container image repository override (for example an Amazon ECR or AWS Marketplace ECR repository)."
}

variable "image_tag" {
  type        = string
  default     = "13.1.0-distroless"
  description = "Container image tag override."
}

variable "image_digest" {
  type        = string
  default     = null
  description = "Optional sha256 digest (for example sha256:...) to pin the container image immutably."
}

variable "replica_count" {
  type        = number
  default     = 2
  description = "Number of Mailwoman pods to schedule."

  validation {
    condition     = var.replica_count >= 1
    error_message = "replica_count must be at least 1."
  }
}

variable "batch_max" {
  type        = number
  default     = 1000
  description = "Maximum number of addresses accepted per /parse/batch or /batch request."
}

variable "service_type" {
  type        = string
  default     = "ClusterIP"
  description = "Kubernetes Service type (ClusterIP, NodePort, or LoadBalancer)."

  validation {
    condition     = contains(["ClusterIP", "NodePort", "LoadBalancer"], var.service_type)
    error_message = "service_type must be ClusterIP, NodePort, or LoadBalancer."
  }
}

variable "efs_file_system_id" {
  type        = string
  default     = null
  description = "Optional Amazon EFS file system ID mounted read-only at /data via the AWS EFS CSI driver. Leave null for parse-only mode."
}

variable "efs_access_point_id" {
  type        = string
  default     = null
  description = "Optional Amazon EFS access point ID paired with efs_file_system_id."
}

variable "efs_storage_class_name" {
  type        = string
  default     = "efs-sc"
  description = "Kubernetes StorageClass name registered for the AWS EFS CSI driver."
}

variable "efs_storage_capacity" {
  type        = string
  default     = "20Gi"
  description = "Nominal PersistentVolume / PersistentVolumeClaim capacity for the static EFS CSI volume (EFS ignores quota size)."
}

variable "candidate_db_path" {
  type        = string
  default     = "/data/wof/candidate.db"
  description = "Container path for MAILWOMAN_CANDIDATE_DB when an EFS gazetteer PVC is attached."
}

variable "license_key_k8s_secret_name" {
  type        = string
  default     = null
  description = "Optional Kubernetes Secret name containing an offline mwl1 MAILWOMAN_LICENSE_KEY token (managed manually or synced by External Secrets Operator)."
}

variable "license_key_k8s_secret_key" {
  type        = string
  default     = "MAILWOMAN_LICENSE_KEY"
  description = "Key inside license_key_k8s_secret_name holding the mwl1 token."
}

variable "license_key_secret_arn" {
  type        = string
  default     = null
  description = "Optional AWS Secrets Manager ARN holding the mwl1 token. When paired with eks_oidc_provider_arn and eks_oidc_provider_url, creates a least-privilege IRSA role for External Secrets Operator."
}

variable "license_key_kms_key_arn" {
  type        = string
  default     = null
  description = "Optional customer-managed KMS key ARN used to encrypt license_key_secret_arn."
}

variable "eks_oidc_provider_arn" {
  type        = string
  default     = null
  description = "EKS cluster IAM OIDC provider ARN used to trust the External Secrets Operator ServiceAccount."
}

variable "eks_oidc_provider_url" {
  type        = string
  default     = null
  description = "EKS cluster IAM OIDC provider URL without https:// prefix (for example oidc.eks.us-east-1.amazonaws.com/id/EXAMPLED539D4633E53DE1B716D3041E)."
}

variable "external_secrets_service_account_name" {
  type        = string
  default     = "mailwoman-external-secrets"
  description = "Kubernetes ServiceAccount name bound to the External Secrets IRSA role."
}

variable "extra_values" {
  type        = list(string)
  default     = []
  description = "Additional raw YAML Helm values documents merged after module defaults."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags applied to AWS IAM resources created by this module."
}
