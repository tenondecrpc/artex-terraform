locals {
  settings    = yamldecode(file("${path.module}/../../../settings.yaml"))
  name_prefix = "${local.settings.project_name}-eks-${local.settings.environment}"
}

module "network" {
  source = "../../../modules/network"

  name_prefix              = local.name_prefix
  vpc_cidr                 = var.vpc_cidr
  enable_eks_subnets       = true
  permissions_boundary_arn = var.permissions_boundary_arn
}

module "cluster" {
  source = "../../../modules/eks"

  name_prefix              = local.name_prefix
  kubernetes_version       = var.kubernetes_version
  control_plane_subnet_ids = module.network.control_plane_subnet_ids
  node_subnet_id           = module.network.node_subnet_id
  admin_cidrs              = var.admin_cidrs
  admin_role_arns          = var.admin_role_arns
  viewer_role_arns         = var.viewer_role_arns
  node_instance_type       = var.node_instance_type
}
