# Proyecto AWS CodeBuild para compilar el frontend (Vite), sincronizarlo a S3 e invalidar CloudFront.
# Reemplaza la publicación vía GitHub Actions OIDC manteniendo mínimos privilegios en IAM.

data "aws_caller_identity" "codebuild" {}

resource "aws_cloudwatch_log_group" "codebuild" {
  count             = var.enable_codebuild ? 1 : 0
  name              = "/aws/codebuild/${var.project_name}-fe-deploy-${var.ambiente}"
  retention_in_days = 30

  tags = {
    Name = "/aws/codebuild/${var.project_name}-fe-deploy-${var.ambiente}"
  }
}

resource "aws_iam_role" "codebuild" {
  count                = var.enable_codebuild ? 1 : 0
  name                 = "${var.project_name}-fe-codebuild-${var.ambiente}"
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
    sid       = "AllowS3BucketList"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.frontend.arn]
  }

  statement {
    sid    = "AllowS3ObjectsRW"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = ["${aws_s3_bucket.frontend.arn}/*"]
  }

  statement {
    sid       = "AllowCloudFrontInvalidation"
    effect    = "Allow"
    actions   = ["cloudfront:CreateInvalidation"]
    resources = [aws_cloudfront_distribution.frontend.arn]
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
  name   = "${var.project_name}-fe-codebuild-policy-${var.ambiente}"
  role   = aws_iam_role.codebuild[0].id
  policy = data.aws_iam_policy_document.codebuild_deploy[0].json
}

resource "aws_codebuild_project" "frontend" {
  count         = var.enable_codebuild ? 1 : 0
  name          = "${var.project_name}-fe-deploy-${var.ambiente}"
  description   = "Build Vite y despliegue a S3 + CloudFront para ${var.project_name} (${var.ambiente})"
  service_role  = aws_iam_role.codebuild[0].arn
  build_timeout = 15

  artifacts {
    type = "NO_ARTIFACTS"
  }

  environment {
    compute_type                = var.codebuild_compute_type
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"

    environment_variable {
      name  = "S3_BUCKET_NAME"
      value = aws_s3_bucket.frontend.id
    }

    environment_variable {
      name  = "CLOUDFRONT_DISTRIBUTION_ID"
      value = aws_cloudfront_distribution.frontend.id
    }

    environment_variable {
      name  = "VITE_API_BASE_URL"
      value = var.backend_api_url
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
        install:
          runtime-versions:
            nodejs: 22
          commands:
            - npm ci
        build:
          commands:
            - npm run build
        post_build:
          commands:
            - aws s3 sync dist/ "s3://$S3_BUCKET_NAME/" --delete
            - aws cloudfront create-invalidation --distribution-id "$CLOUDFRONT_DISTRIBUTION_ID" --paths "/*"
    EOT
  }

  tags = {
    Name = "${var.project_name}-fe-deploy-${var.ambiente}"
  }

  depends_on = [aws_iam_role_policy.codebuild]
}
