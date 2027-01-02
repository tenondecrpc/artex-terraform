# Terraform shows only the ones of what is deployed.

output "ec2_egress_ip" {
  description = "Address that the targets see from EC2. Give it to whoever watches them."
  value       = one(module.ec2[*].public_ip)
}

output "ec2_data_volume_id" {
  description = "Volume with the database, the evidence, and the keys: what to snapshot before an upgrade."
  value       = one(module.ec2[*].data_volume_id)
}

output "ec2_shell_command" {
  description = "Opens a shell in the instance."
  value       = one([for id in module.ec2[*].instance_id : "aws ssm start-session --region ${var.region} --target ${id}"])
}

output "ec2_console_command" {
  description = "Brings the console of EC2 to http://localhost:8787 while it runs."
  value       = one([for id in module.ec2[*].instance_id : "aws ssm start-session --region ${var.region} --target ${id} --document-name AWS-StartPortForwardingSession --parameters portNumber=8787,localPortNumber=8787"])
}

output "eks_egress_ip" {
  description = "Address that the targets see from EKS. Give it to whoever watches them."
  value       = one([for deployment, network in module.networking : network.nat_public_ip if deployment == "eks"])
}

# scripts/deploy.sh runs it too, only if it looks exactly like this, and reads the port from its end.
output "eks_tunnel_command" {
  description = "Brings the API of the cluster to this computer while it runs. Terraform and kubectl need it open."
  value       = one([for cluster in module.eks : "aws ssm start-session --region ${var.region} --target ${cluster.tunnel_instance_id} --document-name AWS-StartPortForwardingSessionToRemoteHost --parameters host=${cluster.api_host},portNumber=443,localPortNumber=${local.tunnel_port}"])
}

output "eks_kubeconfig_command" {
  description = "Lets kubectl enter the cluster, through the tunnel."
  value       = one([for cluster in module.eks : "aws eks update-kubeconfig --region ${var.region} --name ${cluster.cluster_name} && kubectl config set-cluster \"$(kubectl config current-context)\" --server=${local.cluster.host} --tls-server-name=${local.cluster.tls_server_name}"])
}

output "eks_setup_token_command" {
  description = "Shows the one-time token that the first visit asks for."
  value       = one([for namespace in module.eks_app[*].namespace : "kubectl -n ${namespace} logs deploy/artex-panel | grep 'Setup token'"])
}

output "eks_console_command" {
  description = "Brings the console of EKS to http://localhost:8787 while it runs."
  value       = one([for namespace in module.eks_app[*].namespace : "kubectl -n ${namespace} port-forward svc/artex-panel 8787:8787"])
}
