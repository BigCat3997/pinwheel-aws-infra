module "local_vpc" {
  source = "../../base/vpc"

  create     = var.create_vpc
  name       = var.vpc_name
  cidr_block = var.vpc_cidr_block
  tags       = var.tags
}

module "local_subnet" {
  source = "../../base/subnet"

  vpc_id          = module.local_vpc.id
  public_subnets  = var.public_subnets
  private_subnets = var.private_subnets
  tags            = var.tags
}

module "local_internet_gateway" {
  source = "../../base/internet-gateway"

  vpc_id = module.local_vpc.id
  name   = var.internet_gateway_name
  tags   = var.tags
}

# Regional NAT gateway: one resource spanning every AZ in the VPC. It needs no
# subnet/EIP of its own (AWS auto-provisions per-AZ capacity and addresses) and
# requires an internet gateway attached to the VPC.
resource "aws_nat_gateway" "regional" {
  vpc_id            = module.local_vpc.id
  availability_mode = "regional"

  tags = merge(var.tags, {
    Name = var.nat_gateway_name
  })

  depends_on = [module.local_internet_gateway]
}

module "local_route_table" {
  source = "../../base/route-table"

  vpc_id              = module.local_vpc.id
  public_route_tables = [{ name = var.public_route_table_name }]
  private_route_tables = [
    { name = var.private_route_table_name, nat_gw_name = "regional" }
  ]
  internet_gateway_id = module.local_internet_gateway.id
  nat_gateway_ids     = { regional = aws_nat_gateway.regional.id }
  tags                = var.tags
}

module "local_route_table_association" {
  source = "../../base/route-table-association"

  public_rtb_assoc = [
    for s in var.public_subnets : {
      key              = "${s.name}-assoc"
      subnet_name      = s.name
      route_table_name = var.public_route_table_name
    }
  ]
  private_rtb_assoc = [
    for s in var.private_subnets : {
      key              = "${s.name}-assoc"
      subnet_name      = s.name
      route_table_name = var.private_route_table_name
    }
  ]
  public_subnet_ids       = module.local_subnet.public_subnets
  private_subnet_ids      = module.local_subnet.private_subnets
  public_route_table_ids  = module.local_route_table.public_route_table_ids
  private_route_table_ids = module.local_route_table.private_route_table_ids
}

module "local_s3_gateway_endpoint" {
  source = "../../base/vpc-endpoint"

  name          = var.s3_gateway_endpoint_name
  vpc_id        = module.local_vpc.id
  service_name  = "com.amazonaws.${var.aws_region}.s3"
  endpoint_type = "Gateway"
  route_table_ids = concat(
    values(module.local_route_table.public_route_table_ids),
    values(module.local_route_table.private_route_table_ids),
  )
  tags = var.tags
}

# No inbound rules: access is through SSM Session Manager only.
module "local_bastion_sg" {
  source = "../../base/sg"

  name   = var.bastion_sg_name
  vpc_id = module.local_vpc.id

  egress_rules = [
    {
      from_port   = 0
      to_port     = 0
      protocol    = "-1"
      cidr_blocks = ["0.0.0.0/0"]
      description = "Allow all outbound"
    }
  ]

  tags = var.tags
}

module "local_bastion_ssm_role" {
  source = "../../base/iam-role"

  name                    = "${var.bastion_name}-ssm-role"
  path                    = "/"
  description             = "Bastion EC2 role for Systems Manager Session Manager access"
  assume_role_policy_file = "${path.module}/files/iam/ec2-assume-role-policy.json"
  managed_policy_arns     = ["arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"]

  tags = var.tags
}

module "local_bastion_ec2" {
  source = "../../base/ec2"

  name                         = var.bastion_name
  ami_id                       = coalesce(var.bastion_ami_id, data.aws_ssm_parameter.amazon_linux_2023_ami.value)
  instance_profile_name        = "${var.bastion_name}-profile"
  role_name                    = module.local_bastion_ssm_role.role_name
  instance_type                = var.bastion_instance_type
  subnet_id                    = module.local_subnet.public_subnets[var.bastion_subnet_name]
  security_group_ids           = [module.local_bastion_sg.id]
  associate_public_ip          = var.bastion_associate_public_ip
  user_data                    = file("${path.module}/scripts/bastion_ec2_setup.sh")
  volume_size                  = var.bastion_volume_size
  volume_type                  = var.bastion_volume_type
  volume_encrypted             = var.bastion_volume_encrypted
  volume_delete_on_termination = var.bastion_volume_delete_on_termination
  volume_tags                  = var.bastion_volume_tags
  tags                         = var.tags

  # IGW route must exist before the SSM agent tries to register
  depends_on = [module.local_route_table_association, module.local_bastion_ssm_role]
}

module "local_aurora_sg" {
  source = "../../base/sg"
  count  = var.create_aurora ? 1 : 0

  name   = var.aurora_sg_name
  vpc_id = module.local_vpc.id

  security_rules = [
    {
      from_port         = var.aurora_port
      to_port           = var.aurora_port
      protocol          = "tcp"
      security_group_id = module.local_bastion_sg.id
      description       = "Aurora from bastion"
    }
  ]

  egress_rules = [
    {
      from_port   = 0
      to_port     = 0
      protocol    = "-1"
      cidr_blocks = ["0.0.0.0/0"]
      description = "Allow all outbound"
    }
  ]

  tags = var.tags
}

module "local_aurora" {
  source = "../../base/aurora-cluster"
  count  = var.create_aurora ? 1 : 0

  identifier      = var.aurora_identifier
  engine          = var.aurora_engine
  engine_version  = var.aurora_engine_version
  instance_class  = var.aurora_instance_class
  instance_count  = var.aurora_instance_count
  port            = var.aurora_port
  database_name   = var.aurora_database_name
  master_username = var.aurora_master_username

  manage_master_user_password         = var.aurora_manage_master_user_password
  master_user_secret_rotation_enabled = var.aurora_master_user_secret_rotation_enabled
  use_existing_master_secret          = var.aurora_use_existing_master_secret
  master_secret_arn                   = var.aurora_master_secret_arn
  master_password_wo_version          = var.aurora_master_password_wo_version
  master_user_secret_rotation_days    = var.aurora_master_user_secret_rotation_days
  iam_database_authentication_enabled = var.aurora_iam_database_authentication_enabled
  storage_type                        = var.aurora_storage_type
  kms_key_id                          = var.aurora_kms_key_id

  subnet_ids             = [for s in var.private_subnets : module.local_subnet.private_subnets[s.name]]
  vpc_security_group_ids = [module.local_aurora_sg[0].id]
  publicly_accessible    = var.aurora_publicly_accessible
  ca_cert_identifier     = var.aurora_ca_cert_identifier

  # With a PITR rule, AWS Backup owns the cluster retention and it must equal the rule's delete_after
  backup_retention_period = var.create_aurora_backup ? var.aurora_pitr_retention_days : var.aurora_backup_retention_days
  # null = leave the window untouched (required while a PITR recovery point is attached)
  backup_window              = var.aurora_set_native_backup_window ? local.aurora_backup_window : null
  maintenance_window         = var.aurora_maintenance_window
  apply_immediately          = var.aurora_apply_immediately
  copy_tags_to_snapshot      = var.aurora_copy_tags_to_snapshot
  auto_minor_version_upgrade = var.aurora_auto_minor_version_upgrade
  deletion_protection        = var.aurora_deletion_protection
  skip_final_snapshot        = var.aurora_skip_final_snapshot
  final_snapshot_identifier  = "${var.aurora_identifier}-final"

  database_insights_mode                = var.aurora_database_insights_mode
  performance_insights_enabled          = var.aurora_performance_insights_enabled
  performance_insights_retention_period = var.aurora_database_insights_mode == "advanced" ? 465 : 7
  monitoring_interval                   = 60
  monitoring_role_name                  = var.aurora_monitoring_role_name

  enabled_cloudwatch_logs_exports = var.aurora_log_exports

  tags = var.tags
}

# AWS Backup for Aurora: PITR rule + snapshot rule
module "local_aurora_backup_vault" {
  source = "../../base/backup-vault"

  create = var.create_aurora && var.create_aurora_backup
  name   = var.aurora_backup_vault_name
  tags   = var.tags
}

module "local_aurora_backup_role" {
  source = "../../base/iam-role"
  count  = var.create_aurora && var.create_aurora_backup ? 1 : 0

  name                    = var.aurora_backup_role_name
  path                    = "/"
  description             = "AWS Backup service role for Aurora backups"
  assume_role_policy_file = "${path.module}/files/iam/backup-assume-role-policy.json"
  managed_policy_arns = [
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup",
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores",
  ]

  tags = var.tags
}

module "local_aurora_backup_plan" {
  source = "../../base/backup-plan"

  create         = var.create_aurora && var.create_aurora_backup
  name           = var.aurora_backup_plan_name
  vault_name     = module.local_aurora_backup_vault.name
  rules          = local.aurora_backup_rules
  selection_name = "${var.aurora_backup_plan_name}-selection"
  iam_role_arn   = try(module.local_aurora_backup_role[0].role_arn, null)
  resource_arns  = var.create_aurora ? [module.local_aurora[0].cluster_arn] : []
  tags           = var.tags
}

module "local_s3" {
  source = "../../base/s3"
  count  = var.create_s3 ? 1 : 0

  bucket_name       = var.s3_bucket_name
  force_destroy     = var.s3_force_destroy
  enable_versioning = var.s3_enable_versioning
  enable_encryption = var.s3_enable_encryption
  tags              = var.tags
}
