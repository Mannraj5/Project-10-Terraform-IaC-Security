mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "111111111111"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "ap-southeast-2"
    }
  }
}

variables {
  name  = "p10-test-trail"
  owner = "manraj"
}

run "trail_covers_all_regions_with_validation" {
  command = plan

  assert {
    condition     = aws_cloudtrail.this.is_multi_region_trail && aws_cloudtrail.this.include_global_service_events
    error_message = "The trail must cover every Region and global services such as IAM."
  }

  assert {
    condition     = aws_cloudtrail.this.enable_log_file_validation
    error_message = "Log file validation must be on, so tampering with log files can be detected."
  }

  assert {
    condition     = aws_cloudtrail.this.enable_logging
    error_message = "Logging must be on."
  }
}

run "bucket_policy_names_this_trail" {
  command = apply

  assert {
    condition     = local.trail_arn == "arn:aws:cloudtrail:ap-southeast-2:111111111111:trail/p10-test-trail"
    error_message = "The ARN given to the bucket policy must be exactly this trail's ARN."
  }

  assert {
    condition     = aws_cloudtrail.this.s3_bucket_name == module.log_bucket.id
    error_message = "The trail must write to the module's own hardened bucket."
  }
}
