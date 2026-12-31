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
  description = "Range of the new VPC, a /16. It must not overlap a private network that ARTEX has to reach."
  type        = string
  default     = "10.90.0.0/16"
}

variable "instance_type" {
  description = "Size of the instance: Nitro and x86_64. Each running task can use up to 2 vCPU and 2 GiB on top of the panel and the database."
  type        = string
  default     = "t3.xlarge"
}

variable "data_volume_size_gb" {
  description = "Size of the volume with the database, the evidence, and the keys."
  type        = number
  default     = 100
}

variable "keep_final_snapshot" {
  description = "Takes a snapshot of the data volume when it is destroyed. The snapshot holds the findings and is billed until somebody deletes it."
  type        = bool
  default     = true
}

variable "artex_release" {
  description = "Release of ARTEX: the tag of its images, and the commit of that release for the Compose file. The two must match."
  type = object({
    version = string
    commit  = string
  })
  default = {
    version = "0.7.3"
    commit  = "13afe834033e8f46014b60936cf97fd27581476d"
  }
}

variable "permissions_boundary_arn" {
  description = "Policy that limits what the roles of this deployment can do, whatever their own policies say. GitHub Actions needs it: see docs/github-actions.md."
  type        = string
  default     = null
}
