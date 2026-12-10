# ----------------------------------------------------------------------------
# start-stop.tf (module: ci-tools)
#
# WHY:     the two machines cost money only while they run. The app pipelines
#          start them just before the SonarQube job and stop them right after.
# WHAT:    a role the app pipelines log in to (with GitHub's login card, no
#          stored keys). It can start and stop these two machines, and see
#          their state. Nothing else.
# CREATES: the role and its one permission set.
#
# Simple picture: a light switch for two rooms. It turns those two rooms on and
# off, and opens no doors.
# ----------------------------------------------------------------------------

data "aws_iam_policy_document" "start_stop_trust" {
  statement {
    sid     = "AppPipelinesOnListedBranches"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = var.start_stop_subjects
    }
  }
}

resource "aws_iam_role" "start_stop" {
  name                 = "${var.name}-start-stop"
  description          = "Used by the app pipelines to start the CI machines before the SonarQube job and stop them after. Nothing else."
  assume_role_policy   = data.aws_iam_policy_document.start_stop_trust.json
  max_session_duration = 3600
  tags                 = var.tags
}

data "aws_iam_policy_document" "start_stop" {
  statement {
    sid       = "StartAndStopTheseTwoMachines"
    effect    = "Allow"
    actions   = ["ec2:StartInstances", "ec2:StopInstances"]
    resources = [aws_instance.sonarqube.arn, aws_instance.runner.arn]
  }

  # AWS doesn't let "describe" be narrowed to single machines. It only reads.
  statement {
    sid       = "SeeMachineState"
    effect    = "Allow"
    actions   = ["ec2:DescribeInstances", "ec2:DescribeInstanceStatus"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "start_stop" {
  name   = "start-stop-ci-machines-only"
  role   = aws_iam_role.start_stop.id
  policy = data.aws_iam_policy_document.start_stop.json
}
