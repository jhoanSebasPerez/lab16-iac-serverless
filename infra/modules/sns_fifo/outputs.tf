output "topic_arn" {
  description = "ARN del topic SNS FIFO"
  value       = aws_sns_topic.this.arn
}

output "topic_name" {
  description = "Nombre del topic SNS FIFO"
  value       = aws_sns_topic.this.name
}
