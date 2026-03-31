variable "project_name" { type = string; default = "predictive-maintenance" }
variable "environment" { type = string }
variable "aws_region" { type = string }
variable "account_id" { type = string }
variable "data_subnet_ids" { type = list(string) }
variable "feature_store_sg_id" { type = string }
variable "kms_key_arn" { type = string }
variable "redis_node_type" { type = string; default = "cache.r7g.xlarge" }
variable "redis_auth_token" { type = string; sensitive = true }
variable "tags" { type = map(string); default = {} }
