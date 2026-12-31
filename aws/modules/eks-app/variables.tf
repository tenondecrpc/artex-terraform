variable "artex_version" {
  description = "Version of the images of ARTEX. It must be the one of the chart."
  type        = string
}

variable "chart_path" {
  description = "Folder with the Helm chart of ARTEX."
  type        = string
}

variable "vpc_cidr" {
  description = "Range of the VPC of the cluster, which no task can reach."
  type        = string
}

variable "service_cidr" {
  description = "Range of the services of Kubernetes, which no task can reach."
  type        = string
}

variable "control_plane_cidrs" {
  description = "Ranges of the subnets of the control plane, where the runner reaches the API of the cluster."
  type        = list(string)
}

variable "data_volume_size_gb" {
  description = "Size of the volume with the recorded traffic and the reports, and of the one with the database."
  type        = number
}

variable "sandbox_volume_size_gb" {
  description = "Size of the volume with the workspaces of the tasks."
  type        = number
}
