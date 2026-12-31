mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }
}

variables {
  name_prefix = "artex-test"
  vpc_cidr    = "10.90.0.0/16"
}

run "without_eks_there_is_no_nat" {
  command = plan

  assert {
    condition     = length(aws_nat_gateway.this) == 0 && length(aws_subnet.nodes) == 0 && length(aws_subnet.control_plane) == 0
    error_message = "The EC2 deployment must not pay for the network of EKS."
  }

  assert {
    condition     = aws_flow_log.this.traffic_type == "ALL"
    error_message = "The flow logs must record all the traffic."
  }
}

run "eks_subnets_do_not_overlap" {
  command = plan

  variables {
    enable_eks_subnets = true
  }

  assert {
    condition     = aws_subnet.public.cidr_block == "10.90.0.0/24" && aws_subnet.nodes[0].cidr_block == "10.90.16.0/20"
    error_message = "The public and node subnets are not where they should be."
  }

  assert {
    condition     = [for subnet in aws_subnet.control_plane : subnet.cidr_block] == ["10.90.255.0/28", "10.90.255.16/28"]
    error_message = "The control plane must have two /28 subnets in two zones."
  }
}

run "refuses_a_range_with_host_bits" {
  command = plan

  variables {
    vpc_cidr = "10.90.1.0/16"
  }

  expect_failures = [var.vpc_cidr]
}

run "the_role_has_its_ceiling" {
  command = plan

  variables {
    permissions_boundary_arn = "arn:aws:iam::111111111111:policy/artex-boundary"
  }

  assert {
    condition     = aws_iam_role.flow_logs.permissions_boundary == var.permissions_boundary_arn
    error_message = "A role without the ceiling could give GitHub Actions the whole account."
  }
}
