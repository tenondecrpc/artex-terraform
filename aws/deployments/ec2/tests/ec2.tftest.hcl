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
}

run "plans_with_the_defaults" {
  command = plan

  assert {
    condition     = module.network.nat_public_ip == null
    error_message = "This deployment has no NAT gateway."
  }
}

run "refuses_a_wrong_account" {
  command = plan

  variables {
    aws_account_id = "1234"
  }

  expect_failures = [var.aws_account_id]
}
