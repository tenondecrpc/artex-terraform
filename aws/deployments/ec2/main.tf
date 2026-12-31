locals {
  settings    = yamldecode(file("${path.module}/../../settings.yaml"))
  name_prefix = "${local.settings.project_name}-ec2-${local.settings.environment}"
}

module "network" {
  source = "../../modules/network"

  name_prefix              = local.name_prefix
  vpc_cidr                 = var.vpc_cidr
  permissions_boundary_arn = var.permissions_boundary_arn
}

module "artex" {
  source = "../../modules/ec2"

  name_prefix              = local.name_prefix
  vpc_id                   = module.network.vpc_id
  subnet_id                = module.network.public_subnet_id
  availability_zone        = module.network.availability_zone
  instance_type            = var.instance_type
  data_volume_size_gb      = var.data_volume_size_gb
  keep_final_snapshot      = var.keep_final_snapshot
  artex_release            = var.artex_release
  permissions_boundary_arn = var.permissions_boundary_arn
}
