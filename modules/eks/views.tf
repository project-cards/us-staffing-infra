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
