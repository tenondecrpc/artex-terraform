# The only way to the API of the cluster from outside its VPC, which has no public address:
# this instance forwards a port with Session Manager. AWS asks for an IAM identity to open
# it, nothing can connect to the instance, and it keeps nothing.
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/arm64/hvm/ebs-gp3/ami-id"
}

resource "aws_security_group" "tunnel" {
  name        = "${var.name_prefix}-tunnel"
  description = "Tunnel to the API of the cluster: nothing comes in, access is through Session Manager"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-tunnel" }
}

# Session Manager and the API of the cluster use 443, and the updates of Ubuntu, which are
# signed, 80.
#trivy:ignore:AVD-AWS-0104
resource "aws_vpc_security_group_egress_rule" "tunnel" {
  for_each = toset(["80", "443"])

  security_group_id = aws_security_group.tunnel.id
  description       = "Session Manager, the API of the cluster, and updates"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

resource "aws_vpc_security_group_ingress_rule" "api_from_tunnel" {
  security_group_id            = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  description                  = "API of the cluster, from the tunnel"
  referenced_security_group_id = aws_security_group.tunnel.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_iam_role" "tunnel" {
  name                 = "${var.name_prefix}-tunnel-instance-role"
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

# Session Manager and nothing else. The cluster does not know this role: whoever goes
# through the tunnel enters with an identity of their own.
resource "aws_iam_role_policy_attachment" "tunnel" {
  role       = aws_iam_role.tunnel.name
  policy_arn = "${local.policy_arn_prefix}/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "tunnel" {
  name = "${var.name_prefix}-tunnel-instance-profile"
  role = aws_iam_role.tunnel.name
}

resource "aws_instance" "tunnel" {
  ami                    = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type          = "t4g.micro"
  subnet_id              = var.node_subnet_id
  vpc_security_group_ids = [aws_security_group.tunnel.id]
  iam_instance_profile   = aws_iam_instance_profile.tunnel.name

  # Ubuntu installs its security updates by itself, and with this it also restarts when
  # one needs it.
  user_data_replace_on_change = true
  user_data                   = <<-EOT
    #!/bin/sh
    cat >/etc/apt/apt.conf.d/60-restart <<'CONF'
    Unattended-Upgrade::Automatic-Reboot "true";
    Unattended-Upgrade::Automatic-Reboot-Time "04:00";
    CONF
  EOT

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  tags = { Name = "${var.name_prefix}-tunnel" }

  depends_on = [
    aws_iam_role_policy_attachment.tunnel,
    aws_vpc_security_group_egress_rule.tunnel,
  ]

  lifecycle {
    # A new image of Ubuntu every few weeks must not replace the instance.
    ignore_changes = [ami]
  }
}
