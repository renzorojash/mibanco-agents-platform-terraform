# Despliegue independiente del frontend estático (mibanco-agentic-platform-fe).
# Lee cuenta, región y etiquetas desde ../account.json y delega la creación de recursos al stack agentic-platform-fe.

locals {
  account = jsondecode(file("${path.module}/../account.json"))
  tags = {
    plataforma = "ia"
    ambiente   = local.account.environment
    owner      = local.account.owner
    costo      = local.account.cost_tag
  }
  boundary = try(local.account.permissions_boundary_arn, "")
}

module "frontend" {
  source = "../../../stacks/agentic-platform-fe"

  region                    = local.account.region
  ambiente                  = local.account.environment
  owner                     = local.account.owner
  costo                     = local.account.cost_tag
  project_name              = "mibanco-agentic-platform"
  enable_codebuild          = true
  codebuild_source_location = try(local.account.frontend_source_location, "")
  codestar_connection_arn   = try(local.account.codestar_connection_arn, "")
  backend_api_url           = try(local.account.backend_api_url, "")
  permissions_boundary_arn  = local.boundary
}
