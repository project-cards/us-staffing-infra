# ----------------------------------------------------------------------------
# main.tf (dev / apps-config)
#
# Reads the cluster (from AWS), the cluster's OIDC provider (EKS state) and the
# database secret (data state), then builds the namespace and the pod roles.
# ----------------------------------------------------------------------------

# WHY: Terraform must know where the cluster is before it can create anything in it.
# WHAT: looks up the cluster's details (its address and certificate) in AWS.
# CREATES NOTHING: this only reads.
data "aws_eks_cluster" "this" {
  name = "us-staffing-dev"
}

# WHY: the cluster checks who is asking. This token proves it is the pipeline role.
# WHAT: a short-lived login token for the cluster, with no password stored anywhere.
# CREATES NOTHING: this only reads.
data "aws_eks_cluster_auth" "this" {
  name = "us-staffing-dev"
}

# WHY: AWS must trust the pods' identities, and the EKS stack already registered that trust.
# WHAT: reads the EKS stack's outputs (here, the OIDC provider) from its state file in S3.
# CREATES NOTHING: we reuse what the EKS stack made.
data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket = "us-staffing-tfstate-061624868468-ap-south-1"
    key    = "dev/eks/terraform.tfstate"
    region = "ap-south-1"
  }
}

# WHY: the pod roles must be allowed to read exactly one secret, so we need to know which one.
# WHAT: reads the database stack's outputs (here, the secret's ARN) from its state file in S3.
# CREATES NOTHING: we reuse what the data stack made.
data "terraform_remote_state" "data" {
  backend = "s3"
  config = {
    bucket = "us-staffing-tfstate-061624868468-ap-south-1"
    key    = "dev/data/terraform.tfstate"
    region = "ap-south-1"
  }
}

# WHY: the rules themselves (namespace, roles, service accounts) live in one reusable module,
#      so prod can use the same code with its own values.
# WHAT: calls modules/apps-config/ with the dev values below. This is what creates things.
module "apps_config" {
  source = "../../../modules/apps-config"

  # WHY: prefix for the AWS role names, so they are easy to find.
  # EXAMPLE: the API role is called us-staffing-dev-api.
  name = "us-staffing-dev"

  # WHY: the app's own room in the cluster. Everything for dev goes in here.
  namespace = "us-staffing-dev"

  # WHY: labels the namespace, so anyone looking at the cluster knows it is dev.
  environment = "dev"

  # WHY: each workload needs its own identity and its own AWS role.
  # EXAMPLE: two staff badges, one for the API and one for the migration job.
  workloads = ["api", "migrate"]

  # WHY: AWS only accepts a pod's identity if the cluster is registered as trusted.
  # This value says which cluster, from the EKS stack.
  oidc_provider_arn = data.terraform_remote_state.eks.outputs.oidc_provider_arn

  # WHY: the trust rules compare the pod's identity against this address, so it must match exactly.
  # WHAT: the cluster's OIDC address, without "https://".
  oidc_host = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")

  # WHY: the roles may read only this one secret, the database password.
  db_secret_arn = data.terraform_remote_state.data.outputs.secret_arn

  # WHY: reading the password needs permission to decrypt it, and this is the key that locks it.
  kms_key_arn = "arn:aws:kms:ap-south-1:061624868468:key/926007ab-1855-49fa-ac56-65f283b59d38"

  # WHY: labels on the roles, for cost reports and searching.
  tags = {
    project = "us-staffing"
    owner   = "pavan"
  }
}
