variable "aws_region" {
  description = "The AWS region to deploy resources in"
  type        = string
  default     = "us-east-1"
}

variable "admin_cidr" {
  description = "The CIDR block for the admin network"
  type        = string
}

variable "enable_nat" {
  type        = bool
  description = "Enable NAT Gateway"
  default     = false
}
