output "queue_url" {
  description = "URL de la cola SQS FIFO"
  value       = aws_sqs_queue.this.id
}

output "queue_arn" {
  description = "ARN de la cola SQS FIFO (usado en políticas IAM y event source mapping)"
  value       = aws_sqs_queue.this.arn
}

output "queue_name" {
  description = "Nombre de la cola SQS FIFO"
  value       = aws_sqs_queue.this.name
}
