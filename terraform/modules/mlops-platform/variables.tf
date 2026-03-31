variable "project_name" { type = string; default = "predictive-maintenance" }
variable "environment" { type = string }
variable "aws_region" { type = string }
variable "account_id" { type = string }
variable "data_subnet_ids" { type = list(string) }
variable "db_security_group_id" { type = string }
variable "kms_key_arn" { type = string }
variable "oidc_provider_arn" { type = string }
variable "oidc_provider_url" { type = string }
variable "db_name" { type = string; default = "mlops_db" }
variable "db_username" { type = string; default = "mlops_admin" }
variable "db_password" { type = string; sensitive = true }
variable "tags" { type = map(string); default = {} }
