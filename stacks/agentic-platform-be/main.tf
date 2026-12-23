# Stack del backend de la plataforma agéntica (CloudFront exclusivo + VPC Origin + Internal ALB + ECS Fargate + ECR).
# El certificado ACM opcional se gestiona en acm.tf (provider us-east-1) y su ARN se pasa al módulo.
module "backend" {
  source = "../../modules/agentic-platform-be"

  project_name                                   = var.project_name
  ambiente                                       = var.ambiente
  vpc_id                                         = var.vpc_id
  private_subnet_ids                             = var.private_subnet_ids
  container_port                                 = var.container_port
  health_check_path                              = var.health_check_path
  image_tag                                      = var.image_tag
  task_cpu                                       = var.task_cpu
  task_memory                                    = var.task_memory
  desired_count                                  = var.desired_count
  spring_profiles_active                         = var.spring_profiles_active
  allowed_origins                                = var.allowed_origins
  environment_variables                          = var.environment_variables
  secrets                                        = var.secrets
  origin_verify_header_value                     = var.origin_verify_header_value
  min_capacity                                   = var.min_capacity
  max_capacity                                   = var.max_capacity
  cpu_target_value                               = var.cpu_target_value
  log_retention_days                             = var.log_retention_days
  enable_deletion_protection                     = var.enable_deletion_protection
  domain_name                                    = var.domain_name
  route53_zone_id                                = var.route53_zone_id
  acm_certificate_arn                            = local.use_custom_domain ? aws_acm_certificate_validation.backend[0].certificate_arn : ""
  cloudfront_price_class                         = var.cloudfront_price_class
  web_acl_id                                     = var.web_acl_id
  enable_codebuild                               = var.enable_codebuild
  codebuild_compute_type                         = var.codebuild_compute_type
  codebuild_source_location                      = var.codebuild_source_location
  codestar_connection_arn                        = var.codestar_connection_arn
  iam_role_path                                  = var.iam_role_path
  permissions_boundary_arn                       = var.permissions_boundary_arn
  enable_dynamodb                                = var.enable_dynamodb
  dynamodb_table_suffix                          = var.dynamodb_table_suffix
  dynamodb_hash_key                              = var.dynamodb_hash_key
  dynamodb_hash_key_type                         = var.dynamodb_hash_key_type
  dynamodb_range_key                             = var.dynamodb_range_key
  dynamodb_range_key_type                        = var.dynamodb_range_key_type
  dynamodb_deletion_protection_enabled           = var.dynamodb_deletion_protection_enabled
  dynamodb_point_in_time_recovery_enabled        = var.dynamodb_point_in_time_recovery_enabled
  enable_agents_dynamodb                         = var.enable_agents_dynamodb
  agents_dynamodb_table_suffix                   = var.agents_dynamodb_table_suffix
  agents_dynamodb_hash_key                       = var.agents_dynamodb_hash_key
  agents_dynamodb_hash_key_type                  = var.agents_dynamodb_hash_key_type
  agents_dynamodb_deletion_protection_enabled    = var.agents_dynamodb_deletion_protection_enabled
  agents_dynamodb_point_in_time_recovery_enabled = var.agents_dynamodb_point_in_time_recovery_enabled
  additional_dynamodb_table_arns                 = var.additional_dynamodb_table_arns
  additional_dynamodb_kms_key_arns               = var.additional_dynamodb_kms_key_arns
  agent_registry_id                              = var.agent_registry_id
  evaluations_dynamodb_table_name                = var.evaluations_dynamodb_table_name
  evaluations_s3_bucket_name                     = var.evaluations_s3_bucket_name
  evaluations_kms_key_arn                        = var.evaluations_kms_key_arn
}
