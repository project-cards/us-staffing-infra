# ----------------------------------------------------------------------------
# variables.tf (module: bastion)
# ----------------------------------------------------------------------------

variable "name" {
  description = "Prefix for the names, e.g. us-staffing-dev."
  type        = string
}

variable "vpc_id" {
  description = "The VPC the bastion lives in."
  type        = string
}

variable "subnet_id" {
  description = "A private app subnet. The bastion gets no public address."
  type        = string
}

variable "instance_type" {
  description = "The instance size. A small one is enough for a tunnel."
  type        = string
  default     = "t3.micro"
}
