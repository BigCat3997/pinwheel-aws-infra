resource "aws_vpc_endpoint_service" "this" {
  acceptance_required        = var.acceptance_required
  network_load_balancer_arns = var.network_load_balancer_arns
  allowed_principals         = var.allowed_principals

  tags = merge(var.tags, {
    Name = var.name
  })
}
