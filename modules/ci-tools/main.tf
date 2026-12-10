# ----------------------------------------------------------------------------
# main.tf (module: ci-tools)
#
# WHY:     the pipeline's SonarQube job needs a SonarQube server, and a runner
#          inside our network to reach it. GitHub's own machines can't reach a
#          private server.
# WHAT:    two private machines in one private subnet:
#            SonarQube machine -> Docker runs SonarQube and its PostgreSQL database
#            runner machine    -> the GitHub runner that runs the SonarQube job
# CREATES: two security groups, two machine roles (SSM access only), and the
#          two EC2 machines. The pipelines' start/stop role is in start-stop.tf.
#
# Neither machine has a public address, and no port is open to the internet.
# People get in through SSM (no SSH keys). Only the runner can reach SonarQube,
# on port 9000.
#
# Simple picture: a back office with no street door. Staff come in through the
# staff tunnel (SSM), and only the messenger (the runner) may knock on the
# SonarQube office.
# ----------------------------------------------------------------------------

# Amazon Linux 2023, the latest image, read from AWS's public parameter.
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# ---------------------------------------------------------------------------
# Security groups (the guards)
# ---------------------------------------------------------------------------

resource "aws_security_group" "sonarqube" {
  name        = "${var.name}-sonarqube"
  description = "SonarQube: port 9000 from the runner only. Nothing from the internet."
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.name}-sonarqube" })
}

resource "aws_security_group" "runner" {
  name        = "${var.name}-runner"
  description = "GitHub runner: nothing comes in. It only connects out."
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.name}-runner" })
}

resource "aws_vpc_security_group_ingress_rule" "sonarqube_from_runner" {
  security_group_id            = aws_security_group.sonarqube.id
  referenced_security_group_id = aws_security_group.runner.id
  from_port                    = 9000
  to_port                      = 9000
  ip_protocol                  = "tcp"
  description                  = "SonarQube, from the runner only"
}

# Both machines may connect out, through the NAT gateway: for software updates,
# Docker images, GitHub, and SSM. Nothing can connect in from outside.
resource "aws_vpc_security_group_egress_rule" "sonarqube_out" {
  security_group_id = aws_security_group.sonarqube.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "Out through the NAT gateway"
}

resource "aws_vpc_security_group_egress_rule" "runner_out" {
  security_group_id = aws_security_group.runner.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "Out through the NAT gateway"
}

# ---------------------------------------------------------------------------
# Machine roles: SSM access only
# Anything running on a machine can use its role, including the jobs the runner
# runs. So both roles stay tiny: just enough for you to open an SSM session or
# tunnel. No access to ECR, S3, the cluster, or anything else.
# ---------------------------------------------------------------------------

data "aws_iam_policy_document" "ec2_trust" {
  statement {
    sid     = "Ec2MachinesOnly"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "machine" {
  for_each = toset(["sonarqube", "runner"])

  name               = "${var.name}-${each.key}"
  description        = "The ${each.key} machine. SSM access only, nothing else."
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "ssm" {
  for_each = aws_iam_role.machine

  role       = each.value.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "machine" {
  for_each = aws_iam_role.machine

  name = each.value.name
  role = each.value.name
  tags = var.tags
}

# ---------------------------------------------------------------------------
# The SonarQube machine
# ---------------------------------------------------------------------------

resource "aws_instance" "sonarqube" {
  ami                         = data.aws_ssm_parameter.al2023.insecure_value
  instance_type               = var.sonarqube_instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.sonarqube.id]
  iam_instance_profile        = aws_iam_instance_profile.machine["sonarqube"].name
  associate_public_ip_address = false

  # Runs once, on the first start: Docker, then SonarQube and its database.
  user_data = templatefile("${path.module}/sonarqube-user-data.sh.tftpl", {
    compose_version = var.compose_version
    compose_sha256  = var.compose_sha256
    sonarqube_image = var.sonarqube_image
    postgres_image  = var.postgres_image
  })
  # A changed script only runs on a new machine, so a change rebuilds it.
  # Note: SonarQube's data is on this machine, so a rebuild starts SonarQube fresh.
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required" # only the safer IMDSv2
    http_put_response_hop_limit = 1          # containers can't reach the machine's role
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
    tags        = merge(var.tags, { Name = "${var.name}-sonarqube" })
  }

  tags = merge(var.tags, { Name = "${var.name}-sonarqube" })

  lifecycle {
    # A newer Amazon Linux image must not rebuild the machine on every plan.
    ignore_changes = [ami]
  }
}

# ---------------------------------------------------------------------------
# The runner machine
# ---------------------------------------------------------------------------

resource "aws_instance" "runner" {
  ami                         = data.aws_ssm_parameter.al2023.insecure_value
  instance_type               = var.runner_instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.runner.id]
  iam_instance_profile        = aws_iam_instance_profile.machine["runner"].name
  associate_public_ip_address = false

  # Runs once, on the first start: swap, tools, a runner user, the runner program.
  # Registering the runner with GitHub is a manual step (it needs a one-time code).
  user_data = templatefile("${path.module}/runner-user-data.sh.tftpl", {
    swap_gb        = var.runner_swap_gb
    runner_version = var.runner_version
    runner_sha256  = var.runner_sha256
  })
  # A rebuilt runner has to be registered again.
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
    tags        = merge(var.tags, { Name = "${var.name}-runner" })
  }

  tags = merge(var.tags, { Name = "${var.name}-runner" })

  lifecycle {
    ignore_changes = [ami]
  }
}
