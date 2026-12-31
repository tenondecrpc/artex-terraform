variable "name_prefix" {
  description = "Prefix of every resource name, as <project_name>-<deployment>-<environment>."
  type        = string
}

variable "vpc_id" {
  description = "VPC of the instance."
  type        = string
}

variable "subnet_id" {
  description = "Subnet of the instance. It needs a route to an internet gateway."
  type        = string
}

variable "availability_zone" {
  description = "Zone of that subnet, for the data volume."
  type        = string
}

variable "instance_type" {
  description = "Size of the instance: Nitro and x86_64. Each running task can use up to 2 vCPU and 2 GiB on top of the panel and the database."
  type        = string
}

variable "data_volume_size_gb" {
  description = "Size of the volume with the database, the evidence, and the keys."
  type        = number

  validation {
    condition     = var.data_volume_size_gb >= 20
    error_message = "data_volume_size_gb must be at least 20."
  }
}

variable "keep_final_snapshot" {
  description = "Takes a snapshot of the data volume when it is destroyed. The snapshot holds the findings and is billed until somebody deletes it."
  type        = bool
}

variable "artex_version" {
  description = "Version of ARTEX, for its images and its Compose file."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Policy that limits what the role of the instance can do, whatever its own policies say. GitHub Actions needs it: see docs/github-actions.md."
  type        = string
  default     = null
}
