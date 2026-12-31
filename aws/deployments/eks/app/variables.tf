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

variable "sandbox_volume_size_gb" {
  description = "Size of the volume with the workspaces of the tasks."
  type        = number
  default     = 50
}

variable "data_volume_size_gb" {
  description = "Size of the volume with the recorded traffic and the reports, and of the one with the database."
  type        = number
  default     = 50
}
