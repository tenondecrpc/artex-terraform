output "setup_token_command" {
  description = "Shows the one-time token that the first visit asks for."
  value       = "kubectl -n ${helm_release.this.namespace} logs deploy/artex-panel | grep 'Setup token'"
}

output "console_command" {
  description = "Brings the console to http://localhost:8787 while it runs."
  value       = "kubectl -n ${helm_release.this.namespace} port-forward svc/artex-panel 8787:8787"
}
