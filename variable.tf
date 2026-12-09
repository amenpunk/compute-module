variable "aws_region" {
  description = "The AWS region to deploy resources in"
  type        = string
  default     = "us-east-1"
  validation {
    condition     = contains(["us-east-1", "us-west-2", "eu-west-1"], var.aws_region)
    error_message = "The AWS region must be one of: us-east-1, us-west-2, eu-west-1."
  }
}

variable "admin_cidr" {
  description = "The CIDR block for the admin network"
  type        = string
  validation {
    condition     = can(cidrnetmask(var.admin_cidr))
    error_message = "The admin_cidr must be a valid CIDR block."
  }
}

variable "enable_nat" {
  type        = bool
  description = "Enable NAT Gateway"
  default     = false
}
