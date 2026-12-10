# ----------------------------------------------------------------------------
# variables.tf (module: ci-tools)
#
# The inputs for the two CI machines (SonarQube and the GitHub runner), and for
# the role the app pipelines use to start and stop them.
# ----------------------------------------------------------------------------

variable "name" {
  description = "Name prefix for everything here, for example us-staffing-dev-ci."
  type        = string
}

variable "vpc_id" {
  description = "The VPC both machines live in."
  type        = string
}

variable "subnet_id" {
  description = "One private subnet with a route to the NAT gateway. Both machines go here, so they can reach the internet but the internet can't reach them."
  type        = string
}

variable "sonarqube_instance_type" {
  description = "Size of the SonarQube machine. SonarQube needs at least 4 GB of memory, so t3.medium is the smallest that works."
  type        = string
  default     = "t3.medium"
}

variable "runner_instance_type" {
  description = "Size of the GitHub runner machine."
  type        = string
  default     = "t3.small"
}

variable "runner_swap_gb" {
  description = "Disk space (GB) the runner machine uses as spare memory, so a big code scan doesn't crash a small machine."
  type        = number
  default     = 4
}

variable "sonarqube_image" {
  description = "SonarQube image, pinned by digest (name:tag@sha256:...)."
  type        = string
}

variable "postgres_image" {
  description = "PostgreSQL image for SonarQube's own database, pinned by digest."
  type        = string
}

variable "compose_version" {
  description = "Docker Compose release to install on the SonarQube machine, for example v5.8.1."
  type        = string
}

variable "compose_sha256" {
  description = "Published SHA-256 checksum of docker-compose-linux-x86_64 for that release. The download is refused if it doesn't match."
  type        = string
}

variable "runner_version" {
  description = "GitHub Actions runner release to install, without the v, for example 2.339.0. The runner updates itself after that."
  type        = string
}

variable "runner_sha256" {
  description = "Published SHA-256 checksum of actions-runner-linux-x64 for that release. The download is refused if it doesn't match."
  type        = string
}

variable "github_oidc_provider_arn" {
  description = "ARN of the GitHub login provider in IAM (made by stacks/bootstrap-oidc)."
  type        = string
}

variable "start_stop_subjects" {
  description = "GitHub badge subjects (repo and branch) allowed to start and stop the two machines."
  type        = list(string)

  validation {
    condition     = length(var.start_stop_subjects) > 0
    error_message = "List at least one repo and branch, or nobody could start the machines."
  }
}

variable "tags" {
  description = "Tags for everything in this module."
  type        = map(string)
  default     = {}
}
