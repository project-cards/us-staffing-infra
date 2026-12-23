# ----------------------------------------------------------------------------
# main.tf (module: app-api-secrets)
#
# WHAT: gives the API its settings and secrets in the cluster.
# WHY: the API must not hold passwords or keys in Git. Its JWT and encryption
#      keys live in Secrets Manager. Its database connection strings are built
#      from the database username and password, so the password is never
#      written anywhere but the copy inside the cluster.
# CREATES:
#   - the Secrets Manager secret for the API's own keys (values are set by hand)
#   - a service account in the app's namespace, used only for this copy
#   - an IAM role that only that service account can assume (IRSA), and a
#     policy that reads these two secrets and nothing else
#   - a SecretStore in the app's namespace
#   - an ExternalSecret that makes the Kubernetes Secret us-staffing-api-secrets
# NOTE: the GitHub App and the other secrets are not in this role, so this
#       service account cannot read them.
# ----------------------------------------------------------------------------

resource "aws_secretsmanager_secret" "api" {
  name                    = var.api_secret_name
  description             = "API keys: JWT signing keys and the data encryption key (values set by hand, never in Git)"
  recovery_window_in_days = 30
}

resource "kubernetes_service_account" "reader" {
  metadata {
    name      = var.service_account_name
    namespace = var.namespace
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.reader.arn
    }
  }
}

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
  name               = "${var.name}-api-secret-reader"
  description        = "Reads the API's keys and the dev database credentials for the app's namespace, nothing else"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

# Both secrets use AWS-managed or the RDS customer key: the database key is
# granted by the database module's policy statement below.
data "aws_iam_policy_document" "read_secrets" {
  statement {
    sid       = "ReadApiAndDatabaseSecrets"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [aws_secretsmanager_secret.api.arn, var.db_secret_arn]
  }

  statement {
    sid       = "DecryptDatabaseSecretKey"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:DescribeKey"]
    resources = [var.db_secret_kms_key_arn]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["secretsmanager.${var.region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "reader" {
  name   = "read-api-and-database-secrets"
  role   = aws_iam_role.reader.id
  policy = data.aws_iam_policy_document.read_secrets.json
}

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

# WHAT THE API GETS: the two connection strings, the three keys, and the
# database host and user settings. The template builds the connection strings;
# the password is URL-encoded in case it has characters that need it.
resource "kubernetes_manifest" "api_secrets" {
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
        template = {
          engineVersion = "v2"
          data = {
            JWT_SECRET          = "{{ .JWT_SECRET }}"
            JWT_REFRESH_SECRET  = "{{ .JWT_REFRESH_SECRET }}"
            ENCRYPTION_KEY      = "{{ .ENCRYPTION_KEY }}"
            DATABASE_URL        = "postgresql://{{ .DB_USERNAME | urlquery }}:{{ .DB_PASSWORD | urlquery }}@${var.db_host}:${var.db_port}/${var.master_db_name}"
            TENANT_DATABASE_URL = "postgresql://{{ .DB_USERNAME | urlquery }}:{{ .DB_PASSWORD | urlquery }}@${var.db_host}:${var.db_port}/${var.tenant_db_name}"
            TENANT_DB_HOST      = var.db_host
            TENANT_DB_PORT      = tostring(var.db_port)
            TENANT_DB_USER      = "{{ .DB_USERNAME }}"
            TENANT_DB_PASSWORD  = "{{ .DB_PASSWORD }}"
          }
        }
      }
      data = [
        {
          secretKey = "JWT_SECRET"
          remoteRef = { key = var.api_secret_name, property = "JWT_SECRET" }
        },
        {
          secretKey = "JWT_REFRESH_SECRET"
          remoteRef = { key = var.api_secret_name, property = "JWT_REFRESH_SECRET" }
        },
        {
          secretKey = "ENCRYPTION_KEY"
          remoteRef = { key = var.api_secret_name, property = "ENCRYPTION_KEY" }
        },
        {
          secretKey = "DB_USERNAME"
          remoteRef = { key = var.db_secret_name, property = "username" }
        },
        {
          secretKey = "DB_PASSWORD"
          remoteRef = { key = var.db_secret_name, property = "password" }
        },
      ]
    }
  }

  depends_on = [kubernetes_manifest.secret_store]
}
