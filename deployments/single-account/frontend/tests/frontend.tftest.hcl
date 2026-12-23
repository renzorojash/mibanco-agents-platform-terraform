mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "366806316558" }
  }
}

override_module {
  target = module.frontend
  outputs = {
    s3_bucket_name             = "ia-platform-portal-fe-dev-366806316558"
    cloudfront_distribution_id = "E1234567890ABC"
    cloudfront_domain_name     = "d111111abcdef8.cloudfront.net"
    frontend_url               = "https://d111111abcdef8.cloudfront.net"
    codebuild_project_name     = "ia-platform-portal-fe-deploy-dev"
    codebuild_role_arn         = "arn:aws:iam::366806316558:role/carga/ia-platform-portal-fe-codebuild-dev"
  }
}

run "single_account_frontend_plan" {
  command = plan

  assert {
    condition     = output.s3_bucket_name == module.frontend.s3_bucket_name && output.cloudfront_distribution_id == module.frontend.cloudfront_distribution_id && output.codebuild_project_name == module.frontend.codebuild_project_name
    error_message = "El root debe exponer las salidas del stack de frontend."
  }

  assert {
    condition     = local.account.account_id == "366806316558" && local.account.region == "us-east-2"
    error_message = "El root debe leer la cuenta y región desde account.json."
  }
}
