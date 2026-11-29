mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "111111111111"
    }
  }
}

variables {
  name_prefix = "p10-test-"
  owner       = "manraj"
  purpose     = "test"
}

run "blocks_all_public_access" {
  command = plan

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.this.block_public_acls,
      aws_s3_bucket_public_access_block.this.block_public_policy,
      aws_s3_bucket_public_access_block.this.ignore_public_acls,
      aws_s3_bucket_public_access_block.this.restrict_public_buckets,
    ])
    error_message = "All four public access block settings must be true."
  }

  assert {
    condition     = aws_s3_bucket_ownership_controls.this.rule[0].object_ownership == "BucketOwnerEnforced"
    error_message = "ACLs must be disabled (BucketOwnerEnforced)."
  }
}

run "versioned_and_encrypted" {
  command = plan

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Enabled"
    error_message = "Versioning must be on."
  }

  assert {
    condition     = [for r in aws_s3_bucket_server_side_encryption_configuration.this.rule : [for d in r.apply_server_side_encryption_by_default : d.sse_algorithm]][0][0] == "AES256"
    error_message = "Default encryption must be SSE-S3."
  }
}

run "owner_tag_set" {
  command = plan

  assert {
    condition     = aws_s3_bucket.this.tags["Owner"] == "manraj"
    error_message = "Owner tag missing."
  }
}

run "empty_owner_rejected" {
  command = plan

  variables {
    owner = " "
  }

  expect_failures = [var.owner]
}

run "policy_denies_plain_http" {
  command = apply

  assert {
    condition     = jsondecode(aws_s3_bucket_policy.this.policy).Statement[0].Sid == "DenyInsecureTransport"
    error_message = "The first statement must deny non-TLS access."
  }

  assert {
    condition     = length(jsondecode(aws_s3_bucket_policy.this.policy).Statement) == 1
    error_message = "Without a trail ARN there must be no CloudTrail statements."
  }
}

run "cloudtrail_write_is_scoped_to_one_trail" {
  command = apply

  variables {
    cloudtrail_source_arn = "arn:aws:cloudtrail:ap-southeast-2:111111111111:trail/p10-test"
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_s3_bucket_policy.this.policy).Statement :
      s.Condition.StringEquals["aws:SourceArn"] == "arn:aws:cloudtrail:ap-southeast-2:111111111111:trail/p10-test"
      if s.Effect == "Allow"
    ])
    error_message = "Every CloudTrail allow statement must be limited to the one trail ARN."
  }

  assert {
    condition     = length(jsondecode(aws_s3_bucket_policy.this.policy).Statement) == 3
    error_message = "Expected the TLS deny plus two CloudTrail statements."
  }
}

run "state_bucket_keeps_current_objects" {
  command = plan

  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.this.rule[0].expiration) == 0
    error_message = "With expire_current_days = null, current objects must never expire."
  }
}
