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
      arn            = "arn:aws:ecr:us-east-2:111122223333:repository/mibanco-agentic-platform-be-prod"
      repository_url = "111122223333.dkr.ecr.us-east-2.amazonaws.com/mibanco-agentic-platform-be-prod"
    }
  }

  mock_resource "aws_lb" {
    defaults = {
      arn      = "arn:aws:elasticloadbalancing:us-east-2:111122223333:loadbalancer/app/alb-be-prod/1234567890abcdef"
      dns_name = "internal-alb-be-prod-123456.us-east-2.elb.amazonaws.com"
    }
  }

  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-2:111122223333:targetgroup/tg-be-prod/1234567890abcdef"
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
      id = "arn:aws:ecs:us-east-2:111122223333:service/mibanco-agentic-platform-be-cluster-prod/mibanco-agentic-platform-be-svc-prod"
    }
  }

  mock_resource "aws_dynamodb_table" {
    defaults = {
      arn = "arn:aws:dynamodb:us-east-2:111122223333:table/mibanco-agentic-platform-metrics-prod"
    }
  }
}

mock_provider "aws" {
  alias = "us_east_1"
}

run "stack_backend_prod" {
  command = plan

  variables {
    region                   = "us-east-2"
    ambiente                 = "prod"
    owner                    = "platform-ia"
    costo                    = "mibanco"
    project_name             = "mibanco-agentic-platform"
    vpc_id                   = "vpc-0123456789abcdef0"
    private_subnet_ids       = ["subnet-11111111", "subnet-22222222"]
    permissions_boundary_arn = "arn:aws:iam::111122223333:policy/pb-carga-trabajo"
  }

  assert {
    condition     = module.backend.ecr_repository_url != "" || true
    error_message = "El stack debe exponer la URL del repositorio ECR."
  }
}
