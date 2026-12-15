<div align="center">

# Pinwheel Infrastructure (AWS)

**Small, composable Terraform building blocks for AWS.**
Pick a ready-made architecture, point it at a `.tfvars` file, and ship.

[![Terraform](https://img.shields.io/badge/terraform-%E2%89%A5%201.5-844FBA?logo=terraform&logoColor=white)](https://www.terraform.io)
[![AWS Provider](https://img.shields.io/badge/aws%20provider-~%3E%206.0-FF9900?logo=amazonaws&logoColor=white)](https://registry.terraform.io/providers/hashicorp/aws/latest)
![Base modules](https://img.shields.io/badge/base%20modules-58-2ea44f)
![Architectures](https://img.shields.io/badge/architectures-33-0969da)

</div>

---

## 💡 The idea

Two layers, one rule: **architectures are made of building blocks, never the other way round.**

```mermaid
flowchart LR
  subgraph impl["modules/impl: architectures"]
    a1["aurora"]
    a2["ec2-rds-mysql"]
    a3["eks-standards"]
    a4["..."]
  end

  subgraph base["modules/base: building blocks"]
    b1["vpc / subnet / sg"]
    b2["ec2 / asg / eks"]
    b3["aurora-cluster / rds"]
    b4["backup-plan / dlm"]
  end

  tfvars[("environments/dev.tfvars")] --> impl
  impl --> base
  base --> aws(["AWS"])
```

| Layer | Path | What lives here |
| --- | --- | --- |
| 🧱 **Base** | [`modules/base`](modules/base) | One resource family each (`vpc`, `sg`, `kms`, `aurora-cluster`, ...). Small, generic, no opinions. |
| 🏗️ **Impl** | [`modules/impl`](modules/impl) | Complete, runnable architectures that wire base modules together. Each has its own README, `environments/dev.tfvars` and `providers.tf`. |

## 🚀 Quick start

```bash
# 1. pick an architecture
cd modules/impl/aurora

# 2. initialize and preview
terraform init
terraform plan  -var-file=environments/dev.tfvars

# 3. build it
terraform apply -var-file=environments/dev.tfvars
```

Every architecture is its own root module with its own state, so you can apply
one without touching the others. Tear down with `terraform destroy -var-file=...`
(read the module README first: some resources have deletion protection on).

## 🗺️ Architecture catalog

Each folder under [`modules/impl`](modules/impl) is a self-contained stack.

### 🌐 Networking

| Architecture | What you get |
| --- | --- |
| [`vpc-standards`](modules/impl/vpc-standards) | The baseline VPC layout |
| [`centralized-egress-vpc`](modules/impl/centralized-egress-vpc) | Shared egress VPC for outbound traffic |
| [`networking-overlay-ip`](modules/impl/networking-overlay-ip) | Overlay IP networking |
| [`cloudwatch-vpce`](modules/impl/cloudwatch-vpce) | CloudWatch reached privately through VPC endpoints |
| [`openvpn-ec2`](modules/impl/openvpn-ec2) | OpenVPN server on EC2 |

### 🖥️ Compute and availability

| Architecture | What you get |
| --- | --- |
| [`ec2-ssm`](modules/impl/ec2-ssm) | EC2 reached through Session Manager, no SSH keys |
| [`ec2-bastion-linux-windows`](modules/impl/ec2-bastion-linux-windows) | Bastion plus private EC2 with CloudWatch |
| [`ec2-ha-load-balanced`](modules/impl/ec2-ha-load-balanced) | EC2 behind a load balancer for high availability |
| [`asg-ft-ec2`](modules/impl/asg-ft-ec2) | Fault-tolerant Auto Scaling group |
| [`nginx-ha-proxy`](modules/impl/nginx-ha-proxy) | Highly available NGINX proxy |
| [`alb-maintenance`](modules/impl/alb-maintenance) | ALB maintenance switch between EC2 and Lambda |
| [`ec2-efs-shared`](modules/impl/ec2-efs-shared) | EC2 instances sharing an EFS file system |
| [`eks-standards`](modules/impl/eks-standards) | EKS cluster standards |
| [`ec2-jenkins-ubuntu-agent`](modules/impl/ec2-jenkins-ubuntu-agent) | Jenkins agent on Ubuntu EC2 |

### 🗄️ Databases and backup

| Architecture | What you get |
| --- | --- |
| [`aurora`](modules/impl/aurora) | 3-AZ VPC, SSM bastion, Aurora PostgreSQL, **AWS Backup with PITR** |
| [`ec2-rds-mysql`](modules/impl/ec2-rds-mysql) | EC2 + RDS MySQL with dual backup |
| [`colocated-ec2-rds`](modules/impl/colocated-ec2-rds) | EC2 and Multi-AZ MySQL side by side |
| [`rds-sqlserver-ec2-ssm`](modules/impl/rds-sqlserver-ec2-ssm) | RDS SQL Server reached over PrivateLink |
| [`dlm-common`](modules/impl/dlm-common) | EBS snapshot lifecycle policies |

### ⚡ Serverless

| Architecture | What you get |
| --- | --- |
| [`lambda-api-gateway`](modules/impl/lambda-api-gateway) | Lambda behind an HTTP API |
| [`lambda-standards`](modules/impl/lambda-standards) | Lambda conventions |
| [`lambda-swap-target-group`](modules/impl/lambda-swap-target-group) | Swap load balancer targets with Lambda |
| [`ec2-monitor-lambda`](modules/impl/ec2-monitor-lambda) | CloudWatch alarms on EC2 with a notifier Lambda |

### 🔭 Observability, security and governance

| Architecture | What you get |
| --- | --- |
| [`ec2-ssm-cloudtrail`](modules/impl/ec2-ssm-cloudtrail) | SSM + CloudWatch agent + CloudTrail |
| [`log-simulator-ec2-cloudwatch`](modules/impl/log-simulator-ec2-cloudwatch) | Log generator with CloudWatch Logs and S3 archive |
| [`aws-config`](modules/impl/aws-config) | AWS Config compliance tracking |
| [`iam`](modules/impl/iam), [`iam-groups`](modules/impl/iam-groups) | Identities and groups |
| [`shared-resource-setup`](modules/impl/shared-resource-setup) | Resources shared across stacks |

### 🔁 Delivery and bootstrap

| Architecture | What you get |
| --- | --- |
| [`terraform-bootstrap`](modules/impl/terraform-bootstrap) | Remote state and first-run plumbing |
| [`terraform-infra-provision-codepipeline`](modules/impl/terraform-infra-provision-codepipeline) | CodePipeline that provisions infrastructure |
| [`terraform-infra-provision-codepipeline-flow`](modules/impl/terraform-infra-provision-codepipeline-flow) | The pipeline flow variant |
| [`code-commit`](modules/impl/code-commit) | CodeCommit repositories |

> Folders ending in `@tmp` are Jenkins workspace leftovers, not modules.

## ✍️ Adding a new architecture

1. Reuse or add **base modules** in `modules/base/<name>` (`main.tf`, `variables.tf`, `outputs.tf`).
2. Create `modules/impl/<name>` with `main.tf`, `variables.tf`, `outputs.tf`, `providers.tf` and `environments/dev.tfvars`.
3. Call base modules with a relative source, for example `source = "../../base/iam-role"`.
4. Keep JSON policies in `files/` or `templates/` instead of inline strings.
5. Run `terraform fmt -recursive` and `terraform validate`, then write a short `README.md` with the diagram, inputs and outputs.

## 🧰 Prerequisites

- [Terraform](https://www.terraform.io/downloads) `>= 1.5`
- [AWS CLI](https://aws.amazon.com/cli/) with working credentials
- An AWS account and IAM permissions for the resources you deploy
- [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) if you connect to EC2 over SSM

## 🛣️ Roadmap

- [ ] CI/CD pipeline for `fmt`, `validate` and `plan` on pull requests
- [ ] `staging` and `prod` variable files next to `dev`
- [ ] READMEs for the architectures that don't have one yet
