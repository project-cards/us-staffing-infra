# ----------------------------------------------------------------------------
# dev-narrow.tf
#
# A narrower dev role, to replace AdministratorAccess stack by stack.
# Trust is the same as the dev role (merges into develop only). Permissions are
# only what a stack needs: its state, EC2 in this region, and IAM roles and
# instance profiles named us-staffing-dev-*. Stage 1: envs/dev/ci-tools. Stage 2 adds ECR and KMS (envs/shared/ecr), RDS (envs/dev/data), and EKS (envs/dev/eks).
# ----------------------------------------------------------------------------

resource "aws_iam_role" "dev_narrow" {
  name                 = "us-staffing-github-dev-narrow"
  description          = "Narrow dev role for GitHub Actions on develop (stage 1: ci-tools)"
  assume_role_policy   = data.aws_iam_policy_document.dev_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "dev_narrow" {
  # Terraform state in S3 (and the lock file next to it).
  statement {
    sid       = "StateBucketList"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::us-staffing-tfstate-${data.aws_caller_identity.current.account_id}-${var.region}"]
  }

  statement {
    sid       = "StateObjects"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["arn:aws:s3:::us-staffing-tfstate-${data.aws_caller_identity.current.account_id}-${var.region}/*"]
  }

  # Encrypt and decrypt the state with its key.
  statement {
    sid       = "StateKey"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey", "kms:DescribeKey"]
    resources = [data.aws_kms_alias.tfstate.target_key_arn]
  }

  # EC2 in this region only (create calls cannot be limited to one resource).
  statement {
    sid       = "Ec2InRegion"
    effect    = "Allow"
    actions   = ["ec2:*"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # IAM only for the dev stack's own roles and instance profiles.
  statement {
    sid     = "IamDevNamesOnly"
    effect  = "Allow"
    actions = ["iam:*"]
    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/us-staffing-dev-*",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:instance-profile/us-staffing-dev-*",
    ]
  }

  # ECR repositories for this project (envs/shared/ecr): create, tag and lifecycle rules.
  statement {
    sid       = "EcrProjectRepos"
    effect    = "Allow"
    actions   = ["ecr:*"]
    resources = ["arn:aws:ecr:${var.region}:${data.aws_caller_identity.current.account_id}:repository/us-staffing-*"]
  }

  statement {
    sid       = "EcrAuthToken"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # KMS keys for the images and the signing key (creating a key cannot be limited by name), in this region only.
  statement {
    sid       = "KmsInRegion"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # RDS for this project (envs/dev/data): the instance, its subnet group and parameter group.
  statement {
    sid     = "RdsProjectResources"
    effect  = "Allow"
    actions = ["rds:*"]
    resources = [
      "arn:aws:rds:${var.region}:${data.aws_caller_identity.current.account_id}:db:us-staffing-dev-*",
      "arn:aws:rds:${var.region}:${data.aws_caller_identity.current.account_id}:subgrp:us-staffing-dev-*",
      "arn:aws:rds:${var.region}:${data.aws_caller_identity.current.account_id}:pg:us-staffing-dev-*",
      "arn:aws:rds:${var.region}:${data.aws_caller_identity.current.account_id}:snapshot:us-staffing-dev-*",
      "arn:aws:rds:${var.region}:${data.aws_caller_identity.current.account_id}:cluster-pg:us-staffing-dev-*",
    ]
  }

  # Read-only RDS calls (Describe*) cannot be limited by resource.
  statement {
    sid       = "RdsDescribe"
    effect    = "Allow"
    actions   = ["rds:Describe*", "rds:ListTagsForResource"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # RDS creates the master password secret ("rds!db-...") in Secrets Manager for us.
  statement {
    sid       = "RdsManagedSecrets"
    effect    = "Allow"
    actions   = ["secretsmanager:*"]
    resources = ["arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:rds!*"]
  }

  statement {
    sid       = "SecretsCreate"
    effect    = "Allow"
    actions   = ["secretsmanager:CreateSecret"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # RDS's service-linked role, created the first time RDS is used in the account.
  statement {
    sid       = "RdsServiceLinkedRole"
    effect    = "Allow"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/rds.amazonaws.com/*"]

    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["rds.amazonaws.com"]
    }
  }

  # EKS for this project (envs/dev/eks): the cluster, node group, add-ons and access entries.
  statement {
    sid     = "EksProjectResources"
    effect  = "Allow"
    actions = ["eks:*"]
    resources = [
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:cluster/us-staffing-dev",
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:nodegroup/us-staffing-dev/*",
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:addon/us-staffing-dev/*",
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:access-entry/us-staffing-dev/*",
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:podidentityassociation/us-staffing-dev/*",
    ]
  }

  # Read-only EKS calls cannot be limited by resource.
  statement {
    sid       = "EksDescribe"
    effect    = "Allow"
    actions   = ["eks:Describe*", "eks:List*"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # The cluster's OIDC provider (for IAM roles for service accounts).
  statement {
    sid    = "EksOidcProvider"
    effect = "Allow"
    actions = [
      "iam:CreateOpenIDConnectProvider",
      "iam:GetOpenIDConnectProvider",
      "iam:DeleteOpenIDConnectProvider",
      "iam:TagOpenIDConnectProvider",
      "iam:UntagOpenIDConnectProvider",
      "iam:UpdateOpenIDConnectProviderThumbprint",
    ]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/oidc.eks.${var.region}.amazonaws.com/id/*"]
  }

  # EKS service-linked roles, created the first time EKS is used in the account.
  statement {
    sid       = "EksServiceLinkedRoles"
    effect    = "Allow"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/*"]

    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["eks.amazonaws.com", "eks-nodegroup.amazonaws.com", "eks-fargate.amazonaws.com"]
    }
  }

  # The app pipelines' push role: the EKS stack keeps one inline policy on it (describe-cluster).
  # Limited to that role and that policy name only.
  statement {
    sid    = "EksAppPushRoleDescribePolicy"
    effect = "Allow"
    actions = [
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:PutRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
    ]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/us-staffing-app-ecr-push"]
  }

  statement {
    sid       = "EksAppPushRoleDescribePolicyNameOnly"
    effect    = "Allow"
    actions   = ["iam:PutRolePolicy", "iam:DeleteRolePolicy"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/us-staffing-app-ecr-push"]

    condition {
      test     = "StringEquals"
      variable = "iam:PolicyName"
      values   = ["describe-cluster-us-staffing-dev"]
    }
  }

  # Platform stack (envs/dev/platform): the uploads bucket and the app's secrets.
  statement {
    sid     = "UploadsBucketProject"
    effect  = "Allow"
    actions = ["s3:*"]
    resources = [
      "arn:aws:s3:::us-staffing-dev-uploads-${data.aws_caller_identity.current.account_id}",
      "arn:aws:s3:::us-staffing-dev-uploads-${data.aws_caller_identity.current.account_id}/*",
    ]
  }

  statement {
    sid       = "AppSecretsProject"
    effect    = "Allow"
    actions   = ["secretsmanager:*"]
    resources = ["arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:us-staffing/*"]
  }

  # Listing OIDC providers cannot be limited by resource (read-only).
  statement {
    sid       = "IamListOidcProviders"
    effect    = "Allow"
    actions   = ["iam:ListOpenIDConnectProviders"]
    resources = ["*"]
  }

  # Dev schedule (envs/dev/schedule): the Lambda that stops and starts dev, its nightly rule, and logs.
  statement {
    sid       = "ScheduleLambda"
    effect    = "Allow"
    actions   = ["lambda:*"]
    resources = ["arn:aws:lambda:${var.region}:${data.aws_caller_identity.current.account_id}:function:us-staffing-dev-*"]
  }

  statement {
    sid       = "ScheduleRules"
    effect    = "Allow"
    actions   = ["scheduler:*"]
    resources = ["arn:aws:scheduler:${var.region}:${data.aws_caller_identity.current.account_id}:schedule/default/us-staffing-dev-*"]
  }

  statement {
    sid     = "ScheduleLogs"
    effect  = "Allow"
    actions = ["logs:*"]
    resources = [
      "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/us-staffing-dev-*",
      "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/us-staffing-dev-*:*",
    ]
  }

  # Listing log groups cannot be limited by name (read-only, region only).
  statement {
    sid       = "LogsDescribe"
    effect    = "Allow"
    actions   = ["logs:DescribeLogGroups"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # AMI lookup used by the CI machines.
  statement {
    sid       = "AmiParameter"
    effect    = "Allow"
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = ["arn:aws:ssm:${var.region}::parameter/aws/service/ami-amazon-linux-latest/*"]
  }
}

resource "aws_iam_role_policy" "dev_narrow" {
  name   = "dev-narrow-stage1"
  role   = aws_iam_role.dev_narrow.id
  policy = data.aws_iam_policy_document.dev_narrow.json
}

output "dev_narrow_role_arn" {
  description = "Set as the repository variable AWS_ROLE_ARN_DEV_NARROW for the infra repo."
  value       = aws_iam_role.dev_narrow.arn
}
