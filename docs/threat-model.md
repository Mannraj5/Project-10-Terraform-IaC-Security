# Threat model: the pipeline itself

The pipeline is part of the attack surface. Whoever can change the Terraform, or
the workflow that runs it, can change the AWS accounts. This is a short STRIDE pass
over that path.

## What is in scope

```mermaid
flowchart LR
    DEV[Me, on my PC] -->|git push / PR| GH[GitHub repo<br/>branch ruleset]
    GH -->|workflow run| GHA[GitHub Actions runner]
    GHA -->|OIDC token| STS[AWS STS]
    STS -->|1 h read-only creds| PLAN[Plan roles<br/>Dev + Management]
    PLAN --> STATE[(State bucket)]
    DEV -->|SSO Admin, 1 h| APPLY[terraform apply]
    APPLY --> AWS[Dev + Management accounts]
    APPLY --> STATE
```

## Who can do what

| Actor | Can change IaC | Can reach AWS | How |
|---|---|---|---|
| Me (repo owner) | Yes, through PRs into `main` | Apply, from my PC only | Identity Center, Admin permission set assigned per session |
| GitHub Actions | No (read-only checkout) | Read-only plan | OIDC, trust pinned to this repo's `main` and its own PRs |
| Anyone opening a fork PR | Proposes changes only | No | Fork PRs get no OIDC token and no secrets |
| Dependabot | Opens PRs | No | Its PRs run the same required checks |

## STRIDE

| Threat | Example | Control in this repo | Left over |
|---|---|---|---|
| **S**poofing | Another repo, or a fork, presents a GitHub token to assume the plan role | Trust policy: exact `sub` for this repo, `aud = sts.amazonaws.com`, `StringEquals` only. Tested by `CKV_P10_4` and the module tests | Any branch PR inside this repo matches `pull_request`; acceptable because only I can push branches |
| **T**ampering | A PR edits the workflow to skip the checks, or disables a scanner | Branch ruleset: PR required, required status checks, no force pushes, no bypass. Checks run from the PR's own workflow, so removing one makes the required check missing and the PR cannot merge | An owner can still edit the ruleset itself |
| **T**ampering | A malicious action release, or a moved tag | Actions pinned to commit SHAs; scanner binaries checked against SHA-256 checksums; Dependabot for updates | A compromised upstream at the pinned SHA would still run; review Dependabot diffs |
| **T**ampering | State file edited or deleted | Versioned bucket, TLS-only policy, public access blocked, CI role cannot write | `force_destroy` is on for lab teardown; off in production |
| **R**epudiation | Who changed the trail? | The trail being built logs every API call; GitHub keeps the PR history; role session names include the run ID (`gha-plan-<run_id>`) | Local applies log as my SSO user, not a PR |
| **I**nformation disclosure | Secrets or account IDs leak through commits, logs or plan output | gitleaks in pre-commit and CI over full history; account IDs, emails and bucket names in `*.tfvars` (gitignored) and GitHub secrets; budget emails marked `sensitive`; plan role denied S3 object, secret and parameter reads | Plan output in the job log shows resource names; repo is public, so the job summary only prints the `Plan:` line |
| **D**enial of service | CI minutes burned, or a lock left behind | `concurrency` cancels superseded runs; `timeout-minutes`; plan never takes the lock | - |
| **E**levation of privilege | The plan role is used to change AWS | `ReadOnlyAccess` plus explicit denies; 1-hour sessions; apply needs a separate human sign-in | `ReadOnlyAccess` still lists a lot of metadata; a custom least-privilege plan policy would be tighter |

## What an attacker with the pipeline could do

With full control of a workflow run (for example a malicious PR from a branch of
this repo), an attacker gets one hour of read-only access to two lab accounts:
resource configuration and the Terraform state, but no S3 objects, secrets or
parameters, and no write access. They cannot apply, and they cannot get long-lived
credentials, because none exist.
