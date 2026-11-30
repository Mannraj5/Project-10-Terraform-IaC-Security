# Project 10: Terraform IaC Security

AWS security baselines written in Terraform, checked by a GitHub Actions pipeline that
blocks insecure changes before they reach AWS. The pipeline has no AWS keys: it signs
in with OIDC to a read-only role that only this repo's `main` branch and its own pull
requests can assume.

It rebuilds part of my identity lab (Project 8) as code: a hardened log bucket, an
account CloudTrail trail, a budget alarm, and the "build in Sydney only" developer
permission set for IAM Identity Center.

![iac](https://github.com/Mannraj5/Project-10-Terraform-IaC-Security/actions/workflows/iac.yml/badge.svg)

## Results so far

| What | Result |
|---|---|
| Terraform module tests (`terraform test`, mocked AWS) | **24 passed**, 0 failed |
| Custom policy tests (pytest, pass and fail case per rule) | **29 passed**, 0 failed |
| Checkov on this repo (built-in + 5 custom checks) | **98 passed, 0 failed**; 12 skips, all from the 8 documented suppressions |
| Trivy misconfiguration scan | **0 findings** left unexplained |
| A deliberately public bucket (demo PR) | **13 Checkov + 7 Trivy failures**, merge blocked |
| Long-lived AWS keys anywhere | **0** |

Still to do in the lab: the live demo PR, the drift test, and the real cost
(see [docs/lab-guide.md](docs/lab-guide.md)).

## How it fits together

```mermaid
flowchart LR
    PR[Pull request] --> S[static checks<br/>fmt, validate, terraform test,<br/>pytest, Checkov, Trivy, gitleaks]
    S --> P[terraform plan<br/>read-only OIDC role]
    P --> CP[Checkov on plan JSON<br/>incl. OIDC trust check]
    CP --> RS{Branch ruleset:<br/>both checks required}
    RS -->|green| M[merge to main]
    M -.-> A[terraform apply<br/>from my PC, SSO Admin 1 h]
    A --> DEV[harbourline-dev:<br/>trail, log bucket, budget]
    A --> MGMT[management:<br/>Sydney-only permission set]
    D[drift.yml daily] -->|plan -detailed-exitcode| P
```

## Custom policies (policy as code)

Written as Checkov Python checks in [`policies/checkov/`](policies/checkov), each with
tests that prove it passes good config and fails bad config.

| ID | Rule | Why it exists |
|---|---|---|
| CKV_P10_1 | Every AWS provider is pinned to `ap-southeast-2` | Data residency: the identity lab only allows Sydney |
| CKV_P10_2 | Every AWS provider sets `allowed_account_ids` | Stops an apply with the wrong SSO profile before it touches AWS |
| CKV_P10_3 | Every S3 bucket has a non-empty `Owner` tag | Someone is accountable for every bucket |
| CKV_P10_4 | GitHub OIDC trust pins `aud` and an exact `sub` for one repo, no wildcards | `repo:owner/*` or a missing `sub` lets other repos assume the role |
| CKV_P10_5 | No resource overrides `region` to anywhere but Sydney | AWS provider v6 added a per-resource `region`, so the provider pin alone is no longer enough |

## What I found

- **A static scanner can't see everything.** My OIDC check failed a correct trust
  policy, because Checkov can't evaluate the `for` expression that builds the
  subjects and saw an empty list. Rather than reshape the Terraform to suit the
  scanner, that check runs on the plan JSON, where every value is resolved.
- **AWS provider v6 changed the Region story.** Every resource can now set its own
  `region`. A provider-level check would have passed a bucket deployed to us-east-1.
- **GitHub changed the OIDC subject, and the trust policy caught it.** The first real
  pipeline run was refused by AWS. This repo uses GitHub's immutable subjects, so the
  token says `repo:Mannraj5@224984902/Project-10-Terraform-IaC-Security@1476351326:...`
  (owner and repo IDs added), not `repo:Mannraj5/Project-10-...`. The exact-match trust
  policy did its job and rejected the unexpected form. The module now takes the IDs, which
  also stops a deleted-and-recreated repo with the same name from inheriting the role.
- **Case matters in OIDC.** AWS compares the subject exactly, so the trust policy uses
  `Project-10-Terraform-IaC-Security`, not the lower-case folder name.

More in [docs/design-notes.md](docs/design-notes.md).

## Repo layout

| Path | What |
|---|---|
| `modules/` | `secure-bucket`, `cloudtrail`, `budget`, `sydney-permission-set`, `github-oidc-plan-role`, each with `tests/` |
| `envs/lab/` | The lab: trail + budget in Dev, permission set in management |
| `bootstrap/` | One-time: state bucket and OIDC plan roles in both accounts |
| `policies/checkov/` | The five custom checks |
| `tests/policies/` | pytest for the custom checks (static and plan JSON) |
| `.github/workflows/` | `iac.yml` (every PR and push), `drift.yml` (daily) |
| `registers/suppressions.md` | Every skipped check, with a reason and a review date |
| `docs/` | Design notes, threat model of the pipeline, lab guide |

## Pipeline hardening

- Actions pinned to full commit SHAs; Dependabot for actions, Terraform providers and pip
- Workflow `permissions: contents: read` by default; only the plan job gets `id-token: write`
- Trivy and gitleaks binaries checked against their published SHA-256 checksums
- gitleaks over the full git history in CI and as a pre-commit hook
- Plan runs with `-lock=false` because the role cannot write anything, not even a lock
- Account IDs, emails and bucket names live in gitignored `*.tfvars` and GitHub secrets

Threat model: [docs/threat-model.md](docs/threat-model.md).

## Run it

Offline (no AWS account needed):

```bash
python -m venv .venv && .venv/bin/pip install -r requirements-dev.txt
terraform fmt -check -recursive
for m in modules/*; do terraform -chdir=$m init -backend=false && terraform -chdir=$m test; done
.venv/bin/python -m pytest -q tests/policies
.venv/bin/checkov --config-file .checkov.yaml --skip-check CKV_P10_4
trivy config --skip-dirs tests --skip-dirs .venv .
```

Against AWS: [docs/lab-guide.md](docs/lab-guide.md).

## Cost

Target US$0-1. Real spend: to be recorded after the lab sessions.

## Licence

MIT
