# ----------------------------------------------------------------------------
# variables.tf (module: apps-config)
# ----------------------------------------------------------------------------

variable "name" {
  description = "Prefix for the AWS role names, for example us-staffing-dev."
  type        = string
}

variable "namespace" {
  description = "The Kubernetes namespace (the app's room), for example us-staffing-dev."
  type        = string
}

variable "environment" {
  description = "dev or prod."
  type        = string
}

variable "workloads" {
  description = "The workloads that get a service account and a role."
  type        = set(string)
  default     = ["api", "migrate"]
}

variable "oidc_provider_arn" {
  description = "The cluster's OIDC provider. Lets the pods' service accounts assume roles."
  type        = string
}

variable "oidc_host" {
  description = "The cluster's OIDC issuer without https://, used in the trust conditions."
  type        = string
}

variable "db_secret_arn" {
  description = "The database password secret. The only secret these roles may read."
  type        = string
}

variable "kms_key_arn" {
  description = "The KMS key that encrypts the database secret."
  type        = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
