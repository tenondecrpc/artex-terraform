variable "aws_account_id" {
  description = "Account to deploy to. Terraform refuses to touch any other."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be the 12 digits of an account."
  }
}

variable "region" {
  description = "AWS Region."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "First part of every resource name. To deploy from GitHub Actions, it must be the ProjectName of aws/bootstrap/github.yaml."
  type        = string
  default     = "artex"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,18}[a-z0-9]$", var.project_name))
    error_message = "project_name must have 3 to 20 lowercase letters, digits, or hyphens, and start with a letter."
  }
}

variable "environment" {
  description = "Last part of the prefix of every resource, as in artex-ec2-dev."
  type        = string
  default     = "dev"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,9}$", var.environment))
    error_message = "environment must have 2 to 10 lowercase letters or digits, and start with a letter."
  }
}

variable "vpc_cidr" {
  description = "Range of the new VPC, a /16. It must not overlap a private network that ARTEX has to reach, or 172.20.0.0/16 or 10.100.0.0/16, which EKS uses for services."
  type        = string
  default     = "10.90.0.0/16"
}

variable "kubernetes_version" {
  description = "Version of Kubernetes. ARTEX needs 1.31 or later."
  type        = string
  default     = "1.36"
}

variable "admin_cidrs" {
  description = "Public addresses that may reach the API of the cluster, such as [\"203.0.113.10/32\"]."
  type        = list(string)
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
  default     = "t3.xlarge"
}

variable "permissions_boundary_arn" {
  description = "Policy that limits what the role of the flow logs can do, whatever its own policies say. GitHub Actions needs it: see docs/github-actions.md."
  type        = string
  default     = null
}
