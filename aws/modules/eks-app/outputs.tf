output "namespace" {
  description = "Namespace of ARTEX. Known only once it is installed."
  value       = helm_release.this.namespace
}
