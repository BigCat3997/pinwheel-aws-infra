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

output "db_endpoint" {
  description = "RDS MySQL endpoint (follows the primary on failover)"
  value       = module.local_rds.endpoint
}

output "db_port" {
  description = "Database port"
  value       = module.local_rds.port
}

output "db_instance_arn" {
  description = "DB instance ARN"
  value       = module.local_rds.arn
}

output "s3_bucket_name" {
  description = "S3 bucket name"
  value       = try(module.local_s3[0].name, null)
}
