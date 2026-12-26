# ----------------------------------------------------------------------------
# dev-narrow.tf
#
# A narrower dev role, to replace AdministratorAccess stack by stack.
# Trust is the same as the dev role (merges into develop only). Permissions are
# only what a stack needs: its state, EC2 in this region, and IAM roles and
# instance profiles named us-staffing-dev-*. Stage 1: envs/dev/ci-tools. Stage 2 adds ECR and KMS (envs/shared/ecr) and RDS (envs/dev/data).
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
