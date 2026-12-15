output "cluster_id" {
  description = "DB cluster identifier"
  value       = aws_rds_cluster.this.id
}

output "cluster_arn" {
  description = "DB cluster ARN"
  value       = aws_rds_cluster.this.arn
}

output "endpoint" {
  description = "Writer endpoint"
  value       = aws_rds_cluster.this.endpoint
}

output "reader_endpoint" {
  description = "Load-balanced reader endpoint"
  value       = aws_rds_cluster.this.reader_endpoint
}

output "port" {
  description = "Database port"
  value       = aws_rds_cluster.this.port
}

output "master_user_secret_arn" {
  description = "Secrets Manager ARN of the managed master password"
  value       = try(aws_rds_cluster.this.master_user_secret[0].secret_arn, null)
}

output "instance_ids" {
  description = "Cluster instance identifiers"
  value       = aws_rds_cluster_instance.this[*].id
}
