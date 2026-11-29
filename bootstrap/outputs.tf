# These three values become GitHub repository secrets (see docs/lab-guide.md).

output "tf_state_bucket" {
  description = "GitHub secret TF_STATE_BUCKET."
  value       = module.state_bucket.id
}

output "plan_role_dev_arn" {
  description = "GitHub secret AWS_PLAN_ROLE_DEV."
  value       = module.plan_role_dev.role_arn
}

output "plan_role_mgmt_arn" {
  description = "GitHub secret AWS_PLAN_ROLE_MGMT."
  value       = module.plan_role_mgmt.role_arn
}
