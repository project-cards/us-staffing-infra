# ----------------------------------------------------------------------------
# main.tf (module: app-uploads)
#
# WHAT: a private S3 bucket for files the app receives (documents, uploads).
# WHY: uploads must not be public. They're encrypted at rest, versioned so an
#      overwrite can be undone, and only the API's own role can read or write.
# CREATES:
#   - the bucket, with public access fully blocked and default encryption
#   - versioning, so a replaced file keeps its previous version
#   - an inline policy on the API role: read and write this bucket only
# ----------------------------------------------------------------------------

resource "aws_s3_bucket" "uploads" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "uploads" {
  bucket                  = aws_s3_bucket.uploads.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "uploads" {
  bucket = aws_s3_bucket.uploads.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "uploads" {
  bucket = aws_s3_bucket.uploads.id
  versioning_configuration {
    status = "Enabled"
  }
}

# WHAT THE API MAY DO: read, write and list this one bucket. Nothing else.
data "aws_iam_policy_document" "api_access" {
  statement {
    sid       = "ListUploadsBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.uploads.arn]
  }
  statement {
    sid       = "ReadWriteUploads"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:GetObjectVersion"]
    resources = ["${aws_s3_bucket.uploads.arn}/*"]
  }
}

resource "aws_iam_role_policy" "api_uploads" {
  name   = "api-uploads-bucket"
  role   = var.api_role_name
  policy = data.aws_iam_policy_document.api_access.json
}
