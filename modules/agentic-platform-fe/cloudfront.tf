# Distribución CDN del frontend. Crea:
#  - Origin Access Control (OAC) con firma SigV4 hacia el bucket S3 privado;
#  - distribución CloudFront HTTP/2 y HTTP/3 con redirección a HTTPS y fallback SPA (403/404 -> /index.html).

locals {
  use_custom_domain = var.domain_name != "" && var.route53_zone_id != ""
  s3_origin_id      = "s3-frontend-origin"
}

data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

# OAC para autenticar las peticiones de CloudFront hacia el origen S3 sin exponer el bucket.
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = "${var.project_name}-fe-oac-${var.ambiente}"
  description                       = "OAC para acceso privado de CloudFront al bucket S3 del frontend"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "frontend" {
  #checkov:skip=CKV_AWS_68: WAF opcional mediante var.web_acl_id; pendiente de definir si la exposición será pública o restringida.
  #checkov:skip=CKV2_AWS_47: WAFv2 opcional mediante var.web_acl_id; la regla AMR de Log4j se configurará al asociar el Web ACL.
  #checkov:skip=CKV_AWS_86: Logging de CloudFront fuera de este módulo base; se habilitará con el bucket centralizado de observabilidad.
  #checkov:skip=CKV_AWS_174: Sin dominio personalizado CloudFront exige TLSv1 en viewer_certificate; con dominio custom aplica TLSv1.2_2021.
  #checkov:skip=CKV_AWS_310: Bucket S3 único con versionado; no requiere origin failover.
  #checkov:skip=CKV_AWS_374: Sin restricción geográfica por defecto; ajustar en geo_restriction si el negocio lo requiere.
  #checkov:skip=CKV2_AWS_32: Política de headers de respuesta administrada se agregará en fase de hardening HTTP.
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "${var.project_name} Frontend (${var.ambiente})"
  default_root_object = "index.html"
  http_version        = "http2and3"
  price_class         = var.cloudfront_price_class
  web_acl_id          = var.web_acl_id != "" ? var.web_acl_id : null

  aliases = local.use_custom_domain ? [var.domain_name] : []

  origin {
    domain_name              = aws_s3_bucket.frontend.bucket_regional_domain_name
    origin_id                = local.s3_origin_id
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
  }

  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id
  }

  # Soporte para rutas client-side (SPA: React + Vite)
  custom_error_response {
    error_code            = 403
    response_code         = 200
    response_page_path    = "/index.html"
    error_caching_min_ttl = 10
  }

  custom_error_response {
    error_code            = 404
    response_code         = 200
    response_page_path    = "/index.html"
    error_caching_min_ttl = 10
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = !(local.use_custom_domain && var.acm_certificate_arn != "")
    acm_certificate_arn            = local.use_custom_domain && var.acm_certificate_arn != "" ? var.acm_certificate_arn : null
    ssl_support_method             = local.use_custom_domain && var.acm_certificate_arn != "" ? "sni-only" : null
    minimum_protocol_version       = local.use_custom_domain && var.acm_certificate_arn != "" ? "TLSv1.2_2021" : "TLSv1"
  }
}
