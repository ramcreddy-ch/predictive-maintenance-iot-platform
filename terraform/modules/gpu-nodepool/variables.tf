variable "project_name" { type = string; default = "predictive-maintenance" }
variable "environment" { type = string }
variable "cluster_name" { type = string }
variable "node_role_arn" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "gpu_instance_types" { type = list(string); default = ["g4dn.xlarge"] }
variable "use_spot" { type = bool; default = true }
variable "min_size" { type = number; default = 0 }
variable "max_size" { type = number; default = 5 }
variable "desired_size" { type = number; default = 0 }
variable "tags" { type = map(string); default = {} }
