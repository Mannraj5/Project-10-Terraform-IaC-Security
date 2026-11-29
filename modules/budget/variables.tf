variable "name" {
  description = "Budget name."
  type        = string
}

variable "limit_usd" {
  description = "Monthly limit in US dollars."
  type        = number

  validation {
    condition     = var.limit_usd > 0 && var.limit_usd <= 20
    error_message = "A lab budget must be between US$0 and US$20."
  }
}

variable "alert_emails" {
  description = "Who gets the alerts. Keep real addresses out of git (tfvars or a CI secret)."
  type        = list(string)
  sensitive   = true

  validation {
    condition     = length(var.alert_emails) > 0
    error_message = "At least one alert email is needed, or nobody hears about the spend."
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
