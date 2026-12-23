output "s3_bucket_name" {
  description = "Nombre del bucket S3 privado para subir el bundle del frontend."
  value       = module.frontend.s3_bucket_name
}

output "cloudfront_distribution_id" {
  description = "ID de la distribución de CloudFront."
  value       = module.frontend.cloudfront_distribution_id
}

output "cloudfront_domain_name" {
  description = "Dominio asignado por CloudFront."
  value       = module.frontend.cloudfront_domain_name
}

output "frontend_url" {
  description = "URL pública del frontend."
  value       = module.frontend.frontend_url
}

output "codebuild_project_name" {
  description = "Nombre del proyecto AWS CodeBuild del frontend."
  value       = module.frontend.codebuild_project_name
}

output "codebuild_role_arn" {
  description = "ARN del rol IAM de servicio para AWS CodeBuild del frontend."
  value       = module.frontend.codebuild_role_arn
}
