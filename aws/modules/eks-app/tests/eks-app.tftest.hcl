mock_provider "helm" {}
mock_provider "kubernetes" {}

variables {
  artex_version          = "0.7.3"
  chart_path             = "chart"
  vpc_cidr               = "10.90.0.0/16"
  service_cidr           = "172.20.0.0/16"
  control_plane_cidrs    = ["10.90.255.0/28"]
  data_volume_size_gb    = 50
  sandbox_volume_size_gb = 50
}

run "no_task_reaches_the_cluster" {
  command = plan

  assert {
    condition     = yamldecode(helm_release.this.values[0]).sandbox.clusterCIDRs == ["10.90.0.0/16", "172.20.0.0/16"]
    error_message = "The VPC and the services must be out of the reach of every task."
  }

  assert {
    condition     = yamldecode(helm_release.this.values[0]).networkPolicy.apiServerCIDRs == ["172.20.0.1/32", "10.90.255.0/28"]
    error_message = "The runner must reach the API of the cluster, and only that."
  }
}

run "a_failed_install_is_rolled_back" {
  command = plan

  assert {
    condition     = helm_release.this.atomic
    error_message = "A failed install would leave the runner without its admission policies."
  }
}
