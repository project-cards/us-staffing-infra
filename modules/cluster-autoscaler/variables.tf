# ----------------------------------------------------------------------------
# variables.tf (module: cluster-autoscaler)
# ----------------------------------------------------------------------------

variable "cluster_name" {
  description = "The EKS cluster the autoscaler manages. It finds the node groups by this name's tags."
  type        = string
}

variable "region" {
  description = "The AWS region of the cluster."
  type        = string
}

variable "chart_version" {
  description = "The pinned cluster-autoscaler chart version. Change it only through a reviewed pull request."
  type        = string
}

variable "namespace" {
  description = "The namespace the autoscaler runs in."
  type        = string
  default     = "kube-system"
}

variable "service_account_name" {
  description = "The autoscaler's service account name. The IAM trust is exact on this name."
  type        = string
  default     = "cluster-autoscaler"
}

variable "oidc_provider_arn" {
  description = "The EKS cluster's OIDC provider ARN, so the service account can assume the role."
  type        = string
}

variable "oidc_host" {
  description = "The cluster's OIDC issuer without https://, used in the trust conditions."
  type        = string
}
