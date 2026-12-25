# ----------------------------------------------------------------------------
# main.tf (module: bastion)
#
# WHAT: one small machine inside the VPC, with no public address and no open
#       ports. You reach it through AWS Session Manager, and use it to open a
#       private port to the internal load balancer on your laptop.
# WHY: the dev app sits behind an internal load balancer. Without a machine
#      inside the network, nothing outside can reach it for a browser check.
# CREATES:
#   - an IAM role and instance profile with only the Session Manager permission
#   - a security group with no inbound rules (outbound stays open, so the agent
#     can reach AWS through the NAT)
#   - one instance (Amazon Linux 2023, IMDSv2 required, encrypted disk)
# COST: about $0.30 a day while it runs. Stop it when it is not needed.
# ----------------------------------------------------------------------------

# The current Amazon Linux 2023 image, looked up from the public AWS parameter.
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "bastion" {
  name               = "${var.name}-bastion"
  description        = "Bastion: Session Manager access only. No other AWS permissions."
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.bastion.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "bastion" {
  name = "${var.name}-bastion"
  role = aws_iam_role.bastion.name
}

# No inbound rules at all: nothing can connect in. Session Manager works
# over the outbound connection the agent opens itself.
resource "aws_security_group" "bastion" {
  name        = "${var.name}-bastion"
  description = "Bastion: no inbound. Outbound open for the SSM agent and the internal load balancer."
  vpc_id      = var.vpc_id

  egress {
    description = "Outbound, so the SSM agent reaches AWS and the internal load balancer can be reached"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "bastion" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.bastion.id]
  iam_instance_profile        = aws_iam_instance_profile.bastion.name
  associate_public_ip_address = false

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${var.name}-bastion"
  }

  # A new Amazon Linux image should not replace the bastion by surprise.
  lifecycle {
    ignore_changes = [ami]
  }
}
