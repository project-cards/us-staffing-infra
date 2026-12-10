# ----------------------------------------------------------------------------
# outputs.tf (module: ci-tools)
# ----------------------------------------------------------------------------

output "sonarqube_instance_id" {
  description = "ID of the SonarQube machine."
  value       = aws_instance.sonarqube.id
}

output "runner_instance_id" {
  description = "ID of the runner machine."
  value       = aws_instance.runner.id
}

output "sonar_host_url" {
  description = "SonarQube's address inside the network. Store it as the UI repo variable SONAR_HOST_URL. A private address stays the same when the machine is stopped and started."
  value       = "http://${aws_instance.sonarqube.private_ip}:9000"
}

output "start_stop_role_arn" {
  description = "Store it as the UI repo variable AWS_ROLE_ARN_CI_START_STOP."
  value       = aws_iam_role.start_stop.arn
}

output "sonarqube_tunnel_command" {
  description = "Opens SonarQube on your laptop at http://localhost:9001 (port 9000 stays free for a local SonarQube). Add your --profile."
  value       = "aws ssm start-session --region ap-south-1 --target ${aws_instance.sonarqube.id} --document-name AWS-StartPortForwardingSession --parameters '{\"portNumber\":[\"9000\"],\"localPortNumber\":[\"9001\"]}'"
}

output "runner_session_command" {
  description = "Opens a terminal on the runner machine, to register the runner. Add your --profile."
  value       = "aws ssm start-session --region ap-south-1 --target ${aws_instance.runner.id}"
}
