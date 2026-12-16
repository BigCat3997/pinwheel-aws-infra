variable "aws_region" {
  description = "AWS region (also used for the endpoint service names)"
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

variable "private_subnets" {
  description = "Private subnets (no route to the internet)"
  type = list(object({
    name = string
    cidr = string
    az   = string
  }))
}

variable "private_route_table_name" {
  description = "Route table shared by all private subnets (local route + S3 gateway endpoint only)"
  type        = string
}

variable "s3_gateway_endpoint_name" {
  description = "S3 gateway endpoint name"
  type        = string
}

variable "ssm_endpoint_name_prefix" {
  description = "Name prefix of the SSM interface endpoints; the service name is appended"
  type        = string
}

variable "ssm_endpoint_sg_name" {
  description = "Security group name for the SSM interface endpoints"
  type        = string
}

variable "ec2_name" {
  description = "EC2 instance name"
  type        = string
}

variable "ec2_sg_name" {
  description = "EC2 security group name"
  type        = string
}

variable "ec2_subnet_name" {
  description = "Name of the private subnet for the EC2 instance"
  type        = string
}

variable "ec2_instance_type" {
  description = "Instance type"
  type        = string
  default     = "t3.micro"
}

variable "ec2_ami_id" {
  description = "AMI override; null uses the latest Amazon Linux 2023"
  type        = string
  default     = null
}

variable "ec2_volume_size" {
  description = "Root volume size in GiB"
  type        = number
  default     = 20
}

variable "s3_bucket_name" {
  description = "Test bucket name (globally unique)"
  type        = string
}

variable "s3_force_destroy" {
  description = "Allow deleting a non-empty bucket"
  type        = bool
  default     = true
}

variable "s3_test_objects" {
  description = "Objects uploaded to the bucket for the fetch test. Key is the object key; source is a local file"
  type = map(object({
    source       = string
    content_type = optional(string)
  }))
  default = {}
}
