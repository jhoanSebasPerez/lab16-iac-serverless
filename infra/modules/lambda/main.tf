locals {
  full_name = "${var.name_prefix}-${var.function_name}"
  # Cuando se proporciona un rol existente se omite la creación de recursos IAM
  create_iam = var.existing_role_arn == null
  role_arn   = local.create_iam ? aws_iam_role.this[0].arn : var.existing_role_arn
}

# ─── Empaquetado del código fuente → ZIP ──────────────────────────────────────
# source_code_hash garantiza que Terraform redeploya la Lambda cuando el código cambia.

data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = var.source_dir
  output_path = "${path.module}/builds/${var.function_name}.zip"
}

# ─── CloudWatch Log Group (con retención) ─────────────────────────────────────
# Se crea antes de la función para que Terraform lo gestione (no AWS automáticamente).

resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${local.full_name}"
  retention_in_days = var.log_retention_days
}

# ─── IAM Role (solo si no se usa un rol existente) ───────────────────────────

data "aws_iam_policy_document" "assume_role" {
  count = local.create_iam ? 1 : 0

  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "this" {
  count              = local.create_iam ? 1 : 0
  name               = "${local.full_name}-role"
  assume_role_policy = data.aws_iam_policy_document.assume_role[0].json
}

data "aws_iam_policy_document" "base_logs" {
  count = local.create_iam ? 1 : 0

  statement {
    sid    = "AllowCloudWatchLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.this.arn}:*"]
  }
}

data "aws_iam_policy_document" "additional" {
  count = local.create_iam ? 1 : 0

  dynamic "statement" {
    for_each = var.policy_statements
    content {
      sid       = statement.value.sid
      effect    = statement.value.effect
      actions   = statement.value.actions
      resources = statement.value.resources
    }
  }
}

data "aws_iam_policy_document" "combined" {
  count = local.create_iam ? 1 : 0

  source_policy_documents = concat(
    [data.aws_iam_policy_document.base_logs[0].json],
    length(var.policy_statements) > 0 ? [data.aws_iam_policy_document.additional[0].json] : [],
  )
}

resource "aws_iam_role_policy" "this" {
  count  = local.create_iam ? 1 : 0
  name   = "${local.full_name}-policy"
  role   = aws_iam_role.this[0].id
  policy = data.aws_iam_policy_document.combined[0].json
}

resource "aws_iam_role_policy_attachment" "xray" {
  count      = local.create_iam ? 1 : 0
  role       = aws_iam_role.this[0].name
  policy_arn = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
}

# ─── Lambda Function ──────────────────────────────────────────────────────────

resource "aws_lambda_function" "this" {
  function_name    = local.full_name
  role             = local.role_arn
  handler          = var.handler
  runtime          = var.runtime
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  timeout          = var.timeout
  memory_size      = var.memory_size

  tracing_config {
    mode = var.tracing_mode
  }

  dynamic "environment" {
    for_each = length(var.environment_variables) > 0 ? [1] : []
    content {
      variables = var.environment_variables
    }
  }

  depends_on = [aws_cloudwatch_log_group.this]
}

# ─── Event Source Mapping SQS (opcional) ─────────────────────────────────────
# Se activa únicamente cuando se pasa var.event_source_arn.
# function_response_types = ReportBatchItemFailures habilita partial batch response:
# la Lambda devuelve {batchItemFailures: [...]} y solo esos mensajes se reintentan.

resource "aws_lambda_event_source_mapping" "sqs" {
  count = var.enable_event_source ? 1 : 0

  event_source_arn = var.event_source_arn
  function_name    = aws_lambda_function.this.arn
  batch_size       = var.event_source_batch_size

  function_response_types = ["ReportBatchItemFailures"]
}
