# ----------------------------------------------------------------------------
# outputs.tf (module: app-api-secrets)
# ----------------------------------------------------------------------------

output "target_name" {
  description = "The Kubernetes Secret the API reads: us-staffing-api-secrets."
  value       = var.target_name
}

output "api_secret_arn" {
  description = "The Secrets Manager ARN of the API's keys (values are set by hand)."
  value       = aws_secretsmanager_secret.api.arn
}
