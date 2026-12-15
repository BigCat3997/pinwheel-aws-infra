resource "aws_backup_plan" "this" {
  count = var.create ? 1 : 0

  name = var.name

  dynamic "rule" {
    for_each = var.rules
    content {
      rule_name                    = rule.value.name
      target_vault_name            = var.vault_name
      schedule                     = rule.value.schedule
      schedule_expression_timezone = rule.value.timezone
      start_window                 = rule.value.start_window
      completion_window            = rule.value.completion_window
      enable_continuous_backup     = rule.value.enable_continuous_backup
      recovery_point_tags          = rule.value.recovery_point_tags

      lifecycle {
        delete_after       = rule.value.delete_after
        cold_storage_after = rule.value.cold_storage_after
      }
    }
  }

  tags = var.tags
}

resource "aws_backup_selection" "this" {
  count = var.create ? 1 : 0

  name         = var.selection_name
  plan_id      = aws_backup_plan.this[0].id
  iam_role_arn = var.iam_role_arn
  resources    = var.resource_arns
}
