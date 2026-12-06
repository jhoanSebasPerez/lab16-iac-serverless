# ─── API Gateway ──────────────────────────────────────────────────────────────

output "invoke_url" {
  description = "URL completa del endpoint POST /register (API Gateway)"
  value       = module.api_gateway.invoke_url
}

output "api_gateway_id" {
  description = "ID de la REST API"
  value       = module.api_gateway.rest_api_id
}

output "api_stage" {
  description = "Stage desplegado en API Gateway"
  value       = module.api_gateway.stage_name
}

# ─── Lambda ───────────────────────────────────────────────────────────────────

output "validation_lambda_name" {
  description = "Nombre de la Lambda de validación"
  value       = module.lambda_validation.function_name
}

output "consumer_lambda_name" {
  description = "Nombre de la Lambda consumer"
  value       = module.lambda_consumer.function_name
}

output "validation_log_group" {
  description = "CloudWatch Log Group de la Lambda de validación"
  value       = module.lambda_validation.log_group_name
}

output "consumer_log_group" {
  description = "CloudWatch Log Group de la Lambda consumer"
  value       = module.lambda_consumer.log_group_name
}

# ─── DynamoDB ─────────────────────────────────────────────────────────────────

output "dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB de usuarios"
  value       = module.dynamodb.table_name
}

output "dynamodb_table_arn" {
  description = "ARN de la tabla DynamoDB"
  value       = module.dynamodb.table_arn
}

# ─── Mensajería ───────────────────────────────────────────────────────────────

output "sns_topic_arn" {
  description = "ARN del topic SNS FIFO"
  value       = module.sns_fifo.topic_arn
}

output "sqs_queue_url" {
  description = "URL de la cola SQS FIFO"
  value       = module.sqs_fifo.queue_url
}

output "sqs_queue_arn" {
  description = "ARN de la cola SQS FIFO"
  value       = module.sqs_fifo.queue_arn
}
