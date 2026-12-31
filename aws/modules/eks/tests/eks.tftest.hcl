mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  # What EKS always answers.
  mock_resource "aws_eks_cluster" {
    defaults = {
      endpoint              = "https://example.com"
      certificate_authority = [{ data = "" }]
    }
  }
}

variables {
  name_prefix              = "artex-test"
  kubernetes_version       = "1.36"
  control_plane_subnet_ids = ["subnet-11111111111111111", "subnet-22222222222222222"]
  node_subnet_id           = "subnet-33333333333333333"
  admin_cidrs              = ["203.0.113.10/32"]
  node_instance_type       = "t3.xlarge"
}

run "the_tasks_are_isolated" {
  command = plan

  assert {
    condition     = jsondecode(aws_eks_addon.vpc_cni.configuration_values).enableNetworkPolicy == "true"
    error_message = "Without NetworkPolicy ARTEX starts no task."
  }

  assert {
    condition     = aws_launch_template.node.metadata_options[0].http_put_response_hop_limit == 1 && aws_launch_template.node.metadata_options[0].http_tokens == "required"
    error_message = "A pod could read the credentials of the node."
  }

  assert {
    condition     = strcontains(base64decode(aws_launch_template.node.user_data), "podPidsLimit: 2048")
    error_message = "A task could exhaust the processes of the node."
  }
}

run "the_api_is_not_open" {
  command = plan

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].public_access_cidrs == toset(["203.0.113.10/32"])
    error_message = "Only admin_cidrs may reach the API."
  }
}

run "a_viewer_changes_nothing" {
  command = plan

  variables {
    viewer_role_arns = ["arn:aws:iam::111111111111:role/viewer"]
  }

  assert {
    condition     = [for viewer in aws_eks_access_policy_association.viewer : viewer.policy_arn] == ["arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminViewPolicy"]
    error_message = "A viewer must only read."
  }
}

run "refuses_the_whole_internet" {
  command = plan

  variables {
    admin_cidrs = ["0.0.0.0/0"]
  }

  expect_failures = [var.admin_cidrs]
}

run "refuses_an_old_kubernetes" {
  command = plan

  variables {
    kubernetes_version = "1.30"
  }

  expect_failures = [var.kubernetes_version]
}
