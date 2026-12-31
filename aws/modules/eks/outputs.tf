output "cluster_name" {
  description = "Name of the cluster. Known only once it can run ARTEX."
  value       = aws_eks_cluster.this.name

  depends_on = [
    aws_eks_addon.coredns,
    aws_eks_addon.ebs_csi,
  ]
}

output "api_host" {
  description = "Name of the API of the cluster, without https://. It only answers inside its VPC."
  value       = trimprefix(aws_eks_cluster.this.endpoint, "https://")
}

output "tunnel_instance_id" {
  description = "Instance that forwards a port to the API of the cluster. Known only once it can."
  value       = aws_instance.tunnel.id

  depends_on = [aws_vpc_security_group_ingress_rule.api_from_tunnel]
}

output "ca_certificate" {
  description = "Certificate that the API of the cluster proves itself with, in PEM."
  value       = base64decode(aws_eks_cluster.this.certificate_authority[0].data)
}

output "service_cidr" {
  description = "Range of the services of Kubernetes."
  value       = local.service_cidr
}
