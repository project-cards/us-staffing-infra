# ----------------------------------------------------------------------------
# main.tf (module: metrics-server)
#
# WHAT: installs metrics-server, which reports CPU and memory use for every
#       pod and node in the cluster.
# WHY: autoscaling (the Horizontal Pod Autoscaler and the Cluster Autoscaler)
#      reads these numbers. Without it, the cluster can't see how busy it is,
#      and `kubectl top` shows nothing.
# CREATES: one Deployment, Service and APIService in kube-system. No AWS
#          permissions: it only reads numbers from inside the cluster.
# ----------------------------------------------------------------------------

# WHY: installs from the official chart at a pinned version, so the same
#      version runs every time, and an upgrade is a reviewed change.
resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = var.chart_version
  namespace  = var.namespace
  wait       = true
  timeout    = 300
}
