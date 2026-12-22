variable "name_prefix" {
  type        = string
  default     = "mailwoman"
  description = "Prefix applied to ECS, IAM, ALB, Security Group, and CloudWatch Log Group resources."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,28}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 2 to 30 lowercase alphanumeric characters or hyphens."
  }
}

variable "image_uri" {
  type        = string
  default     = "ghcr.io/sister-software/mailwoman:13.1.0-distroless"
  description = "Container image URI. Override with a digest-pinned Amazon ECR or AWS Marketplace ECR image URI for private or air-gapped deployments."
}

variable "cpu_architecture" {
  type        = string
  default     = "X86_64"
  description = "Fargate CPU architecture: X86_64 (default linux/amd64 image) or ARM64 (AWS Graviton with an arm64 image manifest)."

  validation {
    condition     = contains(["X86_64", "ARM64"], var.cpu_architecture)
    error_message = "cpu_architecture must be X86_64 or ARM64."
  }
}

variable "cpu" {
  type        = number
  default     = 1024
  description = "Fargate task CPU units (512, 1024, 2048, or 4096)."

  validation {
    condition     = contains([512, 1024, 2048, 4096], var.cpu)
    error_message = "cpu must be one of 512, 1024, 2048, or 4096."
  }
}

variable "memory" {
  type        = number
  default     = 2048
  description = "Fargate task memory in MiB (must form a valid Fargate CPU/memory combination)."

  validation {
    condition     = var.memory >= 1024 && var.memory <= 30720 && var.memory % 1024 == 0
    error_message = "memory must be a multiple of 1024 MiB between 1024 and 30720."
  }
}

variable "desired_count" {
  type        = number
  default     = 2
  description = "Number of Mailwoman ECS Fargate tasks to run."

  validation {
    condition     = var.desired_count >= 1 && var.desired_count <= 50
    error_message = "desired_count must be between 1 and 50."
  }
}

variable "batch_max" {
  type        = number
  default     = 1000
  description = "Maximum number of addresses accepted per /parse/batch or /batch request."

  validation {
    condition     = var.batch_max >= 1 && var.batch_max <= 10000
    error_message = "batch_max must be between 1 and 10000."
  }
}

variable "vpc_id" {
  type        = string
  description = "Target VPC ID for the ALB and ECS tasks."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnet IDs (at least two AZs) where ECS Fargate tasks run."

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "Provide at least two private subnet IDs across Availability Zones."
  }
}

variable "alb_subnet_ids" {
  type        = list(string)
  description = "Subnet IDs (at least two AZs) for the Application Load Balancer."

  validation {
    condition     = length(var.alb_subnet_ids) >= 2
    error_message = "Provide at least two ALB subnet IDs across Availability Zones."
  }
}

variable "alb_internal" {
  type        = bool
  default     = true
  description = "Deploy an internal VPC-private Application Load Balancer (recommended for sovereign address processing)."
}

variable "allowed_ingress_cidrs" {
  type        = list(string)
  default     = ["10.0.0.0/8"]
  description = "IPv4 CIDR blocks allowed to connect to the ALB listener."
}

variable "alb_certificate_arn" {
  type        = string
  default     = null
  description = "Optional ACM certificate ARN to enable TLS 1.3 HTTPS on port 443. When null, the ALB listens on HTTP port 80."
}

variable "assign_public_ip" {
  type        = bool
  default     = false
  description = "Assign public IP addresses to Fargate tasks. Keep false in private subnets with VPC endpoints or NAT."
}

variable "existing_cluster_arn" {
  type        = string
  default     = null
  description = "Optional existing ECS cluster ARN. Leave null to create a dedicated cluster with Container Insights enabled."
}

variable "efs_file_system_id" {
  type        = string
  default     = null
  description = "Optional Amazon EFS file system ID mounted read-only at /data for geocoding. Leave null for parse-only mode."
}

variable "efs_access_point_id" {
  type        = string
  default     = null
  description = "Optional Amazon EFS access point ID for IAM-authorized read-only mounting when efs_file_system_id is set."
}

variable "candidate_db_path" {
  type        = string
  default     = "/data/wof/candidate.db"
  description = "Container path for MAILWOMAN_CANDIDATE_DB when efs_file_system_id is set."
}

variable "license_key_secret_arn" {
  type        = string
  default     = null
  description = "Optional AWS Secrets Manager ARN containing an offline mwl1 Ed25519 MAILWOMAN_LICENSE_KEY token. Leave null for AGPL-3.0-only deployments."
}

variable "license_key_kms_key_arn" {
  type        = string
  default     = null
  description = "Optional customer-managed KMS key ARN used to encrypt license_key_secret_arn."
}

variable "log_retention_in_days" {
  type        = number
  default     = 30
  description = "CloudWatch Logs retention period in days."
}

variable "log_group_kms_key_arn" {
  type        = string
  default     = null
  description = "Optional KMS key ARN to encrypt the CloudWatch Log Group."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to all created resources."
}
