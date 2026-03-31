###############################################################################
# Feature Store Module — Feast Infrastructure (Redis & S3)
# Author: Ramchandra Chintala
# Description: Provisions ElastiCache (Online Store) and S3 (Offline Store)
#              for the Feast Feature Store and MLflow Artifacts
###############################################################################

# ─── S3 Offline Store & Registry ─────────────────────────────────────────────

resource "aws_s3_bucket" "offline_store" {
  bucket = "${var.project_name}-${var.environment}-feast-offline-${var.account_id}"

  tags = merge(var.tags, {
    Name      = "FeastOfflineStore"
    Component = "mlops"
  })
}

resource "aws_s3_bucket_versioning" "offline_store" {
  bucket = aws_s3_bucket.offline_store.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "offline_store" {
  bucket = aws_s3_bucket.offline_store.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "offline_store" {
  bucket                  = aws_s3_bucket.offline_store.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "offline_store" {
  bucket = aws_s3_bucket.offline_store.id
  rule {
    id     = "archive-old-features"
    status = "Enabled"
    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }
    transition {
      days          = 365
      storage_class = "GLACIER"
    }
  }
}

# ─── Redis Online Store ──────────────────────────────────────────────────────

resource "aws_elasticache_subnet_group" "feast" {
  name       = "${var.project_name}-${var.environment}-feast"
  subnet_ids = var.data_subnet_ids
  tags       = var.tags
}

resource "aws_elasticache_replication_group" "feast_online" {
  replication_group_id          = "${var.project_name}-feast-${var.environment}"
  description                   = "Feast Online Feature Store (Low Latency Reads)"
  engine                        = "redis"
  engine_version               = "7.0"
  node_type                     = var.redis_node_type
  port                          = 6379
  
  num_node_groups               = 2
  replicas_per_node_group       = 1
  
  automatic_failover_enabled    = true
  multi_az_enabled              = true
  subnet_group_name             = aws_elasticache_subnet_group.feast.name
  security_group_ids            = [var.feature_store_sg_id]

  at_rest_encryption_enabled    = true
  kms_key_id                    = var.kms_key_arn
  transit_encryption_enabled    = true
  auth_token                    = var.redis_auth_token

  parameter_group_name          = aws_elasticache_parameter_group.feast.name
  
  # Snapshot configuration
  snapshot_retention_limit      = var.environment == "prod" ? 7 : 1
  snapshot_window               = "04:00-06:00"

  tags = merge(var.tags, {
    Name      = "FeastOnlineStore"
    Component = "mlops"
  })
}

resource "aws_elasticache_parameter_group" "feast" {
  name   = "${var.project_name}-${var.environment}-feast-params"
  family = "redis7"

  parameter {
    name  = "maxmemory-policy"
    value = "allkeys-lru"
  }
}

# ─── Secrets Manager for Feast Credentials ────────────────────────────────────

resource "aws_secretsmanager_secret" "feast_credentials" {
  name        = "${var.project_name}/${var.environment}/feast-credentials"
  description = "Connection string & auth for Feast Online/Offline stores"
  kms_key_id  = var.kms_key_arn

  tags = var.tags
}

resource "aws_secretsmanager_secret_version" "feast_creds_value" {
  secret_id = aws_secretsmanager_secret.feast_credentials.id
  secret_string = jsonencode({
    redis_host   = aws_elasticache_replication_group.feast_online.primary_endpoint_address
    redis_port   = aws_elasticache_replication_group.feast_online.port
    redis_pass   = var.redis_auth_token
    s3_bucket    = aws_s3_bucket.offline_store.bucket
    s3_region    = var.aws_region
  })
}
