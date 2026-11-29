output "role_arn" {
  description = "ARN to put in the GitHub secret for this account."
  value       = aws_iam_role.plan.arn
}
