provider "aws" {
  region              = var.region
  allowed_account_ids = [var.aws_account_id]

  default_tags {
    tags = {
      project     = var.project_name
      environment = var.environment
      managed_by  = "terraform"
    }
  }
}

# The two below enter the cluster of this same configuration. Without EKS they have
# nothing to do, and connect to nothing.
locals {
  cluster_endpoint       = one(module.eks[*].endpoint)
  cluster_ca_certificate = one(module.eks[*].ca_certificate)

  cluster_auth = {
    api_version = "client.authentication.k8s.io/v1"
    command     = "aws"
    args        = ["eks", "get-token", "--region", var.region, "--cluster-name", local.name_prefix["eks"]]
  }
}

provider "kubernetes" {
  host                   = local.cluster_endpoint
  cluster_ca_certificate = local.cluster_ca_certificate

  exec {
    api_version = local.cluster_auth.api_version
    command     = local.cluster_auth.command
    args        = local.cluster_auth.args
  }
}

provider "helm" {
  kubernetes = {
    host                   = local.cluster_endpoint
    cluster_ca_certificate = local.cluster_ca_certificate
    exec                   = local.cluster_auth
  }
}
