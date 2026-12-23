output "ecr_repository_url" {
  description = "URL del repositorio ECR privado del backend."
  value       = module.backend.ecr_repository_url
}

output "ecs_cluster_name" {
  description = "Nombre del clúster ECS Fargate."
  value       = module.backend.ecs_cluster_name
}

output "ecs_service_name" {
  description = "Nombre del servicio ECS Fargate."
  value       = module.backend.ecs_service_name
}

output "ecs_task_definition_family" {
  description = "Familia de la Task Definition de ECS."
  value       = module.backend.ecs_task_definition_family
}

output "alb_arn" {
  description = "ARN del Internal ALB."
  value       = module.backend.alb_arn
}

output "cloudfront_vpc_origin_id" {
  description = "ID del VPC Origin de CloudFront."
  value       = module.backend.cloudfront_vpc_origin_id
}

output "cloudfront_distribution_id" {
  description = "ID de la distribución CloudFront exclusiva del backend."
  value       = module.backend.cloudfront_distribution_id
}

output "cloudfront_domain_name" {
  description = "Dominio asignado por CloudFront."
  value       = module.backend.cloudfront_domain_name
}

output "backend_url" {
  description = "URL pública HTTPS del backend vía CloudFront."
  value       = module.backend.backend_url
}

output "codebuild_project_name" {
  description = "Nombre del proyecto AWS CodeBuild del backend."
  value       = module.backend.codebuild_project_name
}

output "codebuild_role_arn" {
  description = "ARN del rol IAM de servicio para AWS CodeBuild del backend."
  value       = module.backend.codebuild_role_arn
}

output "dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB de métricas del backend."
  value       = module.backend.dynamodb_table_name
}

output "dynamodb_table_arn" {
  description = "ARN de la tabla DynamoDB de métricas del backend."
  value       = module.backend.dynamodb_table_arn
}

output "agents_dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB de agentes registrados del backend."
  value       = module.backend.agents_dynamodb_table_name
}

output "agents_dynamodb_table_arn" {
  description = "ARN de la tabla DynamoDB de agentes registrados del backend."
  value       = module.backend.agents_dynamodb_table_arn
}

output "kms_key_arn" {
  description = "ARN de la clave KMS CMK del backend (ECR, CloudWatch Logs y DynamoDB)."
  value       = module.backend.kms_key_arn
}
