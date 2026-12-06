terraform {
  required_version = ">= 1.9.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }

  backend "s3" {
    bucket  = "REPLACE_WITH_BOOTSTRAP_BUCKET"
    key     = "lab16/infra/terraform.tfstate"
    region  = "eu-west-1"
    encrypt = true
  }
}
