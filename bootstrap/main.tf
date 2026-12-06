provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = var.project
      Environment = "bootstrap"
      ManagedBy   = "terraform"
    }
  }
}

# Sufijo aleatorio para garantizar unicidad global del bucket
resource "random_id" "suffix" {
  byte_length = 4
}

locals {
  bucket_name = "${var.project}-tfstate-${random_id.suffix.hex}"
}

# ─── S3 Bucket para almacenar el tfstate ─────────────────────────────────────

resource "aws_s3_bucket" "tfstate" {
  bucket        = local.bucket_name
  force_destroy = false # protección: no destruir si tiene objetos

  lifecycle {
    prevent_destroy = false # permitir destroy en labs
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    id     = "expire-old-versions"
    status = "Enabled"

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

variable "region" {
  type        = string
  default     = "eu-west-1"
  description = "AWS region"
}

variable "project" {
  type        = string
  default     = "lab16-iac"
  description = "Prefijo del proyecto"
}
