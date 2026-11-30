# Suppressed checks

Every finding the scanners raise is either fixed or listed here with a reason. A
suppression lives next to the resource it applies to (`#checkov:skip=` or
`#trivy:ignore:`), never in a global skip list, so it shows up in code review and
disappears if the resource is deleted.

Review all entries before this code is reused anywhere that is not a free-tier lab.

| ID | Resource | Checkov | Trivy | Why it is accepted here | What production would do | Review by |
|---|---|---|---|---|---|---|
| S-01 | `secure-bucket` S3 bucket | CKV_AWS_18 | AWS-0089 | Server access logging needs a second log bucket for every bucket. CloudTrail already records who changed the bucket. | Central access-log bucket in a log archive account | 2027-03-31 |
| S-02 | `secure-bucket` S3 bucket | CKV_AWS_144 | - | Cross-Region replication would copy data out of Sydney, against the data residency rule from the identity lab. | Replicate to Melbourne (ap-southeast-4) if a second Australian copy is needed | 2027-03-31 |
| S-03 | `secure-bucket` encryption | CKV_AWS_145 | AWS-0132 | SSE-S3 (AES-256, AWS managed) instead of a customer managed KMS key. A key costs US$1 a month plus requests; the lab budget is US$2. | SSE-KMS with a customer managed key and a key policy limited to the log readers | 2027-03-31 |
| S-04 | `secure-bucket` S3 bucket | CKV2_AWS_62 | - | Nothing consumes event notifications in this lab. | Notifications to SQS for the SIEM pipeline | 2027-03-31 |
| S-05 | `cloudtrail` trail | CKV_AWS_35 | AWS-0015 | Same cost reason as S-03. Log file validation is on, so tampering is still detectable. | KMS encryption of the trail | 2027-03-31 |
| S-06 | `cloudtrail` trail | CKV_AWS_252 | - | No one subscribes to per-file delivery notices. | SNS topic if a pipeline needs them | 2027-03-31 |
| S-07 | `cloudtrail` trail | CKV2_AWS_10 | AWS-0162 | Logs are read from S3 by the detection lab; CloudWatch Logs ingestion is billed per GB. | CloudWatch Logs or a SIEM with metric filters and alarms | 2027-03-31 |
| S-08 | `sydney-permission-set` inline policy | CKV_AWS_355 | - | Developers create their own resources, so ARNs are not known in advance. The policy is limited by Region, instance type and explicit denies instead (the same design tested in the identity lab). | Tag-based ABAC (`aws:ResourceTag/Team`) plus an SCP for the Region rule | 2027-03-31 |

## Checks moved, not skipped

| Check | Where it runs | Why |
|---|---|---|
| CKV_P10_4 (GitHub OIDC trust) | Plan JSON only (`checkov -f plan.json`) | The trust policy subjects are built with a `for` expression from variables. Checkov's static parser cannot evaluate it and sees an empty list, which would be a false failure. The plan JSON has the real values. **Gap:** the OIDC roles live in `bootstrap/`, whose state is local, so the CI plan (`envs/lab`) has no roles to check. Run on the bootstrap plan locally on 2026-11-30: 2 roles passed. Fix planned: move bootstrap state into the S3 bucket so CI can plan it too. |
| Built-in checks on the plan | Static job only | The plan JSON carries no `#checkov:skip` comments, so a plan scan re-reports every documented suppression (seen on the first green OIDC run: 7 of them). |
| CKV_P10_1, CKV_P10_2 (provider checks) | Static job only | In the plan JSON, provider settings such as `allowed_account_ids = var.x` are stored as references, not values, so the check cannot see them. |
