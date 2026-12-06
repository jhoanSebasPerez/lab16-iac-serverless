variable "name_prefix" {
  type        = string
  description = "Prefijo del proyecto (ej. userreg-dev)"
}

variable "function_name" {
  type        = string
  description = "Nombre corto de la función Lambda (ej. validation, consumer)"
}

variable "source_dir" {
  type        = string
  description = "Ruta absoluta al directorio con el código fuente de la Lambda"
}

variable "handler" {
  type        = string
  default     = "handler.lambda_handler"
  description = "Handler de la Lambda en formato archivo.función"
}

variable "runtime" {
  type        = string
  default     = "python3.12"
  description = "Runtime de la Lambda"
}

variable "timeout" {
  type        = number
  default     = 30
  description = "Timeout de la Lambda en segundos"
}

variable "memory_size" {
  type        = number
  default     = 128
  description = "Memoria asignada a la Lambda en MB"
}

variable "environment_variables" {
  type        = map(string)
  default     = {}
  description = "Variables de entorno inyectadas en la Lambda"
}

variable "policy_statements" {
  type = list(object({
    sid       = string
    effect    = string
    actions   = list(string)
    resources = list(string)
  }))
  default     = []
  description = "Statements IAM adicionales de least privilege para esta Lambda"
}

variable "log_retention_days" {
  type        = number
  default     = 14
  description = "Días de retención de logs en CloudWatch"
}

variable "existing_role_arn" {
  type        = string
  default     = null
  description = "ARN de un rol IAM ya existente. Cuando se proporciona, no se crea ningún recurso IAM."
}

# Event source SQS (opcional — solo se configura en la Lambda consumer)
# enable_event_source controla el count del resource; debe ser un valor estático
# conocido en plan time (no puede ser un ARN computado en apply).
variable "enable_event_source" {
  type        = bool
  default     = false
  description = "true = crea el aws_lambda_event_source_mapping para SQS"
}

variable "event_source_arn" {
  type        = string
  default     = null
  description = "ARN de la cola SQS que dispara esta Lambda (requerido si enable_event_source = true)"
}

variable "event_source_batch_size" {
  type        = number
  default     = 10
  description = "Número de mensajes SQS por invocación (batch size)"
}

variable "tracing_mode" {
  type        = string
  default     = "Active"
  description = "Modo de X-Ray tracing (Active | PassThrough)"
}
