# ARTEX on one instance, with Docker Compose: docs/ec2.md
module "ec2" {
  source = "../../modules/ec2"
  count  = var.ec2_enabled ? 1 : 0

  name_prefix              = local.name_prefix["ec2"]
  vpc_id                   = module.networking["ec2"].vpc_id
  subnet_id                = module.networking["ec2"].public_subnet_id
  availability_zone        = module.networking["ec2"].availability_zone
  instance_type            = var.instance_type
  data_volume_size_gb      = coalesce(var.data_volume_size_gb, 100)
  keep_final_snapshot      = var.keep_final_snapshot
  artex_version            = var.artex_version
  permissions_boundary_arn = var.permissions_boundary_arn
}
