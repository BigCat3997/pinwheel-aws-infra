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

# Aurora cluster
variable "create_aurora" {
  description = "Create the Aurora cluster"
  type        = bool
  default     = false
}

variable "aurora_identifier" {
  description = "DB cluster identifier"
  type        = string
  default     = null
}

variable "aurora_sg_name" {
  description = "Aurora security group name"
  type        = string
  default     = null
}

variable "aurora_engine" {
  description = "aurora-postgresql or aurora-mysql"
  type        = string
  default     = "aurora-postgresql"
}

variable "aurora_engine_version" {
  description = "Engine version"
  type        = string
  default     = "17.9"
}

variable "aurora_instance_class" {
  description = "Provisioned instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "aurora_instance_count" {
  description = "Writer plus readers; 2 gives Multi-AZ"
  type        = number
  default     = 2
}

variable "aurora_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "aurora_database_name" {
  description = "Initial database name; null creates none"
  type        = string
  default     = null
}

variable "aurora_master_username" {
  description = "Master username"
  type        = string
  default     = "postgres"
}

variable "aurora_iam_database_authentication_enabled" {
  description = "Enable IAM database authentication"
  type        = bool
  default     = false
}

variable "aurora_storage_type" {
  description = "null = Aurora Standard, aurora-iopt1 = I/O-Optimized"
  type        = string
  default     = null
}

variable "aurora_kms_key_id" {
  description = "Storage KMS key ARN; null uses aws/rds"
  type        = string
  default     = null
}

variable "aurora_ca_cert_identifier" {
  description = "Certificate authority"
  type        = string
  default     = "rds-ca-rsa2048-g1"
}

variable "aurora_backup_retention_days" {
  description = "Automated backup retention (1-35). Ignored when create_aurora_backup is true: aurora_pitr_retention_days is used instead"
  type        = number
  default     = 7
}

variable "aurora_deletion_protection" {
  description = "Enable deletion protection"
  type        = bool
  default     = true
}

variable "aurora_skip_final_snapshot" {
  description = "Skip the final snapshot on destroy"
  type        = bool
  default     = false
}

variable "aurora_database_insights_mode" {
  description = "standard or advanced (advanced uses 15 month retention)"
  type        = string
  default     = "advanced"
}

variable "aurora_monitoring_role_name" {
  description = "Enhanced Monitoring IAM role name"
  type        = string
  default     = "rds-monitoring-role"
}

variable "aurora_log_exports" {
  description = "Log types exported to CloudWatch Logs"
  type        = list(string)
  default     = ["iam-db-auth-error", "instance", "postgresql"]
}

# Aurora AWS Backup (times are HH:MM in aurora_backup_timezone, default VNT)
variable "create_aurora_backup" {
  description = "Create the AWS Backup plan for Aurora (requires create_aurora)"
  type        = bool
  default     = false
}

variable "aurora_backup_plan_name" {
  description = "AWS Backup plan name"
  type        = string
  default     = null
}

variable "aurora_backup_vault_name" {
  description = "AWS Backup vault name"
  type        = string
  default     = null
}

variable "aurora_backup_role_name" {
  description = "IAM role name used by AWS Backup"
  type        = string
  default     = null
}

variable "aurora_backup_timezone" {
  description = "IANA timezone for the AWS Backup rule schedules (VNT = Asia/Ho_Chi_Minh, UTC+7)"
  type        = string
  default     = "Asia/Ho_Chi_Minh"
}

variable "aurora_pitr_time" {
  description = "Time (HH:MM) of the continuous backup (PITR) rule"
  type        = string
  default     = "21:30"
}

variable "aurora_pitr_retention_days" {
  description = "PITR recovery point retention (1-35)"
  type        = number
  default     = 35
}

variable "aurora_snapshot_time" {
  description = "Time (HH:MM) of the snapshot backup rule"
  type        = string
  default     = "21:40"
}

variable "aurora_snapshot_retention_days" {
  description = "Snapshot recovery point retention in days"
  type        = number
  default     = 35
}

variable "aurora_set_native_backup_window" {
  description = "Send aurora_native_backup_start to the cluster. Set false while a PITR (continuous) recovery point is attached: RDS then rejects any window change"
  type        = bool
  default     = true
}

variable "aurora_native_backup_start" {
  description = "Start (HH:MM, VNT) of Aurora's native 30-minute automated backup window"
  type        = string
  default     = "21:20"

  validation {
    condition     = can(regex("^([01]?[0-9]|2[0-3]):[0-5][0-9]$", var.aurora_native_backup_start))
    error_message = "Must be H:MM or HH:MM (24h), e.g. 0:35 or 21:20."
  }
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
