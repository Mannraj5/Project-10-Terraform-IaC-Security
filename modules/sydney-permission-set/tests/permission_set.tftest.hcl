mock_provider "aws" {
  mock_data "aws_ssoadmin_instances" {
    defaults = {
      arns = ["arn:aws:sso:::instance/ssoins-0000000000000000"]
    }
  }
}

variables {
  name  = "p10-Developer-Sydney"
  owner = "manraj"
}

run "build_actions_only_in_sydney" {
  command = plan

  assert {
    condition     = local.inline_policy.Statement[0].Condition.StringEquals["aws:RequestedRegion"] == "ap-southeast-2"
    error_message = "Build actions must be limited to ap-southeast-2."
  }
}

run "denies_keys_users_and_trail_tampering" {
  command = plan

  assert {
    condition = length(setsubtract(
      ["iam:CreateUser", "iam:CreateAccessKey", "cloudtrail:StopLogging", "cloudtrail:DeleteTrail"],
      [for s in local.inline_policy.Statement : s.Action if s.Effect == "Deny" && s.Sid == "NoLongLivedCredentialsOrTrailTampering"][0]
    )) == 0
    error_message = "The deny statement must block access keys, IAM users and CloudTrail tampering."
  }
}

run "no_iam_write_in_allow" {
  command = plan

  assert {
    condition = length([
      for a in flatten([for s in local.inline_policy.Statement : s.Action if s.Effect == "Allow"]) :
      a if startswith(a, "iam:") && !contains(["iam:ListRoles", "iam:GetRole", "iam:PassRole"], a)
    ]) == 0
    error_message = "The allow statements must not grant IAM writes beyond scoped PassRole."
  }
}

run "session_four_hours" {
  command = plan

  assert {
    condition     = aws_ssoadmin_permission_set.this.session_duration == "PT4H"
    error_message = "Session length should be 4 hours."
  }
}

run "rejects_long_sessions" {
  command = plan

  variables {
    session_duration = "PT12H"
  }

  expect_failures = [var.session_duration]
}
