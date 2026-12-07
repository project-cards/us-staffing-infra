# ----------------------------------------------------------------------------
# outputs.tf (module: argocd)
# ----------------------------------------------------------------------------

output "namespace" {
  description = "The namespace Argo CD runs in."
  value       = kubernetes_namespace_v1.argocd.metadata[0].name
}
