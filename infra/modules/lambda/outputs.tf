output "function_name" {
  description = "Nombre de la función Lambda"
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "ARN de la función Lambda"
  value       = aws_lambda_function.this.arn
}

output "invoke_arn" {
  description = "Invoke ARN de la función Lambda (usado por API Gateway)"
  value       = aws_lambda_function.this.invoke_arn
}

output "role_arn" {
  description = "ARN del rol IAM de la función Lambda"
  value       = local.role_arn
}

output "log_group_name" {
  description = "Nombre del CloudWatch Log Group de la Lambda"
  value       = aws_cloudwatch_log_group.this.name
}
