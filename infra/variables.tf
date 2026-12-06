variable "region" {
  type        = string
  description = "AWS region donde se despliega la infraestructura"
  default     = "eu-west-1"
}

variable "project" {
  type        = string
  description = "Nombre corto del proyecto (usado como prefijo en todos los recursos)"
  default     = "lab16-iac"

  validation {
    condition     = length(var.project) >= 3 && length(var.project) <= 12
    error_message = "El nombre del proyecto debe tener entre 3 y 12 caracteres."
  }
}

variable "environment" {
  type        = string
  description = "Nombre del ambiente de despliegue"
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "El ambiente debe ser dev, staging o prod."
  }
}

variable "lambda_timeout" {
  type        = number
  description = "Timeout en segundos para las funciones Lambda"
  default     = 30
}

variable "lambda_memory_size" {
  type        = number
  description = "Memoria en MB asignada a las funciones Lambda"
  default     = 128
}

variable "log_retention_days" {
  type        = number
  description = "Días de retención de logs en CloudWatch Logs"
  default     = 14
}

variable "sqs_batch_size" {
  type        = number
  description = "Número de mensajes SQS procesados por invocación de la Lambda consumer"
  default     = 10
}

variable "lambda_role_arn" {
  type        = string
  description = "ARN del rol IAM existente que asumirán las funciones Lambda (requerido en entornos con permisos IAM restringidos)"
  default     = null
}
