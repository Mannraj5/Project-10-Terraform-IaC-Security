terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Partial config: bucket and profile come from backend.hcl locally and from
  # -backend-config flags in CI. use_lockfile = S3 native locking (no DynamoDB).
  backend "s3" {
    key          = "lab/terraform.tfstate"
    region       = "ap-southeast-2"
    encrypt      = true
    use_lockfile = true
  }
}
