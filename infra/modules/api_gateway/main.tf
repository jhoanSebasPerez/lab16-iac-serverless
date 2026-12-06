# ─── REST API ────────────────────────────────────────────────────────────────

resource "aws_api_gateway_rest_api" "this" {
  name        = "${var.name_prefix}-api"
  description = "API de registro de usuarios — lab16"

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

# ─── Recurso: /register ───────────────────────────────────────────────────────

resource "aws_api_gateway_resource" "register" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "register"
}

# ─── Método: POST /register ───────────────────────────────────────────────────

resource "aws_api_gateway_method" "post" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  resource_id   = aws_api_gateway_resource.register.id
  http_method   = "POST"
  authorization = "NONE" # El diagrama no define authorizer
}

# ─── Integración: AWS_PROXY → Lambda ─────────────────────────────────────────
# AWS_PROXY pasa el evento completo a la Lambda (método, path, headers, body).
# La Lambda devuelve la respuesta HTTP completa.

resource "aws_api_gateway_integration" "lambda" {
  rest_api_id             = aws_api_gateway_rest_api.this.id
  resource_id             = aws_api_gateway_resource.register.id
  http_method             = aws_api_gateway_method.post.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = var.lambda_invoke_arn
}

# ─── Permiso: API Gateway puede invocar la Lambda ────────────────────────────
# source_arn restringido a POST /register para evitar over-permissioning.

resource "aws_lambda_permission" "apigw" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/*/POST/register"
}

# ─── Deployment ───────────────────────────────────────────────────────────────
# El trigger `redeploy` fuerza un nuevo deployment cuando cambia algún recurso de la API.
# create_before_destroy garantiza zero-downtime en actualizaciones.

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  triggers = {
    redeploy = sha1(jsonencode([
      aws_api_gateway_resource.register.id,
      aws_api_gateway_method.post.id,
      aws_api_gateway_integration.lambda.id,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [aws_api_gateway_integration.lambda]
}

# ─── Stage ────────────────────────────────────────────────────────────────────

resource "aws_api_gateway_stage" "this" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  deployment_id = aws_api_gateway_deployment.this.id
  stage_name    = var.environment

  # Observabilidad: X-Ray tracing
  xray_tracing_enabled = true
}
