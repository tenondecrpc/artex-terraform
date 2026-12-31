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
  artex_release = {
    version = "0.7.3"
    commit  = "1111111111111111111111111111111111111111"
  }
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

run "refuses_a_moving_version" {
  command = plan

  variables {
    artex_release = {
      version = "latest"
      commit  = "1111111111111111111111111111111111111111"
    }
  }

  expect_failures = [var.artex_release]
}

run "refuses_a_tag_as_commit" {
  command = plan

  variables {
    artex_release = {
      version = "0.7.3"
      commit  = "v0.7.3"
    }
  }

  expect_failures = [var.artex_release]
}

run "refuses_a_vulnerable_version" {
  command = plan

  variables {
    artex_release = {
      version = "0.7.2"
      commit  = "1111111111111111111111111111111111111111"
    }
  }

  expect_failures = [var.artex_release]
}

run "accepts_a_later_version" {
  command = plan

  variables {
    artex_release = {
      version = "0.10.0"
      commit  = "1111111111111111111111111111111111111111"
    }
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
