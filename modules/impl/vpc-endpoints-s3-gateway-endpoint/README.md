# Private EC2 with S3 Gateway Endpoint (no internet)

A VPC with **no internet gateway, NAT gateway or Elastic IP**. An Amazon Linux
2023 instance in a private subnet is reached only through SSM Session Manager,
and reads files from S3 through an **S3 gateway endpoint**. Use it to prove that
S3 is reachable while the internet is not.

## Prerequisites

- Terraform `>= 1.5` and the AWS provider `~> 6.0` (installed by `terraform init`)
- AWS credentials with permission to create VPC, EC2, IAM, S3 and VPC endpoint resources
- AWS CLI and the [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) on your machine
- A globally unique `s3_bucket_name`

## Runtime traffic flow

```mermaid
flowchart TB
  admin((Administrator))
  ssm_svc["AWS Systems Manager<br/>Session Manager"]
  s3[("Amazon S3<br/>test bucket")]

  subgraph vpc["VPC 10.97.0.0/16 (no IGW / NAT / EIP)"]
    subgraph private["Private subnet<br/>route table: local + S3 prefix list only"]
      ec2["EC2<br/>Amazon Linux 2023"]
      ssmep["SSM interface endpoints<br/>ssm, ssmmessages, ec2messages"]
    end
    s3ep["S3 Gateway Endpoint"]
  end

  admin -->|"Session Manager"| ssm_svc
  ssm_svc -.-> ssmep
  ssmep -.->|"agent connection"| ec2
  ec2 -->|"aws s3 cp / ls<br/>(S3 prefix list route)"| s3ep
  s3ep --> s3
```

## Why interface endpoints too?

The S3 gateway endpoint only carries S3 traffic. Without internet, the SSM agent
cannot reach Systems Manager, so Session Manager needs three **interface
endpoints** (`ssm`, `ssmmessages`, `ec2messages`) with private DNS enabled. They
cost per hour per AZ and are not NAT or EIP; remove them only if you reach the
instance some other way.

## Resources

| Component | Details |
| --- | --- |
| VPC | DNS support and hostnames enabled (needed for endpoint private DNS) |
| Private subnet(s) | From `private_subnets`; the route table has no default route |
| S3 gateway endpoint | `com.amazonaws.<region>.s3`, attached to the private route table |
| SSM interface endpoints | `ssm`, `ssmmessages`, `ec2messages` in the private subnets; SG allows 443 from the EC2 security group only |
| EC2 | Latest AL2023 AMI, no public IP, IMDSv2, encrypted gp3 root, SSM agent enabled |
| EC2 role | `AmazonSSMManagedInstanceCore` plus inline read-only access (`ListBucket`, `GetObject`) to the test bucket |
| EC2 security group | No inbound; outbound TCP 443 only |
| S3 bucket | Versioned, SSE-S3, public access blocked; objects from `s3_test_objects` are uploaded |

## Layout

```text
vpc-endpoints-s3-gateway-endpoint/
├── main.tf
├── variables.tf
├── locals.tf
├── outputs.tf
├── data.tf                       # AL2023 AMI lookup
├── providers.tf
├── environments/dev.tfvars
├── files/iam/ec2-assume-role-policy.json
├── files/s3/hello.txt            # test object
├── templates/iam/s3-read-policy.json.tftpl
└── scripts/ec2_setup.sh          # user data: enable the SSM agent
```

Base modules used: `vpc`, `subnet`, `route-table`, `route-table-association`,
`vpc-endpoint`, `sg`, `iam-role`, `ec2`, `s3`.

## Usage

Set a globally unique `s3_bucket_name` in `environments/dev.tfvars`, then run
everything from this folder (the `s3_test_objects` source paths are relative to it):

```bash
cd modules/impl/vpc-endpoints-s3-gateway-endpoint
terraform init
terraform plan  -var-file=environments/dev.tfvars
terraform apply -var-file=environments/dev.tfvars
```

Wait a couple of minutes for the instance to show as a managed node, then connect:

```bash
$(terraform output -raw ssm_start_session_command)
```

The AWS CLI needs the Session Manager plugin installed locally.

## Test: fetch from S3 without internet

Run inside the session (AL2023 includes the AWS CLI):

```bash
BUCKET=<value of the s3_bucket_name output>   # or use s3_bucket_uri / s3_test_object_uris

# 1. S3 works through the gateway endpoint
aws s3 ls "s3://$BUCKET/test/"
aws s3 cp "s3://$BUCKET/test/hello.txt" -

# 2. The internet does not (expect a timeout)
curl -m 5 https://example.com || echo "no internet, as expected"
```

Additional checks:

- The bucket must be in the same region as the endpoint (`aws_region`); the
  gateway endpoint does not carry cross-region S3 traffic.
- To prove the gateway endpoint is what makes S3 work, remove the endpoint from
  the route table (or destroy `local_s3_gateway_endpoint`) and run the `aws s3`
  command again: it should hang and fail.

## Troubleshooting

| Symptom | Likely cause and fix |
| --- | --- |
| `start-session` says the target is not connected | The instance is not yet a managed node. Wait 2-3 minutes after `apply`, then check `aws ssm describe-instance-information`. If it never appears, confirm the three SSM endpoints are `available`, have private DNS enabled, and that their security group allows 443 from the EC2 security group |
| `aws s3 ls` hangs, then times out | The gateway endpoint is not on the route table, or the bucket is in another region. Check the private route table for the `pl-...` S3 prefix list route |
| `AccessDenied` on `ls` or `cp` | The role only allows `ListBucket` and `GetObject` on the test bucket. Other buckets and uploads are denied |
| `BucketAlreadyExists` on `apply` | `s3_bucket_name` is not globally unique |
| `no file exists at files/s3/hello.txt` on `plan` | Run Terraform from this folder so `files/s3/hello.txt` resolves |

## Cleanup

```bash
terraform destroy -var-file=environments/dev.tfvars
```

`s3_force_destroy = true` (the default) lets Terraform empty and delete the
bucket, including object versions. Set it to `false` if you keep real data there.
The interface endpoints are billed hourly, so destroy the stack when you finish.

## Inputs

| Name | Description | Default |
| --- | --- | --- |
| `aws_region` | AWS region | required |
| `tags` | Common tags | `{}` |
| `vpc_name`, `vpc_cidr_block` | VPC name and CIDR | required |
| `private_subnets` | List of `{ name, cidr, az }` | required |
| `private_route_table_name` | Private route table name | required |
| `s3_gateway_endpoint_name` | S3 gateway endpoint name | required |
| `ssm_endpoint_name_prefix`, `ssm_endpoint_sg_name` | SSM endpoint name prefix and security group name | required |
| `ec2_name`, `ec2_sg_name` | Instance and security group names | required |
| `ec2_subnet_name` | Private subnet for the instance | required |
| `ec2_instance_type` | Instance type | `t3.micro` |
| `ec2_ami_id` | AMI override; `null` uses the latest AL2023 | `null` |
| `ec2_volume_size` | Root volume size (GiB) | `20` |
| `s3_bucket_name` | Test bucket name (globally unique) | required |
| `s3_force_destroy` | Allow deleting a non-empty bucket | `true` |
| `s3_test_objects` | Map of key to `{ source, content_type }` uploaded to the bucket | `{}` |

## Outputs

| Name | Description |
| --- | --- |
| `vpc_id` | VPC ID |
| `private_subnets` | Map of subnet name to ID |
| `s3_gateway_endpoint_id` | S3 gateway endpoint ID |
| `ssm_endpoint_ids` | SSM interface endpoint IDs by service |
| `ec2_instance_id` | Instance ID, used as the SSM target |
| `ec2_private_ip` | Instance private IP |
| `s3_bucket_name` | Test bucket name |
| `ssm_start_session_command` | Ready-to-run `aws ssm start-session` command for the instance |
| `s3_bucket_uri` | `s3://<bucket>` URI for `aws s3` commands |
| `s3_bucket_console_url` | AWS console URL of the bucket |
| `s3_test_object_uris` | `s3://` URIs of the uploaded test objects |

## Notes

- **Cost:** the three interface endpoints are billed per hour for each AZ they
  span, plus data processed. The S3 gateway endpoint is free. There is no NAT
  gateway charge.
- **Single AZ:** the default `dev.tfvars` uses one private subnet. Add subnets
  to `private_subnets` for more AZs; the interface endpoints are created in
  every listed subnet.
- **Egress:** the instance security group allows outbound `443` to `0.0.0.0/0`.
  This is safe here because the route table has no internet route; only the
  VPC and the S3 prefix list are reachable.
- **Gateway endpoint policy:** the S3 endpoint uses the default policy (full
  access). Add a restrictive endpoint policy if you want to limit which buckets
  the VPC can reach.
- **CIDR:** `10.97.0.0/16` does not overlap the `aurora` module (`10.96.0.0/16`);
  keep ranges unique if you peer or attach these VPCs later.
