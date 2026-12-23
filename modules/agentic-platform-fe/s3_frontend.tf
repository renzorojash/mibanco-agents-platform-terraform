# Almacenamiento estático del frontend (SPA). Crea:
#  - bucket S3 privado con nombres determinísticos por ambiente y cuenta;
#  - bloqueo total de acceso público, BucketOwnerEnforced, versionado y limpieza de versiones antiguas;
#  - política de bucket que solo permite lectura desde CloudFront (OAC) y exige HTTPS (aws:SecureTransport).

data "aws_caller_identity" "current" {}

locals {
  frontend_bucket_name = "${var.project_name}-fe-${var.ambiente}-${data.aws_caller_identity.current.account_id}"
}

# Bucket privado para el bundle compilado del frontend (dist/).
resource "aws_s3_bucket" "frontend" {
  #checkov:skip=CKV_AWS_18: Bucket de assets estáticos servidos vía CloudFront; los registros de acceso se centralizan fuera del módulo.
  #checkov:skip=CKV_AWS_144: No requiere replicación entre regiones; el bundle se reconstruye desde CI/CD y cuenta con versionado.
  #checkov:skip=CKV_AWS_145: Assets estáticos públicos del SPA servidos por CloudFront OAC; AES256 evita dependencias KMS en despliegues frontend.
  #checkov:skip=CKV2_AWS_62: No requiere notificaciones de eventos S3.
  bucket = local.frontend_bucket_name
}

# Bloquea todo acceso público directo; el contenido se sirve únicamente mediante CloudFront OAC.
resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Deshabilita ACLs y garantiza propiedad exclusiva de la cuenta sobre todos los objetos.
resource "aws_s3_bucket_ownership_controls" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Versionado y retención: conserva versiones anteriores por 30 días para rollback y limpia uploads incompletos.
resource "aws_s3_bucket_versioning" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    id     = "cleanup-old-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.frontend]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Política de acceso al bucket: solo CloudFront (OAC) puede leer objetos y se rechaza cualquier petición sin TLS.
data "aws_iam_policy_document" "frontend_s3_policy" {
  statement {
    sid    = "AllowCloudFrontServicePrincipalReadOnly"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.frontend.arn}/*"]

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.frontend.arn]
    }
  }

  statement {
    sid    = "DenegarTransporteNoSeguro"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.frontend.arn,
      "${aws_s3_bucket.frontend.arn}/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "frontend" {
  bucket = aws_s3_bucket.frontend.id
  policy = data.aws_iam_policy_document.frontend_s3_policy.json

  depends_on = [aws_s3_bucket_public_access_block.frontend]
}
