# rds-mysql-multi-az

A VPC over three Availability Zones with public and private subnets, a regional
NAT gateway, an S3 gateway endpoint, an SSM-only bastion, an optional S3 bucket
and an **Amazon RDS for MySQL Multi-AZ DB instance deployment** (one primary and
one synchronous standby). Backups use **RDS automated backups** only; there is no
AWS Backup plan. Cloned from the [`aurora`](../aurora) module.

## Runtime traffic flow

```mermaid
flowchart TB
  admin((Administrator))
  ssm["AWS Systems Manager<br/>Session Manager"]
  cw[("CloudWatch Logs<br/>Database Insights")]

  subgraph vpc["VPC 10.98.0.0/16"]
    subgraph public["Public subnets"]
      bastion["Bastion EC2"]
    end
    subgraph private["Private subnets (3 AZs)"]
      primary["RDS MySQL primary"]
      standby["Standby (another AZ)<br/>not readable"]
    end
  end

  admin --> ssm -.-> bastion
  bastion -->|"3306"| primary
  primary -->|"synchronous replication"| standby
  primary -->|"log exports, metrics"| cw
```

## Database

| Setting | Value |
| --- | --- |
| Engine | MySQL 8.4 |
| Deployment | Multi-AZ DB instance (2 instances: primary + standby), automatic failover |
| Instance class | `db.t3.medium` |
| Storage | gp3, 20 GiB with autoscaling to 100 GiB, encrypted (`aws/rds`) |
| Credentials | User `admin`, password managed in Secrets Manager; IAM database authentication on |
| Backups | RDS automated backups, 7 days, window `14:20-14:50` UTC (21:20 VNT), point-in-time recovery |
| Maintenance | `sun:19:00-sun:19:30` UTC; minor version auto upgrade off |
| Monitoring | Database Insights **Advanced** (465 days), Enhanced Monitoring at 60s |
| Protection | Deletion protection on, final snapshot required |

## Logs

All MySQL log types are exported to `/aws/rds/instance/<identifier>/<type>`
(retention `db_log_retention_days`, 14 days):

| Export | Enabled by |
| --- | --- |
| `audit` | Option group with `MARIADB_AUDIT_PLUGIN`, events `CONNECT,QUERY` |
| `error` | On by default |
| `general` | Parameter `general_log=1` |
| `slowquery` | Parameters `slow_query_log=1`, `long_query_time=2`, `log_output=FILE` |
| `iam-db-auth-error` | IAM database authentication |

`general` and audit `QUERY` events record every statement. That costs storage,
CloudWatch ingestion and some performance on a `t3.medium`, and the logs can
contain sensitive data. For production, consider removing `general` or narrowing
`db_audit_events`.

## Usage

`s3_bucket_name` must be globally unique.

```bash
cd modules/impl/rds-mysql-multi-az
terraform init
terraform plan  -var-file=environments/dev.tfvars
terraform apply -var-file=environments/dev.tfvars
```

Reach the database with an SSM port forward through the bastion:

```bash
aws ssm start-session --target "$(terraform output -raw bastion_instance_id)" \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters "host=$(terraform output -raw db_endpoint),portNumber=3306,localPortNumber=3306"
```

To test a failover:

```bash
aws rds reboot-db-instance --db-instance-identifier bc-rds-mysql-dev-0 --force-failover
```

To destroy, first set `db_deletion_protection = false` (and optionally
`db_skip_final_snapshot = true`) and apply.

## Database inputs

| Name | Default |
| --- | --- |
| `db_identifier`, `db_sg_name`, `db_parameter_group_name`, `db_option_group_name`, `db_monitoring_role_name` | required |
| `db_engine_version` | `8.4` |
| `db_instance_class` | `db.t3.medium` |
| `db_allocated_storage`, `db_max_allocated_storage` | `20`, `100` |
| `db_name`, `db_master_username`, `db_port` | `null`, `admin`, `3306` |
| `db_kms_key_id`, `db_ca_cert_identifier` | `null`, `rds-ca-rsa2048-g1` |
| `db_backup_retention_days`, `db_backup_window` | `7`, `14:20-14:50` |
| `db_maintenance_window` | `sun:19:00-sun:19:30` |
| `db_deletion_protection`, `db_skip_final_snapshot` | `true`, `false` |
| `db_audit_events`, `db_long_query_time` | `CONNECT,QUERY`, `2` |
| `db_log_exports`, `db_log_retention_days` | all five types, `14` |

The VPC, bastion and S3 inputs are the same as in [`aurora`](../aurora/README.md).

## Outputs

`vpc_id`, `public_subnets`, `private_subnets`, `nat_gateway_id`,
`s3_gateway_endpoint_id`, `bastion_instance_id`, `bastion_public_ip`,
`db_endpoint`, `db_port`, `db_instance_arn`, `s3_bucket_name`.

The master password secret is listed in the RDS console under the instance's
**Configuration** tab (the `base/rds` module does not output its ARN).
