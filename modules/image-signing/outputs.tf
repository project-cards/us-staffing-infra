# ----------------------------------------------------------------------------
# outputs.tf (module: image-signing)
# ----------------------------------------------------------------------------

output "key_arn" {
  description = "The signing key's ARN. The app repos store it as the COSIGN_KMS_KEY_ARN variable."
  value       = aws_kms_key.this.arn
}

output "alias_name" {
  description = "The signing key's alias."
  value       = aws_kms_alias.this.name
}
