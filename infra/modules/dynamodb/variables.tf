variable "name_prefix" {
  type        = string
  description = "Prefijo para el nombre de la tabla (ej. userreg-dev)"
}

variable "environment" {
  type        = string
  description = "Nombre del ambiente (dev, staging, prod)"
}
