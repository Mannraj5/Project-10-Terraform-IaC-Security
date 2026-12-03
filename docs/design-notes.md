# Design notes

The decisions that shaped this repo, why I made them, and what I would change for a
real team.

## 1. New resources next to the identity lab, not an import of it

The identity lab (Project 8) already runs an organisation CloudTrail, IAM Identity
Center and a Developer permission set, all built by hand in the console. Importing
them into Terraform would have been the better story ("ClickOps to code"), but one
bad `apply` or `destroy` could break a lab other projects still use.

So everything here is new and prefixed `p10-`: an account trail in harbourline-dev
with its own bucket, a budget, and a copy of the Developer permission set called
`p10-Developer-Sydney`. The permission set is created **unassigned**, so applying or
destroying it never changes anyone's access. `terraform destroy` removes only
Project 10 resources.

Trade-off: a second trail in the Dev account means management events are delivered
twice (once by the org trail, once by this one). The second copy is billed at
US$2 per 100,000 events. A lab account produces a few thousand events a day, so
that is cents, and the trail only exists during a session.

## 2. The pipeline can only read

GitHub Actions reaches AWS through OIDC. There are no access keys in GitHub or
anywhere else. Each job gets a token from GitHub, AWS checks it against the role's
trust policy and hands back credentials that last at most an hour.

- **Trust is pinned to exact subjects:** `repo:Mannraj5@224984902/Project-10-Terraform-IaC-Security@1476351326:ref:refs/heads/main`
  and `...:pull_request`. The numbers are the owner and repo IDs (GitHub's immutable
  subjects, see below). No `StringLike`, no wildcards. The audience is pinned to
  `sts.amazonaws.com`. Pull requests from forks get no OIDC token from GitHub at
  all, and the workflow skips the plan job for them.
- **The role is read-only:** `ReadOnlyAccess`, plus an inline deny on data reads
  that `ReadOnlyAccess` would otherwise allow: S3 objects (except the state file),
  Secrets Manager values, SSM parameters, KMS decrypt, DynamoDB items, Lambda code.
  Plan needs to read configuration, not data.
- **`terraform plan -lock=false`:** taking the state lock is a write. Because the
  role cannot write anything, plan runs without the lock. A plan that races an apply
  could show stale changes, which is harmless; it cannot corrupt state.
- **Applies happen from my PC**, signed in through Identity Center with the Admin
  permission set (1-hour session), assigned only for the session and removed after.
  A real team would add a separate apply role behind a GitHub environment with a
  required reviewer.

**What broke on the first run:** I wrote the trust policy with the classic subject,
`repo:Mannraj5/Project-10-Terraform-IaC-Security:...`. The first pipeline run got
"Not authorized to perform sts:AssumeRoleWithWebIdentity". The repo's OIDC settings
(`gh api repos/<owner>/<repo>/actions/oidc/customization/sub`) showed
`use_immutable_subject: true`: GitHub now adds the numeric owner and repo IDs. A name
can be reused after a repo is deleted or renamed; an ID cannot, so an attacker who
recreates a repo with the same name no longer matches. The module takes
`github_owner_id` and `github_repo_id`, and `CKV_P10_4` accepts both forms but still
requires the right owner and no wildcards. The failure was the control working: an
unexpected subject was refused, not let through.

Repo names are case-sensitive here. GitHub puts the repo name into the token with
its real capitalisation and AWS compares it with `StringEquals`, so
`project-10-terraform-iac-security` would never match.

## 3. Two scan layers: code and plan

Static scans (Checkov, Trivy) read the `.tf` files. That is fast and needs no
credentials, so it runs on every push and every pull request. But a static parser
cannot evaluate everything Terraform can.

I found this with my own OIDC check: the trust policy's subjects are built with a
`for` expression from a variable. Checkov's static parser resolved the list to `[]`,
so a correct trust policy looked like one with no `sub` condition at all. Switching
to `formatlist()` made it worse (left as unevaluated text). Instead of bending the
Terraform to suit the scanner, `CKV_P10_4` runs on the JSON plan, where every value
is resolved. The other custom checks work on plain code and run in both places.

## 4. AWS provider v6 broke the "one provider region" assumption

`CKV_P10_1` checks that every `provider "aws"` block is pinned to ap-southeast-2. In
provider v6, every regional resource also accepts a `region` argument, so one
resource can quietly land in us-east-1 even when the provider is pinned. `CKV_P10_5`
fails any resource whose `region` is set to anything other than ap-southeast-2. The
same logic in the identity lab is enforced at runtime by the permission set's
`aws:RequestedRegion` condition; this catches it before anything is deployed.

`CKV_P10_2` (provider must set `allowed_account_ids`) comes from the same worry: with
two SSO profiles on one PC, it is easy to run `apply` with the wrong one. Pinned
account IDs make Terraform stop before it calls AWS.

## 5. State in S3 with native locking

State lives in a versioned, encrypted, TLS-only, non-public S3 bucket in the Dev
account. Terraform 1.10 added S3 native locking (`use_lockfile = true`), which writes
a `.tflock` object next to the state, so there is no DynamoDB table to pay for or
manage. The bucket is created by `bootstrap/`. Its first apply has to use local state,
because the bucket does not exist yet; after that the state is moved into the bucket it
created (`terraform init -migrate-state`, key `bootstrap/terraform.tfstate`).

That move closed a gap: while the bootstrap state was on my PC, the CI plan could only
see `envs/lab`, so my own OIDC trust check (`CKV_P10_4`) had no roles to look at in CI.
Now the plan job plans both configs, the check runs on the real trust policies on every
PR, and the daily drift job would fail if someone loosened a trust policy in the console.
The plan role can read exactly two objects: the two state files.

**Bootstrap is kept, the lab is destroyed.** The lab's 18 resources are destroyed after
every session (the November bill for the lab day was US$0.00). Bootstrap costs about a
cent a month (a few KB in S3; IAM roles and OIDC providers are free) and is what lets
the pipeline sign in at all. Destroying it would make every later PR fail its required
plan check. To remove it for good, move its state back to local first
(`terraform init -migrate-state` with the backend block removed), then destroy.

## 6. Scanner binaries are verified, not trusted

Trivy and gitleaks are downloaded from their official releases in CI and checked
against the published SHA-256 checksums before they run. GitHub Actions are pinned to
full commit SHAs (the tag is only a comment), and Dependabot proposes updates. A tag
can be moved to point at different code; a commit SHA cannot.

## What I would change in production

- Separate apply role in CI, behind a GitHub environment with a required reviewer,
  instead of applies from a laptop.
- KMS customer managed keys for state and logs (see S-03, S-05).
- A hash-locked requirements file for Checkov (`pip install --require-hashes`).
  Generating one for Linux from Windows was fragile, so CI installs exact top-level
  versions only.
- Remote state for `bootstrap/` too, once the bucket exists.
- SCPs to enforce the Region rule for every principal, not only the permission set.
