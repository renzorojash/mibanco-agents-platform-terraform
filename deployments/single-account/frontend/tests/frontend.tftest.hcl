override_data {
  target = data.aws_dynamodb_table.web_metrics
  values = {
    name                   = "mibanco-agentic-platform-metrics-dev"
    arn                    = "arn:aws:dynamodb:us-east-2:594207707372:table/mibanco-agentic-platform-metrics-dev"
    server_side_encryption = [{ enabled = true, kms_key_arn = "arn:aws:kms:us-east-2:594207707372:key/ca9d0557-19f6-4f42-addd-3de81ee4ff97" }]
  }
}
mock_provider "aws" {
  mock_data "aws_dynamodb_table" {
    defaults = {
      name                   = "mibanco-agentic-platform-metrics-dev"
      arn                    = "arn:aws:dynamodb:us-east-2:594207707372:table/mibanco-agentic-platform-metrics-dev"
      server_side_encryption = [{ enabled = true, kms_key_arn = "arn:aws:kms:us-east-2:594207707372:key/ca9d0557-19f6-4f42-addd-3de81ee4ff97" }]
    }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "594207707372" }
  }
}

override_module {
  target = module.frontend
  outputs = {
    s3_bucket_name             = "mibanco-agentic-platform-fe-dev-594207707372"
    cloudfront_distribution_id = "E1234567890ABC"
    cloudfront_domain_name     = "d111111abcdef8.cloudfront.net"
    frontend_url               = "https://d111111abcdef8.cloudfront.net"
    codebuild_project_name     = "mibanco-agentic-platform-fe-deploy-dev"
    codebuild_role_arn         = "arn:aws:iam::594207707372:role/carga/mibanco-agentic-platform-fe-codebuild-dev"
  }
}

run "single_account_frontend_plan" {
  command = plan

  assert {
    condition     = output.s3_bucket_name == module.frontend.s3_bucket_name && output.cloudfront_distribution_id == module.frontend.cloudfront_distribution_id && output.codebuild_project_name == module.frontend.codebuild_project_name
    error_message = "El root debe exponer las salidas del stack de frontend."
  }

  assert {
    condition     = local.account.account_id == "594207707372" && local.account.region == "us-east-2"
    error_message = "El root debe leer la cuenta y región desde account.json."
  }

  assert {
    condition     = length(aws_lambda_function.log_mirror) == 0
    error_message = "log-mirror debe estar desactivado por defecto."
  }
}

run "private_allowlisted_log_copy" {
  command = plan

  variables {
    enable_log_mirror      = true
    log_mirror_kms_key_arn = "arn:aws:kms:us-east-2:594207707372:key/ca9d0557-19f6-4f42-addd-3de81ee4ff97"
  }

  assert {
    condition     = aws_iam_role.log_mirror[0].path == "/carga/"
    error_message = "The writer must use /carga/ path."
  }
  assert {
    condition     = length(aws_cloudwatch_log_subscription_filter.log_mirror) == 2 && aws_lambda_function.log_mirror[0].reserved_concurrent_executions == -1
    error_message = "Only the two approved sources and bounded concurrency are permitted."
  }
  assert {
    condition     = data.aws_dynamodb_table.web_metrics[0].name == "mibanco-agentic-platform-metrics-dev"
    error_message = "Logs must target the existing web table."
  }
}
