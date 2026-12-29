variable "environment" {
  description = "Target environment identifier"
  type        = string
  default     = "lab"
}

variable "s3_endpoint" {
  description = "S3-compatible endpoint URL (MinIO on linux01 or LocalStack)"
  type        = string
  default     = "http://192.168.0.51:9000"
}

variable "immutable_bucket_name" {
  description = "WORM-enabled S3 bucket name for K8S01 Velero backups"
  type        = string
  default     = "k8s01-immutable-backups"
}

variable "worm_retention_days" {
  description = "Compliance retention period in days for Velero snapshots"
  type        = number
  default     = 30
}
