mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "111122223333"
      arn        = "arn:aws:sts::111122223333:assumed-role/role-gha-terraform-apply/sesion"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-2"
    }
  }

  mock_data "aws_vpc" {
    defaults = {
      id         = "vpc-0123456789abcdef0"
      cidr_block = "10.76.0.0/22"
    }
  }

  mock_data "aws_ec2_managed_prefix_list" {
    defaults = {
      id = "pl-0123456789abcdef0"
    }
  }

  mock_data "aws_cloudfront_cache_policy" {
    defaults = {
      id = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad"
    }
  }

  mock_data "aws_cloudfront_origin_request_policy" {
    defaults = {
      id = "b689b0a8-53d0-40ab-baf2-68738e2966ac"
    }
  }

  mock_data "aws_iam_openid_connect_provider" {
    defaults = {
      arn = "arn:aws:iam::111122223333:oidc-provider/token.actions.githubusercontent.com"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      arn    = "arn:aws:kms:us-east-2:111122223333:key/12345678-1234-1234-1234-123456789012"
      key_id = "12345678-1234-1234-1234-123456789012"
    }
  }

  mock_resource "aws_ecr_repository" {
    defaults = {
      arn            = "arn:aws:ecr:us-east-2:111122223333:repository/mibanco-agentic-platform-be-dev"
      repository_url = "111122223333.dkr.ecr.us-east-2.amazonaws.com/mibanco-agentic-platform-be-dev"
    }
  }

  mock_resource "aws_lb" {
    defaults = {
      arn      = "arn:aws:elasticloadbalancing:us-east-2:111122223333:loadbalancer/app/alb-be-dev/1234567890abcdef"
      dns_name = "internal-alb-be-dev-123456.us-east-2.elb.amazonaws.com"
    }
  }

  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-2:111122223333:targetgroup/tg-be-dev/1234567890abcdef"
    }
  }

  mock_resource "aws_cloudfront_vpc_origin" {
    defaults = {
      id = "vo_1234567890abcdef"
    }
  }

  mock_resource "aws_cloudfront_distribution" {
    defaults = {
      arn            = "arn:aws:cloudfront::111122223333:distribution/E1234567890ABC"
      domain_name    = "d111111abcdef8.cloudfront.net"
      hosted_zone_id = "Z2FDTNDATAQYW2"
    }
  }

  mock_resource "aws_ecs_service" {
    defaults = {
      id = "arn:aws:ecs:us-east-2:111122223333:service/mibanco-agentic-platform-be-cluster-dev/mibanco-agentic-platform-be-svc-dev"
    }
  }

  mock_resource "aws_dynamodb_table" {
    defaults = {
      arn = "arn:aws:dynamodb:us-east-2:111122223333:table/mibanco-agentic-platform-metrics-dev"
    }
  }
}

run "base_vpc_origin_alb_ecs" {
  command = plan

  variables {
    project_name                    = "mibanco-agentic-platform"
    ambiente                        = "dev"
    vpc_id                          = "vpc-0123456789abcdef0"
    private_subnet_ids              = ["subnet-11111111", "subnet-22222222"]
    agent_registry_id               = "KGWLdH5lYhbKXfAk"
    evaluations_dynamodb_table_name = "agente-cicd-dev-registro"
    evaluations_s3_bucket_name      = "agente-cicd-resultados-dev-111122223333"
    evaluations_kms_key_arn         = "arn:aws:kms:us-east-2:111122223333:key/d9bb6c15-cec7-4778-bf53-cac9abb3288a"
  }

  assert {
    condition     = aws_lb.backend.internal == true && aws_lb.backend.drop_invalid_header_fields == true
    error_message = "El ALB debe ser interno y descartar cabeceras inválidas."
  }

  assert {
    condition     = aws_lb_target_group.backend.target_type == "ip" && aws_lb_target_group.backend.health_check[0].path == "/actuator/health"
    error_message = "El Target Group debe usar tipo ip y health check en /actuator/health."
  }

  assert {
    condition     = aws_ecs_service.backend.launch_type == "FARGATE" && aws_ecs_service.backend.network_configuration[0].assign_public_ip == false
    error_message = "El servicio ECS debe correr en Fargate sin IP pública."
  }

  assert {
    condition     = aws_cloudfront_distribution.backend.http_version == "http2and3"
    error_message = "CloudFront debe habilitar http2and3."
  }

  assert {
    condition     = length(aws_codebuild_project.backend) == 1 && aws_codebuild_project.backend[0].name == "mibanco-agentic-platform-be-deploy-dev"
    error_message = "Debe crearse el proyecto CodeBuild del backend por defecto."
  }

  assert {
    condition     = aws_dynamodb_table.metrics[0].name == "mibanco-agentic-platform-metrics-dev" && aws_dynamodb_table.metrics[0].billing_mode == "PAY_PER_REQUEST"
    error_message = "La tabla DynamoDB debe crearse con el nombre esperado y modo PAY_PER_REQUEST."
  }

  assert {
    condition     = aws_dynamodb_table.metrics[0].hash_key == "PK" && aws_dynamodb_table.metrics[0].range_key == "SK"
    error_message = "La tabla DynamoDB debe usar llaves genéricas PK y SK."
  }

  assert {
    condition     = aws_dynamodb_table.metrics[0].server_side_encryption[0].enabled == true && aws_dynamodb_table.metrics[0].point_in_time_recovery[0].enabled == true
    error_message = "La tabla DynamoDB debe tener cifrado KMS CMK y PITR habilitados."
  }

  assert {
    condition     = length(aws_iam_role_policy.ecs_task_dynamodb) == 1 && local.base_env_vars["DYNAMODB_TABLE_NAME"] == "mibanco-agentic-platform-metrics-dev"
    error_message = "El Task Role de ECS debe incluir política CRUD de DynamoDB y la Task Definition debe inyectar DYNAMODB_TABLE_NAME."
  }

  assert {
    condition     = length(aws_iam_role_policy.ecs_task_agent_registry) == 1 && local.base_env_vars["AGENT_REGISTRY_ID"] == "KGWLdH5lYhbKXfAk"
    error_message = "El Task Role de ECS debe incluir política de lectura sobre Agent Registry e inyectar AGENT_REGISTRY_ID."
  }

  assert {
    condition     = length(aws_iam_role_policy.ecs_task_evaluations_read) == 1 && local.base_env_vars["DYNAMODB_EVALUATIONS_TABLE_NAME"] == "agente-cicd-dev-registro" && local.base_env_vars["S3_EVALUATIONS_BUCKET_NAME"] == "agente-cicd-resultados-dev-111122223333"
    error_message = "El Task Role de ECS debe incluir política de solo lectura de Evaluaciones de IA (DynamoDB, S3 y KMS) e inyectar variables de entorno."
  }
}

run "con_codebuild_y_permissions_boundary" {
  command = plan

  variables {
    project_name             = "mibanco-agentic-platform"
    ambiente                 = "dev"
    vpc_id                   = "vpc-0123456789abcdef0"
    private_subnet_ids       = ["subnet-11111111", "subnet-22222222"]
    permissions_boundary_arn = "arn:aws:iam::111122223333:policy/pb-carga-trabajo"
  }

  assert {
    condition     = aws_iam_role.ecs_execution.path == "/carga/" && aws_iam_role.ecs_task.path == "/carga/" && aws_iam_role.codebuild[0].path == "/carga/"
    error_message = "Todos los roles IAM de carga deben crearse bajo /carga/."
  }

  assert {
    condition     = aws_iam_role.ecs_execution.permissions_boundary == "arn:aws:iam::111122223333:policy/pb-carga-trabajo" && aws_iam_role.codebuild[0].permissions_boundary == "arn:aws:iam::111122223333:policy/pb-carga-trabajo"
    error_message = "Los roles IAM deben tener asignado el permissions_boundary."
  }

  assert {
    condition     = aws_codebuild_project.backend[0].name == "mibanco-agentic-platform-be-deploy-dev" && aws_codebuild_project.backend[0].environment[0].privileged_mode == true
    error_message = "Debe crearse el proyecto CodeBuild del backend con privileged_mode habilitado para Docker."
  }
}

run "con_origin_verify_y_secrets" {
  command = plan

  variables {
    project_name               = "mibanco-agentic-platform"
    ambiente                   = "prod"
    vpc_id                     = "vpc-0123456789abcdef0"
    private_subnet_ids         = ["subnet-11111111", "subnet-22222222"]
    origin_verify_header_value = "secreto-cloudfront-alb"
    secrets = {
      DB_PASSWORD = "arn:aws:secretsmanager:us-east-2:111122223333:secret:be/db-pass"
    }
    min_capacity = 2
    max_capacity = 6
  }

  assert {
    condition     = length(aws_lb_listener_rule.origin_verify) == 1
    error_message = "Debe crearse la regla X-Origin-Verify en el ALB cuando origin_verify_header_value está definido."
  }

  assert {
    condition     = aws_appautoscaling_target.ecs.min_capacity == 2 && aws_appautoscaling_target.ecs.max_capacity == 6
    error_message = "El Auto Scaling de ECS debe respetar min_capacity y max_capacity."
  }

  assert {
    condition     = aws_dynamodb_table.agents[0].name == "mibanco-agentic-platform-agents-prod" && aws_dynamodb_table.agents[0].hash_key == "id" && aws_dynamodb_table.agents[0].deletion_protection_enabled == false
    error_message = "Debe crearse la tabla DynamoDB de agentes registrados con hash_key 'id'."
  }

  assert {
    condition     = local.base_env_vars["DYNAMODB_AGENTS_TABLE_NAME"] == "mibanco-agentic-platform-agents-prod" && aws_iam_role_policy.ecs_task_agents_dynamodb[0].name == "mibanco-agentic-platform-be-ecs-task-agents-dynamodb-prod"
    error_message = "La configuración de ECS debe incluir DYNAMODB_AGENTS_TABLE_NAME y la política IAM para la tabla de agentes."
  }
}
