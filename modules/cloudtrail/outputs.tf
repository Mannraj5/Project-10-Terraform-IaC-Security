output "trail_arn" {
  description = "Trail ARN."
  value       = aws_cloudtrail.this.arn
}

output "log_bucket" {
  description = "Name of the bucket that receives the logs."
  value       = module.log_bucket.id
}
