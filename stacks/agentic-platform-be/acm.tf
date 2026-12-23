# Certificado TLS público en ACM (us-east-1, requerido por CloudFront) y validación DNS en Route 53
# cuando se configura un dominio personalizado (domain_name + route53_zone_id).

locals {
  use_custom_domain = var.domain_name != "" && var.route53_zone_id != ""
}

# Certificado TLS público emitido en us-east-1 (requisito de CloudFront) cuando se usa dominio personalizado.
resource "aws_acm_certificate" "backend" {
  count    = local.use_custom_domain ? 1 : 0
  provider = aws.us_east_1

  domain_name       = var.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# Registros CNAME en Route 53 para validar automáticamente la propiedad del dominio ante ACM.
resource "aws_route53_record" "backend_cert_validation" {
  for_each = local.use_custom_domain ? {
    for dvo in aws_acm_certificate.backend[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  } : {}

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = var.route53_zone_id
}

# Espera a que ACM complete la validación DNS antes de asociar el certificado a CloudFront.
resource "aws_acm_certificate_validation" "backend" {
  count    = local.use_custom_domain ? 1 : 0
  provider = aws.us_east_1

  certificate_arn         = aws_acm_certificate.backend[0].arn
  validation_record_fqdns = [for record in aws_route53_record.backend_cert_validation : record.fqdn]
}
