output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "public_subnet_id" {
  description = "Subnet with a route to the internet. Known only once the route works, so that what starts in it has network."
  value       = aws_subnet.public.id

  depends_on = [aws_route.public_internet, aws_route_table_association.public]
}

output "availability_zone" {
  description = "Zone of the public subnet and of the nodes."
  value       = local.availability_zones[0]
}

output "node_subnet_id" {
  description = "Private subnet of the EKS nodes. Null without enable_eks_subnets."
  value       = one(aws_subnet.nodes[*].id)

  depends_on = [aws_route.nodes_internet, aws_route_table_association.nodes]
}

output "control_plane_subnet_ids" {
  description = "Subnets of the EKS control plane. Empty without enable_eks_subnets."
  value       = [for subnet in aws_subnet.control_plane : subnet.id]
}

output "nat_public_ip" {
  description = "Address that the targets see from the private subnet. Null without enable_eks_subnets."
  value       = one(aws_eip.nat[*].public_ip)
}

output "control_plane_cidrs" {
  description = "Ranges of those subnets. Empty without enable_eks_subnets."
  value       = values(local.control_plane_cidrs)
}
