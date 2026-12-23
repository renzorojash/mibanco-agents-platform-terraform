# Tabla DynamoDB para métricas (OpenTelemetry) y política IAM CRUD para el rol de tarea ECS.

# Tabla DynamoDB cifrada con CMK KMS, facturación On-Demand y Point-in-Time Recovery habilitado.
resource "aws_dynamodb_table" "metrics" {
  count = var.enable_dynamodb ? 1 : 0

  name                        = "${var.project_name}-${var.dynamodb_table_suffix}-${var.ambiente}"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = var.dynamodb_hash_key
  range_key                   = var.dynamodb_range_key != "" ? var.dynamodb_range_key : null
  deletion_protection_enabled = var.dynamodb_deletion_protection_enabled

  attribute {
    name = var.dynamodb_hash_key
    type = var.dynamodb_hash_key_type
  }

  dynamic "attribute" {
    for_each = var.dynamodb_range_key != "" ? [1] : []
    content {
      name = var.dynamodb_range_key
      type = var.dynamodb_range_key_type
    }
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.backend.arn
  }

  point_in_time_recovery {
    enabled = var.dynamodb_point_in_time_recovery_enabled
  }

  tags = {
    Name = "${var.project_name}-${var.dynamodb_table_suffix}-${var.ambiente}"
  }
}

data "aws_iam_policy_document" "ecs_task_dynamodb" {
  count = var.enable_dynamodb ? 1 : 0

  statement {
    sid    = "AllowDynamoDBMetricsCRUD"
    effect = "Allow"
    actions = [
      "dynamodb:BatchGetItem",
      "dynamodb:BatchWriteItem",
      "dynamodb:ConditionCheckItem",
      "dynamodb:DeleteItem",
      "dynamodb:DescribeTable",
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:Query",
      "dynamodb:Scan",
      "dynamodb:UpdateItem",
    ]
    resources = [
      aws_dynamodb_table.metrics[0].arn,
      "${aws_dynamodb_table.metrics[0].arn}/index/*",
    ]
  }

  statement {
    sid    = "AllowKMSForDynamoDBMetrics"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:DescribeKey",
      "kms:Encrypt",
      "kms:GenerateDataKey",
      "kms:GenerateDataKeyWithoutPlaintext",
      "kms:ReEncryptFrom",
      "kms:ReEncryptTo",
    ]
    resources = [aws_kms_key.backend.arn]
  }
}

# Política IAM adjunta al rol de tarea ECS con permisos CRUD sobre la tabla DynamoDB y su clave KMS.
resource "aws_iam_role_policy" "ecs_task_dynamodb" {
  count = var.enable_dynamodb ? 1 : 0

  name   = "${var.project_name}-be-ecs-task-dynamodb-${var.ambiente}"
  role   = aws_iam_role.ecs_task.id
  policy = data.aws_iam_policy_document.ecs_task_dynamodb[0].json
}

# Tabla DynamoDB para el catálogo de agentes registrados, cifrada con CMK KMS, On-Demand y PITR habilitado.
resource "aws_dynamodb_table" "agents" {
  count = var.enable_agents_dynamodb ? 1 : 0

  name                        = "${var.project_name}-${var.agents_dynamodb_table_suffix}-${var.ambiente}"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = var.agents_dynamodb_hash_key
  deletion_protection_enabled = var.agents_dynamodb_deletion_protection_enabled

  attribute {
    name = var.agents_dynamodb_hash_key
    type = var.agents_dynamodb_hash_key_type
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.backend.arn
  }

  point_in_time_recovery {
    enabled = var.agents_dynamodb_point_in_time_recovery_enabled
  }

  tags = {
    Name = "${var.project_name}-${var.agents_dynamodb_table_suffix}-${var.ambiente}"
  }
}

data "aws_iam_policy_document" "ecs_task_agents_dynamodb" {
  count = var.enable_agents_dynamodb ? 1 : 0

  statement {
    sid    = "AllowDynamoDBAgentsCRUD"
    effect = "Allow"
    actions = [
      "dynamodb:BatchGetItem",
      "dynamodb:BatchWriteItem",
      "dynamodb:ConditionCheckItem",
      "dynamodb:DeleteItem",
      "dynamodb:DescribeTable",
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:Query",
      "dynamodb:Scan",
      "dynamodb:UpdateItem",
    ]
    resources = [
      aws_dynamodb_table.agents[0].arn,
      "${aws_dynamodb_table.agents[0].arn}/index/*",
    ]
  }

  statement {
    sid    = "AllowKMSForDynamoDBAgents"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:DescribeKey",
      "kms:Encrypt",
      "kms:GenerateDataKey",
      "kms:GenerateDataKeyWithoutPlaintext",
      "kms:ReEncryptFrom",
      "kms:ReEncryptTo",
    ]
    resources = [aws_kms_key.backend.arn]
  }
}

# Política IAM adjunta al rol de tarea ECS con permisos CRUD sobre la tabla DynamoDB de agentes y su clave KMS.
resource "aws_iam_role_policy" "ecs_task_agents_dynamodb" {
  count = var.enable_agents_dynamodb ? 1 : 0

  name   = "${var.project_name}-be-ecs-task-agents-dynamodb-${var.ambiente}"
  role   = aws_iam_role.ecs_task.id
  policy = data.aws_iam_policy_document.ecs_task_agents_dynamodb[0].json
}

data "aws_iam_policy_document" "ecs_task_additional_dynamodb" {
  count = length(var.additional_dynamodb_table_arns) > 0 ? 1 : 0

  statement {
    sid    = "AllowAdditionalDynamoDBCRUD"
    effect = "Allow"
    actions = [
      "dynamodb:BatchGetItem",
      "dynamodb:BatchWriteItem",
      "dynamodb:ConditionCheckItem",
      "dynamodb:DeleteItem",
      "dynamodb:DescribeTable",
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:Query",
      "dynamodb:Scan",
      "dynamodb:UpdateItem",
    ]
    resources = concat(
      var.additional_dynamodb_table_arns,
      [for arn in var.additional_dynamodb_table_arns : "${arn}/index/*"]
    )
  }

  dynamic "statement" {
    for_each = length(var.additional_dynamodb_kms_key_arns) > 0 ? [1] : []
    content {
      sid    = "AllowKMSForAdditionalDynamoDB"
      effect = "Allow"
      actions = [
        "kms:Decrypt",
        "kms:DescribeKey",
        "kms:Encrypt",
        "kms:GenerateDataKey",
        "kms:GenerateDataKeyWithoutPlaintext",
        "kms:ReEncryptFrom",
        "kms:ReEncryptTo",
      ]
      resources = var.additional_dynamodb_kms_key_arns
    }
  }
}

# Política IAM opcional para otorgar acceso al rol ECS hacia tablas DynamoDB adicionales en la cuenta.
resource "aws_iam_role_policy" "ecs_task_additional_dynamodb" {
  count = length(var.additional_dynamodb_table_arns) > 0 ? 1 : 0

  name   = "${var.project_name}-be-ecs-task-additional-dynamodb-${var.ambiente}"
  role   = aws_iam_role.ecs_task.id
  policy = data.aws_iam_policy_document.ecs_task_additional_dynamodb[0].json
}
