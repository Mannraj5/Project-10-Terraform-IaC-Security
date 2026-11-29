variable "dev_account_id" {
  description = "harbourline-dev account ID (terraform.tfvars locally, a secret in CI)."
  type        = string
}

variable "mgmt_account_id" {
  description = "Management account ID."
  type        = string
}

variable "dev_profile" {
  description = "AWS CLI profile for harbourline-dev."
  type        = string
  default     = "p10-dev"
}

variable "mgmt_profile" {
  description = "AWS CLI profile for the management account."
  type        = string
  default     = "p10-mgmt"
}

variable "budget_alert_emails" {
  description = "Budget alert recipients."
  type        = list(string)
  sensitive   = true
}

variable "owner" {
  description = "Owner tag on every resource."
  type        = string
  default     = "manraj"
}
