mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111111111111:role/mock"
    }
  }

  mock_resource "aws_launch_template" {
    defaults = {
      id = "lt-11111111111111111"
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
  vpc_id                   = "vpc-11111111111111111"
  control_plane_subnet_ids = ["subnet-11111111111111111", "subnet-22222222222222222"]
  node_subnet_id           = "subnet-33333333333333333"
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

run "the_api_has_no_public_address" {
  command = plan

  assert {
    condition     = !aws_eks_cluster.this.vpc_config[0].endpoint_public_access && aws_eks_cluster.this.vpc_config[0].endpoint_private_access
    error_message = "Only the VPC of the cluster may reach its API."
  }
}

run "the_tunnel_is_closed" {
  # The mocks make up the IDs that a plan does not know.
  command = apply

  assert {
    condition     = aws_vpc_security_group_ingress_rule.api_from_tunnel.security_group_id != aws_security_group.tunnel.id && aws_vpc_security_group_ingress_rule.api_from_tunnel.referenced_security_group_id == aws_security_group.tunnel.id && aws_vpc_security_group_ingress_rule.api_from_tunnel.from_port == 443
    error_message = "The only inbound rule is the one of the API, from the tunnel."
  }

  assert {
    condition     = aws_instance.tunnel.subnet_id == var.node_subnet_id && aws_instance.tunnel.vpc_security_group_ids == toset([aws_security_group.tunnel.id])
    error_message = "The tunnel must be in the private subnet, with no other group."
  }

  assert {
    condition     = aws_instance.tunnel.metadata_options[0].http_tokens == "required" && aws_instance.tunnel.root_block_device[0].encrypted
    error_message = "The tunnel must use IMDSv2 and an encrypted disk."
  }
}

run "the_tunnel_has_its_ceiling" {
  command = plan

  variables {
    permissions_boundary_arn = "arn:aws:iam::111111111111:policy/ceiling"
  }

  assert {
    condition     = aws_iam_role.tunnel.permissions_boundary == "arn:aws:iam::111111111111:policy/ceiling"
    error_message = "GitHub Actions can only create this role with its ceiling."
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

run "refuses_an_old_kubernetes" {
  command = plan

  variables {
    kubernetes_version = "1.30"
  }

  expect_failures = [var.kubernetes_version]
}
