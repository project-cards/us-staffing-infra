# ----------------------------------------------------------------------------
# main.tf (shared / ecr)
#
# The shared values for the image repositories. The logic lives in modules/ecr.
# The KMS key ARN is the one from the bootstrap stack.
# ----------------------------------------------------------------------------

module "ecr" {
  source = "../../../modules/ecr"

  repo_names  = ["us-staffing-api", "us-staffing-ui"]
  kms_key_arn = "arn:aws:kms:ap-south-1:061624868468:key/926007ab-1855-49fa-ac56-65f283b59d38"

  tags = {
    project = "us-staffing"
    owner   = "pavan"
  }
}

# WHY: phase 5 of the app pipelines signs every image with this key (Cosign).
#      Later, the cluster can refuse any image that isn't signed with it.
#      Only the app pipeline role may sign; it can't manage or delete the key.
# CREATES: a KMS signing key and alias/us-staffing-image-signing (about $1 a month).
module "image_signing" {
  source = "../../../modules/image-signing"

  alias_name       = "us-staffing-image-signing"
  description      = "Signs us-staffing container images (Cosign). The private key never leaves KMS."
  signer_role_arns = ["arn:aws:iam::061624868468:role/us-staffing-app-ecr-push"]

  tags = {
    project = "us-staffing"
    owner   = "pavan"
  }
}
