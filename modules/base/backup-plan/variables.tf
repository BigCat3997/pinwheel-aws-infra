variable "create" {
  description = "Whether to create the backup plan and selection"
  type        = bool
  default     = true
}

variable "name" {
  description = "Name of the backup plan"
  type        = string
}

variable "vault_name" {
  description = "Name of the backup vault the rules store recovery points in"
  type        = string
}

variable "rules" {
  description = <<-EOT
    Backup rules. `schedule` is a cron expression evaluated in `timezone`.
    Set `enable_continuous_backup = true` for point-in-time recovery (PITR);
    continuous rules support `delete_after` of 1-35 days and no cold storage.
  EOT
  type = list(object({
    name                     = string
    schedule                 = string
    timezone                 = optional(string, "UTC")
    start_window             = optional(number, 60)
    completion_window        = optional(number, 180)
    enable_continuous_backup = optional(bool, false)
    delete_after             = optional(number, 7)
    cold_storage_after       = optional(number)
    recovery_point_tags      = optional(map(string), {})
  }))

  validation {
    condition     = length(var.rules) > 0
    error_message = "At least one rule is required."
  }

  validation {
    condition     = alltrue([for r in var.rules : !r.enable_continuous_backup || (r.delete_after >= 1 && r.delete_after <= 35)])
    error_message = "Continuous (PITR) rules must have delete_after between 1 and 35 days."
  }

  validation {
    condition     = alltrue([for r in var.rules : !r.enable_continuous_backup || r.cold_storage_after == null])
    error_message = "Continuous (PITR) rules do not support cold storage."
  }

  validation {
    condition     = length(distinct([for r in var.rules : r.name])) == length(var.rules)
    error_message = "Rule names must be unique."
  }
}

variable "selection_name" {
  description = "Name of the backup selection"
  type        = string
}

variable "iam_role_arn" {
  description = "IAM role ARN AWS Backup assumes to run the jobs"
  type        = string
}

variable "resource_arns" {
  description = "ARNs of the resources to back up"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to the plan"
  type        = map(string)
  default     = {}
}
