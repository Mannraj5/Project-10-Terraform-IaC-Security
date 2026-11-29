variable "github_repo" {
  description = "owner/name of the only repo allowed to assume the role."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$", var.github_repo))
    error_message = "Use owner/name, with no wildcards."
  }
}

variable "allowed_subjects" {
  description = "OIDC subject suffixes allowed, e.g. ref:refs/heads/main and pull_request."
  type        = list(string)
  default     = ["ref:refs/heads/main", "pull_request"]

  validation {
    condition     = alltrue([for s in var.allowed_subjects : !strcontains(s, "*")])
    error_message = "Wildcards are not allowed in OIDC subjects."
  }
}

variable "role_name" {
  description = "IAM role name."
  type        = string
  default     = "p10-github-terraform-plan"
}

variable "create_oidc_provider" {
  description = "false if the account already has the GitHub OIDC provider."
  type        = bool
  default     = true
}

variable "state_object_arn" {
  description = "ARN of the state file the role may read. null = no S3 object reads at all."
  type        = string
  default     = null
}

variable "owner" {
  description = "Owner tag."
  type        = string
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
