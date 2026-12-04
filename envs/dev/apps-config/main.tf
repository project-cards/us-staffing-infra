# ----------------------------------------------------------------------------
# main.tf (dev / apps-config)
#
# Reads the cluster (from AWS), the cluster's OIDC provider (EKS state) and the
# database secret (data state), then builds the namespace and the pod roles.
# ----------------------------------------------------------------------------

data "aws_eks_cluster" "this" {
  name = "us-staffing-dev"
}

data "aws_eks_cluster_auth" "this" {
  name = "us-staffing-dev"
}

data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket = "us-staffing-tfstate-061624868468-ap-south-1"
    key    = "dev/eks/terraform.tfstate"
    region = "ap-south-1"
  }
}

data "terraform_remote_state" "data" {
  backend = "s3"
  config = {
    bucket = "us-staffing-tfstate-061624868468-ap-south-1"
    key    = "dev/data/terraform.tfstate"
    region = "ap-south-1"
  }
}

module "apps_config" {
  source = "../../../modules/apps-config"

  name        = "us-staffing-dev"
  namespace   = "us-staffing-dev"
  environment = "dev"
  workloads   = ["api", "migrate"]

  oidc_provider_arn = data.terraform_remote_state.eks.outputs.oidc_provider_arn
  oidc_host         = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")
  db_secret_arn     = data.terraform_remote_state.data.outputs.secret_arn
  kms_key_arn       = "arn:aws:kms:ap-south-1:061624868468:key/926007ab-1855-49fa-ac56-65f283b59d38"

  tags = {
    project = "us-staffing"
    owner   = "pavan"
  }
}
