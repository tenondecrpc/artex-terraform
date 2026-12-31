locals {
  # EC2 and EKS can be in the same account at once, so each has names of its own, such as
  # artex-ec2-dev and artex-eks-dev.
  name_prefix = {
    for deployment in ["ec2", "eks"] : deployment => "${var.project_name}-${deployment}-${var.environment}"
  }

  enabled = toset(concat(var.ec2_enabled ? ["ec2"] : [], var.eks_enabled ? ["eks"] : []))
}
