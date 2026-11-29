variable "name" {
  description = "Trail name. Also used as the log bucket prefix."
  type        = string
}

variable "owner" {
  description = "Owner tag."
  type        = string
}

variable "log_retention_days" {
  description = "Days to keep log files before S3 deletes them."
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Allow terraform destroy to remove the log bucket with logs in it. Lab only."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
