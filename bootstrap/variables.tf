variable "dev_account_id" {
  description = "harbourline-dev account ID. Keep it in terraform.tfvars (gitignored)."
  type        = string
}

variable "mgmt_account_id" {
  description = "Management account ID (IAM Identity Center lives here)."
  type        = string
}

variable "dev_profile" {
  description = "AWS CLI SSO profile for harbourline-dev."
  type        = string
  default     = "p10-dev"
}

variable "mgmt_profile" {
  description = "AWS CLI SSO profile for the management account."
  type        = string
  default     = "p10-mgmt"
}

variable "github_repo" {
  description = "owner/name of the repo whose workflows may assume the plan roles."
  type        = string
  default     = "Mannraj5/Project-10-Terraform-IaC-Security"
}

variable "github_owner_id" {
  description = "Numeric GitHub owner ID (the repo uses immutable OIDC subjects). Public, not a secret."
  type        = string
  default     = "224984902"
}

variable "github_repo_id" {
  description = "Numeric GitHub repo ID: gh api repos/<owner>/<name> --jq .id"
  type        = string
  default     = "1476351326"
}

variable "owner" {
  description = "Owner tag."
  type        = string
  default     = "manraj"
}
