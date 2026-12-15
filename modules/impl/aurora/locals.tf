locals {
  vnt_utc_offset_minutes = 7 * 60

  # "HH:MM" (VNT) -> AWS Backup cron; evaluated in var.aurora_backup_timezone
  aurora_pitr_cron     = "cron(${tonumber(split(":", var.aurora_pitr_time)[1])} ${tonumber(split(":", var.aurora_pitr_time)[0])} * * ? *)"
  aurora_snapshot_cron = "cron(${tonumber(split(":", var.aurora_snapshot_time)[1])} ${tonumber(split(":", var.aurora_snapshot_time)[0])} * * ? *)"

  # Aurora native backup window is in UTC (hh24:mi-hh24:mi)
  aurora_window_start_vnt = tonumber(split(":", var.aurora_native_backup_start)[0]) * 60 + tonumber(split(":", var.aurora_native_backup_start)[1])
  aurora_window_start_utc = (local.aurora_window_start_vnt - local.vnt_utc_offset_minutes + 1440) % 1440
  aurora_window_end_utc   = (local.aurora_window_start_utc + 30) % 1440

  aurora_backup_window = format(
    "%02d:%02d-%02d:%02d",
    floor(local.aurora_window_start_utc / 60), local.aurora_window_start_utc % 60,
    floor(local.aurora_window_end_utc / 60), local.aurora_window_end_utc % 60,
  )

  aurora_backup_rules = [
    {
      name                     = "aurora-pitr"
      schedule                 = local.aurora_pitr_cron
      timezone                 = var.aurora_backup_timezone
      enable_continuous_backup = true
      delete_after             = var.aurora_pitr_retention_days
    },
    {
      name                     = "aurora-snapshot"
      schedule                 = local.aurora_snapshot_cron
      timezone                 = var.aurora_backup_timezone
      enable_continuous_backup = false
      delete_after             = var.aurora_snapshot_retention_days
    },
  ]
}
