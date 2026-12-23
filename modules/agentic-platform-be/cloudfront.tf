# Distribución CloudFront exclusiva del backend conectada mediante VPC Origin al Internal ALB.

locals {
  use_custom_domain = var.domain_name != "" && var.route53_zone_id != ""
  alb_origin_id     = "internal-alb-vpc-origin"
}

data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

data "aws_cloudfront_origin_request_policy" "all_viewer_except_host" {
  name = "Managed-AllViewerExceptHostHeader"
}

# VPC Origin de CloudFront que conecta el borde público HTTPS con el Internal ALB sin exponerlo a Internet.
resource "aws_cloudfront_vpc_origin" "backend" {
  vpc_origin_endpoint_config {
    name                   = "${var.project_name}-be-vpco-${var.ambiente}"
    arn                    = aws_lb.backend.arn
    http_port              = 80
    https_port             = 443
    origin_protocol_policy = "http-only"

    origin_ssl_protocols {
      items    = ["TLSv1.2"]
      quantity = 1
    }
  }

  tags = {
    Name = "${var.project_name}-be-vpco-${var.ambiente}"
  }
}

# Distribución CloudFront dedicada a la API del backend: termina TLS en el borde y reenvía sin caché al Internal ALB.
resource "aws_cloudfront_distribution" "backend" {
  #checkov:skip=CKV_AWS_68: WAF opcional mediante var.web_acl_id; pendiente de definir según política de exposición.
  #checkov:skip=CKV2_AWS_47: WAFv2 opcional mediante var.web_acl_id; regla AMR Log4j se asociará con el Web ACL.
  #checkov:skip=CKV_AWS_86: Logging de CloudFront se habilitará con el bucket centralizado de observabilidad.
  #checkov:skip=CKV_AWS_174: Sin dominio personalizado CloudFront exige TLSv1 en viewer_certificate; con dominio custom aplica TLSv1.2_2021.
  #checkov:skip=CKV_AWS_305: Distribución dedicada a API REST; no sirve archivos estáticos ni requiere default_root_object.
  #checkov:skip=CKV_AWS_310: Origen único detrás de Internal ALB Multi-AZ; no requiere origin failover.
  #checkov:skip=CKV_AWS_374: Sin restricción geográfica por defecto; ajustar en geo_restriction si el negocio lo requiere.
  #checkov:skip=CKV2_AWS_32: Política de headers de respuesta se agregará en fase de hardening HTTP.
  enabled         = true
  is_ipv6_enabled = true
  comment         = "${var.project_name} Backend API (${var.ambiente})"
  http_version    = "http2and3"
  price_class     = var.cloudfront_price_class
  web_acl_id      = var.web_acl_id != "" ? var.web_acl_id : null

  aliases = local.use_custom_domain ? [var.domain_name] : []

  origin {
    domain_name = aws_lb.backend.dns_name
    origin_id   = local.alb_origin_id

    dynamic "custom_header" {
      for_each = var.origin_verify_header_value != "" ? [1] : []
      content {
        name  = "X-Origin-Verify"
        value = var.origin_verify_header_value
      }
    }

    vpc_origin_config {
      vpc_origin_id = aws_cloudfront_vpc_origin.backend.id
    }
  }

  default_cache_behavior {
    allowed_methods          = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods           = ["GET", "HEAD"]
    target_origin_id         = local.alb_origin_id
    viewer_protocol_policy   = "redirect-to-https"
    compress                 = true
    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id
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
