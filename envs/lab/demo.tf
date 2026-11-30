# DEMO: a "quick" bucket for sharing files, written the way it often is in a hurry.
# The pipeline must refuse to merge this.

resource "aws_s3_bucket" "shared_files" {
  bucket_prefix = "p10-shared-files-"
}

resource "aws_s3_bucket_public_access_block" "shared_files" {
  bucket = aws_s3_bucket.shared_files.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "shared_files" {
  bucket = aws_s3_bucket.shared_files.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AnyoneCanDownload"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.shared_files.arn}/*"
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.shared_files]
}
