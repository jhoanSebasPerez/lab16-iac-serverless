locals {
  name_prefix = "${var.project}-${var.environment}"
  # Rutas absolutas a los directorios de código fuente de cada Lambda
  src_validation = "${path.module}/src/validation"
  src_consumer   = "${path.module}/src/consumer"
}

# ─── 1. DynamoDB ──────────────────────────────────────────────────────────────

module "dynamodb" {
  source = "./modules/dynamodb"

  name_prefix = local.name_prefix
  environment = var.environment
}

# ─── 2. SNS FIFO Topic ────────────────────────────────────────────────────────

module "sns_fifo" {
  source = "./modules/sns_fifo"

  name_prefix = local.name_prefix
}

# ─── 3. SQS FIFO Queue + suscripción SNS → SQS ───────────────────────────────
# visibility_timeout = lambda_timeout + margen de seguridad (30 s)

module "sqs_fifo" {
  source = "./modules/sqs_fifo"

  name_prefix                = local.name_prefix
  sns_topic_arn              = module.sns_fifo.topic_arn
  visibility_timeout_seconds = var.lambda_timeout + 30
}

# ─── 4. Lambda de validación ──────────────────────────────────────────────────
# Permisos mínimos: PutItem en DynamoDB + Publish en SNS

module "lambda_validation" {
  source = "./modules/lambda"

  name_prefix       = local.name_prefix
  function_name     = "validation"
  source_dir        = local.src_validation
  existing_role_arn = var.lambda_role_arn
  timeout           = var.lambda_timeout
  memory_size       = var.lambda_memory_size

  log_retention_days = var.log_retention_days

  environment_variables = {
    TABLE_NAME    = module.dynamodb.table_name
    SNS_TOPIC_ARN = module.sns_fifo.topic_arn
  }

  policy_statements = [
    {
      sid       = "AllowDynamoDBPutItem"
      effect    = "Allow"
      actions   = ["dynamodb:PutItem"]
      resources = [module.dynamodb.table_arn]
    },
    {
      sid       = "AllowSNSPublish"
      effect    = "Allow"
      actions   = ["sns:Publish"]
      resources = [module.sns_fifo.topic_arn]
    },
  ]
}

# ─── 5. API Gateway → Lambda de validación ───────────────────────────────────

module "api_gateway" {
  source = "./modules/api_gateway"

  name_prefix          = local.name_prefix
  environment          = var.environment
  lambda_invoke_arn    = module.lambda_validation.invoke_arn
  lambda_function_name = module.lambda_validation.function_name
}

# ─── 6. Lambda consumer (trigger SQS) ────────────────────────────────────────
# Permisos mínimos: ReceiveMessage/DeleteMessage/GetQueueAttributes en la cola SQS

module "lambda_consumer" {
  source = "./modules/lambda"

  name_prefix       = local.name_prefix
  function_name     = "consumer"
  source_dir        = local.src_consumer
  existing_role_arn = var.lambda_role_arn
  timeout           = var.lambda_timeout
  memory_size       = var.lambda_memory_size

  log_retention_days = var.log_retention_days

  enable_event_source     = true
  event_source_arn        = module.sqs_fifo.queue_arn
  event_source_batch_size = var.sqs_batch_size

  policy_statements = [
    {
      sid    = "AllowSQSConsume"
      effect = "Allow"
      actions = [
        "sqs:ReceiveMessage",
        "sqs:DeleteMessage",
        "sqs:GetQueueAttributes",
      ]
      resources = [module.sqs_fifo.queue_arn]
    },
  ]
}
