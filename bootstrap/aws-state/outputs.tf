output "bucket_name" {
  description = "Nombre del bucket de estado (va en envs/prod.s3.tfbackend)."
  value       = aws_s3_bucket.estado.bucket
}

output "bucket_arn" {
  description = "ARN del bucket de estado (entrada `state_bucket_arn` de bootstrap/aws-oidc)."
  value       = aws_s3_bucket.estado.arn
}

output "kms_key_arn" {
  description = "ARN de la CMK del estado (entrada `state_kms_key_arn` de bootstrap/aws-oidc)."
  value       = aws_kms_key.estado.arn
}
