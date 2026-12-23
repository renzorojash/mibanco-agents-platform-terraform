variable "project_name" {
  description = "Prefijo base para nombrar los recursos del backend."
  type        = string
}

variable "ambiente" {
  description = "Ambiente (prod, dev, qa) usado en nombres de recursos."
  type        = string

  validation {
    condition     = contains(["dev", "qa", "prod"], var.ambiente)
    error_message = "ambiente debe ser dev, qa o prod."
  }
}

variable "vpc_id" {
  description = "ID de la VPC privada donde se despliegan el ALB interno y las tareas ECS Fargate."
  type        = string
}

variable "private_subnet_ids" {
  description = "Lista de IDs de subredes privadas (mínimo 2 en distintas AZ) para el ALB interno y ECS Fargate."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "private_subnet_ids debe incluir al menos 2 subredes en distintas AZs para el ALB interno y ECS Fargate."
  }
}

variable "container_port" {
  description = "Puerto HTTP que expone el contenedor Spring Boot."
  type        = number
  default     = 8080
}

variable "health_check_path" {
  description = "Ruta HTTP de health check en el Target Group del ALB interno."
  type        = string
  default     = "/actuator/health"
}

variable "image_tag" {
  description = "Tag inicial de la imagen Docker en ECR para la definición de tarea ECS."
  type        = string
  default     = "latest"
}

variable "task_cpu" {
  description = "Unidades de CPU para la tarea Fargate (ej. 512 = 0.5 vCPU)."
  type        = number
  default     = 512
}

variable "task_memory" {
  description = "Memoria en MiB para la tarea Fargate (ej. 1024 = 1 GiB)."
  type        = number
  default     = 1024
}

variable "desired_count" {
  description = "Número deseado de tareas ECS Fargate en ejecución."
  type        = number
  default     = 2
}

variable "spring_profiles_active" {
  description = "Perfil activo de Spring Boot (SPRING_PROFILES_ACTIVE)."
  type        = string
  default     = "prod"
}

variable "allowed_origins" {
  description = "Orígenes permitidos para CORS (ALLOWED_ORIGINS), separados por coma."
  type        = string
  default     = ""
}

variable "environment_variables" {
  description = "Variables de entorno adicionales para el contenedor del backend."
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Mapa de secretos (NOMBRE_ENV => ARN de AWS Secrets Manager) inyectados de forma segura en ECS."
  type        = map(string)
  default     = {}
}

variable "origin_verify_header_value" {
  description = "Valor secreto para la cabecera X-Origin-Verify entre CloudFront y el Internal ALB. Vacío desactiva la validación."
  type        = string
  default     = ""
  sensitive   = true
}

variable "min_capacity" {
  description = "Número mínimo de tareas ECS Fargate para Auto Scaling."
  type        = number
  default     = 1
}

variable "max_capacity" {
  description = "Número máximo de tareas ECS Fargate para Auto Scaling."
  type        = number
  default     = 4
}

variable "cpu_target_value" {
  description = "Porcentaje objetivo de CPU promedio para el Auto Scaling de ECS Fargate."
  type        = number
  default     = 70
}

variable "log_retention_days" {
  description = "Días de retención de logs en CloudWatch Logs."
  type        = number
  default     = 365
}

variable "enable_deletion_protection" {
  description = "Habilita la protección contra borrado en el ALB interno."
  type        = bool
  default     = false
}

variable "domain_name" {
  description = "Dominio personalizado para el backend (ej. api.agente.mibanco.com). Vacío usa el dominio por defecto de CloudFront."
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "ID de la Hosted Zone en Route 53 (requerido si domain_name está definido)."
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "ARN del certificado ACM en us-east-1 para CloudFront (requerido si domain_name está definido)."
  type        = string
  default     = ""
}

variable "cloudfront_price_class" {
  description = "Price class de la distribución CloudFront."
  type        = string
  default     = "PriceClass_100"
}

variable "web_acl_id" {
  description = "ARN del Web ACL de AWS WAFv2 para asociar a CloudFront (opcional)."
  type        = string
  default     = ""
}

variable "enable_codebuild" {
  description = "Habilita el proyecto AWS CodeBuild y su rol IAM para compilar y desplegar el backend en ECR/ECS."
  type        = bool
  default     = true
}

variable "codebuild_compute_type" {
  description = "Tipo de cómputo de CodeBuild para el backend (ej. BUILD_GENERAL1_SMALL, BUILD_GENERAL1_MEDIUM)."
  type        = string
  default     = "BUILD_GENERAL1_MEDIUM"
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

variable "iam_role_path" {
  description = "Ruta IAM para los roles de carga (/carga/)."
  type        = string
  default     = "/carga/"
}

variable "permissions_boundary_arn" {
  description = "ARN del límite de permisos (pb-carga-trabajo) para todos los roles IAM creados."
  type        = string
  default     = ""
}

variable "enable_dynamodb" {
  description = "Habilita la creación de la tabla DynamoDB de métricas y los permisos CRUD en el rol de tarea ECS."
  type        = bool
  default     = true
}

variable "dynamodb_table_suffix" {
  description = "Sufijo para el nombre de la tabla DynamoDB (<project_name>-<suffix>-<ambiente>)."
  type        = string
  default     = "metrics"
}

variable "dynamodb_hash_key" {
  description = "Nombre del atributo Partition Key (hash_key) de la tabla DynamoDB."
  type        = string
  default     = "PK"
}

variable "dynamodb_hash_key_type" {
  description = "Tipo del Partition Key en DynamoDB (S, N o B)."
  type        = string
  default     = "S"

  validation {
    condition     = contains(["S", "N", "B"], var.dynamodb_hash_key_type)
    error_message = "dynamodb_hash_key_type debe ser S, N o B."
  }
}

variable "dynamodb_range_key" {
  description = "Nombre del atributo Sort Key (range_key) de la tabla DynamoDB. Vacío deshabilita Sort Key."
  type        = string
  default     = "SK"
}

variable "dynamodb_range_key_type" {
  description = "Tipo del Sort Key en DynamoDB (S, N o B)."
  type        = string
  default     = "S"

  validation {
    condition     = contains(["S", "N", "B"], var.dynamodb_range_key_type)
    error_message = "dynamodb_range_key_type debe ser S, N o B."
  }
}

variable "dynamodb_deletion_protection_enabled" {
  description = "Habilita la protección contra borrado en la tabla DynamoDB."
  type        = bool
  default     = false
}

variable "dynamodb_point_in_time_recovery_enabled" {
  description = "Habilita Point-in-Time Recovery (PITR) en la tabla DynamoDB."
  type        = bool
  default     = true
}

variable "enable_agents_dynamodb" {
  description = "Habilita la creación de la tabla DynamoDB para el catálogo de agentes registrados y los permisos CRUD en el rol de tarea ECS."
  type        = bool
  default     = true
}

variable "agents_dynamodb_table_suffix" {
  description = "Sufijo para el nombre de la tabla DynamoDB de agentes registrados (<project_name>-<suffix>-<ambiente>)."
  type        = string
  default     = "agents"
}

variable "agents_dynamodb_hash_key" {
  description = "Nombre del atributo Partition Key (hash_key) de la tabla DynamoDB de agentes registrados."
  type        = string
  default     = "id"
}

variable "agents_dynamodb_hash_key_type" {
  description = "Tipo del Partition Key en la tabla DynamoDB de agentes registrados (S, N o B)."
  type        = string
  default     = "S"

  validation {
    condition     = contains(["S", "N", "B"], var.agents_dynamodb_hash_key_type)
    error_message = "agents_dynamodb_hash_key_type debe ser S, N o B."
  }
}

variable "agents_dynamodb_deletion_protection_enabled" {
  description = "Habilita la protección contra borrado en la tabla DynamoDB de agentes registrados."
  type        = bool
  default     = false
}

variable "agents_dynamodb_point_in_time_recovery_enabled" {
  description = "Habilita Point-in-Time Recovery (PITR) en la tabla DynamoDB de agentes registrados."
  type        = bool
  default     = true
}

variable "additional_dynamodb_table_arns" {
  description = "ARNs adicionales de tablas DynamoDB a las que el rol de tarea ECS tendrá acceso CRUD (ej. otras tablas o arn:aws:dynamodb:region:account:table/*)."
  type        = list(string)
  default     = []
}

variable "additional_dynamodb_kms_key_arns" {
  description = "ARNs de claves KMS CMK asociadas a las tablas DynamoDB adicionales."
  type        = list(string)
  default     = []
}

variable "agent_registry_id" {
  description = "ID del AWS Agent Registry para consultar el catálogo oficial de agentes (opcional)."
  type        = string
  default     = ""
}

variable "evaluations_dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB externa de evaluaciones CI/CD (solo lectura desde el rol de tarea ECS)."
  type        = string
  default     = ""
}

variable "evaluations_s3_bucket_name" {
  description = "Nombre del bucket S3 externo de resultados/evidencia de evaluaciones CI/CD (solo lectura sobre evaluations/*)."
  type        = string
  default     = ""
}

variable "evaluations_kms_key_arn" {
  description = "ARN de la clave KMS CMK con la que están cifrados la tabla y el bucket de evaluaciones CI/CD (solo kms:Decrypt/DescribeKey)."
  type        = string
  default     = ""
}
