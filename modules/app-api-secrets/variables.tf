# ----------------------------------------------------------------------------
# variables.tf (module: app-api-secrets)
# ----------------------------------------------------------------------------

variable "name" {
  description = "Prefix for the AWS role name, e.g. us-staffing-dev."
  type        = string
}

variable "namespace" {
  description = "The app's namespace."
  type        = string
}

variable "region" {
  description = "The AWS region of the secrets."
  type        = string
}

variable "api_secret_name" {
  description = "The Secrets Manager name for the API's keys."
  type        = string
}

variable "db_secret_name" {
  description = "The Secrets Manager name of the RDS-managed database secret."
  type        = string
}

variable "db_secret_arn" {
  description = "The ARN of the RDS-managed database secret."
  type        = string
}

variable "db_secret_kms_key_arn" {
  description = "The customer-managed KMS key that encrypts the database secret."
  type        = string
}

variable "db_host" {
  description = "The database address (the RDS endpoint)."
  type        = string
}

variable "db_port" {
  description = "The database port."
  type        = number
  default     = 5432
}

variable "master_db_name" {
  description = "The master database name the API uses."
  type        = string
  default     = "master_db"
}

variable "tenant_db_name" {
  description = "The tenant database name the API uses."
  type        = string
  default     = "tenant_db"
}

variable "service_account_name" {
  description = "The service account that reads the secrets. The IAM trust is exact on this name."
  type        = string
  default     = "api-secret-reader"
}

variable "secret_store_name" {
  description = "The name of the SecretStore in the app's namespace."
  type        = string
  default     = "aws-secrets-api"
}

variable "target_name" {
  description = "The Kubernetes Secret the API reads."
  type        = string
  default     = "us-staffing-api-secrets"
}

variable "refresh_interval" {
  description = "How often the copy is refreshed."
  type        = string
  default     = "1h"
}

variable "oidc_provider_arn" {
  description = "The EKS cluster's OIDC provider ARN."
  type        = string
}

variable "oidc_host" {
  description = "The cluster's OIDC issuer without https://."
  type        = string
}
