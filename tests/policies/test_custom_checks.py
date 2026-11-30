"""Each custom check gets at least one config that must pass and one that must fail.

The HCL is written to a temp folder and scanned with Checkov's own runner, so the
test exercises the same code path as `checkov --external-checks-dir` in CI.
"""

from __future__ import annotations

import json
import textwrap
from pathlib import Path

import pytest
from checkov.runner_filter import RunnerFilter
from checkov.terraform.runner import Runner

CHECKS_DIR = str(Path(__file__).resolve().parents[2] / "policies" / "checkov")

PROVIDER_OK = """
provider "aws" {
  region              = "ap-southeast-2"
  allowed_account_ids = ["111111111111"]
}
"""


def scan(tmp_path: Path, hcl: str, check_id: str) -> tuple[int, int]:
    (tmp_path / "main.tf").write_text(textwrap.dedent(hcl), encoding="utf-8")
    report = Runner().run(
        root_folder=str(tmp_path),
        external_checks_dir=[CHECKS_DIR],
        runner_filter=RunnerFilter(framework=["terraform"], checks=[check_id]),
    )
    return len(report.passed_checks), len(report.failed_checks)


def trust_role(statement: dict) -> str:
    policy = json.dumps({"Version": "2012-10-17", "Statement": [statement]})
    return f"""
resource "aws_iam_role" "r" {{
  name               = "r"
  assume_role_policy = <<JSON
{policy}
JSON
}}
"""


def github_statement(sub, op="StringEquals", aud="sts.amazonaws.com"):
    condition = {"StringEquals": {}}
    if aud is not None:
        condition["StringEquals"]["token.actions.githubusercontent.com:aud"] = aud
    if sub is not None:
        condition.setdefault(op, {})["token.actions.githubusercontent.com:sub"] = sub
    return {
        "Effect": "Allow",
        "Principal": {"Federated": "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"},
        "Action": "sts:AssumeRoleWithWebIdentity",
        "Condition": condition,
    }


REPO_MAIN = "repo:Mannraj5/Project-10-Terraform-IaC-Security:ref:refs/heads/main"
# GitHub immutable subject: owner and repo carry their numeric IDs.
REPO_MAIN_IMMUTABLE = "repo:Mannraj5@224984902/Project-10-Terraform-IaC-Security@1476351326:ref:refs/heads/main"

CASES = [
    # CKV_P10_1 provider Region
    ("CKV_P10_1", PROVIDER_OK, "pass"),
    ("CKV_P10_1", 'provider "aws" {\n  region = "us-east-1"\n}\n', "fail"),
    ("CKV_P10_1", 'provider "aws" {\n  profile = "x"\n}\n', "fail"),
    # CKV_P10_2 account pin
    ("CKV_P10_2", PROVIDER_OK, "pass"),
    ("CKV_P10_2", 'provider "aws" {\n  region = "ap-southeast-2"\n}\n', "fail"),
    ("CKV_P10_2", 'provider "aws" {\n  region = "ap-southeast-2"\n  forbidden_account_ids = ["1"]\n}\n', "fail"),
    # CKV_P10_3 Owner tag
    ("CKV_P10_3", 'resource "aws_s3_bucket" "b" {\n  bucket = "b"\n  tags = { Owner = "manraj" }\n}\n', "pass"),
    ("CKV_P10_3", 'resource "aws_s3_bucket" "b" {\n  bucket = "b"\n  tags = { Team = "x" }\n}\n', "fail"),
    ("CKV_P10_3", 'resource "aws_s3_bucket" "b" {\n  bucket = "b"\n  tags = { Owner = " " }\n}\n', "fail"),
    ("CKV_P10_3", 'resource "aws_s3_bucket" "b" {\n  bucket = "b"\n}\n', "fail"),
    # CKV_P10_4 GitHub OIDC trust
    ("CKV_P10_4", trust_role(github_statement([REPO_MAIN])), "pass"),
    ("CKV_P10_4", trust_role(github_statement(REPO_MAIN)), "pass"),
    ("CKV_P10_4", trust_role(github_statement([REPO_MAIN_IMMUTABLE])), "pass"),
    ("CKV_P10_4", trust_role(github_statement("repo:someone-else@1/app@2:ref:refs/heads/main")), "fail"),
    ("CKV_P10_4", trust_role(github_statement("repo:Mannraj5@224984902/Project-10-Terraform-IaC-Security:ref:refs/heads/main")), "fail"),
    ("CKV_P10_4", trust_role(github_statement("repo:Mannraj5/*")), "fail"),
    ("CKV_P10_4", trust_role(github_statement(REPO_MAIN, op="StringLike")), "fail"),
    ("CKV_P10_4", trust_role(github_statement(None)), "fail"),
    ("CKV_P10_4", trust_role(github_statement("repo:someone-else/app:ref:refs/heads/main")), "fail"),
    ("CKV_P10_4", trust_role(github_statement([REPO_MAIN], aud=None)), "fail"),
    (
        "CKV_P10_4",
        trust_role({"Effect": "Allow", "Principal": {"Service": "lambda.amazonaws.com"}, "Action": "sts:AssumeRole"}),
        "pass",
    ),
    # CKV_P10_5 per-resource Region override (AWS provider v6)
    ("CKV_P10_5", 'resource "aws_sqs_queue" "q" {\n  name = "q"\n}\n', "pass"),
    ("CKV_P10_5", 'resource "aws_sqs_queue" "q" {\n  name = "q"\n  region = "ap-southeast-2"\n}\n', "pass"),
    ("CKV_P10_5", 'resource "aws_sqs_queue" "q" {\n  name = "q"\n  region = "us-west-2"\n}\n', "fail"),
]


@pytest.mark.parametrize(("check_id", "hcl", "expected"), CASES)
def test_custom_check(tmp_path, check_id, hcl, expected):
    passed, failed = scan(tmp_path, hcl, check_id)
    if expected == "pass":
        assert (passed, failed) == (1, 0), f"{check_id} should pass:\n{hcl}"
    else:
        assert failed == 1, f"{check_id} should fail:\n{hcl}"


def test_repo_itself_is_clean():
    """The real configs must pass every custom check (static scan)."""
    root = Path(__file__).resolve().parents[2]
    failed = []
    for folder in ("envs/lab", "bootstrap"):
        report = Runner().run(
            root_folder=str(root / folder),
            external_checks_dir=[CHECKS_DIR],
            runner_filter=RunnerFilter(framework=["terraform"], checks=["CKV_P10_1", "CKV_P10_2", "CKV_P10_3", "CKV_P10_5"]),
        )
        failed += [f"{folder}: {c.check_id} {c.resource}" for c in report.failed_checks]
    assert not failed, failed
