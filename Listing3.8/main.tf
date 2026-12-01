# Listing 3.8: AWSLAB07/main.tf
# ==============================================================================
# LAB 07: Amazon S3 – Security, Versioning i Lifecycle Rules
# ==============================================================================

# 1. GENEROWANIE UNIKALNEJ NAZWY BUCKETU
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# 2. GŁÓWNY ZASÓB AMAZON S3 BUCKET
resource "aws_s3_bucket" "secure_bucket" {
  bucket        = "md-s3-lab07-tf-${random_id.bucket_suffix.hex}"
  force_destroy = true # Automatyczne czyszczenie zawartości przy destrucji!

  tags = {
    Name        = "md-s3-lab07-tf"
    Environment = "Lab"
  }
}

# 3. WŁĄCZENIE WERSJONOWANIA OBIEKTÓW
resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.secure_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# 4. BLOKADA DOSTĘPU PUBLICZNEGO (BLOCK PUBLIC ACCESS)
resource "aws_s3_bucket_public_access_block" "public_access" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 5. DOMYŚLNE SZYFROWANIE PO STRONIE SERWERA (SSE-S3)
resource "aws_s3_bucket_server_side_encryption_configuration" "encryption" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# 6. REGUŁY CYKLU ŻYCIA (LIFECYCLE RULES)
resource "aws_s3_bucket_lifecycle_configuration" "lifecycle" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    id     = "archiver-and-cleanup"
    status = "Enabled"

    filter {}

    # Przeniesienie do S3 Glacier po 30 dniach
    transition {
      days          = 30
      storage_class = "GLACIER"
    }

    # Usunięcie obiektu po 365 dniach
    expiration {
      days = 365
    }
  }
}

# 7. OUTPUTS
output "s3_bucket_name" {
  value       = aws_s3_bucket.secure_bucket.id
  description = "Unikalna nazwa utworzonego bucketu S3"
}

output "s3_bucket_arn" {
  value       = aws_s3_bucket.secure_bucket.arn
  description = "ARN bucketu Amazon S3"
}