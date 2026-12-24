# ----------------------------------------------------------------------------
# outputs.tf (module: app-uploads)
# ----------------------------------------------------------------------------

output "bucket_name" {
  description = "The uploads bucket name. The API reads it from the AWS_S3_BUCKET setting."
  value       = aws_s3_bucket.uploads.bucket
}
