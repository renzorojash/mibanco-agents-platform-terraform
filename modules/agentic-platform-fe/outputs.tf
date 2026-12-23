output "s3_bucket_name" {
  description = "Nombre del bucket S3 privado para subir el bundle del frontend."
  value       = aws_s3_bucket.frontend.id
}

output "cloudfront_distribution_id" {
  description = "ID de la distribución de CloudFront."
  value       = aws_cloudfront_distribution.frontend.id
}

output "cloudfront_domain_name" {
  description = "Dominio asignado por CloudFront."
  value       = aws_cloudfront_distribution.frontend.domain_name
}

output "frontend_url" {
  description = "URL pública del frontend."
  value       = local.use_custom_domain ? "https://${var.domain_name}" : "https://${aws_cloudfront_distribution.frontend.domain_name}"
}

output "codebuild_project_name" {
  description = "Nombre del proyecto AWS CodeBuild del frontend."
  value       = try(aws_codebuild_project.frontend[0].name, null)
}

output "codebuild_role_arn" {
  description = "ARN del rol IAM de servicio para AWS CodeBuild del frontend."
  value       = try(aws_iam_role.codebuild[0].arn, null)
}
