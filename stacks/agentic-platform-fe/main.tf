# Stack del frontend estático de la plataforma agéntica (S3 + CloudFront OAC + rol OIDC).
# El certificado ACM opcional se gestiona en acm.tf (provider us-east-1) y su ARN se pasa al módulo.
module "frontend" {
  source = "../../modules/agentic-platform-fe"

  project_name              = var.project_name
  ambiente                  = var.ambiente
  domain_name               = var.domain_name
  route53_zone_id           = var.route53_zone_id
  acm_certificate_arn       = local.use_custom_domain ? aws_acm_certificate_validation.frontend[0].certificate_arn : ""
  cloudfront_price_class    = var.cloudfront_price_class
  enable_codebuild          = var.enable_codebuild
  codebuild_compute_type    = var.codebuild_compute_type
  codebuild_source_location = var.codebuild_source_location
  codestar_connection_arn   = var.codestar_connection_arn
  backend_api_url           = var.backend_api_url
  iam_role_path             = var.iam_role_path
  permissions_boundary_arn  = var.permissions_boundary_arn
  web_acl_id                = var.web_acl_id
}
