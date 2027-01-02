data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

data "aws_partition" "current" {}

resource "aws_security_group" "this" {
  name        = "${var.name_prefix}-instance"
  description = "ARTEX instance: nothing comes in, access is through Session Manager"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-instance" }

  lifecycle {
    create_before_destroy = true
  }
}

# The targets can be anywhere and on any port. What a task may reach is decided by
# its scope, which the egress proxy of ARTEX enforces.
#trivy:ignore:AVD-AWS-0104
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.this.id
  description       = "Targets of the tests, LLM provider, and updates"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# The interface and its address outlive the instance: the targets always see the
# same address, and the instance has internet from its first second.
resource "aws_network_interface" "this" {
  subnet_id       = var.subnet_id
  security_groups = [aws_security_group.this.id]

  tags = { Name = "${var.name_prefix}-instance" }
}

resource "aws_eip" "this" {
  domain            = "vpc"
  network_interface = aws_network_interface.this.id

  tags = { Name = "${var.name_prefix}-egress" }
}

resource "aws_iam_role" "this" {
  name                 = "${var.name_prefix}-instance-role"
  permissions_boundary = var.permissions_boundary_arn

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

# Session Manager and nothing else: whoever takes over the instance gets no
# access to the account.
resource "aws_iam_role_policy_attachment" "session_manager" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# That policy of AWS also reads every parameter of the account, with its secrets.
# Session Manager does not need them.
resource "aws_iam_role_policy" "no_parameters" {
  name = "${var.name_prefix}-no-parameters-policy"
  role = aws_iam_role.this.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Deny"
      Action   = "ssm:GetParameter*"
      Resource = "*"
    }]
  })
}

resource "aws_iam_instance_profile" "this" {
  name = "${var.name_prefix}-instance-profile"
  role = aws_iam_role.this.name
}

resource "aws_ebs_volume" "data" {
  availability_zone = var.availability_zone
  size              = var.data_volume_size_gb
  type              = "gp3"
  encrypted         = true
  final_snapshot    = var.keep_final_snapshot

  tags = { Name = "${var.name_prefix}-data" }
}

resource "aws_instance" "this" {
  ami                  = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type        = var.instance_type
  iam_instance_profile = aws_iam_instance_profile.this.name

  user_data_replace_on_change = true
  user_data = join("\n", [
    "#!/usr/bin/env bash",
    "ARTEX_VERSION='${var.artex_version}'",
    "DATA_VOLUME_ID='${aws_ebs_volume.data.id}'",
    file("${path.module}/files/bootstrap.sh"),
  ])

  primary_network_interface {
    network_interface_id = aws_network_interface.this.id
  }

  # With one hop, the answer never reaches a container: an agent, or a target that
  # tricks it, cannot read the credentials of the instance.
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 40
    encrypted   = true
  }

  tags = { Name = var.name_prefix }

  depends_on = [
    aws_eip.this,
    aws_iam_role_policy.no_parameters,
    aws_iam_role_policy_attachment.session_manager,
    aws_vpc_security_group_egress_rule.all,
  ]

  lifecycle {
    # A new image of Ubuntu every few weeks must not replace the instance. The
    # instance installs its security updates by itself.
    ignore_changes = [ami]
  }
}

resource "aws_volume_attachment" "data" {
  device_name                    = "/dev/sdf"
  volume_id                      = aws_ebs_volume.data.id
  instance_id                    = aws_instance.this.id
  stop_instance_before_detaching = true
}
