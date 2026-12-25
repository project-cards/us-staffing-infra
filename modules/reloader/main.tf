# ----------------------------------------------------------------------------
# main.tf (module: reloader)
#
# WHAT: Reloader restarts an app's pods when a Secret or ConfigMap it uses changes.
# WHY: the database password rotates every 7 days. An app reads its settings only
#      when it starts, so without Reloader it keeps the old password until someone
#      restarts it by hand (the outage we saw on 25 December).
# OPT-IN: nothing restarts unless a Deployment carries the annotation
#      reloader.stakater.com/auto: "true" (the API chart sets it).
# CREATES: one Deployment and its RBAC in the "reloader" namespace. No AWS
#          permissions: it only watches Kubernetes objects.
# ----------------------------------------------------------------------------

resource "helm_release" "reloader" {
  name             = "reloader"
  repository       = "https://stakater.github.io/stakater-charts"
  chart            = "reloader"
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = true
  wait             = true
  timeout          = 300

  values = [
    yamlencode({
      reloader = {
        deployment = {
          resources = {
            requests = { cpu = "10m", memory = "64Mi" }
            limits   = { cpu = "100m", memory = "128Mi" }
          }
        }
      }
    })
  ]
}
