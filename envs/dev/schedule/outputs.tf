output "function_name" {
  description = "Invoke by hand: aws lambda invoke --function-name <name> --payload '{\"action\":\"start\"}'"
  value       = aws_lambda_function.schedule.function_name
}
