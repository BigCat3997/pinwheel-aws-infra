output "vpc_id" {
  description = "VPC ID"
  value       = module.local_vpc.id
}

output "private_subnets" {
  description = "Map of private subnet names to IDs"
  value       = module.local_subnet.private_subnets
}

output "s3_gateway_endpoint_id" {
  description = "S3 gateway endpoint ID"
  value       = module.local_s3_gateway_endpoint.id
}

output "ssm_endpoint_ids" {
  description = "SSM interface endpoint IDs by service"
  value       = { for k, m in module.local_ssm_endpoints : k => m.id }
}

output "ec2_instance_id" {
  description = "EC2 instance ID (use with: aws ssm start-session --target <id>)"
  value       = module.local_ec2.id
}

output "ec2_private_ip" {
  description = "EC2 private IP"
  value       = module.local_ec2.private_ip
}

output "s3_bucket_name" {
  description = "Test bucket name"
  value       = module.local_s3.name
}

output "ssm_start_session_command" {
  description = "Command to open a Session Manager shell on the EC2 instance"
  value       = "aws ssm start-session --target ${module.local_ec2.id} --region ${var.aws_region}"
}

output "s3_bucket_uri" {
  description = "S3 URI of the test bucket (use with aws s3 ls / cp)"
  value       = "s3://${module.local_s3.name}"
}

output "s3_bucket_console_url" {
  description = "AWS console URL of the test bucket"
  value       = "https://s3.console.aws.amazon.com/s3/buckets/${module.local_s3.name}?region=${var.aws_region}"
}

output "s3_test_object_uris" {
  description = "S3 URIs of the uploaded test objects"
  value       = [for k in keys(var.s3_test_objects) : "s3://${module.local_s3.name}/${k}"]
}
