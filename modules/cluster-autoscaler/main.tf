# ----------------------------------------------------------------------------
# main.tf (module: cluster-autoscaler)
#
# WHAT: adds worker nodes when pods can't fit, and removes them when they're idle.
# WHY: the dev cluster's two nodes are full by pod slots. The autoscaler adds a
#      node when a pod is stuck waiting, up to the node group's maximum (4).
# CREATES:
#   - an IAM role that only the autoscaler's service account can assume (IRSA)
#   - a policy that can change only Auto Scaling groups tagged for this cluster
#   - the autoscaler's Helm install in kube-system
# ----------------------------------------------------------------------------

# WHO may wear the role: only the autoscaler's service account, in kube-system.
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
      values   = ["system:serviceaccount:kube-system:${var.service_account_name}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${var.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "autoscaler" {
  name               = "us-staffing-dev-cluster-autoscaler"
  description        = "Cluster Autoscaler: adds and removes nodes in the dev node group, nothing else"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

# WHAT IT MAY DO: read the Auto Scaling groups (read-only, so the autoscaler can
# see the nodes), and change only the groups tagged for this cluster.
data "aws_iam_policy_document" "permissions" {
  statement {
    sid    = "ReadAutoScaling"
    effect = "Allow"
    actions = [
      "autoscaling:DescribeAutoScalingGroups",
      "autoscaling:DescribeAutoScalingInstances",
      "autoscaling:DescribeLaunchConfigurations",
      "autoscaling:DescribeScalingActivities",
      "autoscaling:DescribeTags",
      "ec2:DescribeImages",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeLaunchTemplateVersions",
      "ec2:DescribeInstances",
      "ec2:GetInstanceTypesFromInstanceRequirements",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ChangeOwnNodeGroupOnly"
    effect = "Allow"
    actions = [
      "autoscaling:SetDesiredCapacity",
      "autoscaling:TerminateInstanceInAutoScalingGroup",
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/k8s.io/cluster-autoscaler/${var.cluster_name}"
      values   = ["owned"]
    }
  }
}

resource "aws_iam_role_policy" "autoscaler" {
  name   = "scale-own-node-group-only"
  role   = aws_iam_role.autoscaler.id
  policy = data.aws_iam_policy_document.permissions.json
}

# The autoscaler's own install. It finds the node groups by their tags, and it
# gets its AWS role through the service account annotation below.
resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = var.chart_version
  namespace  = var.namespace
  wait       = true
  timeout    = 300

  values = [
    yamlencode({
      autoDiscovery = {
        clusterName = var.cluster_name
      }
      awsRegion = var.region
      rbac = {
        serviceAccount = {
          create = true
          name   = var.service_account_name
          annotations = {
            "eks.amazonaws.com/role-arn" = aws_iam_role.autoscaler.arn
          }
        }
      }
    })
  ]
}
