# ----------------------------------------------------------------------------
# outputs.tf (module: apps-config)
# ----------------------------------------------------------------------------

output "namespace" {
  value = kubernetes_namespace_v1.app.metadata[0].name
}

output "role_arns" {
  description = "The AWS role each workload wears, keyed by workload name."
  value       = { for k, r in aws_iam_role.workload : k => r.arn }
}
