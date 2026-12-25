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

# WHY: the dev database's password, held by RDS in Secrets Manager. It's looked
#      up here only, not written anywhere. Creates nothing.
data "aws_secretsmanager_secret" "db" {
  name = "rds!db-67d4e1c5-31f7-4c55-a25a-b345b4d51415"
}

# WHY: copies the database username and password into the app's namespace, so the
#      app reads them at runtime and the password never sits in Git (item 13).
module "app_database_secret" {
  source = "../../../modules/app-database-secret"

  name        = "us-staffing-dev"
  namespace   = "us-staffing-dev"
  region      = "ap-south-1"
  secret_name = data.aws_secretsmanager_secret.db.name
  secret_arn  = data.aws_secretsmanager_secret.db.arn
  # WHY: the database secret uses this customer-managed key (same as EKS secrets).
  secret_kms_key_arn = "arn:aws:kms:ap-south-1:061624868468:key/926007ab-1855-49fa-ac56-65f283b59d38"
  oidc_provider_arn  = data.aws_iam_openid_connect_provider.cluster.arn
  oidc_host          = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")

  # WHY: the External Secrets operator must be installed first (it owns the CRDs).
  depends_on = [module.external_secrets]
}

# WHY: the dev database's address, for the API's connection strings. Looked up, not typed.
# CREATES NOTHING: a lookup of the database that already exists.
data "aws_db_instance" "dev" {
  db_instance_identifier = "us-staffing-dev-postgres"
}

# WHY: gives the API its keys and connection strings (plan Step 5). The API's
#      keys are set by hand in Secrets Manager; the database values are copied.
module "app_api_secrets" {
  source = "../../../modules/app-api-secrets"

  name                  = "us-staffing-dev"
  namespace             = "us-staffing-dev"
  region                = "ap-south-1"
  api_secret_name       = "us-staffing/api/dev"
  db_secret_name        = data.aws_secretsmanager_secret.db.name
  db_secret_arn         = data.aws_secretsmanager_secret.db.arn
  db_secret_kms_key_arn = "arn:aws:kms:ap-south-1:061624868468:key/926007ab-1855-49fa-ac56-65f283b59d38"
  db_host               = data.aws_db_instance.dev.address
  oidc_provider_arn     = data.aws_iam_openid_connect_provider.cluster.arn
  oidc_host             = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")

  depends_on = [module.external_secrets]
}

# WHY: a private bucket for the files the app receives (plan Step 7), and the
#      API's role gets read and write on it only (plan Step 8).
module "app_uploads" {
  source = "../../../modules/app-uploads"

  bucket_name   = "us-staffing-dev-uploads-061624868468"
  api_role_name = "us-staffing-dev-api"
}

# WHY: the private app subnets, so the bastion can sit inside the VPC.
# CREATES NOTHING: a lookup of subnets that already exist (in the network stack).
data "aws_subnets" "app" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }
  filter {
    name   = "tag:tier"
    values = ["app"]
  }
}

# WHY: a machine inside the VPC for browser checks of the internal load balancer.
#      Reached through Session Manager only: no open ports, no public address.
module "bastion" {
  source = "../../../modules/bastion"

  name      = "us-staffing-dev"
  vpc_id    = data.aws_vpc.this.id
  subnet_id = sort(data.aws_subnets.app.ids)[0]
}

# WHY: restarts the API when its Secret changes (the database password rotates every
#      7 days). Opt-in per Deployment, so nothing else is restarted.
module "reloader" {
  source = "../../../modules/reloader"

  chart_version = "2.2.21"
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
