output "egress_ip" {
  description = "Address that the targets see. Give it to whoever watches them."
  value       = module.network.nat_public_ip
}

output "cluster_name" {
  description = "Name of the cluster: the cluster_name of ../app."
  value       = module.cluster.cluster_name
}

output "kubeconfig_command" {
  description = "Lets kubectl enter the cluster."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.cluster.cluster_name}"
}
