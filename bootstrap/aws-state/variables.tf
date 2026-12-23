variable "region" {
  description = "Región AWS donde se crean los recursos (cadena libre; en prod es un marcador hasta definir la región D2)."
  type        = string
}

variable "ambiente" {
  description = "Ambiente; se usa en la etiqueta `ambiente`."
  type        = string
  default     = "prod"
}

variable "owner" {
  description = "Responsable; se usa en la etiqueta `owner`."
  type        = string
}

variable "costo" {
  description = "Centro de costo; se usa en la etiqueta `costo`."
  type        = string
}

variable "bucket_name" {
  description = "Nombre del bucket S3 de estado de Terraform."
  type        = string
  default     = "mibanco-plataforma-ia-tfstate-prod"
}

variable "noncurrent_version_retention_days" {
  description = "Días que se conservan las versiones no vigentes del estado antes de expirar."
  type        = number
  default     = 90
}
