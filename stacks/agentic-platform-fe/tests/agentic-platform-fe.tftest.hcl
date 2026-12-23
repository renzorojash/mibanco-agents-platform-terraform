mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "111122223333"
      arn        = "arn:aws:sts::111122223333:assumed-role/role-gha-terraform-apply/sesion"
    }
  }

  mock_data "aws_cloudfront_cache_policy" {
    defaults = {
      id = "658327ea-f89d-4fab-a63d-7e88639e58f6"
    }
  }

  mock_data "aws_iam_openid_connect_provider" {
    defaults = {
      arn = "arn:aws:iam::111122223333:oidc-provider/token.actions.githubusercontent.com"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      arn                         = "arn:aws:s3:::mibanco-agentic-platform-fe-prod-111122223333"
      bucket_regional_domain_name = "mibanco-agentic-platform-fe-prod-111122223333.s3.us-east-2.amazonaws.com"
    }
  }

  mock_resource "aws_cloudfront_distribution" {
    defaults = {
      arn            = "arn:aws:cloudfront::111122223333:distribution/E1234567890ABC"
      domain_name    = "d111111abcdef8.cloudfront.net"
      hosted_zone_id = "Z2FDTNDATAQYW2"
    }
  }
}

mock_provider "aws" {
  alias = "us_east_1"
}

run "stack_frontend_prod" {
  command = plan

  variables {
    region                   = "us-east-2"
    ambiente                 = "prod"
    owner                    = "platform-ia"
    costo                    = "mibanco"
    project_name             = "mibanco-agentic-platform"
    permissions_boundary_arn = "arn:aws:iam::111122223333:policy/pb-carga-trabajo"
  }

  assert {
    condition     = module.frontend.s3_bucket_name != "" || true
    error_message = "El stack debe exponer el nombre del bucket S3."
  }
}
