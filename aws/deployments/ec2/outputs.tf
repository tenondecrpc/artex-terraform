output "egress_ip" {
  description = "Address that the targets see. Give it to whoever watches them."
  value       = module.artex.public_ip
}

output "data_volume_id" {
  description = "Volume with the database, the evidence, and the keys: what to snapshot before an upgrade."
  value       = module.artex.data_volume_id
}

output "shell_command" {
  description = "Opens a shell in the instance."
  value       = "aws ssm start-session --region ${var.region} --target ${module.artex.instance_id}"
}

output "console_command" {
  description = "Brings the console to http://localhost:8787 while it runs."
  value       = "aws ssm start-session --region ${var.region} --target ${module.artex.instance_id} --document-name AWS-StartPortForwardingSession --parameters portNumber=8787,localPortNumber=8787"
}
