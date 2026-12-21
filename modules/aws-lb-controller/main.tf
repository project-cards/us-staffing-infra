# ----------------------------------------------------------------------------
# main.tf (module: aws-lb-controller)
#
# WHAT: the AWS Load Balancer Controller. When an Ingress object is created in
#       the cluster, this controller builds an AWS load balancer (ALB) for it.
# WHY: the cluster needs one front door that takes traffic from outside and
#      sends it to the right pods. The ALB is that door.
# CREATES:
#   - an IAM role that only the controller's service account can assume (IRSA)
#   - the official permissions file for the controller (iam_policy.json, v3.7.1)
#   - the controller's Helm install in kube-system
# NOTE: installing the controller creates NO load balancer by itself. A load
#       balancer appears only when an Ingress object is applied (a later step).
# ----------------------------------------------------------------------------

# WHO may wear the role: only the controller's service account, in kube-system.
data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${var.oidc_host}:sub"
      values   = ["system:serviceaccount:${var.namespace}:${var.service_account_name}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${var.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "controller" {
  name               = "us-staffing-dev-aws-lb-controller"
  description        = "AWS Load Balancer Controller: creates and manages load balancers for this cluster only"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

# WHAT IT MAY DO: the official permissions list from the controller's project
# (v3.7.1). It is kept as a file so a version change shows up as a clear diff.
resource "aws_iam_role_policy" "controller" {
  name   = "aws-lb-controller-v3-7-1"
  role   = aws_iam_role.controller.id
  policy = file("${path.module}/iam_policy.json")
}

# The controller's install. It reads the cluster name and VPC from these values,
# and gets its AWS role through the service account annotation below.
resource "helm_release" "controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_version
  namespace  = var.namespace
  wait       = true
  timeout    = 600

  values = [
    yamlencode({
      clusterName = var.cluster_name
      region      = var.region
      vpcId       = var.vpc_id
      serviceAccount = {
        create = true
        name   = var.service_account_name
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.controller.arn
        }
      }
    })
  ]
}
