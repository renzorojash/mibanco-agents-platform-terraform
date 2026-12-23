# Clave KMS para cifrar el repositorio ECR y los logs de CloudWatch del backend.

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
  region     = data.aws_region.current.region

  kms_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AdministracionCuenta"
        Effect    = "Allow"
        Action    = "kms:*"
        Resource  = "*"
        Principal = { AWS = "arn:${local.partition}:iam::${local.account_id}:root" }
      },
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*",
        ]
        Resource  = "*"
        Principal = { Service = "logs.${local.region}.amazonaws.com" }
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:*"
          }
        }
      }
    ]
  })
}

# Clave KMS administrada por el cliente con rotación anual para cifrar el repositorio ECR y los logs de ECS.
resource "aws_kms_key" "backend" {
  #checkov:skip=CKV_AWS_109: Política de clave KMS: Resource "*" se refiere a la propia clave; el administrador es la cuenta.
  #checkov:skip=CKV_AWS_111: Política de clave KMS: Resource "*" se refiere a la propia clave.
  #checkov:skip=CKV_AWS_356: Política de clave KMS: Resource "*" se refiere a la propia clave.
  description             = "Cifrado de ECR y CloudWatch Logs para ${var.project_name}-be (${var.ambiente})"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  policy                  = local.kms_policy

  tags = {
    Name = "kms-${var.project_name}-be-${var.ambiente}"
  }
}

# Alias legible para referenciar la clave KMS del backend.
resource "aws_kms_alias" "backend" {
  name          = "alias/${var.project_name}-be-${var.ambiente}"
  target_key_id = aws_kms_key.backend.key_id
}
