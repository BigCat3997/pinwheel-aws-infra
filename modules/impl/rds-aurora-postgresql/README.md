# VPC (3 AZs) with Regional NAT, SSM Bastion and Aurora

This implementation builds a VPC spread over three Availability Zones, each
with a public and a private subnet. An internet gateway serves the public
subnets and a regional NAT gateway serves the private subnets. An S3 gateway
endpoint is attached to every route table. A single Amazon Linux 2023 bastion
sits in a public subnet and is reached only through SSM Session Manager.
Optionally, an Aurora PostgreSQL cluster (writer and reader) runs in the private
subnets and accepts connections only from the bastion. An AWS Backup plan can
protect the cluster with a point-in-time recovery (PITR) rule and a snapshot rule.

## Runtime traffic flow

```mermaid
flowchart TB
  admin((Administrator))
  ssm_svc["AWS Systems Manager<br/>Session Manager"]
  s3[("Amazon S3")]
  internet(("Internet"))

  igw["Internet Gateway"]

  subgraph vpc["VPC 10.96.0.0/16"]
    subgraph public["Public subnets (3 AZs)<br/>route table: 0.0.0.0/0 -> IGW"]
      bastion["Bastion EC2<br/>Amazon Linux 2023"]
    end

    subgraph private["Private subnets (3 AZs)<br/>route table: 0.0.0.0/0 -> NAT"]
      workloads["Future workloads"]
      aurora_w["Aurora writer"]
      aurora_r["Aurora reader<br/>(second AZ)"]
    end

    nat["Regional NAT Gateway<br/>(spans all AZs)"]
    s3ep["S3 Gateway Endpoint"]
  end

  admin -->|"Session Manager"| ssm_svc
  ssm_svc -.->|"SSM agent outbound HTTPS"| bastion
  bastion --> igw
  igw --> internet
  workloads --> nat
  nat --> igw
  bastion -->|"S3 prefix list route"| s3ep
  workloads -->|"S3 prefix list route"| s3ep
  s3ep --> s3
  bastion -->|"PostgreSQL 5432<br/>(bastion SG only)"| aurora_w
  aurora_w -.->|"Replication"| aurora_r
```

## Resources

| Component | Details |
| --- | --- |
| VPC | DNS support and hostnames enabled, CIDR from `vpc_cidr_block` |
| Subnets | 3 public and 3 private, one of each per AZ (`public_subnets`, `private_subnets`) |
| Internet gateway | Attached to the VPC; the public route table sends `0.0.0.0/0` to it |
| NAT gateway | Regional (`availability_mode = "regional"`): one resource for all AZs, no subnet or EIP needed. Requires the IGW |
| Route tables | One shared public table and one shared private table (enough because the NAT is regional) |
| S3 gateway endpoint | `com.amazonaws.<region>.s3`, attached to both route tables |
| Bastion | Latest Amazon Linux 2023 AMI (SSM public parameter), public IP optional (`bastion_associate_public_ip`, default `false`), IMDSv2 required, encrypted gp3 root volume |
| Bastion IAM | Role with `AmazonSSMManagedInstanceCore` and an instance profile |
| Bastion security group | No inbound rules; all outbound allowed. There is no key pair, so SSH is not available |

## Aurora cluster (optional)

Set `create_aurora = true` to add an Aurora PostgreSQL cluster (defined in
`main.tf`) built by the base module [`modules/base/aurora-cluster`](../../base/aurora-cluster). The
defaults mirror the console settings:

| Setting | Value |
| --- | --- |
| Engine | Aurora PostgreSQL 17.9, provisioned, `db.t3.medium` |
| Cluster ID / SG | `bc-rds-postgrea-dev-0` / `bc-sg-postgrea-dev-0` |
| Availability | 1 writer + 1 reader (`aurora_instance_count = 2`), in the 3 private subnets via a new DB subnet group |
| Credentials | Master user `postgres`, password managed in Secrets Manager (`aws/secretsmanager` key) |
| Storage | Aurora Standard, encrypted with `aws/rds`, port 5432, CA `rds-ca-rsa2048-g1` |
| Access | Not public; the security group allows 5432 only from the bastion security group |
| Monitoring | Database Insights Advanced (465-day Performance Insights), Enhanced Monitoring at 60s with role `rds-monitoring-role`, logs `postgresql`, `iam-db-auth-error`, `instance` exported to CloudWatch |
| Backup / maintenance | 7-day native retention, native backup window 21:20 VNT (`14:20-14:50` UTC), tags copied to snapshots, auto minor upgrades, deletion protection on |

Because deletion protection is on and a final snapshot is required, set
`aurora_deletion_protection = false` (and optionally `aurora_skip_final_snapshot = true`)
and apply before running `terraform destroy`. The monitoring role name is fixed,
so only one cluster per account can use the default `rds-monitoring-role`;
override `aurora_monitoring_role_name` for more.

Reach the database through the bastion with an SSM port-forward to the
`aurora_endpoint` output; fetch the password from the secret in
`aurora_master_user_secret_arn`.

## Aurora backup plan (optional)

Set `create_aurora_backup = true` (together with `create_aurora`) to protect the
cluster with AWS Backup. The plan is built by the base module
[`modules/base/backup-plan`](../../base/backup-plan), with a vault
(`backup-vault`) and a service role (`iam-role`, AWS Backup managed policies for
backup and restore). The selection is the Aurora cluster ARN only. All times are
Vietnam time (VNT, UTC+7); rule schedules use the `Asia/Ho_Chi_Minh` timezone
(`aurora_backup_timezone`), so no manual UTC conversion is needed.

| Item | Time (VNT) | Details |
| --- | --- | --- |
| Rule `aurora-pitr` | 21:30 | Continuous backup (PITR), `cron(30 21 * * ? *)`, retention 1-35 days (`aurora_pitr_retention_days`, default 35) |
| Rule `aurora-snapshot` | 21:40 | Regular snapshot backup, `cron(40 21 * * ? *)`, retention `aurora_snapshot_retention_days` (default 35) |
| Aurora native backup window | 21:20 | `aurora_native_backup_start`, converted to `14:20-14:50` UTC and set as the cluster `backup_window`; also shown by the `aurora_backup_window_utc` output |

Notes:

- The native window is not an AWS Backup rule: it is the cluster's own automated
  backup window, set on the cluster (30 minutes, the RDS minimum). It overlaps
  the 21:30 and 21:40 rules, which is harmless because Aurora backups are
  incremental and storage-level.
- While the PITR rule is attached, AWS Backup owns the cluster's backup
  retention, so the cluster uses `aurora_pitr_retention_days` and ignores
  `aurora_backup_retention_days`. Setting any other value fails with
  `InvalidParameterValue ... associated with AwsBackupRecoveryPointArn`.
- The native window has the same restriction: while a PITR recovery point is
  attached, RDS rejects window changes (`The PreferredBackupWindow can be blank,
  or you can use the current value`). Keep `aurora_set_native_backup_window = false`
  in that state. To move the window to 21:20 VNT, set the window before PITR
  exists (first apply with `create_aurora_backup = false`, `aurora_set_native_backup_window = true`),
  or delete the continuous recovery point from the vault, apply the window, then
  re-enable the backup plan.
- A PITR rule cannot use cold storage, and PITR retention is capped at 35 days.
- Vault, role and plan are created only when both `create_aurora` and
  `create_aurora_backup` are true. The vault name, plan name and role name are
  required inputs in that case (`aurora_backup_vault_name`,
  `aurora_backup_plan_name`, `aurora_backup_role_name`).
- A vault that still holds recovery points cannot be deleted; remove them before
  `terraform destroy`.

## S3 bucket (optional)

Set `create_s3 = true` and `s3_bucket_name` (globally unique) to add a bucket
from the `s3` base module: versioning on, SSE-S3 encryption, public access
blocked. Traffic from the VPC reaches it through the S3 gateway endpoint. The
bucket is not granted to the bastion role; add an IAM policy if the bastion needs
access. `s3_force_destroy` allows deleting a non-empty bucket.

## Layout

```text
aurora/
├── main.tf            # VPC, NAT, endpoint, bastion, Aurora, backup plan
├── variables.tf
├── locals.tf          # VNT -> UTC backup window, backup rules
├── outputs.tf
├── data.tf            # AL2023 AMI lookup
├── providers.tf
├── environments/dev.tfvars
├── files/iam/ec2-assume-role-policy.json
├── files/iam/backup-assume-role-policy.json
└── scripts/bastion_ec2_setup.sh   # user data: enable the SSM agent
```

Base modules used: `vpc`, `subnet`, `internet-gateway`, `route-table`,
`route-table-association`, `vpc-endpoint`, `sg`, `iam-role`, `ec2`,
`aurora-cluster`, `backup-vault`, `backup-plan`, `s3`.

## Usage

```bash
cd modules/impl/aurora
terraform init
terraform plan  -var-file=environments/dev.tfvars
terraform apply -var-file=environments/dev.tfvars
```

Connect to the bastion:

```bash
aws ssm start-session --target "$(terraform output -raw bastion_instance_id)"
```

The AWS CLI needs the Session Manager plugin installed locally.

## Inputs

| Name | Description | Default |
| --- | --- | --- |
| `aws_region` | AWS region (also used for the S3 endpoint service name) | required |
| `tags` | Common tags | `{}` |
| `vpc_name`, `vpc_cidr_block` | VPC name and CIDR | required |
| `public_subnets`, `private_subnets` | Lists of `{ name, cidr, az }`, one entry per AZ | required |
| `internet_gateway_name` | Internet gateway name | required |
| `nat_gateway_name` | Regional NAT gateway name | required |
| `public_route_table_name`, `private_route_table_name` | Route table names | required |
| `s3_gateway_endpoint_name` | S3 gateway endpoint name | required |
| `bastion_name`, `bastion_sg_name` | Bastion and security group names | required |
| `bastion_subnet_name` | Name of the public subnet for the bastion | required |
| `bastion_ami_id` | AMI override; `null` uses the latest AL2023 | `null` |
| `bastion_instance_type` | Instance type | `t3.micro` |
| `bastion_volume_size` / `_type` / `_encrypted` | Root volume settings | `20` / `gp3` / `true` |
| `bastion_associate_public_ip` | Assign a public IP to the bastion | `false` |
| `bastion_volume_tags` | Extra tags for the root volume | `{}` |
| `create_aurora` | Create the Aurora cluster and its security group | `false` |
| `aurora_identifier`, `aurora_sg_name` | Cluster ID and security group name (required when `create_aurora` is true) | `null` |
| `aurora_engine`, `aurora_engine_version` | Engine and version | `aurora-postgresql`, `17.9` |
| `aurora_instance_class`, `aurora_instance_count` | Instance class; writer plus readers (2 = Multi-AZ) | `db.t3.medium`, `2` |
| `aurora_port`, `aurora_database_name` | Port and optional initial database | `5432`, `null` |
| `aurora_master_username` | Master user (password managed in Secrets Manager) | `postgres` |
| `aurora_iam_database_authentication_enabled` | IAM database authentication | `false` |
| `aurora_storage_type` | `null` = Aurora Standard, `aurora-iopt1` = I/O-Optimized | `null` |
| `aurora_kms_key_id` | Storage KMS key ARN; `null` uses `aws/rds` | `null` |
| `aurora_ca_cert_identifier` | Certificate authority | `rds-ca-rsa2048-g1` |
| `aurora_backup_retention_days` | Backup retention (1-35) | `7` |
| `aurora_deletion_protection`, `aurora_skip_final_snapshot` | Deletion safeguards | `true`, `false` |
| `aurora_database_insights_mode` | `standard` or `advanced` | `advanced` |
| `aurora_monitoring_role_name` | Enhanced Monitoring role name | `rds-monitoring-role` |
| `create_aurora_backup` | Create the AWS Backup plan for Aurora (requires `create_aurora`) | `false` |
| `aurora_backup_plan_name`, `aurora_backup_vault_name`, `aurora_backup_role_name` | Backup plan, vault and IAM role names (required when `create_aurora_backup` is true) | `null` |
| `aurora_backup_timezone` | IANA timezone of the rule schedules | `Asia/Ho_Chi_Minh` |
| `aurora_pitr_time`, `aurora_pitr_retention_days` | PITR rule time (HH:MM) and retention (1-35) | `21:30`, `35` |
| `aurora_snapshot_time`, `aurora_snapshot_retention_days` | Snapshot rule time (HH:MM) and retention | `21:40`, `35` |
| `aurora_native_backup_start` | Start (HH:MM, VNT) of Aurora's native 30-minute backup window | `21:20` |
| `aurora_set_native_backup_window` | Send the native window to the cluster; `false` leaves it untouched (needed while PITR is attached) | `true` |
| `create_s3` | Create the S3 bucket | `false` |
| `s3_bucket_name` | Bucket name (required when `create_s3` is true) | `null` |
| `s3_force_destroy` | Allow deleting a non-empty bucket | `false` |
| `aurora_log_exports` | Log types exported to CloudWatch | `postgresql`, `iam-db-auth-error`, `instance` |

## Outputs

| Name | Description |
| --- | --- |
| `vpc_id` | VPC ID |
| `public_subnets`, `private_subnets` | Maps of subnet name to ID |
| `nat_gateway_id` | Regional NAT gateway ID |
| `s3_gateway_endpoint_id` | S3 gateway endpoint ID |
| `bastion_instance_id` | Bastion instance ID, used as the SSM target |
| `bastion_public_ip` | Bastion public IP (empty unless `bastion_associate_public_ip` is true) |
| `aurora_endpoint` | Aurora writer endpoint (`null` when not created) |
| `aurora_reader_endpoint` | Aurora reader endpoint (`null` when not created) |
| `aurora_master_user_secret_arn` | Secrets Manager ARN of the master password |
| `aurora_backup_plan_id` | AWS Backup plan ID (`null` when not created) |
| `aurora_backup_window_utc` | Aurora native backup window in UTC (`14:20-14:50` by default) |
| `s3_bucket_name` | S3 bucket name (`null` when not created) |

## Notes

- The regional NAT gateway needs a recent AWS provider (`~> 6.0`, locked at a
  version that supports `availability_mode`) and is not available in every
  region; check regional NAT support before changing `aws_region`.
- The bastion sits in a public subnet. With `bastion_associate_public_ip = false`
  (default) it has no public IP and the SSM agent reaches the SSM endpoints
  through the regional NAT gateway; set it to `true` to give it a public IP and
  use the IGW directly. To make it fully private, also move it to a private
  subnet.
- Choose a `vpc_cidr_block` that does not overlap other VPCs you may peer or
  attach to a transit gateway.
