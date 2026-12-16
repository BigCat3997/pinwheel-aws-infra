module "local_vpc" {
  source = "../../base/vpc"

  create     = true
  name       = var.vpc_name
  cidr_block = var.vpc_cidr_block
  tags       = var.tags
}

module "local_subnet" {
  source = "../../base/subnet"

  vpc_id          = module.local_vpc.id
  private_subnets = var.private_subnets
  tags            = var.tags
}

# No internet gateway, NAT gateway or EIP: the only routes are the implicit
# local one and the S3 gateway endpoint prefix list.
module "local_route_table" {
  source = "../../base/route-table"

  vpc_id = module.local_vpc.id
  private_route_tables = [
    { name = var.private_route_table_name, nat_gw_name = null }
  ]
  tags = var.tags
}

module "local_route_table_association" {
  source = "../../base/route-table-association"

  private_rtb_assoc = [
    for s in var.private_subnets : {
      key              = "${s.name}-assoc"
      subnet_name      = s.name
      route_table_name = var.private_route_table_name
    }
  ]
  public_subnet_ids       = {}
  private_subnet_ids      = module.local_subnet.private_subnets
  public_route_table_ids  = {}
  private_route_table_ids = module.local_route_table.private_route_table_ids
}

module "local_s3_gateway_endpoint" {
  source = "../../base/vpc-endpoint"

  name            = var.s3_gateway_endpoint_name
  vpc_id          = module.local_vpc.id
  service_name    = "com.amazonaws.${var.aws_region}.s3"
  endpoint_type   = "Gateway"
  route_table_ids = values(module.local_route_table.private_route_table_ids)
  tags            = var.tags
}

# Security groups
module "local_ec2_sg" {
  source = "../../base/sg"

  name   = var.ec2_sg_name
  vpc_id = module.local_vpc.id

  # No inbound rules: access is through SSM Session Manager only.
  # HTTPS out reaches the SSM endpoints (VPC) and S3 (via the gateway endpoint).
  egress_rules = [
    {
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "HTTPS to SSM interface endpoints and S3 gateway endpoint"
    }
  ]

  tags = var.tags
}

module "local_ssm_endpoint_sg" {
  source = "../../base/sg"

  name   = var.ssm_endpoint_sg_name
  vpc_id = module.local_vpc.id

  security_rules = [
    {
      from_port         = 443
      to_port           = 443
      protocol          = "tcp"
      security_group_id = module.local_ec2_sg.id
      description       = "HTTPS from the EC2 instance"
    }
  ]

  tags = var.tags
}

# SSM interface endpoints: ssm, ssmmessages, ec2messages
module "local_ssm_endpoints" {
  source   = "../../base/vpc-endpoint"
  for_each = toset(local.ssm_endpoint_services)

  name                = "${var.ssm_endpoint_name_prefix}-${each.key}"
  vpc_id              = module.local_vpc.id
  service_name        = "com.amazonaws.${var.aws_region}.${each.key}"
  endpoint_type       = "Interface"
  subnet_ids          = local.private_subnet_ids
  security_group_ids  = [module.local_ssm_endpoint_sg.id]
  private_dns_enabled = true
  tags                = var.tags
}

# Test bucket
module "local_s3" {
  source = "../../base/s3"

  bucket_name       = var.s3_bucket_name
  force_destroy     = var.s3_force_destroy
  enable_versioning = true
  enable_encryption = true
  s3_objects        = var.s3_test_objects
  tags              = var.tags
}

# EC2 role: Session Manager + read-only access to the test bucket
module "local_ec2_role" {
  source = "../../base/iam-role"

  name                    = "${var.ec2_name}-role"
  path                    = "/"
  description             = "EC2 role for Session Manager and read access to the test bucket"
  assume_role_policy_file = "${path.module}/files/iam/ec2-assume-role-policy.json"
  managed_policy_arns     = ["arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"]
  inline_policies = {
    "S3ReadTestBucket" = templatefile("${path.module}/templates/iam/s3-read-policy.json.tftpl", {
      bucket_arn         = jsonencode(module.local_s3.arn)
      bucket_objects_arn = jsonencode("${module.local_s3.arn}/*")
    })
  }

  tags = var.tags
}

module "local_ec2" {
  source = "../../base/ec2"

  name                         = var.ec2_name
  ami_id                       = coalesce(var.ec2_ami_id, data.aws_ssm_parameter.amazon_linux_2023_ami.value)
  instance_profile_name        = "${var.ec2_name}-profile"
  role_name                    = module.local_ec2_role.role_name
  instance_type                = var.ec2_instance_type
  subnet_id                    = module.local_subnet.private_subnets[var.ec2_subnet_name]
  security_group_ids           = [module.local_ec2_sg.id]
  associate_public_ip          = false
  user_data                    = file("${path.module}/scripts/ec2_setup.sh")
  volume_size                  = var.ec2_volume_size
  volume_type                  = "gp3"
  volume_encrypted             = true
  volume_delete_on_termination = true
  tags                         = var.tags

  # The SSM agent can only register once the endpoints exist
  depends_on = [
    module.local_route_table_association,
    module.local_ssm_endpoints,
    module.local_s3_gateway_endpoint,
  ]
}
