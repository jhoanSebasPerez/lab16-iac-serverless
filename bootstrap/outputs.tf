output "tfstate_bucket" {
  description = "Nombre del bucket S3 que almacena el estado de Terraform"
  value       = aws_s3_bucket.tfstate.bucket
}

output "tfstate_bucket_arn" {
  description = "ARN del bucket S3 de estado"
  value       = aws_s3_bucket.tfstate.arn
}

output "backend_config_snippet" {
  description = "Fragmento listo para pegar en infra/versions.tf → backend \"s3\""
  value       = <<-EOT
    backend "s3" {
      bucket  = "${aws_s3_bucket.tfstate.bucket}"
      key     = "lab16/infra/terraform.tfstate"
      region  = "${var.region}"
      encrypt = true
    }
  EOT
}
