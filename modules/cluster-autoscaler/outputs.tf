# ----------------------------------------------------------------------------
# outputs.tf (module: cluster-autoscaler)
# ----------------------------------------------------------------------------

output "role_arn" {
  description = "The autoscaler's IAM role ARN."
  value       = aws_iam_role.autoscaler.arn
}
