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
  aws_account_id = "111111111111"
  artex_version  = "0.7.3"
  project_name   = "artex"
  ec2_enabled    = true
  eks_enabled    = false
}

run "ec2_alone" {
  command = plan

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
    condition     = local.cluster.host == "https://localhost:9443"
    error_message = "Terraform must enter the cluster through the tunnel."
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

run "accepts_a_fix_with_a_fourth_number" {
  command = plan

  variables {
    artex_version = "0.7.3.1"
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

run "github_cannot_give_itself_more" {
  command = plan

  # Terraform does not allow path.module here.
  variables {
    github = yamldecode(file("../../bootstrap/github.yaml")).Resources

    # What gives GitHub each of these, in any policy of the file, also with a wildcard.
    allowed = {
      for action in [
        "ec2:AuthorizeSecurityGroupIngress",
        "iam:AttachRolePolicy",
        "iam:CreateAccessKey",
        "iam:CreatePolicyVersion",
        "iam:CreateRole",
        "iam:CreateUser",
        "iam:DeleteRolePermissionsBoundary",
        "iam:PutRolePermissionsBoundary",
        "iam:PutRolePolicy",
        "iam:UpdateAssumeRolePolicy",
        "sts:AssumeRole",
        ] : action => [
        for statement in flatten([
          for resource in yamldecode(file("../../bootstrap/github.yaml")).Resources : [
            try(resource.Properties.PolicyDocument.Statement, []),
            try(resource.Properties.Policies[*].PolicyDocument.Statement, []),
          ]
        ]) : statement
        if statement.Effect == "Allow" && anytrue([
          for pattern in flatten([statement.Action]) : can(regex("(?i)^${replace(replace(pattern, "*", ".*"), "?", ".")}$", action))
        ])
      ]
    }
  }

  assert {
    condition     = alltrue([for role in ["PlanRole", "DeployRole"] : jsonencode(var.github[role].Properties.ManagedPolicyArns) == jsonencode([{ Ref = "ReadPolicy" }])])
    error_message = "The roles of GitHub Actions may only have the policies of this file, which are the ones that this test reads."
  }

  assert {
    condition = length(flatten([
      for action in ["iam:CreateAccessKey", "iam:CreatePolicyVersion", "iam:CreateUser", "iam:DeleteRolePermissionsBoundary", "sts:AssumeRole"] : var.allowed[action]
    ])) == 0
    error_message = "GitHub Actions must not make users or keys, change its ceiling, or enter as another role."
  }

  assert {
    condition = alltrue(flatten([
      for action in ["iam:AttachRolePolicy", "iam:CreateRole", "iam:PutRolePermissionsBoundary", "iam:PutRolePolicy"] : [
        for statement in var.allowed[action] : try(statement.Condition.StringEquals["iam:PermissionsBoundary"].Ref == "Boundary", false)
      ]
    ]))
    error_message = "GitHub Actions may only create a role, or give it permissions, under the ceiling."
  }

  # AWS has no condition for this one: the names are the ones of the roles with the ceiling.
  assert {
    condition = alltrue(flatten([
      for statement in var.allowed["iam:UpdateAssumeRolePolicy"] : [
        for role in flatten([statement.Resource]) : can(regex("-(flow-logs|instance)-role$", role["Fn::Sub"]))
      ]
    ]))
    error_message = "GitHub Actions could enter as a role that has no ceiling."
  }

  assert {
    condition = alltrue([
      for statement in var.allowed["ec2:AuthorizeSecurityGroupIngress"] :
      can(statement.Condition.StringLike["aws:ResourceTag/aws:eks:cluster-name"]) || can(regex(":security-group-rule/[*]$", statement.Resource["Fn::Sub"]))
    ])
    error_message = "GitHub Actions may only add an inbound rule to the group of a cluster, which has no public address."
  }

  assert {
    condition = toset(flatten([
      for statement in flatten(var.github.DeployRole.Properties.Policies[*].PolicyDocument.Statement) :
      statement.Action if statement.Effect == "Deny" && strcontains(jsonencode(statement.Condition), "\"eks:endpointPublicAccess\":\"true\"")
    ])) == toset(["eks:CreateCluster", "eks:UpdateClusterConfig"])
    error_message = "GitHub Actions must not be able to give the API of a cluster a public address."
  }

  assert {
    condition     = startswith(var.github.DeployRole.Properties.AssumeRolePolicyDocument.Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"]["Fn::Sub"][0], "repo:$${GitHubRepository}:environment:aws:")
    error_message = "The role that changes AWS must need an approval in GitHub."
  }

  # The name of a workflow is free text, and a push or a comment runs one too.
  assert {
    condition = alltrue(flatten([
      for role in ["PlanRole", "DeployRole"] : [
        for statement in var.github[role].Properties.AssumeRolePolicyDocument.Statement :
        endswith(statement.Condition.StringEquals["token.actions.githubusercontent.com:sub"]["Fn::Sub"][0], ":event_name:workflow_dispatch:workflow_ref:$${Owner}/$${Name}/.github/workflows/deploy.yml@refs/heads/main")
      ]
    ]))
    error_message = "AWS may only trust deploy.yml, and only when somebody starts it by hand."
  }
}
