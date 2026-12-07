# ----------------------------------------------------------------------------
# main.tf (module: argocd)
#
# Installs Argo CD into its own namespace, using the official Helm chart.
#   namespace -> Argo CD's own room, kept apart from the app's room
#   helm      -> installs Argo CD's software, at a pinned version
# Argo CD is the tool that later reads our Git repo and keeps the cluster matching it.
# ----------------------------------------------------------------------------

# WHY: Argo CD gets its own namespace, so its pods are separate from the app's.
# CREATES: the namespace "argocd".
resource "kubernetes_namespace_v1" "argocd" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/part-of" = "us-staffing"
    }
  }
}

# WHY: installs Argo CD from the official chart. Pinning the version means an
#      upgrade happens only when we choose it, through a reviewed change.
# CREATES: Argo CD's pods, services, and settings in the argocd namespace.
resource "helm_release" "argocd" {
  name       = "argo-cd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.chart_version
  namespace  = kubernetes_namespace_v1.argocd.metadata[0].name

  # WHY: the dashboard stays private. It's reached with a port-forward from a laptop,
  #      until we add a proper ingress.
  values = [
    yamlencode({
      server = {
        service = {
          type = "ClusterIP"
        }
      }
    })
  ]
}
