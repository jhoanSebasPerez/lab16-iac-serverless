# ─── DynamoDB — tabla de usuarios ────────────────────────────────────────────
# PK: USER#{email}   (hash key, tipo S)
# SK: {dateBirth}    (range key, tipo S, formato dd-mm-YYYY)
# Atributos extra (email, firstName, lastName, createdAt) son schemaless en DynamoDB:
# se persisten desde la Lambda sin necesidad de declararlos aquí.

resource "aws_dynamodb_table" "this" {
  name         = "${var.name_prefix}-users"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "PK"
  range_key    = "SK"

  attribute {
    name = "PK"
    type = "S"
  }

  attribute {
    name = "SK"
    type = "S"
  }

  # Cifrado en reposo (SSE con clave gestionada por AWS)
  server_side_encryption {
    enabled = true
  }

  # Backups automáticos (Point-In-Time Recovery)
  point_in_time_recovery {
    enabled = true
  }

  # Protección contra borrado accidental en producción
  deletion_protection_enabled = var.environment == "prod"
}
