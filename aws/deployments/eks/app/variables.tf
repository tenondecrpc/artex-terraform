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

variable "cluster_name" {
  description = "Name of the cluster: the cluster_name output of ../cluster."
  type        = string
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
