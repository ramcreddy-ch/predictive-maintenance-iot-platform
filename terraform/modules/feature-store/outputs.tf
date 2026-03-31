output "redis_endpoint" { value = aws_elasticache_replication_group.feast_online.primary_endpoint_address }
output "redis_port" { value = aws_elasticache_replication_group.feast_online.port }
output "offline_store_bucket" { value = aws_s3_bucket.offline_store.bucket }
output "feast_secret_arn" { value = aws_secretsmanager_secret.feast_credentials.arn }
