# The chart of ARTEX is in its repository and in no registry. A module without
# Terraform files is only a way to have terraform init download it, at a commit.
# The commit is the one of the release in local.artex_version: change both.
module "artex_chart" {
  source = "git::https://github.com/BaaRai/ARTEX.git//deploy/helm/artex?ref=13afe834033e8f46014b60936cf97fd27581476d"
}

locals {
  artex_version = "0.7.3"
  chart_path    = "${path.root}/.terraform/modules/artex_chart/deploy/helm/artex"

  settings = yamldecode(file("${path.module}/../../../settings.yaml"))
  # The one of ../cluster.
  cluster_name = "${local.settings.project_name}-eks-${local.settings.environment}"
  service_cidr = data.aws_eks_cluster.this.kubernetes_network_config[0].service_ipv4_cidr
}

data "aws_eks_cluster" "this" {
  name = local.cluster_name
}

data "aws_vpc" "this" {
  id = data.aws_eks_cluster.this.vpc_config[0].vpc_id
}

data "aws_subnet" "control_plane" {
  for_each = data.aws_eks_cluster.this.vpc_config[0].subnet_ids

  id = each.value
}

resource "kubernetes_storage_class_v1" "this" {
  metadata {
    name = "artex-gp3"
  }

  storage_provisioner    = "ebs.csi.aws.com"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true

  parameters = {
    type      = "gp3"
    encrypted = "true"
  }
}

# Only for ARTEX: its tasks run here, and the policies of the chart count on
# nothing else being in it.
resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = "artex"

    labels = {
      "pod-security.kubernetes.io/enforce" = "baseline"
    }
  }

  # On destroy, the namespace takes its volumes with it, and the class has to
  # still be there.
  depends_on = [kubernetes_storage_class_v1.this]
}

ephemeral "random_password" "postgres" {
  length  = 48
  special = false
}

ephemeral "random_password" "runner_token" {
  length  = 64
  special = false
}

# Written once and never read back: the values are not in the Terraform state. A
# new revision would lock ARTEX out of its database, which keeps the old password.
resource "kubernetes_secret_v1" "this" {
  metadata {
    name      = "artex-secrets"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  data_wo = {
    POSTGRES_PASSWORD  = ephemeral.random_password.postgres.result
    ARTEX_RUNNER_TOKEN = ephemeral.random_password.runner_token.result
  }
  data_wo_revision = 1
}

resource "helm_release" "this" {
  name      = "artex"
  namespace = kubernetes_namespace_v1.this.metadata[0].name
  chart     = local.chart_path

  # A failed install must not leave the runner without its admission policies.
  atomic  = true
  timeout = 900

  values = [yamlencode({
    images         = { tag = local.artex_version }
    existingSecret = kubernetes_secret_v1.this.metadata[0].name

    # No scope of a task can open these ranges.
    sandbox = {
      clusterCIDRs = [data.aws_vpc.this.cidr_block, local.service_cidr]
    }

    networkPolicy = {
      apiServerCIDRs = concat(
        ["${cidrhost(local.service_cidr, 1)}/32"],
        sort([for subnet in data.aws_subnet.control_plane : subnet.cidr_block]),
      )
    }

    persistence = {
      data    = { size = "${var.data_volume_size_gb}Gi", storageClass = kubernetes_storage_class_v1.this.metadata[0].name }
      keys    = { size = "1Gi", storageClass = kubernetes_storage_class_v1.this.metadata[0].name }
      sandbox = { size = "${var.sandbox_volume_size_gb}Gi", storageClass = kubernetes_storage_class_v1.this.metadata[0].name }
    }

    postgres = {
      storage = { size = "${var.data_volume_size_gb}Gi", storageClass = kubernetes_storage_class_v1.this.metadata[0].name }
    }
  })]
}
