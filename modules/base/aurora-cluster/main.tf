resource "aws_db_subnet_group" "this" {
  name       = "${var.identifier}-subnet-group"
  subnet_ids = var.subnet_ids

  tags = merge(var.tags, {
    Name = "${var.identifier}-subnet-group"
  })
}

# Existing secret holding the master password, read ephemerally so it never reaches plan/state
ephemeral "aws_secretsmanager_secret_version" "master_password" {
  count = var.use_existing_master_secret ? 1 : 0

  secret_id = var.master_secret_arn
}

# Rotation of the RDS-managed master secret (RDS rotates it every 7 days by default)
resource "aws_secretsmanager_secret_rotation" "master_user" {
  count = var.manage_master_user_password ? 1 : 0

  secret_id        = aws_rds_cluster.this.master_user_secret[0].secret_arn
  rotation_enabled = var.master_user_secret_rotation_enabled

  rotation_rules {
    automatically_after_days = var.master_user_secret_rotation_days
  }
}

# Pre-create the export log groups so retention is controlled
resource "aws_cloudwatch_log_group" "this" {
  for_each = toset(var.enabled_cloudwatch_logs_exports)

  name              = "/aws/rds/cluster/${var.identifier}/${each.value}"
  retention_in_days = var.cloudwatch_log_retention_in_days

  tags = merge(var.tags, {
    Name = "/aws/rds/cluster/${var.identifier}/${each.value}"
  })
}

resource "aws_iam_role" "monitoring" {
  count = var.monitoring_interval > 0 ? 1 : 0

  name = var.monitoring_role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "monitoring" {
  count = var.monitoring_interval > 0 ? 1 : 0

  role       = aws_iam_role.monitoring[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

resource "aws_rds_cluster" "this" {
  cluster_identifier = var.identifier

  engine         = var.engine
  engine_version = var.engine_version
  engine_mode    = "provisioned"
  database_name  = var.database_name
  port           = var.port

  master_username               = var.master_username
  manage_master_user_password   = var.manage_master_user_password ? true : null
  master_user_secret_kms_key_id = var.manage_master_user_password ? var.master_user_secret_kms_key_id : null
  master_password               = var.manage_master_user_password || var.use_existing_master_secret ? null : var.master_password
  master_password_wo            = var.use_existing_master_secret ? ephemeral.aws_secretsmanager_secret_version.master_password[0].secret_string : null
  master_password_wo_version    = var.use_existing_master_secret ? var.master_password_wo_version : null

  iam_database_authentication_enabled = var.iam_database_authentication_enabled

  storage_type      = var.storage_type
  storage_encrypted = var.storage_encrypted
  kms_key_id        = var.kms_key_id

  db_subnet_group_name            = aws_db_subnet_group.this.name
  vpc_security_group_ids          = var.vpc_security_group_ids
  db_cluster_parameter_group_name = var.cluster_parameter_group_name

  enable_local_write_forwarding = var.enable_local_write_forwarding

  backup_retention_period      = var.backup_retention_period
  preferred_backup_window      = var.backup_window
  preferred_maintenance_window = var.maintenance_window
  copy_tags_to_snapshot        = var.copy_tags_to_snapshot

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : var.final_snapshot_identifier
  apply_immediately         = var.apply_immediately

  database_insights_mode                = var.database_insights_mode
  performance_insights_enabled          = var.performance_insights_enabled
  performance_insights_retention_period = var.performance_insights_enabled ? var.performance_insights_retention_period : null
  performance_insights_kms_key_id       = var.performance_insights_enabled ? var.performance_insights_kms_key_id : null

  monitoring_interval = var.monitoring_interval
  monitoring_role_arn = try(aws_iam_role.monitoring[0].arn, null)

  enabled_cloudwatch_logs_exports = var.enabled_cloudwatch_logs_exports

  tags = var.tags

  lifecycle {
    precondition {
      condition     = var.skip_final_snapshot || var.final_snapshot_identifier != null
      error_message = "final_snapshot_identifier must be set when skip_final_snapshot is false."
    }

    precondition {
      condition     = var.manage_master_user_password || var.use_existing_master_secret || var.master_password != null
      error_message = "master_password must be provided when manage_master_user_password and use_existing_master_secret are both false."
    }

    precondition {
      condition     = !(var.manage_master_user_password && var.use_existing_master_secret)
      error_message = "manage_master_user_password and use_existing_master_secret are mutually exclusive."
    }

    precondition {
      condition     = !var.use_existing_master_secret || var.master_secret_arn != null
      error_message = "master_secret_arn must be set when use_existing_master_secret is true."
    }

    precondition {
      condition     = var.database_insights_mode != "advanced" || (var.performance_insights_enabled && var.performance_insights_retention_period == 465)
      error_message = "Advanced Database Insights requires Performance Insights enabled with a 465-day (15 month) retention."
    }
  }

  depends_on = [aws_cloudwatch_log_group.this, aws_iam_role_policy_attachment.monitoring]
}

resource "aws_rds_cluster_instance" "this" {
  count = var.instance_count

  identifier         = "${var.identifier}-${count.index}"
  cluster_identifier = aws_rds_cluster.this.id

  engine         = aws_rds_cluster.this.engine
  engine_version = aws_rds_cluster.this.engine_version
  instance_class = var.instance_class

  db_subnet_group_name    = aws_db_subnet_group.this.name
  db_parameter_group_name = var.instance_parameter_group_name
  publicly_accessible     = var.publicly_accessible
  ca_cert_identifier      = var.ca_cert_identifier

  auto_minor_version_upgrade = var.auto_minor_version_upgrade
  copy_tags_to_snapshot      = var.copy_tags_to_snapshot
  apply_immediately          = var.apply_immediately

  performance_insights_enabled          = var.performance_insights_enabled
  performance_insights_retention_period = var.performance_insights_enabled ? var.performance_insights_retention_period : null
  performance_insights_kms_key_id       = var.performance_insights_enabled ? var.performance_insights_kms_key_id : null

  monitoring_interval = var.monitoring_interval
  monitoring_role_arn = try(aws_iam_role.monitoring[0].arn, null)

  tags = merge(var.tags, {
    Name = "${var.identifier}-${count.index}"
  })
}
