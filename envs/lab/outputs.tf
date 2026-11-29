output "trail_log_bucket" {
  description = "Bucket that receives the trail's logs."
  value       = module.trail.log_bucket
}

output "permission_set_arn" {
  description = "ARN of the Sydney-only developer permission set."
  value       = module.developer_permission_set.arn
}
