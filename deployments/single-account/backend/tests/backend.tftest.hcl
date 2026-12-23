mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "594207707372" }
  }

  mock_data "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:us-east-2:594207707372:key/d9bb6c15-cec7-4778-bf53-cac9abb3288a"
    }
  }

  mock_resource "aws_vpc" {
    defaults = {
      id = "vpc-0123456789abcdef0"
    }
  }

  mock_resource "aws_subnet" {
    defaults = {
      id = "subnet-11111111"
    }
  }

  mock_resource "aws_route_table" {
    defaults = {
      id = "rtb-11111111"
    }
  }

  mock_resource "aws_nat_gateway" {
    defaults = {
      id = "nat-11111111"
    }
  }
}

override_module {
  target = module.backend
  outputs = {
    ecr_repository_url         = "594207707372.dkr.ecr.us-east-2.amazonaws.com/mibanco-agentic-platform-be-dev"
    ecs_cluster_name           = "mibanco-agentic-platform-be-cluster-dev"
    ecs_service_name           = "mibanco-agentic-platform-be-svc-dev"
    ecs_task_definition_family = "mibanco-agentic-platform-be-dev"
    alb_arn                    = "arn:aws:elasticloadbalancing:us-east-2:594207707372:loadbalancer/app/alb-mibanco-ag-be-dev/1234567890abcdef"
    cloudfront_vpc_origin_id   = "vo_1234567890abcdef"
    cloudfront_distribution_id = "E1234567890ABC"
    cloudfront_domain_name     = "d111111abcdef8.cloudfront.net"
    backend_url                = "https://d111111abcdef8.cloudfront.net"
    codebuild_project_name     = "mibanco-agentic-platform-be-deploy-dev"
    codebuild_role_arn         = "arn:aws:iam::594207707372:role/carga/mibanco-agentic-platform-be-codebuild-dev"
    dynamodb_table_name        = "mibanco-agentic-platform-metrics-dev"
    dynamodb_table_arn         = "arn:aws:dynamodb:us-east-2:594207707372:table/mibanco-agentic-platform-metrics-dev"
    agents_dynamodb_table_name = "mibanco-agentic-platform-agents-dev"
    agents_dynamodb_table_arn  = "arn:aws:dynamodb:us-east-2:594207707372:table/mibanco-agentic-platform-agents-dev"
    kms_key_arn                = "arn:aws:kms:us-east-2:594207707372:key/12345678-1234-1234-1234-123456789012"
  }
}

run "single_account_backend_plan" {
  command = plan

  assert {
    condition     = output.ecr_repository_url == module.backend.ecr_repository_url && output.cloudfront_distribution_id == module.backend.cloudfront_distribution_id && output.codebuild_project_name == module.backend.codebuild_project_name && output.dynamodb_table_name == "mibanco-agentic-platform-metrics-dev"
    error_message = "El root debe exponer las salidas del stack de backend incluyendo CodeBuild y DynamoDB."
  }

  assert {
    condition     = aws_vpc_endpoint.s3.vpc_endpoint_type == "Gateway" && aws_vpc_endpoint.s3.service_name == "com.amazonaws.us-east-2.s3"
    error_message = "El backend debe crear su propio Gateway Endpoint de S3 asociado a sus tablas de rutas dedicadas."
  }

  assert {
    condition     = local.account.account_id == "594207707372" && local.account.region == "us-east-2"
    error_message = "El root debe leer la cuenta y región desde account.json."
  }
}
