mock_provider "aws" {}

variables {
  region = "<región D2>"
  owner  = "plataforma"
  costo  = "cc-001"
}

run "bucket_seguro" {
  command = apply

  assert {
    condition     = aws_s3_bucket_versioning.estado.versioning_configuration[0].status == "Enabled"
    error_message = "El versionado debe estar Enabled."
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.estado.rule).apply_server_side_encryption_by_default[0].sse_algorithm == "aws:kms"
    error_message = "El cifrado debe ser aws:kms."
  }

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.estado.block_public_acls,
      aws_s3_bucket_public_access_block.estado.block_public_policy,
      aws_s3_bucket_public_access_block.estado.ignore_public_acls,
      aws_s3_bucket_public_access_block.estado.restrict_public_buckets,
    ])
    error_message = "Los cuatro bloqueos de acceso público deben estar activos."
  }

  assert {
    condition = anytrue([
      for s in jsondecode(aws_s3_bucket_policy.estado.policy).Statement :
      s.Effect == "Deny" && s.Condition.Bool["aws:SecureTransport"] == "false"
    ])
    error_message = "La política del bucket debe denegar aws:SecureTransport = false."
  }

  assert {
    condition     = aws_kms_key.estado.enable_key_rotation
    error_message = "La CMK debe tener rotación habilitada."
  }
}
