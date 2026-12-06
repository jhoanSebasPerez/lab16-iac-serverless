variable "name_prefix" {
  type        = string
  description = "Prefijo para el nombre de la cola SQS"
}

variable "sns_topic_arn" {
  type        = string
  description = "ARN del topic SNS FIFO que publicará en esta cola"
}

variable "visibility_timeout_seconds" {
  type        = number
  default     = 60
  description = "Debe ser >= al timeout de la Lambda consumer para evitar reprocesamiento"
}
