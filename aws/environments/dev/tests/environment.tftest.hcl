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

  # What EKS always answers.
  mock_resource "aws_eks_cluster" {
    defaults = {
      endpoint              = "https://example.com"
      certificate_authority = [{ data = "" }]
    }
  }
}

mock_provider "helm" {}
mock_provider "kubernetes" {}

# Terraform also reads the terraform.tfvars of whoever runs this, and these win.
variables {
  aws_account_id  = "111111111111"
  artex_version   = "0.7.3"
  project_name    = "artex"
  admin_cidrs     = ["203.0.113.10/32"]
  temporary_cidrs = []
  ec2_enabled     = true
  eks_enabled     = false
}

run "ec2_alone" {
  command = plan

  variables {
    # Only EKS needs it.
    admin_cidrs = []
  }

  assert {
    condition     = length(module.ec2) == 1 && keys(module.networking) == ["ec2"] && length(module.eks) + length(module.eks_app) == 0
    error_message = "It must deploy EC2 and nothing of EKS."
  }

  assert {
    condition     = module.networking["ec2"].nat_public_ip == null
    error_message = "EC2 has no NAT gateway."
  }
}

run "eks_alone" {
  command = plan

  variables {
    ec2_enabled = false
    eks_enabled = true
  }

  assert {
    condition     = length(module.eks) == 1 && length(module.eks_app) == 1 && keys(module.networking) == ["eks"] && length(module.ec2) == 0
    error_message = "It must deploy EKS, with ARTEX in it, and nothing of EC2."
  }

  assert {
    condition     = fileexists("${path.root}/.terraform/modules/artex_chart/deploy/helm/artex/Chart.yaml")
    error_message = "terraform init did not download the chart."
  }
}

run "both_at_once" {
  command = plan

  variables {
    ec2_enabled = true
    eks_enabled = true
  }

  assert {
    condition     = length(module.ec2) == 1 && length(module.eks_app) == 1
    error_message = "It must deploy EC2 and EKS."
  }

  assert {
    condition     = local.name_prefix == { ec2 = "artex-ec2-${var.environment}", eks = "artex-eks-${var.environment}" }
    error_message = "EC2 and EKS must not use the same names: both fit in one account."
  }
}

run "refuses_to_deploy_nothing" {
  command = plan

  variables {
    ec2_enabled = false
  }

  expect_failures = [var.ec2_enabled]
}

run "refuses_a_moving_version" {
  command = plan

  variables {
    artex_version = "latest"
  }

  expect_failures = [var.artex_version]
}

run "refuses_a_vulnerable_version" {
  command = plan

  variables {
    artex_version = "0.7.2"
  }

  expect_failures = [var.artex_version]
}

run "accepts_a_later_version" {
  command = plan

  variables {
    artex_version = "0.10.0"
  }
}

run "refuses_a_wrong_account" {
  command = plan

  variables {
    aws_account_id = "1234"
  }

  expect_failures = [var.aws_account_id]
}

run "refuses_the_name_of_another_folder" {
  command = plan

  variables {
    environment = "other"
  }

  expect_failures = [var.environment]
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
