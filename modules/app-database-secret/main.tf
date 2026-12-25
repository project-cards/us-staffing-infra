# ----------------------------------------------------------------------------
# main.tf (module: app-database-secret)
#
# WHAT: copies the database username and password into the app's namespace,
#       so the app's pods can read them as a Kubernetes Secret.
# WHY: the app must not hold the password in Git. External Secrets reads it
#      from Secrets Manager at runtime, and refreshes it every 5 minutes.
# CREATES:
#   - a service account in the app's namespace, used only for this copy
#   - an IAM role that only that service account can assume (IRSA), and a
#     policy that reads the one database secret and nothing else
#   - a SecretStore in the app's namespace (the connection to Secrets Manager)
#   - an ExternalSecret that makes the Kubernetes Secret database-credentials
# NOTE: the shared ClusterSecretStore stays limited to argocd. The GitHub App
#       key is therefore not reachable from the app's namespace.
# ----------------------------------------------------------------------------

resource "kubernetes_service_account" "reader" {
  metadata {
    name      = var.service_account_name
    namespace = var.namespace
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.reader.arn
    }
  }
}

# WHO may wear the role: only that one service account, in the app's namespace.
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

resource "aws_iam_role" "reader" {
  name               = "${var.name}-database-secret-reader"
  description        = "Reads the dev database credentials for the app's namespace, nothing else"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

# WHAT IT MAY DO: read the one database secret, and decrypt it with its key.
# The RDS secret is encrypted with a customer-managed KMS key (the same key that
# encrypts EKS secrets), not the AWS-managed one. The key policy delegates to IAM,
# so this identity policy grants the decrypt. It is limited to Secrets Manager use.
data "aws_iam_policy_document" "read_db_secret" {
  statement {
    sid       = "ReadDatabaseSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.secret_arn]
  }

  statement {
    sid       = "DecryptDatabaseSecretKey"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:DescribeKey"]
    resources = [var.secret_kms_key_arn]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["secretsmanager.${var.region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "reader" {
  name   = "read-database-secret"
  role   = aws_iam_role.reader.id
  policy = data.aws_iam_policy_document.read_db_secret.json
}

# WHERE to read in this namespace: the connection, using the service account above.
resource "kubernetes_manifest" "secret_store" {
  manifest = {
    apiVersion = "external-secrets.io/v1"
    kind       = "SecretStore"
    metadata = {
      name      = var.secret_store_name
      namespace = var.namespace
    }
    spec = {
      provider = {
        aws = {
          service = "SecretsManager"
          region  = var.region
          auth = {
            jwt = {
              serviceAccountRef = {
                name = kubernetes_service_account.reader.metadata[0].name
              }
            }
          }
        }
      }
    }
  }
}

# WHICH two values to copy, and the name of the Kubernetes Secret the app reads.
resource "kubernetes_manifest" "database_credentials" {
  manifest = {
    apiVersion = "external-secrets.io/v1"
    kind       = "ExternalSecret"
    metadata = {
      name      = var.target_name
      namespace = var.namespace
    }
    spec = {
      refreshInterval = var.refresh_interval
      secretStoreRef = {
        kind = "SecretStore"
        name = var.secret_store_name
      }
      target = {
        name           = var.target_name
        creationPolicy = "Owner"
      }
      data = [
        {
          secretKey = "DB_USERNAME"
          remoteRef = {
            key      = var.secret_name
            property = "username"
          }
        },
        {
          secretKey = "DB_PASSWORD"
          remoteRef = {
            key      = var.secret_name
            property = "password"
          }
        },
      ]
    }
  }

  depends_on = [kubernetes_manifest.secret_store]
}
