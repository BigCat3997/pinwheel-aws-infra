output "plan_id" {
  description = "Backup plan ID"
  value       = try(aws_backup_plan.this[0].id, null)
}

output "plan_arn" {
  description = "Backup plan ARN"
  value       = try(aws_backup_plan.this[0].arn, null)
}

output "selection_id" {
  description = "Backup selection ID"
  value       = try(aws_backup_selection.this[0].id, null)
}
