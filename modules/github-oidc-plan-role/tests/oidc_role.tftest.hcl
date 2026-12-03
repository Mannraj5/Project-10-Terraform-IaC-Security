mock_provider "aws" {
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = {
      arn = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"
    }
  }
}

variables {
  github_repo = "Mannraj5/Project-10-Terraform-IaC-Security"
  owner       = "manraj"
  state_object_arns = [
    "arn:aws:s3:::p10-tfstate-test/lab/terraform.tfstate",
    "arn:aws:s3:::p10-tfstate-test/bootstrap/terraform.tfstate",
  ]
}

run "trust_pins_exact_repo_and_refs" {
  command = apply

  assert {
    condition = toset(jsondecode(aws_iam_role.plan.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"]) == toset([
      "repo:Mannraj5/Project-10-Terraform-IaC-Security:ref:refs/heads/main",
      "repo:Mannraj5/Project-10-Terraform-IaC-Security:pull_request",
    ])
    error_message = "Only main and same-repo pull requests may assume the role."
  }

  assert {
    condition     = jsondecode(aws_iam_role.plan.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:aud"] == "sts.amazonaws.com"
    error_message = "The audience must be pinned to STS."
  }

  assert {
    condition     = !can(jsondecode(aws_iam_role.plan.assume_role_policy).Statement[0].Condition.StringLike)
    error_message = "No StringLike (wildcard) conditions in the trust policy."
  }
}

run "read_only_and_short_sessions" {
  command = plan

  assert {
    condition     = aws_iam_role_policy_attachment.read_only.policy_arn == "arn:aws:iam::aws:policy/ReadOnlyAccess"
    error_message = "The plan role must be read-only."
  }

  assert {
    condition     = aws_iam_role.plan.max_session_duration == 3600
    error_message = "Sessions must last one hour at most."
  }
}

run "only_state_file_readable" {
  command = apply

  assert {
    condition     = jsondecode(aws_iam_role_policy.no_data_reads.policy).Statement[1].NotResource == ["arn:aws:s3:::p10-tfstate-test/lab/terraform.tfstate", "arn:aws:s3:::p10-tfstate-test/bootstrap/terraform.tfstate"]
    error_message = "S3 object reads must be denied everywhere except the state file."
  }
}

run "immutable_subjects_include_ids" {
  command = apply

  variables {
    github_owner_id = "224984902"
    github_repo_id  = "1476351326"
  }

  assert {
    condition = toset(jsondecode(aws_iam_role.plan.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"]) == toset([
      "repo:Mannraj5@224984902/Project-10-Terraform-IaC-Security@1476351326:ref:refs/heads/main",
      "repo:Mannraj5@224984902/Project-10-Terraform-IaC-Security@1476351326:pull_request",
    ])
    error_message = "With IDs set, subjects must use GitHub's immutable owner@id/repo@id form."
  }
}

run "ids_must_be_set_together" {
  command = plan

  variables {
    github_repo_id = "1476351326"
  }

  expect_failures = [var.github_repo_id]
}

run "rejects_wildcard_repo" {
  command = plan

  variables {
    github_repo = "Mannraj5/*"
  }

  expect_failures = [var.github_repo]
}

run "rejects_wildcard_subject" {
  command = plan

  variables {
    allowed_subjects = ["ref:refs/heads/*"]
  }

  expect_failures = [var.allowed_subjects]
}
