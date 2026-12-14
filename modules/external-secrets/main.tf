# ----------------------------------------------------------------------------
# main.tf (module: external-secrets)
#
# Connects the cluster to AWS Secrets Manager, so Argo CD can read our GitHub
# repos through a GitHub App (step 2 of the plan).
#   secret    -> the locked box that holds the GitHub App's three values
#   role      -> the badge External Secrets uses to open that one box
#   helm      -> installs External Secrets, the helper that copies the box's
#                contents into a Kubernetes Secret
#
# WHY this stack creates the EMPTY secret: Terraform owns the container. The
# values are added by hand afterwards, so no credential is ever in Terraform
# code, state, or a pull request.
# ----------------------------------------------------------------------------

# WHY: its own room in the cluster, apart from Argo CD and the app.
# CREATES: the namespace "external-secrets".
resource "kubernetes_namespace_v1" "external_secrets" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/part-of" = "us-staffing"
    }
  }
}

# WHY: the box. Its name is the one the ExternalSecret reads later.
# The AWS-managed key encrypts it (no extra key permission needed).
# CREATES: an empty secret. Its value is added by hand, never in Terraform.
resource "aws_secretsmanager_secret" "argocd_github_app" {
  name                    = var.secret_name
  description             = "GitHub App credentials for Argo CD (read-only). Values are added by hand, never in Terraform."
  recovery_window_in_days = 30
}

# WHY: only the matching service account in this namespace may wear the badge.
#      Exact matching on the subject and the audience (no wildcards).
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

# WHY: the badge. Its name follows our naming: us-staffing-dev-<purpose>.
# CREATES: an IAM role that only the External Secrets service account can assume.
resource "aws_iam_role" "external_secrets" {
  name               = "us-staffing-dev-external-secrets"
  description        = "External Secrets controller: reads only the Argo CD GitHub App secret"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

# WHY: least privilege. Read this one secret, and nothing else.
#      No KMS statement: the secret uses the AWS-managed key.
# CREATES: an inline policy on the role.
data "aws_iam_policy_document" "read_github_app_secret" {
  statement {
    sid       = "ReadGitHubAppSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [aws_secretsmanager_secret.argocd_github_app.arn]
  }
}

resource "aws_iam_role_policy" "read_github_app_secret" {
  name   = "read-github-app-secret"
  role   = aws_iam_role.external_secrets.id
  policy = data.aws_iam_policy_document.read_github_app_secret.json
}

# WHY: installs External Secrets from its official chart, at a pinned version.
#      The chart also installs its own CRDs (installCRDs), which the next
#      stack (ClusterSecretStore and ExternalSecret) needs.
#      The service account is named explicitly, so the trust above matches it.
# CREATES: the External Secrets pods, service account, and CRDs.
resource "helm_release" "external_secrets" {
  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"
  version    = var.chart_version
  namespace  = kubernetes_namespace_v1.external_secrets.metadata[0].name
  wait       = true
  timeout    = 300

  values = [
    yamlencode({
      installCRDs = true
      serviceAccount = {
        name = var.service_account_name
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.external_secrets.arn
        }
      }
    })
  ]
}
