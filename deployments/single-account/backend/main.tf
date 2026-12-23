# Despliegue independiente y autocontenido del backend Java Spring Boot (mibanco-agentic-platform-be).
# Lee cuenta, región y etiquetas desde ../account.json y utiliza la VPC propia creada en network.tf.

locals {
  account = jsondecode(file("${path.module}/../account.json"))
  tags = {
    plataforma = "ia"
    ambiente   = local.account.environment
    owner      = local.account.owner
    costo      = local.account.cost_tag
  }
  boundary        = try(local.account.permissions_boundary_arn, "")
  allowed_origins = try(local.account.allowed_origins, "https://*.cloudfront.net,http://localhost:*")
}

module "backend" {
  source = "../../../stacks/agentic-platform-be"

  region                                      = local.account.region
  ambiente                                    = local.account.environment
  owner                                       = local.account.owner
  costo                                       = local.account.cost_tag
  project_name                                = "mibanco-agentic-platform"
  vpc_id                                      = aws_vpc.backend.id
  private_subnet_ids                          = aws_subnet.be_app[*].id
  spring_profiles_active                      = local.account.environment
  allowed_origins                             = local.allowed_origins
  desired_count                               = 1
  min_capacity                                = 1
  max_capacity                                = 2
  enable_codebuild                            = true
  codebuild_source_location                   = try(local.account.backend_source_location, "")
  codestar_connection_arn                     = try(local.account.codestar_connection_arn, "")
  permissions_boundary_arn                    = local.boundary
  enable_dynamodb                             = true
  dynamodb_deletion_protection_enabled        = local.account.environment == "prod"
  enable_agents_dynamodb                      = true
  agents_dynamodb_deletion_protection_enabled = local.account.environment == "prod"
  additional_dynamodb_table_arns              = try(local.account.additional_dynamodb_table_arns, [])
  additional_dynamodb_kms_key_arns            = try(local.account.additional_dynamodb_kms_key_arns, [])
  agent_registry_id                           = try(local.account.agent_registry_id, "")
}
