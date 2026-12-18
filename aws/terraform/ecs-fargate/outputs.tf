output "load_balancer_dns_name" {
  description = "DNS name of the Mailwoman Application Load Balancer."
  value       = aws_lb.this.dns_name
}

output "service_endpoint_url" {
  description = "Base URL of the Mailwoman HTTP and OGC API."
  value       = "${local.endpoint_scheme}://${aws_lb.this.dns_name}"
}

output "health_check_url" {
  description = "Health endpoint URL (/health)."
  value       = "${local.endpoint_scheme}://${aws_lb.this.dns_name}/health"
}

output "cluster_arn" {
  description = "ARN of the ECS cluster running Mailwoman."
  value       = local.cluster_arn
}

output "service_arn" {
  description = "ARN of the ECS Fargate service."
  value       = aws_ecs_service.this.id
}

output "task_definition_arn" {
  description = "ARN of the registered ECS task definition."
  value       = aws_ecs_task_definition.this.arn
}

output "task_security_group_id" {
  description = "Security group ID attached to Mailwoman Fargate tasks (permit inbound TCP 2049 on EFS mount targets from this SG)."
  value       = aws_security_group.task.id
}

output "task_role_arn" {
  description = "IAM role ARN assumed by Mailwoman containers at runtime."
  value       = aws_iam_role.task.arn
}

output "log_group_name" {
  description = "CloudWatch Logs group receiving Mailwoman container logs."
  value       = aws_cloudwatch_log_group.this.name
}

output "runtime_mode" {
  description = "Active deployment mode: parse-only (zero external gazetteer) or gazetteer-efs."
  value       = local.use_efs ? "gazetteer-efs" : "parse-only"
}
