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

# WHY: metrics-server reports CPU and memory use, which autoscaling reads.
#      It's the first platform add-on, so the Cluster Autoscaler can use it.
module "metrics_server" {
  source = "../../../modules/metrics-server"

  chart_version = "3.13.1"
}

# WHY: adds nodes when pods can't fit, and removes them when idle. It scales the
#      dev node group between 2 and 4. Reads the metrics that metrics-server reports.
module "cluster_autoscaler" {
  source = "../../../modules/cluster-autoscaler"

  cluster_name      = data.aws_eks_cluster.this.name
  region            = "ap-south-1"
  chart_version     = "9.53.0"
  oidc_provider_arn = data.aws_iam_openid_connect_provider.cluster.arn
  oidc_host         = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")
}

# WHY: the VPC the cluster runs in. The load balancer controller needs its ID.
# CREATES NOTHING: a lookup of the VPC that already exists (in the network stack).
data "aws_vpc" "this" {
  filter {
    name   = "tag:Name"
    values = ["us-staffing-dev-vpc"]
  }
}

# WHY: the AWS Load Balancer Controller. It creates the load balancer (ALB) that
#      takes traffic into the cluster, using the subnets tagged for it. It creates
#      no load balancer by itself; one appears when an Ingress is applied.
module "aws_lb_controller" {
  source = "../../../modules/aws-lb-controller"

  cluster_name      = data.aws_eks_cluster.this.name
  region            = "ap-south-1"
  vpc_id            = data.aws_vpc.this.id
  chart_version     = "3.7.1"
  oidc_provider_arn = data.aws_iam_openid_connect_provider.cluster.arn
  oidc_host         = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")
}

# WHY: the cluster's login provider. The External Secrets role trusts it, so
#      only pods of the right service account can use that role.
# CREATES NOTHING: a lookup of the provider that already exists (in the EKS stack).
data "aws_iam_openid_connect_provider" "cluster" {
  url = data.aws_eks_cluster.this.identity[0].oidc[0].issuer
}

# WHY: connects the cluster to Secrets Manager (step 2 of the plan): the empty
#      GitHub App secret, the role that reads it, and the External Secrets install.
#      The values are added to the secret by hand, not here.
module "external_secrets" {
  source = "../../../modules/external-secrets"

  namespace         = "external-secrets"
  chart_version     = "2.15.0"
  oidc_provider_arn = data.aws_iam_openid_connect_provider.cluster.arn
  oidc_host         = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")

  # WHY: the ExternalSecret writes into the argocd namespace, so Argo CD's
  #      namespace must exist first (this reference orders it).
  argocd_namespace = module.argocd.namespace
}
