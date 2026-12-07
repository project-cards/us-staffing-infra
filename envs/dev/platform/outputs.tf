# ----------------------------------------------------------------------------
# outputs.tf (dev / platform)
# ----------------------------------------------------------------------------

output "argocd_namespace" {
  description = "The namespace Argo CD runs in."
  value       = module.argocd.namespace
}
