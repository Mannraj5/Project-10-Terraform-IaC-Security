data "aws_caller_identity" "current" {}

# Same decisions as the checkov:skip lines below, in Trivy's IDs (registers/suppressions.md).
#trivy:ignore:AWS-0089
resource "aws_s3_bucket" "this" {
  #checkov:skip=CKV_AWS_18:S-01 server access logging needs a second bucket per bucket; CloudTrail already records the API calls
  #checkov:skip=CKV_AWS_144:S-02 cross-Region replication would break the Sydney-only data residency rule
  #checkov:skip=CKV_AWS_145:S-03 SSE-S3 instead of a customer managed KMS key keeps the lab free (a key is US$1 a month)
  #checkov:skip=CKV2_AWS_62:S-04 nothing consumes S3 event notifications in this lab
  bucket_prefix = var.name_prefix
  force_destroy = var.force_destroy

  tags = merge(var.tags, {
    Owner   = var.owner
    Purpose = var.purpose
  })
}

resource "aws_s3_bucket_ownership_controls" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

#trivy:ignore:AWS-0132
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "tidy-up"
    status = "Enabled"

    filter {}

    dynamic "expiration" {
      for_each = var.expire_current_days == null ? [] : [var.expire_current_days]
      content {
        days = expiration.value
      }
    }

    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

locals {
  deny_insecure_transport = {
    Sid       = "DenyInsecureTransport"
    Effect    = "Deny"
    Principal = "*"
    Action    = "s3:*"
    Resource  = [aws_s3_bucket.this.arn, "${aws_s3_bucket.this.arn}/*"]
    Condition = { Bool = { "aws:SecureTransport" = "false" } }
  }

  cloudtrail_statements = var.cloudtrail_source_arn == null ? [] : [
    {
      Sid       = "CloudTrailAclCheck"
      Effect    = "Allow"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Action    = "s3:GetBucketAcl"
      Resource  = aws_s3_bucket.this.arn
      Condition = { StringEquals = { "aws:SourceArn" = var.cloudtrail_source_arn } }
    },
    {
      Sid       = "CloudTrailWrite"
      Effect    = "Allow"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Action    = "s3:PutObject"
      Resource  = "${aws_s3_bucket.this.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
      Condition = { StringEquals = { "aws:SourceArn" = var.cloudtrail_source_arn } }
    },
  ]
}

resource "aws_s3_bucket_policy" "this" {
  bucket = aws_s3_bucket.this.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = concat([local.deny_insecure_transport], local.cloudtrail_statements)
  })

  # The public access block goes first, so the bucket is never briefly open.
  depends_on = [aws_s3_bucket_public_access_block.this]
}
