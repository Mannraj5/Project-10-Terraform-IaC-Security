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
