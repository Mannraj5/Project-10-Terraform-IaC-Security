"""CKV_P10_4 runs on `terraform show -json` output, where variables are resolved.

These tests feed Checkov's plan runner a minimal plan file shaped like Terraform's
JSON plan format, with the trust policy as Terraform renders it (a JSON string).
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest
from checkov.runner_filter import RunnerFilter
from checkov.terraform.plan_runner import Runner as PlanRunner

CHECKS_DIR = str(Path(__file__).resolve().parents[2] / "policies" / "checkov")
ISSUER = "token.actions.githubusercontent.com"


def plan_with_role(subjects, op="StringEquals") -> dict:
    trust = {
        "Version": "2012-10-17",
        "Statement": [{
            "Effect": "Allow",
            "Principal": {"Federated": f"arn:aws:iam::111111111111:oidc-provider/{ISSUER}"},
            "Action": "sts:AssumeRoleWithWebIdentity",
            "Condition": {
                "StringEquals": {f"{ISSUER}:aud": "sts.amazonaws.com"},
                op: {f"{ISSUER}:sub": subjects},
            } if op != "StringEquals" else {
                "StringEquals": {f"{ISSUER}:aud": "sts.amazonaws.com", f"{ISSUER}:sub": subjects},
            },
        }],
    }
    values = {"name": "p10-github-terraform-plan", "assume_role_policy": json.dumps(trust), "max_session_duration": 3600}
    address = "module.plan_role_dev.aws_iam_role.plan"
    return {
        "format_version": "1.2",
        "terraform_version": "1.17.2",
        "planned_values": {"root_module": {"child_modules": [{
            "address": "module.plan_role_dev",
            "resources": [{
                "address": address, "mode": "managed", "type": "aws_iam_role", "name": "plan",
                "provider_name": "registry.terraform.io/hashicorp/aws", "schema_version": 0, "values": values,
            }],
        }]}},
        "resource_changes": [{
            "address": address, "module_address": "module.plan_role_dev", "mode": "managed",
            "type": "aws_iam_role", "name": "plan", "provider_name": "registry.terraform.io/hashicorp/aws",
            "change": {"actions": ["create"], "before": None, "after": values, "after_unknown": {}},
        }],
        "configuration": {"root_module": {}},
    }


GOOD = [
    "repo:Mannraj5/Project-10-Terraform-IaC-Security:ref:refs/heads/main",
    "repo:Mannraj5/Project-10-Terraform-IaC-Security:pull_request",
]


@pytest.mark.parametrize(
    ("subjects", "op", "expected_failed"),
    [
        (GOOD, "StringEquals", 0),
        (["repo:Mannraj5/*"], "StringEquals", 1),
        (GOOD, "StringLike", 1),
        (["repo:attacker/fork:ref:refs/heads/main"], "StringEquals", 1),
    ],
)
def test_oidc_trust_in_plan(tmp_path, subjects, op, expected_failed):
    plan_file = tmp_path / "plan.json"
    plan_file.write_text(json.dumps(plan_with_role(subjects, op)), encoding="utf-8")
    report = PlanRunner().run(
        root_folder=None,
        files=[str(plan_file)],
        external_checks_dir=[CHECKS_DIR],
        runner_filter=RunnerFilter(framework=["terraform_plan"], checks=["CKV_P10_4"]),
    )
    assert len(report.failed_checks) == expected_failed
    assert len(report.passed_checks) == 1 - expected_failed
