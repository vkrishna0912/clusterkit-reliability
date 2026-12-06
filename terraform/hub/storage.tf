# Object storage for logs (Loki) and traces (Tempo). Telemetry lives in the
# hub, not in workload clusters, so it survives a cluster being reaped and is
# still there for the postmortem.

locals {
  telemetry_buckets = toset(["loki", "tempo"])
}

resource "aws_s3_bucket" "telemetry" {
  for_each = local.telemetry_buckets

  bucket = "${local.name}-${each.key}-${local.account_id}"

  # Demo project: `terraform destroy` should not get stuck on a non-empty bucket.
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "telemetry" {
  for_each = aws_s3_bucket.telemetry

  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "telemetry" {
  for_each = aws_s3_bucket.telemetry

  bucket = each.value.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "telemetry" {
  for_each = aws_s3_bucket.telemetry

  bucket = each.value.id

  rule {
    id     = "expire-old-telemetry"
    status = "Enabled"
    filter {}

    expiration {
      days = var.telemetry_bucket_expiry_days
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}
