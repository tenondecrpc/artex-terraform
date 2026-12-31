variable "name_prefix" {
  description = "Prefix of every resource name, as <project_name>-<deployment>-<environment>."
  type        = string
}

variable "vpc_cidr" {
  description = "Range of the VPC, a /16. It must not overlap a private network that ARTEX has to reach."
  type        = string

  validation {
    condition     = can(regex("/16$", var.vpc_cidr)) && try(cidrhost(var.vpc_cidr, 0) == split("/", var.vpc_cidr)[0], false)
    error_message = "vpc_cidr must be the network address of a /16, such as 10.90.0.0/16."
  }
}

variable "enable_eks_subnets" {
  description = "Adds what EKS needs: a private subnet for the nodes behind a NAT gateway, and two small subnets for the control plane."
  type        = bool
  default     = false
}

variable "flow_log_retention_days" {
  description = "Days that the VPC flow logs are kept. They are the record, independent of ARTEX, of which addresses were tested."
  type        = number
  default     = 90
}

variable "permissions_boundary_arn" {
  description = "Policy that limits what the role of the flow logs can do, whatever its own policies say. GitHub Actions needs it: see docs/github-actions.md."
  type        = string
  default     = null
}
