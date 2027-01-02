mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
}

variables {
  name_prefix         = "artex-test"
  vpc_id              = "vpc-11111111111111111"
  subnet_id           = "subnet-11111111111111111"
  availability_zone   = "us-east-1a"
  instance_type       = "t3.xlarge"
  data_volume_size_gb = 50
  keep_final_snapshot = true
  artex_version       = "0.7.3"
}

run "nobody_reaches_the_credentials" {
  command = plan

  assert {
    condition     = aws_instance.this.metadata_options[0].http_tokens == "required" && aws_instance.this.metadata_options[0].http_put_response_hop_limit == 1
    error_message = "A container could read the credentials of the instance."
  }

  assert {
    condition     = endswith(aws_iam_role_policy_attachment.session_manager.policy_arn, "/AmazonSSMManagedInstanceCore")
    error_message = "The instance must only have access to Session Manager."
  }
}

# Without permissions_boundary_arn, as who deploys from a computer.
run "the_role_reads_no_parameters" {
  command = plan

  assert {
    condition     = aws_iam_role.this.permissions_boundary == null && aws_iam_role_policy.no_parameters.role == aws_iam_role.this.name
    error_message = "The role must lose the parameters also without a ceiling."
  }

  assert {
    condition = jsondecode(aws_iam_role_policy.no_parameters.policy).Statement == [
      { Effect = "Deny", Action = "ssm:GetParameter*", Resource = "*" }
    ]
    error_message = "Whoever takes over the instance could read the secrets of the account in Parameter Store."
  }
}

run "the_disks_are_encrypted" {
  command = plan

  assert {
    condition     = aws_ebs_volume.data.encrypted && aws_instance.this.root_block_device[0].encrypted
    error_message = "The findings must be encrypted at rest."
  }

  assert {
    condition     = aws_ebs_volume.data.final_snapshot
    error_message = "The findings would be lost with the volume."
  }
}

run "the_role_has_its_ceiling" {
  command = plan

  variables {
    permissions_boundary_arn = "arn:aws:iam::111111111111:policy/artex-boundary"
  }

  assert {
    condition     = aws_iam_role.this.permissions_boundary == var.permissions_boundary_arn
    error_message = "A role without the ceiling could give GitHub Actions the whole account."
  }
}
