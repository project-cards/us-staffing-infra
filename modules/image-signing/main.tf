# ----------------------------------------------------------------------------
# main.tf (module: image-signing)
#
# WHAT: a private KMS key that signs container images (Cosign, phase 5 of the
#       app pipelines), and a readable alias for it.
# WHY: a signature proves an image came from our pipeline and wasn't changed
#      afterwards. The private half of the key never leaves KMS: the pipeline
#      asks KMS to sign, and only gets the signature back. Nothing is written
#      to any public log.
# CREATES: one KMS key (asymmetric, ECC P-256, sign and verify only), and
#          alias/<alias_name>. Cost: about $1 a month.
# ----------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

# WHY: the key policy decides who may use the key.
#   1. The account (through IAM) manages it, so the key can never be locked out.
#   2. The signer roles may sign and read the public key. Nothing else.
# CREATES NOTHING: it only writes the policy text.
data "aws_iam_policy_document" "key" {
  statement {
    sid       = "AccountManagesKey"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid       = "PipelinesSignOnly"
    actions   = ["kms:Sign", "kms:GetPublicKey", "kms:DescribeKey"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = var.signer_role_arns
    }
  }
}

# WHY: asymmetric (a private half that signs, a public half that verifies).
#      Asymmetric keys can't rotate automatically; a new key would be a new
#      resource, verified alongside the old one for a while.
resource "aws_kms_key" "this" {
  description              = var.description
  key_usage                = "SIGN_VERIFY"
  customer_master_key_spec = "ECC_NIST_P256"
  deletion_window_in_days  = 30
  policy                   = data.aws_iam_policy_document.key.json

  tags = merge(var.tags, {
    Name = var.alias_name
  })
}

# WHY: a readable name instead of the key's long ID.
resource "aws_kms_alias" "this" {
  name          = "alias/${var.alias_name}"
  target_key_id = aws_kms_key.this.key_id
}
