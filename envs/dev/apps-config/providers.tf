# ----------------------------------------------------------------------------
# providers.tf (dev / apps-config)
#
# AWS for the roles. Kubernetes for the namespace and service accounts. The
# Kubernetes provider logs in to the cluster with the same AWS identity (no keys).
# ----------------------------------------------------------------------------

provider "aws" {
  region = "ap-south-1"

  default_tags {
    tags = {
      project     = "us-staffing"
      environment = "dev"
      owner       = "pavan"
      managed_by  = "terraform"
      stack       = "apps-config"
    }
  }
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.this.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.this.token
}
