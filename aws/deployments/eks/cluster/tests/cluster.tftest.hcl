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
  environment    = "test"
  admin_cidrs    = ["203.0.113.10/32"]
}

run "plans_with_the_defaults" {
  command = plan

  assert {
    condition     = output.cluster_name == "artex-test"
    error_message = "The cluster must be named <project_name>-<environment>."
  }
}
