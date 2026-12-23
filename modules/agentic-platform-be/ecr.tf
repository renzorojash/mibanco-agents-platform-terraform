# Repositorio ECR privado del backend Spring Boot con escaneo al hacer push, cifrado KMS y política de ciclo de vida.

# Repositorio ECR privado donde CI/CD publica las imágenes Docker del backend Spring Boot.
resource "aws_ecr_repository" "backend" {
  #checkov:skip=CKV_AWS_51: Permite sobrescribir el tag latest en despliegues continuos de dev/qa; en prod se despliega por SHA.
  name                 = "${var.project_name}-be-${var.ambiente}"
  image_tag_mutability = "MUTABLE"
  force_delete         = var.ambiente != "prod"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "KMS"
    kms_key         = aws_kms_key.backend.arn
  }

  tags = {
    Name = "${var.project_name}-be-${var.ambiente}"
  }
}

# Política de ciclo de vida para limpiar imágenes sin tag (7 días) y conservar solo las últimas 20 etiquetadas.
resource "aws_ecr_lifecycle_policy" "backend" {
  repository = aws_ecr_repository.backend.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expirar imágenes sin etiqueta tras 7 días"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Conservar únicamente las últimas 20 imágenes etiquetadas"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v", "sha-", "latest"]
          countType     = "imageCountMoreThan"
          countNumber   = 20
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
