# ----------------------------------------------------------------------------
# variables.tf (module: external-secrets)
# ----------------------------------------------------------------------------

variable "namespace" {
  description = "The namespace External Secrets is installed into."
  type        = string
  default     = "external-secrets"
}

variable "service_account_name" {
  description = "The controller's service account name. The IAM trust is exact on this name."
  type        = string
  default     = "external-secrets"
}

variable "chart_version" {
  description = "The pinned External Secrets Helm chart version. Change it only through a reviewed pull request."
  type        = string
}

variable "secret_name" {
  description = "The Secrets Manager secret that holds the GitHub App values."
  type        = string
  default     = "us-staffing/argocd/github-app"
}

variable "oidc_provider_arn" {
  description = "The EKS cluster's OIDC provider ARN. Lets the service account assume the role."
  type        = string
}

variable "oidc_host" {
  description = "The cluster's OIDC issuer without https://, used in the trust conditions."
  type        = string
}
