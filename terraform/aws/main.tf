###############################################################################
# AWS Root Configuration — Predictive Maintenance & IoT Analytics Platform
# Author: Ramchandra Chintala
# Description: Instantiates modules for IoT telemetry ingestion, real-time
#              anomaly detection, and Kubeflow/MLflow infrastructure.
###############################################################################

data "aws_caller_identity" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  account_id  = data.aws_caller_identity.current.account_id
  
  common_tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Owner       = "Ramchandra Chintala"
  })
}

# ─── Networking (Assumes standard VPC module) ────────────────────────────────

module "networking" {
  source = "../../realtime-fraud-detection-platform/terraform/modules/networking"

  project_name            = var.project_name
  environment             = var.environment
  aws_region              = var.aws_region
  vpc_cidr                = var.vpc_cidr
  az_count                = var.az_count
  cluster_name            = "${local.name_prefix}-eks"
  enable_ha_nat           = var.environment == "prod" ? true : false
  flow_log_retention_days = 90
  kms_key_arn             = module.security.kms_key_arn

  tags = local.common_tags
}

# ─── Security (KMS, Secrets, IAM) ───────────────────────────────────────────

module "security" {
  source = "../../realtime-fraud-detection-platform/terraform/modules/security"

  project_name               = var.project_name
  environment                = var.environment
  aws_region                 = var.aws_region
  account_id                 = local.account_id
  eks_cluster_role_arn       = module.kubernetes.node_role_arn
  oidc_provider_arn          = module.kubernetes.oidc_provider_arn
  oidc_provider_url          = module.kubernetes.oidc_provider_url
  model_artifacts_bucket_arn = module.mlops_platform.artifacts_bucket
  waf_rate_limit             = 10000 # High API rate limit for telemetry
  blocked_countries          = []

  tags = local.common_tags
}

# ─── Kubernetes (EKS Core) ───────────────────────────────────────────────────

module "kubernetes" {
  source = "../../realtime-fraud-detection-platform/terraform/modules/kubernetes"

  cluster_name           = "${local.name_prefix}-eks"
  environment            = var.environment
  vpc_id                 = module.networking.vpc_id
  private_subnet_ids     = module.networking.private_subnet_ids
  public_subnet_ids      = module.networking.public_subnet_ids
  kms_key_arn            = module.security.kms_key_arn
  enable_public_endpoint = false

  core_instance_types = ["m6i.2xlarge"] # Heavier for Kubeflow system services
  core_node_desired   = 3
  spot_instance_types = ["m6i.xlarge"]
  spot_node_desired   = 2

  tags = local.common_tags
}

# ─── EKS GPU NodePool for Training/Inference ─────────────────────────────────

module "gpu_nodepool" {
  source = "../modules/gpu-nodepool"

  project_name       = var.project_name
  environment        = var.environment
  cluster_name       = module.kubernetes.cluster_name
  node_role_arn      = module.kubernetes.node_role_arn
  private_subnet_ids = module.networking.private_subnet_ids
  
  gpu_instance_types = var.gpu_instance_types
  use_spot           = var.use_spot_gpu
  min_size           = var.gpu_min_size
  max_size           = var.gpu_max_size
  desired_size       = var.gpu_desired_size

  tags = local.common_tags
}

# ─── Kafka (MSK Buffer for Telemetry) ────────────────────────────────────────

module "kafka" {
  source = "../../realtime-fraud-detection-platform/terraform/modules/kafka"

  project_name              = var.project_name
  environment               = var.environment
  broker_count              = var.kafka_broker_count
  broker_instance_type      = var.kafka_instance_type
  private_subnet_ids        = module.networking.private_subnet_ids
  kafka_security_group_id   = module.networking.kafka_security_group_id
  kms_key_arn               = module.security.kms_key_arn
  log_bucket_name           = "${local.name_prefix}-kafka-logs-${local.account_id}"

  tags = local.common_tags
}

# ─── IoT Gateway (AWS IoT Core) ──────────────────────────────────────────────

module "iot_gateway" {
  source = "../modules/iot-hub"

  project_name            = var.project_name
  environment             = var.environment
  aws_region              = var.aws_region
  account_id              = local.account_id
  vpc_id                  = module.networking.vpc_id
  private_subnet_ids      = module.networking.private_subnet_ids
  iot_security_group_id   = module.networking.application_security_group_id
  kafka_bootstrap_brokers = module.kafka.bootstrap_brokers_tls
  kafka_topic_name        = "iot-telemetry-raw"
  dlq_bucket_name         = "iot-dlq-${local.account_id}"

  tags = local.common_tags
}

# ─── MLOps Platform (MLflow + Kubeflow Storage) ──────────────────────────────

module "mlops_platform" {
  source = "../modules/mlops-platform"

  project_name          = var.project_name
  environment           = var.environment
  aws_region            = var.aws_region
  account_id            = local.account_id
  data_subnet_ids       = module.networking.data_subnet_ids
  db_security_group_id  = module.networking.database_security_group_id
  kms_key_arn           = module.security.kms_key_arn
  oidc_provider_arn     = module.kubernetes.oidc_provider_arn
  oidc_provider_url     = module.kubernetes.oidc_provider_url
  
  db_name      = "mlopsdb"
  db_username  = "mladmin"
  db_password  = var.mlops_db_password

  tags = local.common_tags
}

# ─── Feature Store (Feast: Redis + S3) ──────────────────────────────────────−

module "feature_store" {
  source = "../modules/feature-store"

  project_name          = var.project_name
  environment           = var.environment
  aws_region            = var.aws_region
  account_id            = local.account_id
  data_subnet_ids       = module.networking.data_subnet_ids
  feature_store_sg_id   = module.networking.database_security_group_id # Using DB SG
  kms_key_arn           = module.security.kms_key_arn
  redis_node_type       = var.redis_node_type
  redis_auth_token      = var.redis_auth_token

  tags = local.common_tags
}

# ─── Observability Stack ─────────────────────────────────────────────────────

module "observability" {
  source = "../../realtime-fraud-detection-platform/terraform/modules/observability"

  project_name           = var.project_name
  environment            = var.environment
  aws_region             = var.aws_region
  cluster_name           = module.kubernetes.cluster_name
  grafana_admin_password = var.grafana_admin_password

  depends_on = [module.kubernetes]

  tags = local.common_tags
}
