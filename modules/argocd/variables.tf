# ----------------------------------------------------------------------------
# variables.tf (module: argocd)
# ----------------------------------------------------------------------------

variable "namespace" {
  description = "The namespace Argo CD is installed into."
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "The pinned version of the Argo CD Helm chart. Change it only through a reviewed pull request."
  type        = string
}
