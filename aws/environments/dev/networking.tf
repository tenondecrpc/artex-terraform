# One VPC for each deployment, with the same module: what ARTEX tests from one never
# goes through the network of the other.
module "networking" {
  source   = "../../modules/networking"
  for_each = local.enabled

  name_prefix              = local.name_prefix[each.key]
  vpc_cidr                 = var.vpc_cidr
  enable_eks_subnets       = each.key == "eks"
  permissions_boundary_arn = var.permissions_boundary_arn
}
