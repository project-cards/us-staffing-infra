# ----------------------------------------------------------------------------
# variables.tf (module: image-signing)
# ----------------------------------------------------------------------------

variable "alias_name" {
  description = "The key's alias, without the alias/ prefix."
  type        = string
}

variable "description" {
  description = "What the key is for (shown in the KMS console)."
  type        = string
}

variable "signer_role_arns" {
  description = "IAM roles that may sign images with this key (the app pipelines)."
  type        = list(string)

  validation {
    condition     = length(var.signer_role_arns) > 0
    error_message = "Name at least one role that signs images."
  }
}

variable "tags" {
  description = "Tags for the key."
  type        = map(string)
  default     = {}
}
