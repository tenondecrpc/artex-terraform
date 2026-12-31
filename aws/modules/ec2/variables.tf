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

variable "artex_release" {
  description = "Release of ARTEX: the tag of its images, and the commit of that release for the Compose file. The two must match."
  type = object({
    version = string
    commit  = string
  })

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.artex_release.version))
    error_message = "artex_release.version must be a full version without the v, such as 0.7.3: a tag that moves would change what runs without a plan."
  }

  # SECURITY.md says why. Raise it when a release fixes something as serious.
  validation {
    condition     = try(tonumber(format("%d%03d%03d", split(".", var.artex_release.version)...)) >= 7003, false)
    error_message = "artex_release.version must be 0.7.3 or later: in the versions before it, a tested site can take credentials from ARTEX."
  }

  validation {
    condition     = can(regex("^[0-9a-f]{40}$", var.artex_release.commit))
    error_message = "artex_release.commit must be a full commit hash of 40 characters."
  }
}

variable "permissions_boundary_arn" {
  description = "Policy that limits what the role of the instance can do, whatever its own policies say. GitHub Actions needs it: see docs/github-actions.md."
  type        = string
  default     = null
}
