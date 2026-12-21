# ----------------------------------------------------------------------------
# outputs.tf (module: metrics-server)
# ----------------------------------------------------------------------------

output "release_name" {
  description = "The Helm release name, for checks."
  value       = helm_release.metrics_server.name
}
