###############################################################################
# MLOps Platform Module — MLflow & Kubeflow Backing Stores
# Author: Ramchandra Chintala
# Description: Provisions S3 for Model Registry artifacts and Aurora Serverless
#              v2 for Kubeflow Pipeline/MLflow metadata tracking.
###############################################################################

# ─── MLflow & Kubeflow Artifact Storage ─────────────────────────────────────

resource "aws_s3_bucket" "mlops_artifacts" {
  bucket = "${var.project_name}-${var.environment}-mlops-artifacts-${var.account_id}"

  tags = merge(var.tags, {
    Name      = "MLOpsArtifacts"
    Component = "mlops"
  })
}

resource "aws_s3_bucket_versioning" "mlops_artifacts" {
  bucket = aws_s3_bucket.mlops_artifacts.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "mlops_artifacts" {
  bucket = aws_s3_bucket.mlops_artifacts.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "mlops_artifacts" {
  bucket                  = aws_s3_bucket.mlops_artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ─── Aurora Postgres for MLflow Tracking & Kubeflow Katib/Pipelines ──────────

resource "aws_rds_cluster" "mlops_db" {
  cluster_identifier      = "${var.project_name}-${var.environment}-mlops-db"
  engine                  = "aurora-postgresql"
  engine_mode             = "provisioned"
  engine_version          = "15.4"
  database_name           = var.db_name
  master_username         = var.db_username
  master_password         = var.db_password
  
  db_subnet_group_name    = aws_db_subnet_group.mlops.name
  vpc_security_group_ids  = [var.db_security_group_id]
  
  storage_encrypted       = true
  kms_key_id              = var.kms_key_arn

  serverlessv2_scaling_configuration {
    min_capacity = 0.5
    max_capacity = 8.0
  }

  skip_final_snapshot     = var.environment == "prod" ? false : true
  backup_retention_period = 7

  tags = merge(var.tags, {
    Name      = "MLOpsDatabase"
    Component = "mlops"
  })
}

resource "aws_rds_cluster_instance" "mlops_instance" {
  count              = 1
  identifier         = "${var.project_name}-${var.environment}-mlops-instance"
  cluster_identifier = aws_rds_cluster.mlops_db.id
  instance_class     = "db.serverless"
  engine             = aws_rds_cluster.mlops_db.engine
  engine_version     = aws_rds_cluster.mlops_db.engine_version
}

resource "aws_db_subnet_group" "mlops" {
  name       = "${var.project_name}-${var.environment}-mlops"
  subnet_ids = var.data_subnet_ids
  tags       = var.tags
}

# ─── IRSA Role for Kubeflow/MLflow ───────────────────────────────────────────

resource "aws_iam_role" "mlops_core_role" {
  name_prefix = "mlops-core-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { Federated = var.oidc_provider_arn }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringLike = {
          "${var.oidc_provider_url}:sub" = "system:serviceaccount:kubeflow:*"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "mlops_core_policy" {
  name_prefix = "mlops-s3-access-"
  role        = aws_iam_role.mlops_core_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.mlops_artifacts.arn,
          "${aws_s3_bucket.mlops_artifacts.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = [var.kms_key_arn]
      }
    ]
  })
}
