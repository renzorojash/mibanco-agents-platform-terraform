# Registro Alias en Route 53 hacia CloudFront cuando se configura dominio personalizado.

# Registro Alias IPv4 en Route 53 que apunta el dominio personalizado hacia la distribución CloudFront del backend.
resource "aws_route53_record" "backend_alias" {
  count   = local.use_custom_domain ? 1 : 0
  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.backend.domain_name
    zone_id                = aws_cloudfront_distribution.backend.hosted_zone_id
    evaluate_target_health = false
  }
}
