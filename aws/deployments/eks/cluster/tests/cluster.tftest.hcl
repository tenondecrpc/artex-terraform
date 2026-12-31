mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b"]
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
}

variables {
  aws_account_id = "111111111111"
  project_name   = "artex"
  environment    = "dev"
  admin_cidrs    = ["203.0.113.10/32"]
}

run "plans_with_the_defaults" {
  command = plan

  assert {
    condition     = output.cluster_name == "artex-eks-dev"
    error_message = "EC2 and EKS must not use the same names: both fit in one account. ../app also uses this one."
  }
}
