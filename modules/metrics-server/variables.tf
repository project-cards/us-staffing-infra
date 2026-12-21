# ----------------------------------------------------------------------------
# variables.tf (module: metrics-server)
# ----------------------------------------------------------------------------

variable "chart_version" {
  description = "The pinned metrics-server chart version. Change it only through a reviewed pull request."
  type        = string
}

variable "namespace" {
  description = "The namespace metrics-server runs in. kube-system is where cluster add-ons live."
  type        = string
  default     = "kube-system"
}
