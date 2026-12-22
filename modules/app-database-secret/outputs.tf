# ----------------------------------------------------------------------------
# outputs.tf (module: app-database-secret)
# ----------------------------------------------------------------------------

output "target_name" {
  description = "The Kubernetes Secret the app reads: database-credentials."
  value       = var.target_name
}

output "role_arn" {
  description = "The reader's IAM role ARN."
  value       = aws_iam_role.reader.arn
}
