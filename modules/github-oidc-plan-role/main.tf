# A read-only role that GitHub Actions assumes with OIDC to run `terraform plan`.
# No access keys exist anywhere: GitHub issues a short-lived token per job, AWS
# checks it against the trust policy below, and the session lasts one hour at most.

locals {
  github_issuer = "token.actions.githubusercontent.com"

  # Exact subjects only, no wildcards: pushes/schedules on main, and pull requests
  # opened from branches of this repo. Fork PRs never get an OIDC token.
  #
  # Repos that use GitHub's immutable subjects send owner and repo IDs as well:
  #   repo:<owner>@<owner_id>/<name>@<repo_id>:<ref or event>
  # A deleted-and-recreated repo with the same name gets a new ID, so it no longer
  # matches. Check with: gh api repos/<owner>/<name>/actions/oidc/customization/sub
  repo_owner = split("/", var.github_repo)[0]
  repo_name  = split("/", var.github_repo)[1]
  sub_prefix = (
    var.github_repo_id == null
    ? "repo:${var.github_repo}"
    : "repo:${local.repo_owner}@${var.github_owner_id}/${local.repo_name}@${var.github_repo_id}"
  )

  # Static scanners cannot resolve this expression, so CKV_P10_4 checks the plan JSON.
  subjects = [for s in var.allowed_subjects : "${local.sub_prefix}:${s}"]
}

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url            = "https://${local.github_issuer}"
  client_id_list = ["sts.amazonaws.com"]

  tags = merge(var.tags, { Owner = var.owner })
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 0 : 1
  url   = "https://${local.github_issuer}"
}

locals {
  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.github[0].arn
}

resource "aws_iam_role" "plan" {
  name                 = var.role_name
  description          = "Read-only terraform plan from GitHub Actions (${var.github_repo})"
  max_session_duration = 3600

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "GitHubActionsOidc"
      Effect    = "Allow"
      Principal = { Federated = local.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.github_issuer}:aud" = "sts.amazonaws.com"
          "${local.github_issuer}:sub" = local.subjects
        }
      }
    }]
  })

  tags = merge(var.tags, { Owner = var.owner })
}

resource "aws_iam_role_policy_attachment" "read_only" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

locals {
  deny_all_object_reads = {
    Sid      = "NoS3ObjectReads"
    Effect   = "Deny"
    Action   = ["s3:GetObject", "s3:GetObjectVersion"]
    Resource = "*"
  }

  deny_reads_except_state = {
    Sid         = "OnlyTheStateFile"
    Effect      = "Deny"
    Action      = ["s3:GetObject", "s3:GetObjectVersion"]
    NotResource = var.state_object_arns
  }
}

# ReadOnlyAccess can still read data (S3 objects, secrets, parameters). Plan only
# needs the state file, so everything else is denied.
resource "aws_iam_role_policy" "no_data_reads" {
  name = "deny-data-reads"
  role = aws_iam_role.plan.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Sid    = "NoSecretOrDataReads"
          Effect = "Deny"
          Action = [
            "secretsmanager:GetSecretValue",
            "ssm:GetParameter",
            "ssm:GetParameters",
            "ssm:GetParametersByPath",
            "kms:Decrypt",
            "dynamodb:GetItem",
            "dynamodb:BatchGetItem",
            "dynamodb:Query",
            "dynamodb:Scan",
            "lambda:GetFunction",
            "athena:GetQueryResults",
          ]
          Resource = "*"
        },
      ],
      length(var.state_object_arns) == 0 ? [local.deny_all_object_reads] : [],
      length(var.state_object_arns) == 0 ? [] : [local.deny_reads_except_state],
    )
  })
}
