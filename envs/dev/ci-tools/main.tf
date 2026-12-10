# ----------------------------------------------------------------------------
# main.tf (dev / ci-tools)
#
# WHY:     the app pipelines' SonarQube job needs a SonarQube server, and a
#          runner inside our network that can reach it.
# WHAT:    the SonarQube machine (t3.medium) and the GitHub runner machine
#          (t3.small), both private, in dev app subnet A. Plus the role the app
#          pipelines use to start them before the SonarQube job and stop them
#          after, so they cost money only for a few minutes per run.
# CREATES: see modules/ci-tools.
#
# Nothing is typed in by hand: the VPC and subnet come from the network stack.
# Versions are pinned, and every download is checked against its published
# checksum or image digest.
# ----------------------------------------------------------------------------

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "us-staffing-tfstate-061624868468-ap-south-1"
    key    = "dev/network/terraform.tfstate"
    region = "ap-south-1"
  }
}

module "ci_tools" {
  source = "../../../modules/ci-tools"

  name      = "us-staffing-dev-ci"
  vpc_id    = data.terraform_remote_state.network.outputs.vpc_id
  subnet_id = data.terraform_remote_state.network.outputs.app_subnet_ids[0] # private, goes out through the NAT

  # SonarQube needs 4 GB, so t3.medium is the smallest that works.
  # The runner is small on purpose; 4 GB of swap covers the big code scan.
  sonarqube_instance_type = "t3.medium"
  runner_instance_type    = "t3.small"
  runner_swap_gb          = 4

  # Pinned versions (checked 2026-12-10).
  sonarqube_image = "sonarqube:26.12.0.136340-community@sha256:94ee8e7807f7eabc591eb00000a71d6d4e13327e631a3af0cd9b8abe2d3d6be6"
  postgres_image  = "postgres:17-alpine@sha256:cc4e2396139bef278ab10859a6c70354cdf388d845381a01ca0aadce12f104c0"
  compose_version = "v5.8.1"
  compose_sha256  = "cf2713394ca63900da5d00e0be12045634cea93a504e1ab2f2ae24eed7f2d359"
  runner_version  = "2.339.0"
  runner_sha256   = "f0838d46be1acab720e7d01fdb60ff7b3b5b6c763c3de9d045aadfcbbb4a1599"

  # Only the UI and API pipelines, on develop, may start and stop the machines.
  # The subjects use the org's and repos' numeric IDs, like the app push role.
  github_oidc_provider_arn = "arn:aws:iam::061624868468:oidc-provider/token.actions.githubusercontent.com"
  start_stop_subjects = [
    "repo:project-cards@306973792/us-staffing-multitenant-ui@1469725201:ref:refs/heads/develop",
    "repo:project-cards@306973792/us-staffing-multitenant-api@1469725149:ref:refs/heads/develop",
  ]

  tags = {
    project = "us-staffing"
    owner   = "pavan"
  }
}
