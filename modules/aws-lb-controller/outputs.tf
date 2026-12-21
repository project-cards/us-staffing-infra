# ----------------------------------------------------------------------------
# outputs.tf (module: aws-lb-controller)
# ----------------------------------------------------------------------------

output "role_arn" {
  description = "The controller's IAM role ARN."
  value       = aws_iam_role.controller.arn
}
