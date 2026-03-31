output "artifacts_bucket" { value = aws_s3_bucket.mlops_artifacts.bucket }
output "aurora_endpoint" { value = aws_rds_cluster.mlops_db.endpoint }
output "mlops_core_role_arn" { value = aws_iam_role.mlops_core_role.arn }
