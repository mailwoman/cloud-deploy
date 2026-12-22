data "aws_region" "current" {}
data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  use_efs            = var.efs_file_system_id != null && var.efs_file_system_id != ""
  use_efs_ap         = local.use_efs && var.efs_access_point_id != null && var.efs_access_point_id != ""
  has_license_secret = var.license_key_secret_arn != null && var.license_key_secret_arn != ""
  has_license_kms    = local.has_license_secret && var.license_key_kms_key_arn != null && var.license_key_kms_key_arn != ""
  has_certificate    = var.alb_certificate_arn != null && var.alb_certificate_arn != ""
  create_cluster     = var.existing_cluster_arn == null || var.existing_cluster_arn == ""
  listener_port      = local.has_certificate ? 443 : 80
  listener_protocol  = local.has_certificate ? "HTTPS" : "HTTP"
  endpoint_scheme    = local.has_certificate ? "https" : "http"
  cluster_arn        = local.create_cluster ? aws_ecs_cluster.this[0].arn : var.existing_cluster_arn
  common_tags = merge(
    {
      "app.kubernetes.io/name"    = "mailwoman"
      "app.kubernetes.io/part-of" = "mailwoman"
      "ManagedBy"                 = "terraform"
    },
    var.tags
  )

  container_environment = concat(
    [
      {
        name  = "NODE_ENV"
        value = "production"
      },
      {
        name  = "MAILWOMAN_DATA_ROOT"
        value = "/data"
      },
      {
        name  = "MAILWOMAN_BATCH_MAX"
        value = tostring(var.batch_max)
      }
    ],
    local.use_efs ? [
      {
        name  = "MAILWOMAN_CANDIDATE_DB"
        value = var.candidate_db_path
      }
    ] : []
  )

  container_mount_points = concat(
    [
      {
        sourceVolume  = "tmp"
        containerPath = "/tmp"
        readOnly      = false
      }
    ],
    local.use_efs ? [
      {
        sourceVolume  = "mailwoman-data"
        containerPath = "/data"
        readOnly      = true
      }
    ] : []
  )

  container_secrets = local.has_license_secret ? [
    {
      name      = "MAILWOMAN_LICENSE_KEY"
      valueFrom = var.license_key_secret_arn
    }
  ] : []
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/ecs/${var.name_prefix}"
  retention_in_days = var.log_retention_in_days
  kms_key_id        = var.log_group_kms_key_arn
  tags              = local.common_tags
}

resource "aws_ecs_cluster" "this" {
  count = local.create_cluster ? 1 : 0

  name = var.name_prefix

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = local.common_tags
}

data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${data.aws_partition.current.partition}:ecs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:*"]
    }
  }
}

resource "aws_iam_role" "execution" {
  name_prefix        = "${var.name_prefix}-exec-"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy_attachment" "execution_managed" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "execution_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["${aws_cloudwatch_log_group.this.arn}:*"]
  }
}

resource "aws_iam_role_policy" "execution_logs" {
  name   = "cloudwatch-logs-scoped"
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.execution_logs.json
}

data "aws_iam_policy_document" "execution_license_secret" {
  count = local.has_license_secret ? 1 : 0

  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.license_key_secret_arn]
  }
}

resource "aws_iam_role_policy" "execution_license_secret" {
  count = local.has_license_secret ? 1 : 0

  name   = "mailwoman-license-secret-read"
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.execution_license_secret[0].json
}

data "aws_iam_policy_document" "execution_license_kms" {
  count = local.has_license_kms ? 1 : 0

  statement {
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [var.license_key_kms_key_arn]
  }
}

resource "aws_iam_role_policy" "execution_license_kms" {
  count = local.has_license_kms ? 1 : 0

  name   = "mailwoman-license-kms-decrypt"
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.execution_license_kms[0].json
}

resource "aws_iam_role" "task" {
  name_prefix        = "${var.name_prefix}-task-"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "task_efs_ro" {
  count = local.use_efs_ap ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["elasticfilesystem:ClientMount"]
    resources = [
      "arn:${data.aws_partition.current.partition}:elasticfilesystem:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:file-system/${var.efs_file_system_id}"
    ]

    condition {
      test     = "StringEquals"
      variable = "elasticfilesystem:AccessPointArn"
      values = [
        "arn:${data.aws_partition.current.partition}:elasticfilesystem:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:access-point/${var.efs_access_point_id}"
      ]
    }
  }
}

resource "aws_iam_role_policy" "task_efs_ro" {
  count = local.use_efs_ap ? 1 : 0

  name   = "mailwoman-efs-read-only-mount"
  role   = aws_iam_role.task.id
  policy = data.aws_iam_policy_document.task_efs_ro[0].json
}

resource "aws_security_group" "alb" {
  name_prefix = "${var.name_prefix}-alb-"
  description = "Mailwoman Application Load Balancer security group"
  vpc_id      = var.vpc_id
  tags        = local.common_tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_client" {
  for_each = toset(var.allowed_ingress_cidrs)

  security_group_id = aws_security_group.alb.id
  description       = "Allowed client traffic to Mailwoman ALB"
  ip_protocol       = "tcp"
  from_port         = local.listener_port
  to_port           = local.listener_port
  cidr_ipv4         = each.value
}

resource "aws_security_group" "task" {
  name_prefix = "${var.name_prefix}-task-"
  description = "Mailwoman ECS Fargate task security group"
  vpc_id      = var.vpc_id
  tags        = local.common_tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "alb_to_task" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Forward HTTP traffic from ALB to Mailwoman tasks"
  ip_protocol                  = "tcp"
  from_port                    = 9895
  to_port                      = 9895
  referenced_security_group_id = aws_security_group.task.id
}

resource "aws_vpc_security_group_ingress_rule" "task_from_alb" {
  security_group_id            = aws_security_group.task.id
  description                  = "Accept HTTP API and health check traffic from ALB"
  ip_protocol                  = "tcp"
  from_port                    = 9895
  to_port                      = 9895
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "task_https_egress" {
  security_group_id = aws_security_group.task.id
  description       = "HTTPS egress for container image pulls and AWS VPC endpoints"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "task_efs_egress" {
  count = local.use_efs ? 1 : 0

  security_group_id = aws_security_group.task.id
  description       = "NFSv4 egress to Amazon EFS mount targets for read-only /data gazetteer"
  ip_protocol       = "tcp"
  from_port         = 2049
  to_port           = 2049
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_lb" "this" {
  name_prefix                = substr(replace(var.name_prefix, "/[^a-zA-Z0-9-]/", ""), 0, 6)
  internal                   = var.alb_internal
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = var.alb_subnet_ids
  drop_invalid_header_fields = true
  tags                       = local.common_tags
}

resource "aws_lb_target_group" "this" {
  name_prefix          = substr(replace(var.name_prefix, "/[^a-zA-Z0-9-]/", ""), 0, 6)
  port                 = 9895
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = var.vpc_id
  deregistration_delay = 30

  health_check {
    enabled             = true
    path                = "/health"
    protocol            = "HTTP"
    port                = "traffic-port"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
    matcher             = "200"
  }

  tags = local.common_tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_listener" "this" {
  load_balancer_arn = aws_lb.this.arn
  port              = local.listener_port
  protocol          = local.listener_protocol
  certificate_arn   = var.alb_certificate_arn
  ssl_policy        = local.has_certificate ? "ELBSecurityPolicy-TLS13-1-2-2021-06" : null

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }

  tags = local.common_tags
}

resource "aws_ecs_task_definition" "this" {
  family                   = var.name_prefix
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = tostring(var.cpu)
  memory                   = tostring(var.memory)
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    cpu_architecture        = var.cpu_architecture
    operating_system_family = "LINUX"
  }

  volume {
    name = "tmp"
  }

  dynamic "volume" {
    for_each = local.use_efs ? [1] : []
    content {
      name = "mailwoman-data"

      efs_volume_configuration {
        file_system_id     = var.efs_file_system_id
        transit_encryption = "ENABLED"

        dynamic "authorization_config" {
          for_each = local.use_efs_ap ? [1] : []
          content {
            access_point_id = var.efs_access_point_id
            iam             = "ENABLED"
          }
        }
      }
    }
  }

  container_definitions = jsonencode([
    {
      name                   = "mailwoman"
      image                  = var.image_uri
      essential              = true
      user                   = "65532:65532"
      readonlyRootFilesystem = true
      stopTimeout            = 30
      linuxParameters = {
        initProcessEnabled = true
        capabilities = {
          drop = ["ALL"]
        }
      }
      portMappings = [
        {
          containerPort = 9895
          protocol      = "tcp"
        }
      ]
      mountPoints = local.container_mount_points
      environment = local.container_environment
      secrets     = local.container_secrets
      healthCheck = {
        command = [
          "CMD",
          "/nodejs/bin/node",
          "-e",
          "fetch('http://127.0.0.1:9895/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
        ]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.this.name
          "awslogs-region"        = data.aws_region.current.region
          "awslogs-stream-prefix" = "mailwoman"
        }
      }
    }
  ])

  tags = local.common_tags
}

resource "aws_ecs_service" "this" {
  name                              = var.name_prefix
  cluster                           = local.cluster_arn
  task_definition                   = aws_ecs_task_definition.this.arn
  desired_count                     = var.desired_count
  launch_type                       = "FARGATE"
  platform_version                  = "1.4.0"
  health_check_grace_period_seconds = 60
  enable_execute_command            = false

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.task.id]
    assign_public_ip = var.assign_public_ip
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.this.arn
    container_name   = "mailwoman"
    container_port   = 9895
  }

  tags = local.common_tags

  depends_on = [aws_lb_listener.this]
}
