# Bucket de estado de Terraform (se ejecuta una sola vez, con estado local).
# Bloqueo nativo de S3 (`use_lockfile = true`): objetos `<key>.tflock` en el mismo bucket.

data "aws_caller_identity" "actual" {}

resource "aws_kms_key" "estado" {
  # Política explícita: la cuenta administra la clave; el uso se concede por IAM (roles OIDC de aws-oidc).
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AdministracionDeLaCuenta"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.actual.account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      }
    ]
  })

  description             = "CMK para cifrar el estado de Terraform de la plataforma IA"
  enable_key_rotation     = true
  deletion_window_in_days = 30
}

resource "aws_kms_alias" "estado" {
  name          = "alias/kms-plataforma-ia-tfstate"
  target_key_id = aws_kms_key.estado.key_id
}

resource "aws_s3_bucket" "estado" {
  #checkov:skip=CKV_AWS_18: El registro de acceso se centraliza en el bucket de logs de la cuenta de seguridad (fuera de este bootstrap).
  #checkov:skip=CKV2_AWS_62: Sin notificaciones de eventos; el estado no dispara flujos.
  #checkov:skip=CKV_AWS_144: Sin replicación entre regiones; la copia de seguridad es el versionado más la retención.
  bucket = var.bucket_name
}

resource "aws_s3_bucket_versioning" "estado" {
  bucket = aws_s3_bucket.estado.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "estado" {
  bucket = aws_s3_bucket.estado.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.estado.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "estado" {
  bucket                  = aws_s3_bucket.estado.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "estado" {
  bucket = aws_s3_bucket.estado.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "estado" {
  bucket = aws_s3_bucket.estado.id

  rule {
    id     = "expirar-versiones-no-vigentes"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_version_retention_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_policy" "estado" {
  bucket = aws_s3_bucket.estado.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenegarTransporteNoSeguro"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.estado.arn,
          "${aws_s3_bucket.estado.arn}/*",
        ]
        Condition = {
          Bool = { "aws:SecureTransport" = "false" }
        }
      }
    ]
  })

  # La política y el bloqueo de acceso público no deben aplicarse en paralelo.
  depends_on = [aws_s3_bucket_public_access_block.estado]
}
