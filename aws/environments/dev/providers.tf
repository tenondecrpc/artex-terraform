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

# The two below enter the cluster of this same configuration, whose API has no public
# address: they need the tunnel of eks_tunnel_command open. Without EKS they have nothing
# to do, and connect to nothing.
locals {
  tunnel_port = 9443

  cluster = {
    host                   = var.eks_enabled ? "https://localhost:${local.tunnel_port}" : null
    cluster_ca_certificate = one(module.eks[*].ca_certificate)
    # The name that the certificate must have: a tunnel to another cluster is refused.
    tls_server_name = one([for endpoint in module.eks[*].endpoint : trimprefix(endpoint, "https://")])

    exec = {
      api_version = "client.authentication.k8s.io/v1"
      command     = "aws"
      args        = ["eks", "get-token", "--region", var.region, "--cluster-name", local.name_prefix["eks"]]
    }
  }
}

provider "kubernetes" {
  host                   = local.cluster.host
  cluster_ca_certificate = local.cluster.cluster_ca_certificate
  tls_server_name        = local.cluster.tls_server_name

  exec {
    api_version = local.cluster.exec.api_version
    command     = local.cluster.exec.command
    args        = local.cluster.exec.args
  }
}

provider "helm" {
  kubernetes = local.cluster
}
