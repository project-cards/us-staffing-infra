# ----------------------------------------------------------------------------
# views.tf (module: eks)
#
# Read-only cluster access for the plan role. Pull requests plan with it, so it
# must be able to read the cluster, but never change it. Changes happen only with
# the dev role on a merge.
# ----------------------------------------------------------------------------

variable "view_principal_arns" {
  description = "IAM roles that may read the cluster (for plans), but not change it."
  type        = list(string)
  default     = []
}

resource "aws_eks_access_entry" "viewers" {
  for_each = toset(var.view_principal_arns)

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "viewers" {
  for_each = aws_eks_access_entry.viewers

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value.principal_arn
  # AdminView (not plain View) so the plan role can read Helm release records,
  # which Helm keeps as Kubernetes secrets. Still read only: it cannot change anything.
  policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminViewPolicy"

  access_scope {
    type = "cluster"
  }
}

# ----------------------------------------------------------------------------
# Namespace-only read access, for the app pipelines.
#
# WHY: after Argo CD deploys a new version, the app pipeline checks it from the
#      outside: is the new image running, are the pods ready, did the smoke test
#      pass (phases 8 and 9). It only needs to READ, and only its own namespace.
#      AmazonEKSViewPolicy can't read secrets, and the scope stops it at the
#      namespaces listed.
# ----------------------------------------------------------------------------

variable "namespace_view_principals" {
  description = "IAM role ARN => namespaces it may read (no secrets, no changes). Used by app pipelines to check their deploys."
  type        = map(list(string))
  default     = {}
}

# CREATES: one access entry per role (the role's name on the cluster's guest list).
resource "aws_eks_access_entry" "namespace_viewers" {
  for_each = var.namespace_view_principals

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.key
  type          = "STANDARD"
}

# CREATES: the link from each entry to the View policy, limited to its namespaces.
resource "aws_eks_access_policy_association" "namespace_viewers" {
  for_each = var.namespace_view_principals

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_eks_access_entry.namespace_viewers[each.key].principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type       = "namespace"
    namespaces = each.value
  }
}

# WHY: "aws eks update-kubeconfig" looks up the cluster's address and
#      certificate first, which needs eks:DescribeCluster on this one cluster.
#      Read only, nothing else.
# CREATES: one inline policy on each of those roles, named describe-cluster-<cluster>.
#          (The roles themselves are managed by the bootstrap-oidc stack. That
#          stack manages each policy as its own resource, so it leaves this one alone.)
resource "aws_iam_role_policy" "namespace_viewers_describe_cluster" {
  for_each = var.namespace_view_principals

  name = "describe-cluster-${aws_eks_cluster.this.name}"
  role = element(split("/", each.key), length(split("/", each.key)) - 1)

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "DescribeThisClusterOnly"
      Effect   = "Allow"
      Action   = "eks:DescribeCluster"
      Resource = aws_eks_cluster.this.arn
    }]
  })
}
