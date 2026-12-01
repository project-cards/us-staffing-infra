# ----------------------------------------------------------------------------
# main.tf (module: apps-config)
#
# The app's setup inside the cluster:
#   namespace        -> the app's own room in the cluster
#   service accounts -> the identity each pod uses inside the cluster
#   AWS roles        -> the badges those identities can exchange for AWS access
#   policy           -> each role may read only the database secret
# ----------------------------------------------------------------------------

resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/part-of" = "us-staffing"
      "environment"               = var.environment
    }
  }
}

# Who may wear each role: only the matching service account, in this namespace.
data "aws_iam_policy_document" "trust" {
  for_each = var.workloads

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${var.oidc_host}:sub"
      values   = ["system:serviceaccount:${var.namespace}:${each.key}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${var.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "workload" {
  for_each = var.workloads

  name               = "${var.name}-${each.key}"
  description        = "Pod role for the ${each.key} workload: reads only its database secret"
  assume_role_policy = data.aws_iam_policy_document.trust[each.key].json
  tags               = var.tags
}

# What the role may do: read the database secret, and decrypt it. Nothing else.
data "aws_iam_policy_document" "read_db_secret" {
  statement {
    sid       = "ReadDatabaseSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.db_secret_arn]
  }

  statement {
    sid       = "DecryptSecret"
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_arn]
  }
}

resource "aws_iam_role_policy" "read_db_secret" {
  for_each = var.workloads

  name   = "read-db-secret"
  role   = aws_iam_role.workload[each.key].id
  policy = data.aws_iam_policy_document.read_db_secret.json
}

# The service account links a pod to its AWS role through the annotation.
resource "kubernetes_service_account_v1" "workload" {
  for_each = var.workloads

  metadata {
    name      = each.key
    namespace = kubernetes_namespace_v1.app.metadata[0].name
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.workload[each.key].arn
    }
  }
}
