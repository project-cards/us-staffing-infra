# ----------------------------------------------------------------------------
# outputs.tf (shared / ecr)
# Printed after apply: the repository URLs the pipelines push to.
# ----------------------------------------------------------------------------

output "repository_urls" {
  description = "Repository URL for each app."
  value       = module.ecr.repository_urls
}

output "image_signing_key_arn" {
  description = "Signing key ARN. Store it in each app repo as the COSIGN_KMS_KEY_ARN variable."
  value       = module.image_signing.key_arn
}
