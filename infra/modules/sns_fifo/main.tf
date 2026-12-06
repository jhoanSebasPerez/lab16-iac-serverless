# ─── SNS FIFO Topic ───────────────────────────────────────────────────────────
# Los topics FIFO deben tener el sufijo ".fifo" obligatoriamente.
# content_based_deduplication = false → la Lambda envía MessageDeduplicationId explícito.

resource "aws_sns_topic" "this" {
  name                        = "${var.name_prefix}-registration.fifo"
  fifo_topic                  = true
  content_based_deduplication = false

  # Cifrado en reposo usando la clave AWS gestionada para SNS
  kms_master_key_id = "alias/aws/sns"
}
