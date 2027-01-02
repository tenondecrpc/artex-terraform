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

# On destroy, the cluster deletes the volumes a little after their namespace, and it has
# to be there to do it. Without this wait they would stay in the account, and be billed.
resource "time_sleep" "volumes_are_deleted" {
  destroy_duration = "3m"

  depends_on = [kubernetes_storage_class_v1.this]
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

  # On destroy, the namespace takes its volumes with it.
  depends_on = [time_sleep.volumes_are_deleted]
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
  chart     = var.chart_path

  # A failed install must not leave the runner without its admission policies.
  atomic  = true
  timeout = 900

  values = [yamlencode({
    # With the v, as the release: a version with a fourth number has no image without it.
    images         = { tag = "v${var.artex_version}" }
    existingSecret = kubernetes_secret_v1.this.metadata[0].name

    # No scope of a task can open these ranges.
    sandbox = {
      clusterCIDRs = [var.vpc_cidr, var.service_cidr]
    }

    networkPolicy = {
      apiServerCIDRs = concat(
        ["${cidrhost(var.service_cidr, 1)}/32"],
        sort(var.control_plane_cidrs),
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
