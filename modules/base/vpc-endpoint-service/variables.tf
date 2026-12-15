variable "name" {
  description = "Name tag for the VPC endpoint service"
  type        = string
}

variable "network_load_balancer_arns" {
  description = "ARNs of the Network Load Balancers that back the service"
  type        = list(string)
}

variable "acceptance_required" {
  description = "Whether connection requests to the service must be accepted"
  type        = bool
  default     = true
}

variable "allowed_principals" {
  description = "ARNs of the principals allowed to create an endpoint to the service"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default     = {}
}
