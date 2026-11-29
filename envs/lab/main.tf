locals {
  tags = {
    Project   = "project-10-terraform-iac-security"
    ManagedBy = "terraform"
    Owner     = var.owner
  }
}

# harbourline-dev: an account trail with its own hardened log bucket.
module "trail" {
  source = "../../modules/cloudtrail"

  name               = "p10-dev-trail"
  owner              = var.owner
  log_retention_days = 30
  force_destroy      = true # lab: destroyed at the end of every session
}

# harbourline-dev: spend alerts for the account the lab runs in.
module "budget" {
  source = "../../modules/budget"

  name         = "p10-dev-monthly"
  limit_usd    = 2
  alert_emails = var.budget_alert_emails
  owner        = var.owner
}

# Management account: the Project 8 Developer permission set, as code.
# Created unassigned, so nobody's access changes when it is applied or destroyed.
module "developer_permission_set" {
  source = "../../modules/sydney-permission-set"
  providers = {
    aws = aws.mgmt
  }

  name  = "p10-Developer-Sydney"
  owner = var.owner
}
