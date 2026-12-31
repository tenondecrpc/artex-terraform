output "instance_id" {
  description = "ID of the instance."
  value       = aws_instance.this.id
}

output "data_volume_id" {
  description = "ID of the volume with the database, the evidence, and the keys."
  value       = aws_ebs_volume.data.id
}

output "public_ip" {
  description = "Address that the targets see. It stays when the instance is replaced."
  value       = aws_eip.this.public_ip
}
