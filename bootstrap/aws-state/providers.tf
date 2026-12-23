provider "aws" {
  region = var.region

  # Etiquetas comunes de la plataforma.
  default_tags {
    tags = {
      plataforma = "ia"
      ambiente   = var.ambiente
      owner      = var.owner
      costo      = var.costo
    }
  }
}
