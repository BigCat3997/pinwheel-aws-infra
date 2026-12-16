locals {
  # SSM Session Manager in a VPC without internet needs all three
  ssm_endpoint_services = ["ssm", "ssmmessages", "ec2messages"]

  private_subnet_ids = [for s in var.private_subnets : module.local_subnet.private_subnets[s.name]]
}
