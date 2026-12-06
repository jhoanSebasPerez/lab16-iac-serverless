# ─── SQS FIFO Queue ───────────────────────────────────────────────────────────

resource "aws_sqs_queue" "this" {
  name                        = "${var.name_prefix}-registration.fifo"
  fifo_queue                  = true
  content_based_deduplication = true

  # SSE gestionado por SQS (sqs_managed_sse_enabled)
  sqs_managed_sse_enabled = true

  # El visibility timeout debe ser >= al timeout configurado en la Lambda consumer
  visibility_timeout_seconds = var.visibility_timeout_seconds
}

# ─── Suscripción SNS → SQS ────────────────────────────────────────────────────
# raw_message_delivery = false: el consumer recibe el sobre SNS con el campo "Message"
# (replicando el comportamiento de lab13 donde se hace json.loads(body["Message"]))

resource "aws_sns_topic_subscription" "this" {
  topic_arn            = var.sns_topic_arn
  protocol             = "sqs"
  endpoint             = aws_sqs_queue.this.arn
  raw_message_delivery = false
}

# ─── Política de acceso a la cola (least privilege) ──────────────────────────
# Solo el topic SNS especificado puede enviar mensajes (condición aws:SourceArn).

data "aws_iam_policy_document" "sqs_policy" {
  statement {
    sid    = "AllowSNSToSendMessage"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["sns.amazonaws.com"]
    }

    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.this.arn]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [var.sns_topic_arn]
    }
  }
}

resource "aws_sqs_queue_policy" "this" {
  queue_url = aws_sqs_queue.this.id
  policy    = data.aws_iam_policy_document.sqs_policy.json
}
