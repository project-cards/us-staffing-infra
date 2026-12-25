# ----------------------------------------------------------------------------
# variables.tf (module: app-database-secret)
# ----------------------------------------------------------------------------

variable "name" {
  description = "Prefix for the AWS role name, e.g. us-staffing-dev."
  type        = string
}

variable "namespace" {
  description = "The app's namespace. The copy and the store are made here."
  type        = string
}

variable "region" {
  description = "The AWS region of the secret."
  type        = string
}

variable "secret_name" {
  description = "The Secrets Manager name of the database secret (the RDS-managed one)."
  type        = string
}

variable "secret_arn" {
  description = "The ARN of the database secret. The role may read this one secret only."
  type        = string
}

variable "secret_kms_key_arn" {
  description = "The customer-managed KMS key that encrypts the database secret. The role may decrypt with it."
  type        = string
}

variable "service_account_name" {
  description = "The service account that reads the secret. The IAM trust is exact on this name."
  type        = string
  default     = "database-secret-reader"
}

variable "secret_store_name" {
  description = "The name of the SecretStore in the app's namespace."
  type        = string
  default     = "aws-secrets-app"
}

variable "target_name" {
  description = "The Kubernetes Secret the app reads (DB_USERNAME and DB_PASSWORD)."
  type        = string
  default     = "database-credentials"
}

variable "refresh_interval" {
  description = "How often the copy is refreshed from Secrets Manager."
  type        = string
  default     = "5m"
}

variable "oidc_provider_arn" {
  description = "The EKS cluster's OIDC provider ARN, so the service account can assume the role."
  type        = string
}

variable "oidc_host" {
  description = "The cluster's OIDC issuer without https://, used in the trust conditions."
  type        = string
}
