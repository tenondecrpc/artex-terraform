output "cluster_name" {
  description = "Name of the cluster. Known only once it can run ARTEX."
  value       = aws_eks_cluster.this.name

  depends_on = [
    aws_eks_addon.coredns,
    aws_eks_addon.ebs_csi,
  ]
}

output "endpoint" {
  description = "Address of the API of the cluster."
  value       = aws_eks_cluster.this.endpoint
}

output "ca_certificate" {
  description = "Certificate that the API of the cluster proves itself with, in PEM."
  value       = base64decode(aws_eks_cluster.this.certificate_authority[0].data)
}

output "service_cidr" {
  description = "Range of the services of Kubernetes."
  value       = local.service_cidr
}
