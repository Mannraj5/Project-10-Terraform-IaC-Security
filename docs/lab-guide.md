# Lab guide

Step by step, from an empty repo to a blocked-then-fixed pull request and a clean
teardown. Commands are PowerShell on Windows; they work the same in bash.

Budget: the identity lab's US$5 budget stays on. This project adds its own US$2
budget in harbourline-dev. Destroy `envs/lab` at the end of every session.

## 0. Tools

| Tool | Version | Check |
|---|---|---|
| Terraform | 1.17.2 | `terraform version` |
| AWS CLI | v2 | `aws --version` |
| Checkov, pytest | see `requirements-dev.txt` | `.venv\Scripts\checkov --version` |
| Trivy | 0.76.2 | `trivy --version` |
| gitleaks | 8.30.1 | `gitleaks version` |

Offline checks, no AWS needed:

```powershell
terraform fmt -check -recursive
foreach ($m in Get-ChildItem modules -Directory) { terraform -chdir="$($m.FullName)" init -backend=false; terraform -chdir="$($m.FullName)" test }
.venv\Scripts\python -m pytest -q tests/policies
.venv\Scripts\checkov --config-file .checkov.yaml --skip-check CKV_P10_4
trivy config --skip-dirs tests --skip-dirs .venv .
gitleaks git --redact .
```

## 1. Admin access for the session

Applies need write access in two accounts. Sign in to the management account console
as root (only for this assignment step), then IAM Identity Center > AWS accounts:

1. Assign the **Admin** permission set (1-hour session) to your admin identity on
   **harbourline-dev** and on the **management account**.
2. Create two CLI profiles (one-time):

   ```powershell
   aws configure sso --profile p10-dev    # reuse an existing SSO session name; harbourline-dev, role Admin
   aws configure sso --profile p10-mgmt   # same session; the management account, role Admin
   aws sso login --sso-session <session-name>
   aws sts get-caller-identity --profile p10-dev
   aws sts get-caller-identity --profile p10-mgmt
   ```

Sign out of root once the assignment shows Success. Remove both assignments at the end
of the session (step 9).

## 2. Bootstrap (once per project, not per session)

```powershell
cd bootstrap
Copy-Item terraform.tfvars.example terraform.tfvars   # put in the two real account IDs
terraform init
terraform plan "-out=bootstrap.tfplan"   # quotes: PowerShell splits -out=x.y at the dot
terraform apply "bootstrap.tfplan"
terraform output
```

This creates the state bucket, the GitHub OIDC provider and a read-only plan role in
each account. The first apply uses local state (the bucket does not exist yet). Then move
the state into the bucket, so CI can plan bootstrap too:

```powershell
Copy-Item ..\envs\lab\backend.hcl backend.hcl     # same bucket, key comes from main.tf
terraform init -migrate-state "-backend-config=backend.hcl"   # answer yes
``` If an account already has a GitHub OIDC provider, set
`create_oidc_provider = false` for that module.

**Check the repo's OIDC subject format first.** Newer repos use GitHub's immutable
subjects, which include numeric IDs:

```powershell
gh api repos/<owner>/<repo>/actions/oidc/customization/sub   # use_immutable_subject: true?
gh api repos/<owner>/<repo> --jq "{repo_id: .id, owner_id: .owner.id}"
```

If `use_immutable_subject` is true, set `github_owner_id` and `github_repo_id` (defaults
in `bootstrap/variables.tf`). Otherwise the first CI plan fails with "Not authorized to
perform sts:AssumeRoleWithWebIdentity".

## 3. GitHub repository secrets

Settings > Secrets and variables > Actions > New repository secret:

| Secret | Value |
|---|---|
| `AWS_DEV_ACCOUNT_ID` | harbourline-dev account ID |
| `AWS_MGMT_ACCOUNT_ID` | management account ID |
| `AWS_PLAN_ROLE_DEV` | `terraform output -raw plan_role_dev_arn` |
| `AWS_PLAN_ROLE_MGMT` | `terraform output -raw plan_role_mgmt_arn` |
| `TF_STATE_BUCKET` | `terraform output -raw tf_state_bucket` |
| `BUDGET_ALERT_EMAILS` | `["you@example.com"]` (a JSON list) |

None of these are credentials. They are secrets only so that account IDs and the
email stay out of the public logs.

## 4. Deploy the lab

```powershell
cd ..\envs\lab
Copy-Item backend.hcl.example backend.hcl            # bucket = tf_state_bucket output
Copy-Item terraform.tfvars.example terraform.tfvars  # account IDs + alert email
terraform init -backend-config=backend.hcl
terraform plan "-out=lab.tfplan"
terraform apply "lab.tfplan"
```

The budget's alert email arrives as an **AWS User Notifications** verification email
(Gmail may flag it). Don't use the email's button cold: in the harbourline-dev console go to
User Notifications > Delivery channels, tick the Pending address, **Resend verification**,
then click the new email's link while signed in to that account.

Check in the console: CloudTrail > Trails shows `p10-dev-trail` logging; Billing >
Budgets shows `p10-dev-monthly`; Identity Center > Permission sets shows
`p10-Developer-Sydney` (no assignments).

## 5. Make the checks required

Settings > Rules > Rulesets > New branch ruleset, target `main`:

- Restrict deletions, block force pushes
- Require a pull request before merging, **0 required approvals** (a solo owner cannot
  approve their own PR; the status checks do the blocking. In a team, require 1.)
- Require status checks to pass: **static checks** and **terraform plan (read-only OIDC)**
- Bypass list: empty

## 6. The demo pull request

```powershell
git switch -c demo/public-bucket
```

Add `envs/lab/demo.tf` with a bucket that is open to the internet (public access block
off, public-read bucket policy), push, open a PR. Expected: the **static checks**
job fails (on 30 Nov the first failure was custom check CKV_P10_3, no Owner tag; every
scanner now runs, so Checkov and Trivy public-access findings show too) and the merge
button is blocked.
Screenshot the failed check and the blocked merge box.

Then replace the file with the `secure-bucket` module, push again, watch both checks
go green, screenshot, merge.

## 7. Drift test

The drift workflow checks `bootstrap/` every day and `envs/lab` only while it is
deployed.

1. In the console, change the `p10-dev-monthly` budget limit from 2 to 3.
2. Actions > drift > Run workflow. Expected: the job fails with "DRIFT" and shows
   the budget change. Screenshot.
3. `terraform apply` from `envs/lab` to put it back, re-run drift, expect "No drift".

## 8. Teardown (every session)

```powershell
cd envs\lab
terraform destroy
aws cloudtrail describe-trails --profile p10-dev --query "trailList[?Name=='p10-dev-trail']"   # expect []
```

Keep `bootstrap/`: it costs about a cent a month and the pipeline cannot sign in without
it. The drift job skips the lab while it is not deployed, so it can stay on. Next day:
Billing > Bills (management account), record the real spend in the README.

To remove bootstrap for good: delete the `backend "s3"` block in `bootstrap/main.tf`,
`terraform init -migrate-state` (state comes back to a local file), then
`terraform destroy`.

## 9. Close the session

Remove the Admin assignments from step 1: AWS accounts > the account > Users and groups >
select the user > **Change permission sets** > untick **Admin** only. Do not use **Remove
access** if the user has other permission sets on that account: it removes all of them for
the account, with no choice. Check the remaining roles still work (`aws sts
get-caller-identity --profile <other profile>`), then `aws sso logout`.
