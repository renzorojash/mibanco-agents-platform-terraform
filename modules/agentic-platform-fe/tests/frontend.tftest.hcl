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
      arn                         = "arn:aws:s3:::mibanco-agentic-platform-fe-dev-111122223333"
      bucket_regional_domain_name = "mibanco-agentic-platform-fe-dev-111122223333.s3.us-east-2.amazonaws.com"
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

run "base_sin_oidc_ni_dominio" {
  command = plan

  variables {
    project_name = "mibanco-agentic-platform"
    ambiente     = "dev"
  }

  assert {
    condition     = aws_s3_bucket.frontend.bucket == "mibanco-agentic-platform-fe-dev-111122223333"
    error_message = "El nombre del bucket S3 debe seguir el formato <project_name>-fe-<ambiente>-<account_id>."
  }

  assert {
    condition = (
      aws_s3_bucket_public_access_block.frontend.block_public_acls &&
      aws_s3_bucket_public_access_block.frontend.block_public_policy &&
      aws_s3_bucket_public_access_block.frontend.ignore_public_acls &&
      aws_s3_bucket_public_access_block.frontend.restrict_public_buckets
    )
    error_message = "El bucket S3 debe bloquear todo acceso público."
  }

  assert {
    condition     = one(aws_s3_bucket_ownership_controls.frontend.rule).object_ownership == "BucketOwnerEnforced"
    error_message = "El bucket S3 debe usar BucketOwnerEnforced."
  }

  assert {
    condition     = aws_cloudfront_distribution.frontend.http_version == "http2and3" && aws_cloudfront_distribution.frontend.default_root_object == "index.html"
    error_message = "CloudFront debe habilitar http2and3 y servir index.html por defecto."
  }

  assert {
    condition     = length(aws_codebuild_project.frontend) == 1 && aws_codebuild_project.frontend[0].name == "mibanco-agentic-platform-fe-deploy-dev"
    error_message = "Debe crearse el proyecto CodeBuild del frontend por defecto."
  }
}

run "con_codebuild_y_permissions_boundary" {
  command = plan

  variables {
    project_name             = "mibanco-agentic-platform"
    ambiente                 = "dev"
    permissions_boundary_arn = "arn:aws:iam::111122223333:policy/pb-carga-trabajo"
  }

  assert {
    condition     = aws_iam_role.codebuild[0].path == "/carga/"
    error_message = "El rol de CodeBuild debe crearse bajo el path /carga/."
  }

  assert {
    condition     = aws_iam_role.codebuild[0].permissions_boundary == "arn:aws:iam::111122223333:policy/pb-carga-trabajo"
    error_message = "El rol de CodeBuild debe tener el permissions_boundary configurado."
  }
}
