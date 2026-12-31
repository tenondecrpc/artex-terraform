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

variable "ec2_enabled" {
  description = "Deploys ARTEX on EC2. Before you turn it off, read how to remove it in docs/ec2.md."
  type        = bool
  default     = true

  validation {
    condition     = var.ec2_enabled || var.eks_enabled
    error_message = "Set ec2_enabled or eks_enabled to true. To remove everything, use terraform destroy."
  }
}

variable "eks_enabled" {
  description = "Deploys ARTEX on EKS. Before you turn it off, read how to remove it in docs/eks.md."
  type        = bool
  default     = false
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
  description = "Last part of the prefix of every resource, as in artex-ec2-dev. It is the name of this folder."
  type        = string
  default     = "dev"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,9}$", var.environment))
    error_message = "environment must have 2 to 10 lowercase letters or digits, and start with a letter."
  }

  # A folder that somebody copied, and did not finish changing, would touch the other one.
  validation {
    condition     = var.environment == basename(abspath(path.root))
    error_message = "environment must be the name of the folder: ${basename(abspath(path.root))}."
  }
}

# On both

variable "artex_version" {
  description = "Version of ARTEX: https://github.com/BaaRai/ARTEX/releases. After changing it, run terraform init and terraform apply. Read first how to upgrade, in docs/ec2.md or docs/eks.md."
  type        = string
  default     = "0.7.3"
  # Known in terraform init, which downloads the chart of this version.
  const = true

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.artex_version))
    error_message = "artex_version must be a full version without the v, such as 0.7.3: one that moves would change what runs without a plan."
  }

  # SECURITY.md says why. Raise it when a release fixes something as serious.
  validation {
    condition     = try(tonumber(format("%d%03d%03d", split(".", var.artex_version)...)) >= 7003, false)
    error_message = "artex_version must be 0.7.3 or later: in the versions before it, a tested site can take credentials from ARTEX."
  }
}

variable "vpc_cidr" {
  description = "Range of the new VPC of each deployment, a /16. It must not overlap a private network that ARTEX has to reach, or 172.20.0.0/16, which the services of EKS use."
  type        = string
  default     = "10.90.0.0/16"
}

variable "data_volume_size_gb" {
  description = "Size of the volume with the data of ARTEX. On EC2 it is one, of 100 GB unless this says otherwise. On EKS they are two, one for the database and one for the rest, of 50 GB each."
  type        = number
  default     = null
}

variable "permissions_boundary_arn" {
  description = "Policy that limits what the roles of the instance and of the flow logs can do, whatever their own policies say. GitHub Actions needs it: see docs/github-actions.md."
  type        = string
  default     = null
}

# On EC2

variable "instance_type" {
  description = "Size of the instance: Nitro and x86_64. Each running task can use up to 2 vCPU and 2 GiB on top of the panel and the database."
  type        = string
  default     = "t3.xlarge"
}

variable "keep_final_snapshot" {
  description = "Takes a snapshot of the data volume of EC2 when it is destroyed. Without it, destroying EC2 deletes the findings for good. With it, the snapshot is billed until somebody deletes it."
  type        = bool
  default     = false
}

# On EKS

variable "admin_cidrs" {
  description = "Public addresses that may reach the API of the cluster, such as [\"203.0.113.10/32\"]. EKS needs at least one."
  type        = list(string)
  default     = []
}

variable "temporary_cidrs" {
  description = "Only for scripts/deploy.sh: the address of the machine of GitHub, which the API of the cluster answers to during one run. People go in admin_cidrs."
  type        = list(string)
  default     = []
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

variable "kubernetes_version" {
  description = "Version of Kubernetes. ARTEX needs 1.31 or later."
  type        = string
  default     = "1.36"
}

variable "node_instance_type" {
  description = "Size of the node: x86_64. Each running task can use up to 2 vCPU and 2 GiB on top of the panel and the database."
  type        = string
  default     = "t3.xlarge"
}

variable "sandbox_volume_size_gb" {
  description = "Size of the volume of EKS with the workspaces of the tasks."
  type        = number
  default     = 50
}
