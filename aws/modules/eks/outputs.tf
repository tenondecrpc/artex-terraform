output "cluster_name" {
  description = "Name of the cluster. Known only once it can run ARTEX."
  value       = aws_eks_cluster.this.name

  depends_on = [
    aws_eks_addon.coredns,
    aws_eks_addon.ebs_csi,
  ]
}
