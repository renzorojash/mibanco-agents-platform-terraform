# Opcional: copia asíncrona CloudWatch -> Lambda -> DynamoDB (solo si enable_log_mirror = true y existen los log groups origen).
variable "enable_log_mirror" {
  description = "Habilita el despliegue de la Lambda log-mirror hacia DynamoDB."
  type        = bool
  default     = false
}

variable "log_mirror_kms_key_arn" {
  description = "ARN de la clave KMS CMK de DynamoDB/Lambda cuando enable_log_mirror = true."
  type        = string
  default     = ""
}

data "aws_dynamodb_table" "web_metrics" {
  count = var.enable_log_mirror ? 1 : 0
  name  = "mibanco-agentic-platform-metrics-${local.account.environment}"
}

locals {
  log_mirror_name        = "mibanco-agent-log-mirror-${local.account.environment}"
  log_mirror_kms_key_arn = var.log_mirror_kms_key_arn
  mirrored_log_groups = var.enable_log_mirror ? {
    otel   = "/mibanco/observability/agents/${local.account.environment}"
    worker = "/aws/codebuild/mibanco-ai-private-deployer-${local.account.environment}"
  } : {}
}

resource "aws_cloudwatch_log_group" "log_mirror" {
  count = var.enable_log_mirror ? 1 : 0
  #checkov:skip=CKV_AWS_338: Operational Lambda diagnostics contain no source logs; 30-day development retention limits storage while source logs retain their separate policy.
  name              = "/aws/lambda/${local.log_mirror_name}"
  retention_in_days = 30
  kms_key_id        = local.log_mirror_kms_key_arn != "" ? local.log_mirror_kms_key_arn : null
}

resource "aws_sqs_queue" "log_mirror_failures" {
  count                     = var.enable_log_mirror ? 1 : 0
  name                      = "${local.log_mirror_name}-failures"
  message_retention_seconds = 1209600
  sqs_managed_sse_enabled   = true
}

resource "aws_iam_role" "log_mirror" {
  count                = var.enable_log_mirror ? 1 : 0
  name                 = local.log_mirror_name
  path                 = "/carga/"
  permissions_boundary = local.boundary != "" ? local.boundary : null
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow", Action = "sts:AssumeRole"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "log_mirror" {
  count = var.enable_log_mirror ? 1 : 0
  name  = "write-filtered-agent-logs"
  role  = aws_iam_role.log_mirror[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect    = "Allow", Action = ["dynamodb:PutItem"]
          Resource  = data.aws_dynamodb_table.web_metrics[0].arn
          Condition = { "ForAllValues:StringLike" = { "dynamodb:LeadingKeys" = ["SERVICE#mibanco.*#DAY#*"] } }
        },
        {
          Effect   = "Allow", Action = ["logs:CreateLogStream", "logs:PutLogEvents"]
          Resource = "${aws_cloudwatch_log_group.log_mirror[0].arn}:*"
        },
        {
          Effect   = "Allow", Action = ["sqs:SendMessage"]
          Resource = aws_sqs_queue.log_mirror_failures[0].arn
        }
      ],
      local.log_mirror_kms_key_arn != "" ? [
        {
          Effect    = "Allow", Action = ["kms:Decrypt", "kms:GenerateDataKey"]
          Resource  = local.log_mirror_kms_key_arn
          Condition = { StringEquals = { "kms:ViaService" = "dynamodb.${local.account.region}.amazonaws.com" } }
        }
      ] : []
    )
  })
}

resource "aws_lambda_function" "log_mirror" {
  count = var.enable_log_mirror ? 1 : 0
  #checkov:skip=CKV_AWS_115: Account quota is 10 and Lambda reserves all 10 as unreserved; per-function reservations are unavailable. The account quota bounds concurrency.
  #checkov:skip=CKV_AWS_50: PassThrough avoids an additional trace export path; this worker copies sanitized technical records only.
  #checkov:skip=CKV_AWS_117: This function only calls the regional DynamoDB API; no inbound network listener or VPC access is needed.
  #checkov:skip=CKV_AWS_272: Deployment-owned deterministic ZIP; no external code packages or layers are accepted.
  function_name                  = local.log_mirror_name
  description                    = "Allowlisted technical agent logs for private web reporting; never stores prompts or answers"
  role                           = aws_iam_role.log_mirror[0].arn
  handler                        = "handler.handler"
  runtime                        = "python3.13"
  filename                       = "${path.module}/log-mirror/handler.zip"
  source_code_hash               = filebase64sha256("${path.module}/log-mirror/handler.zip")
  timeout                        = 120
  memory_size                    = 256
  reserved_concurrent_executions = -1
  kms_key_arn                    = local.log_mirror_kms_key_arn != "" ? local.log_mirror_kms_key_arn : null

  environment {
    variables = { TABLE_NAME = data.aws_dynamodb_table.web_metrics[0].name }
  }
  dead_letter_config {
    target_arn = aws_sqs_queue.log_mirror_failures[0].arn
  }
  tracing_config {
    mode = "PassThrough"
  }
  depends_on = [aws_iam_role_policy.log_mirror]
}

resource "aws_lambda_function_event_invoke_config" "log_mirror" {
  count                        = var.enable_log_mirror ? 1 : 0
  function_name                = aws_lambda_function.log_mirror[0].function_name
  maximum_event_age_in_seconds = 21600
  maximum_retry_attempts       = 2
}

resource "aws_lambda_permission" "log_mirror" {
  for_each       = local.mirrored_log_groups
  statement_id   = "AllowCloudWatch-${each.key}"
  action         = "lambda:InvokeFunction"
  function_name  = aws_lambda_function.log_mirror[0].function_name
  principal      = "logs.${local.account.region}.amazonaws.com"
  source_account = local.account.account_id
  source_arn     = "arn:aws:logs:${local.account.region}:${local.account.account_id}:log-group:${each.value}:*"
}

resource "aws_cloudwatch_log_subscription_filter" "log_mirror" {
  for_each        = local.mirrored_log_groups
  name            = "web-agent-log-copy"
  log_group_name  = each.value
  filter_pattern  = each.key == "worker" ? "{ $.real_inference = * }" : "{ $.body = \"agent.event\" }"
  destination_arn = aws_lambda_function.log_mirror[0].arn
  depends_on      = [aws_lambda_permission.log_mirror]
}

resource "aws_cloudwatch_metric_alarm" "log_mirror_errors" {
  count               = var.enable_log_mirror ? 1 : 0
  alarm_name          = "${local.log_mirror_name}-errors"
  alarm_description   = "Investigate log mirror failures and the encrypted failure queue; delivery is at least once"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  dimensions          = { FunctionName = aws_lambda_function.log_mirror[0].function_name }
}

output "dynamodb_table_arn" {
  value = try(data.aws_dynamodb_table.web_metrics[0].arn, null)
}
output "dynamodb_table_name" {
  value = try(data.aws_dynamodb_table.web_metrics[0].name, null)
}
output "agent_log_mirror_function" {
  value = try(aws_lambda_function.log_mirror[0].function_name, null)
}
