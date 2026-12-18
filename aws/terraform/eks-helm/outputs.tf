output "helm_release_name" {
  description = "Name of the installed Mailwoman Helm release."
  value       = helm_release.mailwoman.name
}

output "namespace" {
  description = "Kubernetes namespace hosting Mailwoman."
  value       = helm_release.mailwoman.namespace
}

output "chart_version" {
  description = "Deployed Mailwoman Helm chart version."
  value       = helm_release.mailwoman.version
}

output "gazetteer_pvc_name" {
  description = "Name of the read-only EFS gazetteer PersistentVolumeClaim, or null in parse-only mode."
  value       = local.use_efs ? kubernetes_persistent_volume_claim_v1.gazetteer[0].metadata[0].name : null
}

output "external_secrets_role_arn" {
  description = "IAM role ARN created for External Secrets Operator IRSA, or null when not provisioned."
  value       = local.create_eso_irsa ? aws_iam_role.external_secrets[0].arn : null
}

output "external_secrets_secret_store_yaml" {
  description = "Ready-to-apply External Secrets Operator SecretStore YAML bound to the provisioned IRSA ServiceAccount."
  value       = local.external_secret_manifest
}

output "runtime_mode" {
  description = "Active deployment mode: parse-only (zero external gazetteer) or gazetteer-efs."
  value       = local.use_efs ? "gazetteer-efs" : "parse-only"
}
