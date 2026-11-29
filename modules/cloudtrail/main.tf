data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

locals {
  # Built from parts so the bucket policy can name the trail before the trail exists.
  trail_arn = "arn:${data.aws_partition.current.partition}:cloudtrail:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:trail/${var.name}"
}

module "log_bucket" {
  source = "../secure-bucket"

  name_prefix           = "${var.name}-logs-"
  owner                 = var.owner
  purpose               = "CloudTrail logs for ${var.name}"
  expire_current_days   = var.log_retention_days
  noncurrent_days       = 7
  force_destroy         = var.force_destroy
  cloudtrail_source_arn = local.trail_arn
  tags                  = var.tags
}

# Trivy IDs for S-05 and S-07 (registers/suppressions.md).
#trivy:ignore:AWS-0015
#trivy:ignore:AWS-0162
resource "aws_cloudtrail" "this" {
  #checkov:skip=CKV_AWS_35:S-05 SSE-S3 on the log bucket instead of a KMS key, to keep the lab free
  #checkov:skip=CKV_AWS_252:S-06 no SNS topic; nobody subscribes to per-file delivery notices
  #checkov:skip=CKV2_AWS_10:S-07 no CloudWatch Logs delivery; logs are read from S3 (Project 9 SIEM) and CloudWatch ingestion costs money
  name                          = var.name
  s3_bucket_name                = module.log_bucket.id
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  enable_logging                = true

  tags = merge(var.tags, { Owner = var.owner })

  # CloudTrail checks the bucket policy when the trail is created.
  depends_on = [module.log_bucket]
}
