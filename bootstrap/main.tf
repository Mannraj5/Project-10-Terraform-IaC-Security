# Run once, from your PC, signed in through IAM Identity Center (Admin permission
# set, 1 hour). Creates what the main config and the pipeline depend on:
#   - the S3 bucket that holds Terraform state (versioned, encrypted, TLS only)
#   - the GitHub OIDC provider and a read-only plan role in each account
#
# State: the first apply runs with local state (the bucket does not exist yet). After
# that, the state is moved into the bucket it created (terraform init -migrate-state),
# so the CI plan and the drift job can check the OIDC roles too. Before a final
# destroy, move it back to local (docs/lab-guide.md, section 8).

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    key          = "bootstrap/terraform.tfstate"
    region       = "ap-southeast-2"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region              = "ap-southeast-2"
  profile             = var.dev_profile
  allowed_account_ids = [var.dev_account_id]

  default_tags {
    tags = local.tags
  }
}

provider "aws" {
  alias               = "mgmt"
  region              = "ap-southeast-2"
  profile             = var.mgmt_profile
  allowed_account_ids = [var.mgmt_account_id]

  default_tags {
    tags = local.tags
  }
}

locals {
  tags = {
    Project   = "project-10-terraform-iac-security"
    ManagedBy = "terraform-bootstrap"
    Owner     = var.owner
  }
  state_key = "lab/terraform.tfstate"
}

module "state_bucket" {
  source = "../modules/secure-bucket"

  name_prefix     = "p10-tfstate-"
  owner           = var.owner
  purpose         = "Terraform state for envs/lab"
  noncurrent_days = 30
  # Lab teardown has to remove every version; in production this stays false.
  force_destroy = true
}

module "plan_role_dev" {
  source = "../modules/github-oidc-plan-role"

  github_repo     = var.github_repo
  github_owner_id = var.github_owner_id
  github_repo_id  = var.github_repo_id
  owner           = var.owner
  # Plan reads both state files: the lab and this bootstrap config itself.
  state_object_arns = [
    "${module.state_bucket.arn}/${local.state_key}",
    "${module.state_bucket.arn}/bootstrap/terraform.tfstate",
  ]
}

module "plan_role_mgmt" {
  source = "../modules/github-oidc-plan-role"
  providers = {
    aws = aws.mgmt
  }

  github_repo     = var.github_repo
  github_owner_id = var.github_owner_id
  github_repo_id  = var.github_repo_id
  owner           = var.owner
}
