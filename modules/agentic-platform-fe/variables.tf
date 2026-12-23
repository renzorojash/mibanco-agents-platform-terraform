variable "project_name" {
  description = "Prefijo base del proyecto para nombrar recursos (ej. mibanco-agentic-platform)."
  type        = string
}

variable "ambiente" {
  description = "Ambiente de despliegue (dev, qa, prod)."
  type        = string
}

variable "domain_name" {
  description = "Dominio personalizado para el frontend (ej. agentes.mibanco.com). Vacío usa el dominio por defecto de CloudFront."
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "ID de la Hosted Zone en Route 53 (requerido si domain_name está definido)."
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "ARN del certificado ACM en us-east-1 (requerido si domain_name está definido)."
  type        = string
  default     = ""
}

variable "cloudfront_price_class" {
  description = "Price class de CloudFront (PriceClass_100, PriceClass_200, PriceClass_All)."
  type        = string
  default     = "PriceClass_100"
}

variable "enable_codebuild" {
  description = "Habilita el proyecto AWS CodeBuild y su rol IAM para compilar y desplegar el frontend en S3/CloudFront."
  type        = bool
  default     = true
}

variable "codebuild_compute_type" {
  description = "Tipo de cómputo de CodeBuild para el frontend (ej. BUILD_GENERAL1_SMALL)."
  type        = string
  default     = "BUILD_GENERAL1_SMALL"
}

variable "codebuild_source_location" {
  description = "URL del repositorio fuente para CodeBuild (vacío usa NO_SOURCE con buildspec embebido)."
  type        = string
  default     = ""
}

variable "codestar_connection_arn" {
  description = "ARN de la conexión AWS CodeConnections para acceder al repositorio privado (opcional)."
  type        = string
  default     = ""
}

variable "backend_api_url" {
  description = "URL pública del backend (VITE_API_BASE_URL) inyectada durante el build de CodeBuild."
  type        = string
  default     = ""
}

variable "iam_role_path" {
  description = "Ruta IAM para el rol de despliegue (/carga/ requerido por pb-gha-terraform)."
  type        = string
  default     = "/carga/"
}

variable "permissions_boundary_arn" {
  description = "ARN del límite de permisos IAM (pb-carga-trabajo)."
  type        = string
  default     = ""
}

variable "web_acl_id" {
  description = "ARN del Web ACL de AWS WAFv2 para asociar a CloudFront (opcional)."
  type        = string
  default     = ""
}
