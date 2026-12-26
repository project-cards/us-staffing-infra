# ----------------------------------------------------------------------------
# main.tf (dev / schedule)
#
# Nightly stop and manual start of the dev environment, run by a Lambda that
# EventBridge Scheduler calls each night (20:00 IST).
#   stop  : nodes to 0, database stopped, bastion / SonarQube / runner stopped
#   start : machines and database started, nodes back to min 2 / desired 3
# Invoke by hand with {"action": "start"} or {"action": "stop"}; add "dry_run": true to only read.
# ----------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

locals {
  name       = "us-staffing-dev-schedule"
  account_id = data.aws_caller_identity.current.account_id
  machines   = ["us-staffing-dev-bastion", "us-staffing-dev-ci-sonarqube", "us-staffing-dev-ci-runner"]
  nodegroup  = "us-staffing-dev/general"
  db_arn     = "arn:aws:rds:${var.region}:${local.account_id}:db:us-staffing-dev-postgres"
}

# ---- the Lambda's own role: only what the schedule needs -------------------------
resource "aws_iam_role" "lambda" {
  name = "us-staffing-dev-schedule-lambda"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "aws_iam_policy_document" "lambda" {
  statement {
    sid       = "Nodes"
    actions   = ["eks:DescribeNodegroup", "eks:UpdateNodegroupConfig"]
    resources = ["arn:aws:eks:${var.region}:${local.account_id}:nodegroup/${local.nodegroup}/*"]
  }

  statement {
    sid       = "Database"
    actions   = ["rds:DescribeDBInstances", "rds:StartDBInstance", "rds:StopDBInstance"]
    resources = [local.db_arn]
  }

  statement {
    sid       = "DescribeMachines"
    actions   = ["ec2:DescribeInstances"]
    resources = ["*"]
  }

  statement {
    sid       = "StartStopNamedMachines"
    actions   = ["ec2:StartInstances", "ec2:StopInstances"]
    resources = ["arn:aws:ec2:${var.region}:${local.account_id}:instance/*"]

    condition {
      test     = "StringEquals"
      variable = "ec2:ResourceTag/Name"
      values   = local.machines
    }
  }
}

resource "aws_iam_role_policy" "lambda" {
  name   = "schedule-dev"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda.json
}

# ---- the function -----------------------------------------------------------
data "archive_file" "handler" {
  type        = "zip"
  source_file = "${path.module}/lambda/handler.py"
  output_path = "${path.root}/.terraform/schedule-handler.zip"
}

resource "aws_cloudwatch_log_group" "function" {
  name              = "/aws/lambda/${local.name}"
  retention_in_days = 30
}

resource "aws_lambda_function" "schedule" {
  function_name    = local.name
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.12"
  handler          = "handler.handler"
  filename         = data.archive_file.handler.output_path
  source_code_hash = data.archive_file.handler.output_base64sha256
  timeout          = 300

  environment {
    variables = {
      CLUSTER       = "us-staffing-dev"
      NODEGROUP     = "general"
      DB_ID         = "us-staffing-dev-postgres"
      MACHINE_NAMES = join(",", local.machines)
    }
  }

  depends_on = [aws_cloudwatch_log_group.function]
}

# ---- the nightly schedule -----------------------------------------------------
resource "aws_iam_role" "scheduler" {
  name = "us-staffing-dev-scheduler"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "scheduler.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "scheduler" {
  name = "invoke-schedule-lambda"
  role = aws_iam_role.scheduler.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "lambda:InvokeFunction", Resource = aws_lambda_function.schedule.arn }]
  })
}

resource "aws_scheduler_schedule" "nightly_stop" {
  name                         = "us-staffing-dev-nightly-stop"
  schedule_expression          = "cron(0 20 * * ? *)"
  schedule_expression_timezone = "Asia/Kolkata"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_lambda_function.schedule.arn
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({ action = "stop" })
  }
}
