# ----------------------------------------------------------------------------
# outputs.tf (dev / ci-tools)
#
# Printed after apply. The two "store it as" values go into the UI repo's
# variables. The two commands are for you: open SonarQube, and open a terminal
# on the runner machine to register it.
# ----------------------------------------------------------------------------

output "sonarqube_instance_id" {
  description = "ID of the SonarQube machine."
  value       = module.ci_tools.sonarqube_instance_id
}

output "runner_instance_id" {
  description = "ID of the runner machine."
  value       = module.ci_tools.runner_instance_id
}

output "sonar_host_url" {
  description = "Store it as the UI repo variable SONAR_HOST_URL."
  value       = module.ci_tools.sonar_host_url
}

output "start_stop_role_arn" {
  description = "Store it as the UI repo variable AWS_ROLE_ARN_CI_START_STOP."
  value       = module.ci_tools.start_stop_role_arn
}

output "sonarqube_tunnel_command" {
  description = "Opens SonarQube at http://localhost:9001. Add your --profile."
  value       = module.ci_tools.sonarqube_tunnel_command
}

output "runner_session_command" {
  description = "Opens a terminal on the runner machine. Add your --profile."
  value       = module.ci_tools.runner_session_command
}
