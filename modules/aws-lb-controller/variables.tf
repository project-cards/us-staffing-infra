# ----------------------------------------------------------------------------
# variables.tf (module: aws-lb-controller)
# ----------------------------------------------------------------------------

variable "cluster_name" {
  description = "The EKS cluster the controller serves. Its subnets are found by the cluster tag."
  type        = string
}

variable "region" {
  description = "The AWS region of the cluster."
  type        = string
}

variable "vpc_id" {
  description = "The VPC the cluster runs in. Load balancers are created inside it."
  type        = string
}

variable "chart_version" {
  description = "The pinned aws-load-balancer-controller chart version. Change it only through a reviewed pull request."
  type        = string
}

variable "namespace" {
  description = "The namespace the controller runs in."
  type        = string
  default     = "kube-system"
}

variable "service_account_name" {
  description = "The controller's service account name. The IAM trust is exact on this name."
  type        = string
  default     = "aws-load-balancer-controller"
}

variable "oidc_provider_arn" {
  description = "The EKS cluster's OIDC provider ARN, so the service account can assume the role."
  type        = string
}

variable "oidc_host" {
  description = "The cluster's OIDC issuer without https://, used in the trust conditions."
  type        = string
}
