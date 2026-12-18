variable "identifier" {
  description = "DB cluster identifier"
  type        = string
}

variable "engine" {
  description = "aurora-postgresql or aurora-mysql"
  type        = string
  default     = "aurora-postgresql"

  validation {
    condition     = contains(["aurora-postgresql", "aurora-mysql"], var.engine)
    error_message = "engine must be aurora-postgresql or aurora-mysql."
  }
}

variable "engine_version" {
  description = "Engine version, for example 17.9"
  type        = string
}

variable "instance_class" {
  description = "Instance class for every cluster instance"
  type        = string
  default     = "db.t3.medium"
}

variable "instance_count" {
  description = "Number of instances: 1 writer plus (n-1) readers. Use 2 or more for Multi-AZ"
  type        = number
  default     = 2

  validation {
    condition     = var.instance_count >= 1
    error_message = "instance_count must be at least 1."
  }
}

variable "port" {
  description = "Database port; null uses the engine default"
  type        = number
  default     = null
}

variable "database_name" {
  description = "Initial database name; null creates none"
  type        = string
  default     = null
}

variable "master_username" {
  description = "Master username"
  type        = string
}

variable "manage_master_user_password" {
  description = "Let RDS manage the master password in Secrets Manager"
  type        = bool
  default     = true
}

variable "master_user_secret_kms_key_id" {
  description = "KMS key for the managed secret; null uses aws/secretsmanager"
  type        = string
  default     = null
}

variable "master_user_secret_rotation_enabled" {
  description = "Enable automatic rotation of the managed master user secret (only when manage_master_user_password is true)"
  type        = bool
  default     = true
}

variable "master_user_secret_rotation_days" {
  description = "Days between automatic rotations of the managed master user secret"
  type        = number
  default     = 7
}

variable "use_existing_master_secret" {
  description = "Read the master password from an existing Secrets Manager secret (ephemeral, write-only); opposite of manage_master_user_password"
  type        = bool
  default     = false
}

variable "master_secret_arn" {
  description = "ARN or name of the existing secret whose secret string is the master password; required when use_existing_master_secret is true"
  type        = string
  default     = null
}

variable "master_password_wo_version" {
  description = "Increment to make Terraform send the (write-only) master password again, e.g. after the secret changes"
  type        = number
  default     = 1
}

variable "master_password" {
  description = "Master password when manage_master_user_password is false"
  type        = string
  default     = null
  sensitive   = true
}

variable "iam_database_authentication_enabled" {
  description = "Enable IAM database authentication"
  type        = bool
  default     = false
}

variable "storage_type" {
  description = "null for Aurora Standard, aurora-iopt1 for Aurora I/O-Optimized"
  type        = string
  default     = null
}

variable "storage_encrypted" {
  description = "Encrypt the cluster storage"
  type        = bool
  default     = true
}

variable "kms_key_id" {
  description = "KMS key ARN for storage encryption; null uses aws/rds"
  type        = string
  default     = null
}

variable "subnet_ids" {
  description = "Subnet IDs for the DB subnet group (at least 2 AZs)"
  type        = list(string)
}

variable "vpc_security_group_ids" {
  description = "Security group IDs for the cluster"
  type        = list(string)
}

variable "publicly_accessible" {
  description = "Assign public IPs to the instances"
  type        = bool
  default     = false
}

variable "ca_cert_identifier" {
  description = "Certificate authority identifier"
  type        = string
  default     = null
}

variable "cluster_parameter_group_name" {
  description = "DB cluster parameter group; null uses the engine default"
  type        = string
  default     = null
}

variable "instance_parameter_group_name" {
  description = "DB parameter group; null uses the engine default"
  type        = string
  default     = null
}

variable "enable_local_write_forwarding" {
  description = "Forward writes issued on readers to the writer"
  type        = bool
  default     = false
}

variable "backup_retention_period" {
  description = "Automated backup retention in days (1-35)"
  type        = number
  default     = 7
}

variable "backup_window" {
  description = "Daily backup window (UTC); null lets RDS choose"
  type        = string
  default     = null
}

variable "maintenance_window" {
  description = "Weekly maintenance window (UTC); null lets RDS choose"
  type        = string
  default     = null
}

variable "copy_tags_to_snapshot" {
  description = "Copy cluster tags to snapshots and automated backups"
  type        = bool
  default     = true
}

variable "auto_minor_version_upgrade" {
  description = "Enable automatic minor version upgrades"
  type        = bool
  default     = true
}

variable "deletion_protection" {
  description = "Protect the cluster from deletion"
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on destroy"
  type        = bool
  default     = false
}

variable "final_snapshot_identifier" {
  description = "Final snapshot name; required when skip_final_snapshot is false"
  type        = string
  default     = null
}

variable "apply_immediately" {
  description = "Apply modifications immediately instead of in the maintenance window"
  type        = bool
  default     = false
}

variable "database_insights_mode" {
  description = "standard or advanced"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "advanced"], var.database_insights_mode)
    error_message = "database_insights_mode must be standard or advanced."
  }
}

variable "performance_insights_enabled" {
  description = "Enable Performance Insights (required for advanced Database Insights)"
  type        = bool
  default     = true
}

variable "performance_insights_retention_period" {
  description = "Days: 7, 31, 62 ... 731 in months, or 465 (15 months, needed for advanced mode)"
  type        = number
  default     = 7
}

variable "performance_insights_kms_key_id" {
  description = "KMS key for Performance Insights; null uses aws/rds"
  type        = string
  default     = null
}

variable "monitoring_interval" {
  description = "Enhanced Monitoring interval in seconds (0 disables; 1, 5, 10, 15, 30, 60)"
  type        = number
  default     = 60
}

variable "monitoring_role_name" {
  description = "Name of the Enhanced Monitoring IAM role created when monitoring_interval > 0"
  type        = string
  default     = "rds-monitoring-role"
}

variable "enabled_cloudwatch_logs_exports" {
  description = "Log types to export, for example [\"postgresql\", \"iam-db-auth-error\", \"instance\"]"
  type        = list(string)
  default     = []
}

variable "cloudwatch_log_retention_in_days" {
  description = "Retention of the exported log groups"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
  default     = {}
}
