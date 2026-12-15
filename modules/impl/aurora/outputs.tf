output "vpc_id" {
  description = "VPC ID"
  value       = module.local_vpc.id
}

output "public_subnets" {
  description = "Map of public subnet names to IDs"
  value       = module.local_subnet.public_subnets
}

output "private_subnets" {
  description = "Map of private subnet names to IDs"
  value       = module.local_subnet.private_subnets
}

output "nat_gateway_id" {
  description = "Regional NAT gateway ID"
  value       = aws_nat_gateway.regional.id
}

output "s3_gateway_endpoint_id" {
  description = "S3 gateway endpoint ID"
  value       = module.local_s3_gateway_endpoint.id
}

output "bastion_instance_id" {
  description = "Bastion instance ID (use with: aws ssm start-session --target <id>)"
  value       = module.local_bastion_ec2.id
}

output "bastion_public_ip" {
  description = "Bastion public IP"
  value       = module.local_bastion_ec2.public_ip
}

output "aurora_endpoint" {
  description = "Aurora writer endpoint"
  value       = try(module.local_aurora[0].endpoint, null)
}

output "aurora_reader_endpoint" {
  description = "Aurora reader endpoint"
  value       = try(module.local_aurora[0].reader_endpoint, null)
}

output "aurora_master_user_secret_arn" {
  description = "Secrets Manager ARN of the Aurora master password"
  value       = try(module.local_aurora[0].master_user_secret_arn, null)
}

output "aurora_backup_plan_id" {
  description = "AWS Backup plan ID for Aurora"
  value       = module.local_aurora_backup_plan.plan_id
}

output "aurora_backup_window_utc" {
  description = "Aurora native automated backup window (UTC)"
  value       = local.aurora_backup_window
}

output "s3_bucket_name" {
  description = "S3 bucket name"
  value       = try(module.local_s3[0].name, null)
}
