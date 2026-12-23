variable "region" {
  description = "Región AWS principal del stack."
  type        = string
}

variable "ambiente" {
  description = "Ambiente (prod, dev, qa); se usa en la etiqueta `ambiente`."
  type        = string
}

variable "owner" {
  description = "Responsable del stack; se usa en la etiqueta `owner`."
  type        = string
}

variable "costo" {
  description = "Centro de costo; se usa en la etiqueta `costo`."
  type        = string
}

variable "project_name" {
  description = "Prefijo base para nombrar recursos del frontend."
  type        = string
  default     = "mibanco-agentic-platform"
}

variable "domain_name" {
  description = "Dominio personalizado para el frontend. Vacío usa el dominio por defecto de CloudFront."
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "ID de la Hosted Zone en Route 53 (requerido si domain_name está definido)."
  type        = string
  default     = ""
}

variable "cloudfront_price_class" {
  description = "Price class de CloudFront."
  type        = string
  default     = "PriceClass_100"
}

variable "enable_codebuild" {
  description = "Habilita el proyecto AWS CodeBuild y su rol IAM para compilar y desplegar el frontend."
  type        = bool
  default     = true
}

variable "codebuild_compute_type" {
  description = "Tipo de cómputo de CodeBuild para el frontend."
  type        = string
  default     = "BUILD_GENERAL1_SMALL"
}

variable "codebuild_source_location" {
  description = "URL del repositorio fuente para CodeBuild."
  type        = string
  default     = ""
}

variable "codestar_connection_arn" {
  description = "ARN de la conexión AWS CodeConnections (opcional)."
  type        = string
  default     = ""
}

variable "backend_api_url" {
  description = "URL pública del backend (VITE_API_BASE_URL) inyectada durante el build de CodeBuild."
  type        = string
  default     = ""
}

variable "iam_role_path" {
  description = "Ruta IAM para el rol de despliegue (/carga/)."
  type        = string
  default     = "/carga/"
}

variable "permissions_boundary_arn" {
  description = "ARN del límite de permisos pb-carga-trabajo."
  type        = string
  default     = ""
}

variable "web_acl_id" {
  description = "ARN del Web ACL de AWS WAFv2 para CloudFront (opcional)."
  type        = string
  default     = ""
}
