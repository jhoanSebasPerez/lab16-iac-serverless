output "invoke_url" {
  description = "URL de invocación del endpoint POST /register (incluye el path)"
  value       = "${aws_api_gateway_stage.this.invoke_url}/register"
}

output "rest_api_id" {
  description = "ID de la REST API"
  value       = aws_api_gateway_rest_api.this.id
}

output "execution_arn" {
  description = "Execution ARN de la REST API (usado para scoping de permisos Lambda)"
  value       = aws_api_gateway_rest_api.this.execution_arn
}

output "stage_name" {
  description = "Nombre del stage desplegado"
  value       = aws_api_gateway_stage.this.stage_name
}
