# Clúster ECS Fargate, Task Definition, Service, IAM roles (/carga/ + permissions_boundary) y logs cifrados.

locals {
  container_name = "backend"
  ecs_assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowECSTasksAssumeRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "ecs-tasks.amazonaws.com" }
      }
    ]
  })
  base_env_vars = merge(
    {
      PORT                   = tostring(var.container_port)
      SPRING_PROFILES_ACTIVE = var.spring_profiles_active
    },
    var.allowed_origins != "" ? { ALLOWED_ORIGINS = var.allowed_origins } : {},
    var.enable_dynamodb ? { DYNAMODB_TABLE_NAME = aws_dynamodb_table.metrics[0].name } : {},
    var.enable_agents_dynamodb ? { DYNAMODB_AGENTS_TABLE_NAME = aws_dynamodb_table.agents[0].name } : {},
    var.agent_registry_id != "" ? { AGENT_REGISTRY_ID = var.agent_registry_id } : {},
    var.evaluations_dynamodb_table_name != "" ? { DYNAMODB_EVALUATIONS_TABLE_NAME = var.evaluations_dynamodb_table_name } : {},
    var.evaluations_s3_bucket_name != "" ? { S3_EVALUATIONS_BUCKET_NAME = var.evaluations_s3_bucket_name } : {},
    var.environment_variables
  )
  container_environment = [
    for k in sort(keys(local.base_env_vars)) : {
      name  = k
      value = local.base_env_vars[k]
    }
  ]
  container_secrets = [
    for k in sort(keys(var.secrets)) : {
      name      = k
      valueFrom = var.secrets[k]
    }
  ]
}

# Security Group de las tareas ECS Fargate; aísla los contenedores dentro de las subredes privadas.
resource "aws_security_group" "ecs" {
  name        = "${var.project_name}-be-ecs-sg-${var.ambiente}"
  description = "Security Group de las tareas ECS Fargate para ${var.project_name}-be (${var.ambiente})"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project_name}-be-ecs-sg-${var.ambiente}"
  }
}

# Regla de entrada que permite tráfico únicamente desde el Security Group del Internal ALB en el puerto de la app.
resource "aws_vpc_security_group_ingress_rule" "ecs_from_alb" {
  security_group_id            = aws_security_group.ecs.id
  description                  = "HTTP unicamente desde el Internal ALB"
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  referenced_security_group_id = aws_security_group.alb.id
}

# Regla de salida HTTPS (443) hacia VPC endpoints (ECR, Logs, Secrets, Bedrock) y servicios externos.
resource "aws_vpc_security_group_egress_rule" "ecs_https" {
  security_group_id = aws_security_group.ecs.id
  description       = "Salida HTTPS hacia VPC endpoints (ECR, Logs, Bedrock, Secrets) y servicios externos"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

# Log Group de CloudWatch cifrado con KMS para almacenar los logs estándar del contenedor Spring Boot.
resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.project_name}-be-${var.ambiente}"
  retention_in_days = var.log_retention_days
  kms_key_id        = aws_kms_key.backend.arn

  tags = {
    Name = "/ecs/${var.project_name}-be-${var.ambiente}"
  }
}

# Clúster ECS Fargate con Container Insights habilitado para métricas de CPU y memoria.
resource "aws_ecs_cluster" "backend" {
  name = "${var.project_name}-be-cluster-${var.ambiente}"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name = "${var.project_name}-be-cluster-${var.ambiente}"
  }
}

# Rol IAM de ejecución de ECS (usado por el agente de Fargate para descargar imágenes ECR, escribir logs y leer secretos).
resource "aws_iam_role" "ecs_execution" {
  name                 = "${var.project_name}-be-ecs-exec-${var.ambiente}"
  path                 = var.iam_role_path
  permissions_boundary = var.permissions_boundary_arn != "" ? var.permissions_boundary_arn : null
  assume_role_policy   = local.ecs_assume_role_policy
}

data "aws_iam_policy_document" "ecs_execution" {
  statement {
    sid       = "AllowECRAuth"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid    = "AllowECRPull"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
    ]
    resources = [aws_ecr_repository.backend.arn]
  }

  statement {
    sid    = "AllowCloudWatchLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.ecs.arn}:*"]
  }

  statement {
    sid    = "AllowKMSDecrypt"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey",
    ]
    resources = [aws_kms_key.backend.arn]
  }

  dynamic "statement" {
    for_each = length(var.secrets) > 0 ? [1] : []
    content {
      sid       = "AllowSecretsManagerRead"
      effect    = "Allow"
      actions   = ["secretsmanager:GetSecretValue"]
      resources = values(var.secrets)
    }
  }
}

# Política adjunta al rol de ejecución de ECS con permisos sobre ECR, CloudWatch Logs, KMS y Secrets Manager.
resource "aws_iam_role_policy" "ecs_execution" {
  name   = "${var.project_name}-be-ecs-exec-policy-${var.ambiente}"
  role   = aws_iam_role.ecs_execution.id
  policy = data.aws_iam_policy_document.ecs_execution.json
}

# Rol IAM de la tarea ECS asumido por la aplicación Spring Boot en tiempo de ejecución para consumir servicios AWS.
resource "aws_iam_role" "ecs_task" {
  name                 = "${var.project_name}-be-ecs-task-${var.ambiente}"
  path                 = var.iam_role_path
  permissions_boundary = var.permissions_boundary_arn != "" ? var.permissions_boundary_arn : null
  assume_role_policy   = local.ecs_assume_role_policy
}

# Política IAM de solo lectura sobre el AWS Agent Registry para enriquecer el catálogo y telemetría de agentes.
resource "aws_iam_role_policy" "ecs_task_agent_registry" {
  count = var.agent_registry_id != "" ? 1 : 0

  name = "${var.project_name}-be-ecs-task-agent-registry-${var.ambiente}"
  role = aws_iam_role.ecs_task.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAgentRegistryRead"
        Effect = "Allow"
        Action = [
          "agent-registry:ListDiscoverableRegistryRecords",
          "agent-registry:SearchDiscoverableRegistryRecords",
          "agent-registry:BatchGetDiscoverableRegistryRecord",
        ]
        Resource = [
          "arn:${local.partition}:agent-registry:${local.region}:${local.account_id}:registry/${var.agent_registry_id}",
          "arn:${local.partition}:agent-registry:${local.region}:${local.account_id}:registry/${var.agent_registry_id}/record/*",
        ]
      }
    ]
  })
}

# Política IAM de solo lectura para consultar Evaluaciones de IA (tabla DynamoDB, evidencia S3 y clave KMS del agente CI/CD).
resource "aws_iam_role_policy" "ecs_task_evaluations_read" {
  count = (
    var.evaluations_dynamodb_table_name != ""
    || var.evaluations_s3_bucket_name != ""
    || var.evaluations_kms_key_arn != ""
  ) ? 1 : 0

  name = "${var.project_name}-be-ecs-task-evaluations-read-${var.ambiente}"
  role = aws_iam_role.ecs_task.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      var.evaluations_dynamodb_table_name != "" ? [
        {
          Sid    = "AllowEvaluationsDynamoDBRead"
          Effect = "Allow"
          Action = [
            "dynamodb:BatchGetItem",
            "dynamodb:DescribeTable",
            "dynamodb:GetItem",
            "dynamodb:Query",
            "dynamodb:Scan",
          ]
          Resource = [
            "arn:${local.partition}:dynamodb:${local.region}:${local.account_id}:table/${var.evaluations_dynamodb_table_name}",
            "arn:${local.partition}:dynamodb:${local.region}:${local.account_id}:table/${var.evaluations_dynamodb_table_name}/index/*",
          ]
        }
      ] : [],
      var.evaluations_s3_bucket_name != "" ? [
        {
          Sid    = "AllowEvaluationsS3List"
          Effect = "Allow"
          Action = ["s3:ListBucket"]
          Resource = [
            "arn:${local.partition}:s3:::${var.evaluations_s3_bucket_name}",
          ]
        },
        {
          Sid    = "AllowEvaluationsS3Read"
          Effect = "Allow"
          Action = ["s3:GetObject"]
          Resource = [
            "arn:${local.partition}:s3:::${var.evaluations_s3_bucket_name}/evaluations/*",
          ]
        }
      ] : [],
      var.evaluations_kms_key_arn != "" ? [
        {
          Sid    = "AllowEvaluationsKMSDecrypt"
          Effect = "Allow"
          Action = [
            "kms:Decrypt",
            "kms:DescribeKey",
          ]
          Resource = [var.evaluations_kms_key_arn]
        }
      ] : []
    )
  })
}

# Task Definition de Fargate que define la imagen Docker, CPU/memoria, puertos, variables de entorno y logs del backend.
resource "aws_ecs_task_definition" "backend" {
  #checkov:skip=CKV_AWS_336: Spring Boot con Tomcat embebido requiere escritura en /tmp en tiempo de ejecución.
  family                   = "${var.project_name}-be-${var.ambiente}"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = tostring(var.task_cpu)
  memory                   = tostring(var.task_memory)
  execution_role_arn       = aws_iam_role.ecs_execution.arn
  task_role_arn            = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([
    {
      name      = local.container_name
      image     = "${aws_ecr_repository.backend.repository_url}:${var.image_tag}"
      essential = true
      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = var.container_port
          protocol      = "tcp"
        }
      ]
      environment = local.container_environment
      secrets     = local.container_secrets
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
          "awslogs-region"        = local.region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  tags = {
    Name = "${var.project_name}-be-${var.ambiente}"
  }
}

# Servicio ECS Fargate que mantiene el número deseado de tareas en subredes privadas detrás del Internal ALB.
resource "aws_ecs_service" "backend" {
  name                              = "${var.project_name}-be-svc-${var.ambiente}"
  cluster                           = aws_ecs_cluster.backend.id
  task_definition                   = aws_ecs_task_definition.backend.arn
  desired_count                     = var.desired_count
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 60

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.backend.arn
    container_name   = local.container_name
    container_port   = var.container_port
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # Permite que CI/CD actualice la imagen y Auto Scaling ajuste desired_count sin drift en Terraform.
  lifecycle {
    ignore_changes = [task_definition, desired_count]
  }

  depends_on = [aws_lb_listener.http]

  tags = {
    Name = "${var.project_name}-be-svc-${var.ambiente}"
  }
}

# Objetivo de Application Auto Scaling para ajustar dinámicamente el número de tareas del servicio ECS.
resource "aws_appautoscaling_target" "ecs" {
  max_capacity       = var.max_capacity
  min_capacity       = var.min_capacity
  resource_id        = "service/${aws_ecs_cluster.backend.name}/${aws_ecs_service.backend.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# Política de escalado por seguimiento de CPU promedio del servicio ECS entre min_capacity y max_capacity.
resource "aws_appautoscaling_policy" "ecs_cpu" {
  name               = "${var.project_name}-be-cpu-scaling-${var.ambiente}"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = var.cpu_target_value
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}
