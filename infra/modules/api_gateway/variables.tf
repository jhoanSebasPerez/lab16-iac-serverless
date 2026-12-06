variable "name_prefix" {
  type        = string
  description = "Prefijo del proyecto (ej. userreg-dev)"
}

variable "environment" {
  type        = string
  description = "Nombre del stage/ambiente (dev, staging, prod)"
}

variable "lambda_invoke_arn" {
  type        = string
  description = "Invoke ARN de la Lambda de validación (integration URI)"
}

variable "lambda_function_name" {
  type        = string
  description = "Nombre de la función Lambda de validación (para el aws_lambda_permission)"
}
