variable "project_name" { type = string; default = "predictive-maintenance" }
variable "environment" { type = string }
variable "aws_region" { type = string; default = "us-east-1" }
variable "account_id" { type = string }
variable "vpc_id" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "iot_security_group_id" { type = string }
variable "kafka_bootstrap_brokers" { type = string }
variable "kafka_topic_name" { type = string; default = "iot-telemetry-raw" }
variable "dlq_bucket_name" { type = string }
variable "tags" { type = map(string); default = {} }
