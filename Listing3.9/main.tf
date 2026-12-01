# Listing 3.9: AWSLAB08/main.tf
# ==============================================================================
# LAB 08: Statyczna strona WWW – Amazon S3 + CloudFront z OAC
# ==============================================================================

resource "random_id" "suffix" {
  byte_length = 4
}

# 1. PRYWATNY BUCKET S3
resource "aws_s3_bucket" "website_bucket" {
  bucket        = "md-static-site-tf-${random_id.suffix.hex}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "public_access" {
  bucket                  = aws_s3_bucket.website_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 2. WGRANIE PLIKÓW STRONY WWW
resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.website_bucket.id
  key          = "index.html"
  content      = "<h1>Witaj w LAB 08! Strona WWW z buforowaniem CloudFront CDN</h1>"
  content_type = "text/html"
}

resource "aws_s3_object" "error" {
  bucket       = aws_s3_bucket.website_bucket.id
  key          = "error.html"
  content      = "<h1>Błąd! Nie znaleziono strony.</h1>"
  content_type = "text/html"
}

# 3. ORIGIN ACCESS CONTROL (OAC) DLA CLOUDFRONT
resource "aws_cloudfront_origin_access_control" "oac" {
  name                              = "s3-oac-${random_id.suffix.hex}"
  description                       = "OAC dla prywatnego bucketu S3"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# 4. DYSTRYBUCJA CLOUDFRONT
resource "aws_cloudfront_distribution" "cdn" {
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"

  origin {
    domain_name              = aws_s3_bucket.website_bucket.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.oac.id
    origin_id                = "S3Origin"
  }

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "S3Origin"

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 3600
    max_ttl                = 86400
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

# 5. BUCKET POLICY - DOSTĘP TYLKO DLA CLOUDFRONT VIA OAC
resource "aws_s3_bucket_policy" "allow_cloudfront" {
  bucket = aws_s3_bucket.website_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowCloudFrontServicePrincipal"
        Effect    = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.website_bucket.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.cdn.arn
          }
        }
      }
    ]
  })
}

# 6. OUTPUTS
output "cloudfront_url" {
  value       = "https://${aws_cloudfront_distribution.cdn.domain_name}"
  description = "Adres URL Twojej witryny WWW w sieci CloudFront CDN"
}