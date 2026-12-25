# ----------------------------------------------------------------------------
# variables.tf (module: reloader)
# ----------------------------------------------------------------------------

variable "chart_version" {
  description = "The pinned Reloader chart version. Change it only through a reviewed pull request."
  type        = string
}

variable "namespace" {
  description = "The namespace Reloader runs in."
  type        = string
  default     = "reloader"
}
