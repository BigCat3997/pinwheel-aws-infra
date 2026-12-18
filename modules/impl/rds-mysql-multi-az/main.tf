module "local_vpc" {

  source = "../../base/vpc"

  create     = true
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
  volume_delete_on_termination = true
  volume_tags                  = var.bastion_volume_tags
  tags                         = var.tags

  # IGW route must exist before the SSM agent tries to register
  depends_on = [module.local_route_table_association, module.local_bastion_ssm_role]
}

module "local_rds_sg" {
  source = "../../base/sg"

  name   = var.db_sg_name
  vpc_id = module.local_vpc.id

  security_rules = [
    {
      from_port         = var.db_port
      to_port           = var.db_port
      protocol          = "tcp"
      security_group_id = module.local_bastion_sg.id
      description       = "MySQL from bastion"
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

# General and slow query logs must be switched on, or their log exports stay empty
resource "aws_db_parameter_group" "mysql" {
  name   = var.db_parameter_group_name
  family = "mysql${var.db_engine_version}"

  dynamic "parameter" {
    for_each = {
      general_log     = "1"
      slow_query_log  = "1"
      long_query_time = tostring(var.db_long_query_time)
      log_output      = "FILE"
    }
    content {
      name  = parameter.key
      value = parameter.value
    }
  }

  tags = var.tags
}

# Advanced auditing: the MariaDB Audit Plugin produces the "audit" log
resource "aws_db_option_group" "mysql" {
  name                     = var.db_option_group_name
  option_group_description = "MySQL audit logging"
  engine_name              = "mysql"
  major_engine_version     = var.db_engine_version

  option {
    option_name = "MARIADB_AUDIT_PLUGIN"

    option_settings {
      name  = "SERVER_AUDIT_EVENTS"
      value = var.db_audit_events
    }
  }

  tags = var.tags
}

module "local_rds_monitoring_role" {
  source = "../../base/iam-role"

  name                    = var.db_monitoring_role_name
  path                    = "/"
  description             = "RDS Enhanced Monitoring role"
  assume_role_policy_file = "${path.module}/files/iam/rds-monitoring-assume-role-policy.json"
  managed_policy_arns     = ["arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"]

  tags = var.tags
}

# Multi-AZ DB instance deployment: one primary plus one synchronous standby in another AZ
module "local_rds" {
  source = "../../base/rds"

  identifier     = var.db_identifier
  engine         = var.db_engine
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class
  multi_az       = var.db_multi_az

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage
  storage_type          = var.db_storage_type
  storage_encrypted     = var.db_storage_encrypted
  kms_key_id            = var.db_kms_key_id

  primary_database_name               = var.db_name
  secondary_database_name             = var.db_secondary_database_name
  master_username                     = var.db_master_username
  manage_master_user_password         = var.db_manage_master_user_password
  master_user_secret_rotation_enabled = var.db_master_user_secret_rotation_enabled
  master_user_secret_rotation_days    = var.db_master_user_secret_rotation_days
  bootstrap_enabled                   = var.db_bootstrap_enabled
  port                                = var.db_port

  create_db_subnet_group     = true
  db_subnet_group_subnet_ids = [for s in var.private_subnets : module.local_subnet.private_subnets[s.name]]
  vpc_security_group_ids     = [module.local_rds_sg.id]
  publicly_accessible        = var.db_publicly_accessible
  ca_cert_identifier         = var.db_ca_cert_identifier

  # RDS automated backups (snapshots + point-in-time recovery), no AWS Backup
  backup_retention_period   = var.db_backup_retention_days
  backup_window             = var.db_backup_window
  maintenance_window        = var.db_maintenance_window
  copy_tags_to_snapshot     = var.db_copy_tags_to_snapshot
  deletion_protection       = var.db_deletion_protection
  skip_final_snapshot       = var.db_skip_final_snapshot
  final_snapshot_identifier = "${var.db_identifier}-final"

  parameter_group_name       = aws_db_parameter_group.mysql.name
  option_group_name          = aws_db_option_group.mysql.name
  auto_minor_version_upgrade = var.db_auto_minor_version_upgrade

  # Advanced Database Insights and Enhanced Monitoring
  database_insights_mode                = var.db_database_insights_mode
  performance_insights_enabled          = var.db_performance_insights_enabled
  performance_insights_retention_period = coalesce(var.db_performance_insights_retention_days, var.db_database_insights_mode == "advanced" ? 465 : 7)
  monitoring_interval                   = var.db_monitoring_interval
  monitoring_role_arn                   = module.local_rds_monitoring_role.role_arn

  # All MySQL log exports. iam-db-auth-error needs IAM authentication enabled
  iam_database_authentication_enabled = var.db_iam_database_authentication_enabled
  enabled_cloudwatch_logs_exports     = var.db_log_exports
  cloudwatch_log_retention_in_days    = var.db_log_retention_days

  tags = var.tags
}

module "local_s3" {
  source = "../../base/s3"
  count  = var.create_s3 ? 1 : 0

  bucket_name       = var.s3_bucket_name
  force_destroy     = var.s3_force_destroy
  enable_versioning = true
  enable_encryption = true
  tags              = var.tags
}
