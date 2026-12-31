# ARTEX in a cluster with one node: docs/eks.md
module "eks" {
  source = "../../modules/eks"
  count  = var.eks_enabled ? 1 : 0

  name_prefix              = local.name_prefix["eks"]
  kubernetes_version       = var.kubernetes_version
  vpc_id                   = module.networking["eks"].vpc_id
  control_plane_subnet_ids = module.networking["eks"].control_plane_subnet_ids
  node_subnet_id           = module.networking["eks"].node_subnet_id
  admin_role_arns          = var.admin_role_arns
  viewer_role_arns         = var.viewer_role_arns
  node_instance_type       = var.node_instance_type
  permissions_boundary_arn = var.permissions_boundary_arn
  role_arns                = var.eks_role_arns
}

# The chart of ARTEX is in its repository and in no registry. A module without
# Terraform files is only a way to have terraform init download it. The chart and the
# images have to be of the same version.
module "artex_chart" {
  source = "git::https://github.com/BaaRai/ARTEX.git//deploy/helm/artex?ref=v${var.artex_version}"
}

module "eks_app" {
  source = "../../modules/eks-app"
  count  = var.eks_enabled ? 1 : 0

  artex_version          = var.artex_version
  chart_path             = "${path.root}/.terraform/modules/artex_chart/deploy/helm/artex"
  vpc_cidr               = var.vpc_cidr
  service_cidr           = module.eks[0].service_cidr
  control_plane_cidrs    = module.networking["eks"].control_plane_cidrs
  data_volume_size_gb    = coalesce(var.data_volume_size_gb, 50)
  sandbox_volume_size_gb = var.sandbox_volume_size_gb

  # All of it, and not only what is used above: on destroy, the nodes, the add-on of the
  # volumes, and the access of whoever runs Terraform have to be there until the end.
  depends_on = [module.eks]
}
