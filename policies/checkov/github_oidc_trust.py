"""CKV_P10_4: a role trusted by GitHub Actions OIDC is pinned to one exact repo.

Fails when a trust statement for token.actions.githubusercontent.com
  - has no :sub condition (any repo on GitHub could assume the role),
  - uses StringLike or a wildcard in :sub (e.g. repo:owner/*),
  - names a repo outside the allowed owner (name-only or immutable owner@id/repo@id form),
  - does not pin :aud to sts.amazonaws.com.

The trust policy is often built from variables, which a static scan cannot
resolve, so this check is meant for the plan JSON (checkov -f plan.json).
When the policy is still unresolved, the check is skipped instead of guessing.
"""

import os

from checkov.common.models.enums import CheckCategories, CheckResult
from checkov.terraform.checks.resource.base_resource_check import BaseResourceCheck

try:
    from ._helpers import as_list, as_policy, first
except ImportError:
    from _helpers import as_list, as_policy, first

ISSUER = "token.actions.githubusercontent.com"
ALLOWED_OWNER = os.environ.get("P10_ALLOWED_GITHUB_OWNER", "Mannraj5")


def _github_statements(policy):
    for statement in as_list(policy.get("Statement")):
        if not isinstance(statement, dict) or statement.get("Effect") != "Allow":
            continue
        actions = as_list(statement.get("Action"))
        conditions = statement.get("Condition") or {}
        principal = str((statement.get("Principal") or {}).get("Federated", ""))
        mentions_issuer = ISSUER in principal or any(
            ISSUER in key for block in conditions.values() if isinstance(block, dict) for key in block
        )
        if "sts:AssumeRoleWithWebIdentity" in actions and mentions_issuer:
            yield statement


def _statement_ok(statement):
    conditions = statement.get("Condition") or {}
    equals = conditions.get("StringEquals") or {}
    like = conditions.get("StringLike") or {}

    if any(key.startswith(ISSUER) for key in like):
        return False
    if equals.get(f"{ISSUER}:aud") != "sts.amazonaws.com":
        return False

    subjects = as_list(equals.get(f"{ISSUER}:sub"))
    if not subjects:
        return False
    for subject in subjects:
        if not isinstance(subject, str) or "*" in subject or "?" in subject:
            return False
        parts = subject.split(":")
        # repo:<owner>/<name>:<ref or event>, or with GitHub's immutable subjects
        # repo:<owner>@<owner_id>/<name>@<repo_id>:<ref or event>
        if len(parts) < 3 or parts[0] != "repo" or "/" not in parts[1]:
            return False
        owner, _, name = parts[1].partition("/")
        owner_name, _, owner_id = owner.partition("@")
        repo_name, _, repo_id = name.partition("@")
        if owner_name != ALLOWED_OWNER or not repo_name:
            return False
        if ("@" in owner) != ("@" in name) or (owner_id and not owner_id.isdigit()) or (repo_id and not repo_id.isdigit()):
            return False
    return True


class GitHubOidcTrustPinned(BaseResourceCheck):
    def __init__(self) -> None:
        super().__init__(
            name="GitHub OIDC trust must pin aud and an exact sub for one repo (no wildcards)",
            id="CKV_P10_4",
            categories=[CheckCategories.IAM],
            supported_resources=["aws_iam_role"],
        )

    def scan_resource_conf(self, conf):
        policy = as_policy(first(conf, "assume_role_policy"))
        if policy is None:
            return CheckResult.UNKNOWN
        statements = list(_github_statements(policy))
        if not statements:
            return CheckResult.PASSED  # not a GitHub OIDC role
        return CheckResult.PASSED if all(_statement_ok(s) for s in statements) else CheckResult.FAILED


check = GitHubOidcTrustPinned()
