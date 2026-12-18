variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default     = {}
}

variable "vpc_name" {
  description = "VPC name"
  type        = string
}

variable "vpc_cidr_block" {
  description = "VPC CIDR block"
  type        = string
}

variable "public_subnets" {
  description = "Public subnets (one per AZ)"
  type = list(object({
    name = string
    cidr = string
    az   = string
  }))
}

variable "private_subnets" {
  description = "Private subnets (one per AZ)"
  type = list(object({
    name = string
    cidr = string
    az   = string
  }))
}

variable "internet_gateway_name" {
  description = "Internet gateway name"
  type        = string
}

variable "nat_gateway_name" {
  description = "Regional NAT gateway name"
  type        = string
}

variable "public_route_table_name" {
  description = "Route table shared by all public subnets"
  type        = string
}

variable "private_route_table_name" {
  description = "Route table shared by all private subnets (default route -> regional NAT gateway)"
  type        = string
}

variable "s3_gateway_endpoint_name" {
  description = "S3 gateway VPC endpoint name"
  type        = string
}

variable "bastion_name" {
  description = "Bastion EC2 name"
  type        = string
}

variable "bastion_sg_name" {
  description = "Bastion security group name"
  type        = string
}

variable "bastion_subnet_name" {
  description = "Public subnet name where the bastion is placed"
  type        = string
}

variable "bastion_ami_id" {
  description = "Override AMI ID; null uses the latest Amazon Linux 2023"
  type        = string
  default     = null
}

variable "bastion_instance_type" {
  description = "Bastion instance type"
  type        = string
  default     = "t3.micro"
}

variable "bastion_volume_size" {
  description = "Bastion root volume size (GiB)"
  type        = number
  default     = 20
}

variable "bastion_volume_type" {
  description = "Bastion root volume type"
  type        = string
  default     = "gp3"
}

variable "bastion_volume_encrypted" {
  description = "Encrypt the bastion root volume"
  type        = bool
  default     = true
}

variable "bastion_associate_public_ip" {
  description = "Assign a public IP to the bastion"
  type        = bool
  default     = false
}

variable "bastion_volume_tags" {
  description = "Extra tags for the bastion root volume"
  type        = map(string)
  default     = {}
}

# RDS MySQL (Multi-AZ DB instance)
variable "db_identifier" {
  description = "DB instance identifier"
  type        = string
}

variable "db_sg_name" {
  description = "DB security group name"
  type        = string
}

variable "db_parameter_group_name" {
  description = "DB parameter group name"
  type        = string
}

variable "db_option_group_name" {
  description = "DB option group name (audit plugin)"
  type        = string
}

variable "db_monitoring_role_name" {
  description = "Enhanced Monitoring IAM role name"
  type        = string
}

variable "db_engine_version" {
  description = "MySQL major version; also used for the parameter and option group"
  type        = string
  default     = "8.4"
}

variable "db_instance_class" {
  description = "Instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "db_allocated_storage" {
  description = "Storage in GiB"
  type        = number
  default     = 20
}

variable "db_max_allocated_storage" {
  description = "Storage autoscaling ceiling in GiB; null disables"
  type        = number
  default     = 100
}

variable "db_kms_key_id" {
  description = "Storage KMS key ARN; null uses aws/rds"
  type        = string
  default     = null
}

variable "db_name" {
  description = "Initial database name; null creates none"
  type        = string
  default     = null
}

variable "db_master_username" {
  description = "Master username (password managed in Secrets Manager)"
  type        = string
  default     = "admin"
}

variable "db_port" {
  description = "Database port"
  type        = number
  default     = 3306
}

variable "db_ca_cert_identifier" {
  description = "Certificate authority"
  type        = string
  default     = "rds-ca-rsa2048-g1"
}

variable "db_backup_retention_days" {
  description = "Automated backup retention (1-35)"
  type        = number
  default     = 7
}

variable "db_backup_window" {
  description = "Daily backup window in UTC (hh24:mi-hh24:mi). 14:20-14:50 = 21:20 VNT"
  type        = string
  default     = "14:20-14:50"
}

variable "db_maintenance_window" {
  description = "Weekly maintenance window in UTC; must not overlap the backup window"
  type        = string
  default     = "sun:19:00-sun:19:30"
}

variable "db_deletion_protection" {
  description = "Enable deletion protection"
  type        = bool
  default     = true
}

variable "db_skip_final_snapshot" {
  description = "Skip the final snapshot on destroy"
  type        = bool
  default     = false
}

variable "db_audit_events" {
  description = "SERVER_AUDIT_EVENTS of the audit plugin"
  type        = string
  default     = "CONNECT,QUERY"
}

variable "db_long_query_time" {
  description = "Seconds after which a query is logged as slow"
  type        = number
  default     = 2
}

variable "db_log_exports" {
  description = "Log types exported to CloudWatch Logs"
  type        = list(string)
  default     = ["audit", "error", "general", "iam-db-auth-error", "slowquery"]
}

variable "db_log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 14
}

# S3 bucket
variable "create_s3" {
  description = "Create the S3 bucket"
  type        = bool
  default     = false
}

variable "s3_bucket_name" {
  description = "S3 bucket name (globally unique); required when create_s3 is true"
  type        = string
  default     = null
}

variable "s3_force_destroy" {
  description = "Allow deleting a non-empty bucket"
  type        = bool
  default     = false
}

variable "db_performance_insights_enabled" {
  description = "Enable Performance Insights (required for advanced Database Insights)"
  type        = bool
  default     = true
}

variable "db_database_insights_mode" {
  description = "Database Insights mode: standard or advanced (advanced needs Performance Insights enabled, 465-day retention)"
  type        = string
  default     = "advanced"

  validation {
    condition     = contains(["standard", "advanced"], var.db_database_insights_mode)
    error_message = "Must be standard or advanced."
  }
}

variable "db_master_user_secret_rotation_enabled" {
  description = "Enable automatic rotation of the RDS-managed master user secret"
  type        = bool
  default     = true
}

variable "db_master_user_secret_rotation_days" {
  description = "Days between automatic rotations of the managed master user secret"
  type        = number
  default     = 7
}

variable "db_engine" {
  description = "Database engine"
  type        = string
  default     = "mysql"
}

variable "db_multi_az" {
  description = "Deploy a Multi-AZ DB instance (primary plus synchronous standby)"
  type        = bool
  default     = true
}

variable "db_storage_type" {
  description = "Storage type (gp3, io1, io2, gp2)"
  type        = string
  default     = "gp3"
}

variable "db_storage_encrypted" {
  description = "Encrypt the DB storage"
  type        = bool
  default     = true
}

variable "db_secondary_database_name" {
  description = "Secondary database name; empty to skip"
  type        = string
  default     = ""
}

variable "db_manage_master_user_password" {
  description = "Let RDS manage the master password in Secrets Manager"
  type        = bool
  default     = true
}

variable "db_bootstrap_enabled" {
  description = "Run the database bootstrap step (cannot be true with a managed master password)"
  type        = bool
  default     = false
}

variable "db_publicly_accessible" {
  description = "Make the DB instance publicly accessible"
  type        = bool
  default     = false
}

variable "db_copy_tags_to_snapshot" {
  description = "Copy instance tags to snapshots"
  type        = bool
  default     = true
}

variable "db_auto_minor_version_upgrade" {
  description = "Enable automatic minor version upgrades"
  type        = bool
  default     = false
}

variable "db_monitoring_interval" {
  description = "Enhanced Monitoring interval in seconds (0 disables)"
  type        = number
  default     = 60
}

variable "db_iam_database_authentication_enabled" {
  description = "Enable IAM database authentication (needed to export iam-db-auth-error logs)"
  type        = bool
  default     = true
}

variable "db_performance_insights_retention_days" {
  description = "Performance Insights retention in days; null uses 465 for advanced Database Insights and 7 otherwise"
  type        = number
  default     = null
}
