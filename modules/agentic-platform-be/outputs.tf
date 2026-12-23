output "ecr_repository_url" {
  description = "URL del repositorio ECR privado del backend."
  value       = aws_ecr_repository.backend.repository_url
}

output "ecr_repository_arn" {
  description = "ARN del repositorio ECR privado del backend."
  value       = aws_ecr_repository.backend.arn
}

output "ecs_cluster_name" {
  description = "Nombre del clúster ECS Fargate."
  value       = aws_ecs_cluster.backend.name
}

output "ecs_service_name" {
  description = "Nombre del servicio ECS Fargate."
  value       = aws_ecs_service.backend.name
}

output "ecs_task_definition_family" {
  description = "Familia de la Task Definition de ECS."
  value       = aws_ecs_task_definition.backend.family
}

output "alb_arn" {
  description = "ARN del Internal ALB."
  value       = aws_lb.backend.arn
}

output "alb_dns_name" {
  description = "DNS interno del ALB."
  value       = aws_lb.backend.dns_name
}

output "cloudfront_vpc_origin_id" {
  description = "ID del VPC Origin de CloudFront."
  value       = aws_cloudfront_vpc_origin.backend.id
}

output "cloudfront_distribution_id" {
  description = "ID de la distribución CloudFront exclusiva del backend."
  value       = aws_cloudfront_distribution.backend.id
}

output "cloudfront_domain_name" {
  description = "Dominio asignado por CloudFront."
  value       = aws_cloudfront_distribution.backend.domain_name
}

output "backend_url" {
  description = "URL pública HTTPS del backend vía CloudFront."
  value       = local.use_custom_domain ? "https://${var.domain_name}" : "https://${aws_cloudfront_distribution.backend.domain_name}"
}

output "codebuild_project_name" {
  description = "Nombre del proyecto AWS CodeBuild del backend."
  value       = try(aws_codebuild_project.backend[0].name, null)
}

output "codebuild_role_arn" {
  description = "ARN del rol IAM de servicio para AWS CodeBuild del backend."
  value       = try(aws_iam_role.codebuild[0].arn, null)
}

output "dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB de métricas del backend."
  value       = try(aws_dynamodb_table.metrics[0].name, null)
}

output "dynamodb_table_arn" {
  description = "ARN de la tabla DynamoDB de métricas del backend."
  value       = try(aws_dynamodb_table.metrics[0].arn, null)
}

output "agents_dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB de agentes registrados del backend."
  value       = try(aws_dynamodb_table.agents[0].name, null)
}

output "agents_dynamodb_table_arn" {
  description = "ARN de la tabla DynamoDB de agentes registrados del backend."
  value       = try(aws_dynamodb_table.agents[0].arn, null)
}

output "kms_key_arn" {
  description = "ARN de la clave KMS CMK del backend (ECR, CloudWatch Logs y DynamoDB)."
  value       = aws_kms_key.backend.arn
}
