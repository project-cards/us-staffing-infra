# ----------------------------------------------------------------------------
# main.tf (dev / platform)
#
# Looks up the dev cluster, then installs the platform software into it.
# Argo CD is the first piece: it's the tool that keeps the cluster matching Git.
# ----------------------------------------------------------------------------

# WHY: the providers need the cluster's address and a login token.
# CREATES NOTHING: lookups only.
data "aws_eks_cluster" "this" {
  name = "us-staffing-dev"
}

data "aws_eks_cluster_auth" "this" {
  name = "us-staffing-dev"
}

# WHY: installs Argo CD. The chart version is pinned, so the same version is used
#      every time, and an upgrade is a reviewed change.
module "argocd" {
  source = "../../../modules/argocd"

  namespace     = "argocd"
  chart_version = "7.7.11"
}
