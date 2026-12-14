# ----------------------------------------------------------------------------
# config.tf (module: external-secrets)
#
# Step 4 of the GitHub App plan: the two objects that make External Secrets copy
# the App's values into the cluster.
#   ClusterSecretStore -> WHERE the box is (Secrets Manager, ap-south-1) and WHICH
#                         badge to use (the External Secrets service account).
#                         Limited to the argocd namespace, so nothing else can use it.
#   ExternalSecret     -> WHICH three values to copy, and what the copy looks like:
#                         the repo-creds label, the GitHub URL prefix, and the
#                         three GitHub App fields Argo CD 2.13 expects.
# WHY separate from step 2: these are new object types, so they can only be
#      planned once the External Secrets CRDs exist (installed in step 2).
# CREATES: one ClusterSecretStore, and one ExternalSecret in namespace argocd.
#          The ExternalSecret makes the Kubernetes Secret Argo CD reads.
# ----------------------------------------------------------------------------

# WHERE to read, and WHICH badge to use. Limited to the argocd namespace.
resource "kubernetes_manifest" "cluster_secret_store" {
  manifest = {
    apiVersion = "external-secrets.io/v1"
    kind       = "ClusterSecretStore"
    metadata = {
      name = var.secret_store_name
    }
    spec = {
      conditions = [
        {
          namespaces = [var.argocd_namespace]
        }
      ]
      provider = {
        aws = {
          service = "SecretsManager"
          region  = var.region
          auth = {
            jwt = {
              serviceAccountRef = {
                name      = var.service_account_name
                namespace = var.namespace
              }
            }
          }
        }
      }
    }
  }

  depends_on = [helm_release.external_secrets]
}

# WHICH three values to copy, and the shape of the copy Argo CD reads.
# The label makes Argo CD treat the copy as a GitHub login for every repo under
# the URL prefix. The three field names are the ones Argo CD 2.13 documents for
# a GitHub App (githubAppID, githubAppInstallationID, githubAppPrivateKey).
resource "kubernetes_manifest" "argocd_repo_creds" {
  manifest = {
    apiVersion = "external-secrets.io/v1"
    kind       = "ExternalSecret"
    metadata = {
      name      = var.repo_creds_name
      namespace = var.argocd_namespace
    }
    spec = {
      refreshInterval = var.refresh_interval
      secretStoreRef = {
        kind = "ClusterSecretStore"
        name = var.secret_store_name
      }
      target = {
        name           = var.repo_creds_name
        creationPolicy = "Owner"
        template = {
          engineVersion = "v2"
          metadata = {
            labels = {
              "argocd.argoproj.io/secret-type" = "repo-creds"
            }
          }
          data = {
            type                    = "git"
            url                     = var.repo_url_prefix
            githubAppID             = "{{ .githubAppID }}"
            githubAppInstallationID = "{{ .githubAppInstallationID }}"
            githubAppPrivateKey     = "{{ .githubAppPrivateKey }}"
          }
        }
      }
      data = [
        for field in ["githubAppID", "githubAppInstallationID", "githubAppPrivateKey"] : {
          secretKey = field
          remoteRef = {
            key      = var.secret_name
            property = field
          }
        }
      ]
    }
  }

  depends_on = [kubernetes_manifest.cluster_secret_store]
}
