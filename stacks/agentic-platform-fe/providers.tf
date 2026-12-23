provider "aws" {
  region = var.region

  # Etiquetas comunes de la plataforma (todas las cuentas).
  default_tags {
    tags = {
      plataforma = "ia"
      ambiente   = var.ambiente
      owner      = var.owner
      costo      = var.costo
    }
  }
}

# CloudFront exige que los certificados ACM estén en us-east-1.
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = {
      plataforma = "ia"
      ambiente   = var.ambiente
      owner      = var.owner
      costo      = var.costo
    }
  }
}
