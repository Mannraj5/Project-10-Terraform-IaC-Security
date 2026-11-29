# The Project 8 "Developer" permission set, rebuilt as code: build services in one
# Region only, small EC2 types only, no IAM users/keys/roles, no CloudTrail changes.

data "aws_ssoadmin_instances" "this" {}

locals {
  instance_arn = tolist(data.aws_ssoadmin_instances.this.arns)[0]

  inline_policy = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "BuildServicesInAllowedRegionOnly"
        Effect   = "Allow"
        Action   = var.build_actions
        Resource = "*"
        Condition = {
          StringEquals = { "aws:RequestedRegion" = var.allowed_region }
        }
      },
      {
        Sid      = "GlobalReadsTheConsoleNeeds"
        Effect   = "Allow"
        Action   = ["s3:ListAllMyBuckets", "iam:ListRoles", "iam:GetRole", "sts:GetCallerIdentity"]
        Resource = "*"
      },
      {
        Sid      = "PassOnlyApplicationRoles"
        Effect   = "Allow"
        Action   = "iam:PassRole"
        Resource = "arn:aws:iam::*:role/dev-app/*"
        Condition = {
          StringEquals = { "iam:PassedToService" = ["lambda.amazonaws.com", "ec2.amazonaws.com"] }
        }
      },
      {
        Sid      = "SmallInstancesOnly"
        Effect   = "Deny"
        Action   = "ec2:RunInstances"
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringNotLike = { "ec2:InstanceType" = var.allowed_instance_types }
        }
      },
      {
        Sid    = "NoLongLivedCredentialsOrTrailTampering"
        Effect = "Deny"
        Action = [
          "iam:CreateUser",
          "iam:CreateAccessKey",
          "iam:CreateLoginProfile",
          "iam:CreateRole",
          "iam:AttachRolePolicy",
          "iam:PutRolePolicy",
          "cloudtrail:StopLogging",
          "cloudtrail:DeleteTrail",
          "cloudtrail:UpdateTrail",
          "cloudtrail:PutEventSelectors",
          "organizations:LeaveOrganization",
        ]
        Resource = "*"
      },
    ]
  }
}

resource "aws_ssoadmin_permission_set" "this" {
  name             = var.name
  description      = "Build services in ${var.allowed_region} only; no IAM users, keys or roles; no CloudTrail changes"
  instance_arn     = local.instance_arn
  session_duration = var.session_duration

  tags = merge(var.tags, { Owner = var.owner })
}

resource "aws_ssoadmin_permission_set_inline_policy" "this" {
  #checkov:skip=CKV_AWS_355:S-08 developers build their own resources, so names are not known in advance; scoped by Region, instance type and explicit denies instead
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this.arn
  inline_policy      = jsonencode(local.inline_policy)
}
