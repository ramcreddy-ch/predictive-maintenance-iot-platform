variable "project_name" { type = string; default = "predictive-maintenance" }
variable "environment" { type = string }
variable "aws_region" { type = string; default = "us-east-1" }
variable "vpc_cidr" { type = string; default = "10.1.0.0/16" }
variable "az_count" { type = number; default = 3 }

# GPU Specs
variable "gpu_instance_types" { type = list(string); default = ["g5.xlarge", "g4dn.xlarge"] }
variable "use_spot_gpu" { type = bool; default = true }
variable "gpu_min_size" { type = number; default = 0 }
variable "gpu_max_size" { type = number; default = 5 }
variable "gpu_desired_size" { type = number; default = 0 }

# Kafka
variable "kafka_broker_count" { type = number; default = 3 }
variable "kafka_instance_type" { type = string; default = "kafka.m5.xlarge" }

# Database / Redis Config
variable "mlops_db_password" { type = string; sensitive = true }
variable "redis_node_type" { type = string; default = "cache.r7g.large" }
variable "redis_auth_token" { type = string; sensitive = true }
variable "grafana_admin_password" { type = string; sensitive = true }

variable "tags" { type = map(string); default = {} }
