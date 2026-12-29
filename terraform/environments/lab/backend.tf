terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Backend S3-compatible (MinIO / LocalStack) con bloqueo de estado
  backend "s3" {
    bucket                      = "linux-lab-tfstate"
    key                         = "plus-09/lab/terraform.tfstate"
    region                      = "us-east-1"
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_requesting_account_id  = true
    use_path_style              = true
  }
}
