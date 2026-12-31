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

variable "control_plane_subnet_ids" {
  description = "Two subnets in different zones, used by the control plane and nothing else."
  type        = list(string)
}

variable "node_subnet_id" {
  description = "Private subnet of the nodes, with a route to the internet."
  type        = string
}

variable "admin_cidrs" {
  description = "Public addresses that may reach the API of the cluster, such as [\"203.0.113.10/32\"]."
  type        = list(string)

  validation {
    condition     = length(var.admin_cidrs) > 0 && alltrue([for cidr in var.admin_cidrs : can(cidrhost(cidr, 0)) && try(tonumber(split("/", cidr)[1]) >= 16, false)])
    error_message = "admin_cidrs needs at least one CIDR, and none wider than a /16: the API must not be open to the internet."
  }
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

variable "node_instance_type" {
  description = "Size of the node: x86_64. Each running task can use up to 2 vCPU and 2 GiB on top of the panel and the database."
  type        = string
}

variable "log_retention_days" {
  description = "Days that the logs of the control plane are kept."
  type        = number
  default     = 90
}
