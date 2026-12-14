# ----------------------------------------------------------------------------
# outputs.tf (dev / platform)
# ----------------------------------------------------------------------------

output "argocd_namespace" {
  description = "The namespace Argo CD runs in."
  value       = module.argocd.namespace
}

output "github_app_secret_name" {
  description = "The Secrets Manager secret that holds the GitHub App values (added by hand)."
  value       = module.external_secrets.secret_name
}

output "external_secrets_role_arn" {
  description = "The External Secrets role. The ClusterSecretStore uses it through the service account."
  value       = module.external_secrets.role_arn
}
