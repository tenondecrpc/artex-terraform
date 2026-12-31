variable "name_prefix" {
  description = "Prefix of every resource name, as <project_name>-<deployment>-<environment>. It is also the name of the cluster."
  type        = string
}

variable "kubernetes_version" {
  description = "Version of Kubernetes. ARTEX needs 1.31 or later."
  type        = string

  validation {
    condition     = can(regex("^1\\.[0-9]+$", var.kubernetes_version)) && try(tonumber(split(".", var.kubernetes_version)[1]) >= 31, false)
    error_message = "kubernetes_version must be 1.31 or later, such as 1.36."
  }
}

variable "vpc_id" {
  description = "VPC of the cluster."
  type        = string
}

variable "control_plane_subnet_ids" {
  description = "Two subnets in different zones, used by the control plane and nothing else."
  type        = list(string)
}

variable "node_subnet_id" {
  description = "Private subnet of the nodes and of the tunnel, with a route to the internet."
  type        = string
}

variable "admin_role_arns" {
  description = "IAM roles or users that administer the cluster, besides whoever creates it."
  type        = set(string)
  default     = []
}

variable "viewer_role_arns" {
  description = "IAM roles that read everything in the cluster, its secrets too, and change nothing. GitHub Actions plans with one: see docs/github-actions.md."
  type        = set(string)
  default     = []
}

variable "permissions_boundary_arn" {
  description = "Policy that limits what the role of the tunnel can do, whatever its own policy says."
  type        = string
  default     = null
}

variable "role_arns" {
  description = "Roles of the control plane, of the driver of the volumes, and of the nodes, if they exist already. Without them, the module creates its own."
  type = object({
    cluster = string
    ebs_csi = string
    node    = string
  })
  default = null
}

variable "node_instance_type" {
  description = "Size of the node: x86_64. Each running task can use up to 2 vCPU and 2 GiB on top of the panel and the database."
  type        = string
}

variable "log_retention_days" {
  description = "Days that the logs of the control plane are kept."
  type        = number
  default     = 90
}
