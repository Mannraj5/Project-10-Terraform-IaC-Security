variable "name_prefix" {
  description = "Bucket name prefix. AWS adds a unique suffix, so no account ID ends up in the name."
  type        = string
}

variable "owner" {
  description = "Person or team accountable for the bucket (Owner tag)."
  type        = string

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "The owner must not be empty."
  }
}

variable "purpose" {
  description = "Short description, stored in the Purpose tag."
  type        = string
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}

variable "expire_current_days" {
  description = "Delete current objects after this many days. null keeps them (use null for Terraform state)."
  type        = number
  default     = null
}

variable "noncurrent_days" {
  description = "Delete old object versions after this many days."
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Let terraform destroy delete a bucket that still holds objects. Lab teardown only."
  type        = bool
  default     = false
}

variable "cloudtrail_source_arn" {
  description = "If set, the bucket policy lets this CloudTrail trail (and only this trail) write logs."
  type        = string
  default     = null
}
