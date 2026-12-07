# ----------------------------------------------------------------------------
# providers.tf (dev / platform)
#
# AWS for the cluster lookup. Kubernetes and Helm log in to the cluster with the
# same AWS identity (no keys stored), and install software into it.
# ----------------------------------------------------------------------------

provider "aws" {
  region = "ap-south-1"

  default_tags {
    tags = {
      project     = "us-staffing"
      environment = "dev"
      owner       = "pavan"
      managed_by  = "terraform"
      stack       = "platform"
    }
  }
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.this.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.this.token
}

# Helm provider v3 takes the cluster connection as an attribute (note the "=").
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)
    token                  = data.aws_eks_cluster_auth.this.token
  }
}
