provider "aws" {
  region                      = "us-east-1"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    s3 = var.s3_endpoint
  }
}

resource "aws_s3_bucket" "velero_immutable" {
  bucket              = var.immutable_bucket_name
  object_lock_enabled = true

  tags = {
    Project     = "Linux-Lab"
    Module      = "Plus-09"
    Environment = var.environment
    Compliance  = "WORM-Immutable"
  }
}

resource "aws_s3_bucket_versioning" "velero_versioning" {
  bucket = aws_s3_bucket.velero_immutable.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "velero_sse" {
  bucket = aws_s3_bucket.velero_immutable.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "velero_pab" {
  bucket                  = aws_s3_bucket.velero_immutable.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_object_lock_configuration" "velero_worm" {
  bucket = aws_s3_bucket.velero_immutable.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = var.worm_retention_days
    }
  }

  depends_on = [aws_s3_bucket_versioning.velero_versioning]
}
