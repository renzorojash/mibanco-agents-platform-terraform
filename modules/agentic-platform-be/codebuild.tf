# Proyecto AWS CodeBuild para construir la imagen Docker del backend, publicarla en ECR y actualizar el servicio ECS Fargate.
# Reemplaza la publicación vía GitHub Actions OIDC manteniendo mínimos privilegios en IAM.

data "aws_caller_identity" "codebuild" {}

resource "aws_cloudwatch_log_group" "codebuild" {
  count             = var.enable_codebuild ? 1 : 0
  name              = "/aws/codebuild/${var.project_name}-be-deploy-${var.ambiente}"
  retention_in_days = var.log_retention_days
  kms_key_id        = aws_kms_key.backend.arn

  tags = {
    Name = "/aws/codebuild/${var.project_name}-be-deploy-${var.ambiente}"
  }
}

resource "aws_iam_role" "codebuild" {
  count                = var.enable_codebuild ? 1 : 0
  name                 = "${var.project_name}-be-codebuild-${var.ambiente}"
  path                 = var.iam_role_path
  permissions_boundary = var.permissions_boundary_arn != "" ? var.permissions_boundary_arn : null

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowCodeBuildAssumeRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "codebuild.amazonaws.com" }
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.codebuild.account_id
          }
        }
      }
    ]
  })
}

data "aws_iam_policy_document" "codebuild_deploy" {
  count = var.enable_codebuild ? 1 : 0

  statement {
    sid    = "AllowCodeBuildLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = [
      aws_cloudwatch_log_group.codebuild[0].arn,
      "${aws_cloudwatch_log_group.codebuild[0].arn}:*",
    ]
  }

  statement {
    sid    = "AllowKMSForCodeBuild"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:DescribeKey",
      "kms:Encrypt",
      "kms:GenerateDataKey",
      "kms:GenerateDataKeyWithoutPlaintext",
    ]
    resources = [aws_kms_key.backend.arn]
  }

  statement {
    sid       = "AllowECRAuth"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid    = "AllowECRPushPull"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:DescribeImages",
    ]
    resources = [aws_ecr_repository.backend.arn]
  }

  statement {
    sid    = "AllowECSDeploy"
    effect = "Allow"
    actions = [
      "ecs:DescribeTaskDefinition",
      "ecs:RegisterTaskDefinition",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowECSServiceUpdate"
    effect = "Allow"
    actions = [
      "ecs:DescribeServices",
      "ecs:UpdateService",
    ]
    resources = [aws_ecs_service.backend.id]
  }

  statement {
    sid     = "AllowPassECSRoles"
    effect  = "Allow"
    actions = ["iam:PassRole"]
    resources = [
      aws_iam_role.ecs_execution.arn,
      aws_iam_role.ecs_task.arn,
    ]
  }

  dynamic "statement" {
    for_each = var.codestar_connection_arn != "" ? [1] : []
    content {
      sid    = "AllowCodeConnections"
      effect = "Allow"
      actions = [
        "codestar-connections:UseConnection",
        "codeconnections:UseConnection",
      ]
      resources = [var.codestar_connection_arn]
    }
  }
}

resource "aws_iam_role_policy" "codebuild" {
  count  = var.enable_codebuild ? 1 : 0
  name   = "${var.project_name}-be-codebuild-policy-${var.ambiente}"
  role   = aws_iam_role.codebuild[0].id
  policy = data.aws_iam_policy_document.codebuild_deploy[0].json
}

resource "aws_codebuild_project" "backend" {
  count          = var.enable_codebuild ? 1 : 0
  name           = "${var.project_name}-be-deploy-${var.ambiente}"
  description    = "Build Docker y despliegue a ECS Fargate para ${var.project_name} (${var.ambiente})"
  service_role   = aws_iam_role.codebuild[0].arn
  encryption_key = aws_kms_key.backend.arn
  build_timeout  = 20

  artifacts {
    type = "NO_ARTIFACTS"
  }

  environment {
    compute_type                = var.codebuild_compute_type
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = true

    environment_variable {
      name  = "ECR_REPOSITORY_URL"
      value = aws_ecr_repository.backend.repository_url
    }

    environment_variable {
      name  = "ECS_CLUSTER_NAME"
      value = aws_ecs_cluster.backend.name
    }

    environment_variable {
      name  = "ECS_SERVICE_NAME"
      value = aws_ecs_service.backend.name
    }

    environment_variable {
      name  = "IMAGE_TAG"
      value = var.image_tag
    }
  }

  logs_config {
    cloudwatch_logs {
      group_name = aws_cloudwatch_log_group.codebuild[0].name
      status     = "ENABLED"
    }
  }

  source {
    type     = var.codebuild_source_location != "" ? "GITHUB" : "NO_SOURCE"
    location = var.codebuild_source_location != "" ? var.codebuild_source_location : null

    dynamic "auth" {
      for_each = var.codestar_connection_arn != "" ? [1] : []
      content {
        type     = "CODECONNECTIONS"
        resource = var.codestar_connection_arn
      }
    }

    buildspec = <<-EOT
      version: 0.2
      phases:
        pre_build:
          commands:
            - aws ecr get-login-password --region "$AWS_DEFAULT_REGION" | docker login --username AWS --password-stdin "$(echo "$ECR_REPOSITORY_URL" | cut -d/ -f1)"
        build:
          commands:
            - docker build -t "$ECR_REPOSITORY_URL:$IMAGE_TAG" .
        post_build:
          commands:
            - docker push "$ECR_REPOSITORY_URL:$IMAGE_TAG"
            - aws ecs update-service --cluster "$ECS_CLUSTER_NAME" --service "$ECS_SERVICE_NAME" --force-new-deployment
    EOT
  }

  tags = {
    Name = "${var.project_name}-be-deploy-${var.ambiente}"
  }

  depends_on = [aws_iam_role_policy.codebuild]
}
