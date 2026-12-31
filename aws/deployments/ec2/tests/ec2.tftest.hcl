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
}

run "plans_with_the_defaults" {
  command = plan

  assert {
    condition     = module.network.nat_public_ip == null
    error_message = "This deployment has no NAT gateway."
  }

  assert {
    condition     = local.name_prefix == "artex-ec2-dev"
    error_message = "EC2 and EKS must not use the same names: both fit in one account."
  }
}

run "refuses_a_wrong_account" {
  command = plan

  variables {
    aws_account_id = "1234"
  }

  expect_failures = [var.aws_account_id]
}

run "github_cannot_open_the_instance_or_make_keys" {
  command = plan

  assert {
    condition     = !can(regex("AuthorizeSecurityGroupIngress$|iam:Create(User|AccessKey)|Action: \"?[*]", replace(file("${path.module}/../../bootstrap/github.yaml"), "/#.*/", "")))
    error_message = "aws/bootstrap/github.yaml gives GitHub Actions more than it needs."
  }

  assert {
    condition     = strcontains(split("  DeployRole:", file("${path.module}/../../bootstrap/github.yaml"))[1], ":sub\": { Fn::Sub: \"repo:$${GitHubRepository}:environment:aws\" }")
    error_message = "The role that changes AWS must need an approval in GitHub."
  }
}
