# ----------------------------------------------------------------------------
# outputs.tf (module: external-secrets)
# ----------------------------------------------------------------------------

output "namespace" {
  description = "The namespace External Secrets runs in."
  value       = kubernetes_namespace_v1.external_secrets.metadata[0].name
}

output "secret_arn" {
  description = "The GitHub App secret's ARN. The values are added to it by hand."
  value       = aws_secretsmanager_secret.argocd_github_app.arn
}

output "secret_name" {
  description = "The GitHub App secret's name, as the ExternalSecret reads it."
  value       = aws_secretsmanager_secret.argocd_github_app.name
}

output "role_arn" {
  description = "The External Secrets role's ARN (the badge)."
  value       = aws_iam_role.external_secrets.arn
}

output "service_account_name" {
  description = "The controller's service account, for the ClusterSecretStore."
  value       = var.service_account_name
}
