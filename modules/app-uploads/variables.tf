# ----------------------------------------------------------------------------
# variables.tf (module: app-uploads)
# ----------------------------------------------------------------------------

variable "bucket_name" {
  description = "The bucket name, unique across all of AWS."
  type        = string
}

variable "api_role_name" {
  description = "The API's IAM role (created by the apps-config stack). Gets access to this bucket only."
  type        = string
}
