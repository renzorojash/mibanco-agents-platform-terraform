provider "aws" {
  region              = local.account.region
  allowed_account_ids = [local.account.account_id]

  default_tags {
    tags = local.tags
  }
}

# Activa la comprobación del proveedor raíz también con el proveedor interno del stack.
data "aws_caller_identity" "deployment" {
  lifecycle {
    postcondition {
      condition     = self.account_id == local.account.account_id
      error_message = "El despliegue de frontend solo admite la cuenta independiente configurada."
    }
  }
}
