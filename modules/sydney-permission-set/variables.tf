variable "name" {
  description = "Permission set name (32 characters at most)."
  type        = string

  validation {
    condition     = length(var.name) <= 32
    error_message = "IAM Identity Center limits permission set names to 32 characters."
  }
}

variable "allowed_region" {
  description = "The only Region where build actions are allowed."
  type        = string
  default     = "ap-southeast-2"
}

variable "allowed_instance_types" {
  description = "EC2 instance types developers may launch."
  type        = list(string)
  default     = ["t3.micro", "t3.small", "t4g.micro", "t4g.small"]
}

variable "build_actions" {
  description = "Service actions allowed in the allowed Region."
  type        = list(string)
  default = [
    "lambda:*",
    "s3:*",
    "dynamodb:*",
    "logs:*",
    "cloudwatch:*",
    "cloudformation:*",
    "apigateway:*",
    "sqs:*",
    "sns:*",
    "ec2:Describe*",
    "ec2:RunInstances",
    "ec2:StartInstances",
    "ec2:StopInstances",
    "ec2:TerminateInstances",
    "ec2:CreateTags",
  ]
}

variable "session_duration" {
  description = "Sign-in session length (ISO 8601)."
  type        = string
  default     = "PT4H"

  validation {
    condition     = contains(["PT1H", "PT2H", "PT4H"], var.session_duration)
    error_message = "Keep developer sessions at 4 hours or less."
  }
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
