mock_provider "aws" {
  mock_data "aws_eks_cluster" {
    defaults = {
      endpoint                  = "https://example.com"
      certificate_authority     = [{ data = "" }]
      kubernetes_network_config = [{ service_ipv4_cidr = "172.20.0.0/16" }]
      vpc_config = [{
        vpc_id     = "vpc-11111111111111111"
        subnet_ids = ["subnet-11111111111111111"]
      }]
    }
  }

  mock_data "aws_vpc" {
    defaults = {
      cidr_block = "10.90.0.0/16"
    }
  }

  mock_data "aws_subnet" {
    defaults = {
      cidr_block = "10.90.255.0/28"
    }
  }
}

mock_provider "helm" {}
mock_provider "kubernetes" {}

variables {
  aws_account_id = "111111111111"
  project_name   = "artex"
  environment    = "dev"
}

run "no_task_reaches_the_cluster" {
  command = plan

  assert {
    condition     = local.cluster_name == "artex-eks-dev"
    error_message = "It must be the name that ../cluster gives to the cluster."
  }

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

  assert {
    condition     = fileexists("${local.chart_path}/Chart.yaml")
    error_message = "terraform init did not download the chart."
  }
}
