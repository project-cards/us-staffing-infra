# ----------------------------------------------------------------------------
# main.tf (dev / eks)
#
# The dev cluster. The subnets come from the dev network stack's state, so nothing
# is typed in by hand. The KMS key comes from the bootstrap stack.
# ----------------------------------------------------------------------------

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "us-staffing-tfstate-061624868468-ap-south-1"
    key    = "dev/network/terraform.tfstate"
    region = "ap-south-1"
  }
}

module "eks" {
  source = "../../../modules/eks"

  name               = "us-staffing-dev"
  kubernetes_version = "1.34"

  subnet_ids  = data.terraform_remote_state.network.outputs.app_subnet_ids
  kms_key_arn = "arn:aws:kms:ap-south-1:061624868468:key/926007ab-1855-49fa-ac56-65f283b59d38"

  # Who may use the cluster: the dev pipeline role, and your practice user.
  admin_principal_arns = [
    "arn:aws:iam::061624868468:role/us-staffing-github-dev",
    "arn:aws:iam::061624868468:role/us-staffing-github-dev-narrow",
    "arn:aws:iam::061624868468:user/practice-admin",
    "arn:aws:iam::061624868468:user/pavan",
  ]

  # Read-only access for the plan role, so pull requests can plan the cluster resources.
  view_principal_arns = [
    "arn:aws:iam::061624868468:role/us-staffing-github-plan",
  ]

  # The app pipelines' role may READ the app namespace only, to check each
  # deploy (phases 8 and 9): new image running, pods ready, smoke test passed.
  namespace_view_principals = {
    "arn:aws:iam::061624868468:role/us-staffing-app-ecr-push" = ["us-staffing-dev"]
  }

  # Worker nodes: size and count.
  # WHY: t3.small (2 vCPU, 2 GiB) is enough for dev today. Measured on 2026-12-09, the
  #      two t3.medium nodes used about 4% of their CPU and 22% of their memory.
  #      t3.small costs half: about $1.08 a day for two nodes, instead of $2.15.
  # LIMIT: a t3.small holds at most 11 pods (a t3.medium holds 17). The platform
  #        add-ons will need a third node, or t3.medium again.
  # CHANGES: a change to the instance type replaces the node group: the old nodes are
  #          removed, then new ones are created, and pods wait a few minutes in between.
  #          A change to the count (desired size) is applied in place: AWS adds or removes
  #          nodes without replacing the group. Nothing is lost either way: Argo CD's
  #          settings live in the cluster, not on the nodes.
  node_instance_types = ["t3.small"]
  node_min_size       = 2
  node_desired_size   = 3
  node_max_size       = 4

  tags = {
    project = "us-staffing"
    owner   = "pavan"
  }
}
