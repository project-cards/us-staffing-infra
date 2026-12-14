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

variable "region" {
  description = "The AWS region of the secret."
  type        = string
  default     = "ap-south-1"
}

variable "secret_store_name" {
  description = "The name of the ClusterSecretStore (the connection to Secrets Manager)."
  type        = string
  default     = "aws-secrets-manager"
}

variable "argocd_namespace" {
  description = "The namespace Argo CD runs in. The store is limited to it, and the copy is made there."
  type        = string
  default     = "argocd"
}

variable "repo_creds_name" {
  description = "The name of the Kubernetes Secret Argo CD reads as a GitHub login."
  type        = string
  default     = "argocd-repo-creds-project-cards"
}

variable "repo_url_prefix" {
  description = "The URL prefix the GitHub App login covers (every repo under it)."
  type        = string
  default     = "https://github.com/project-cards"
}

variable "refresh_interval" {
  description = "How often External Secrets re-reads the box. A rotated key is picked up at the next refresh."
  type        = string
  default     = "1h"
}

variable "oidc_host" {
  description = "The cluster's OIDC issuer without https://, used in the trust conditions."
  type        = string
}
