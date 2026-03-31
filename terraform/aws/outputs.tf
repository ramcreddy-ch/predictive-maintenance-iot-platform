output "vpc_id" { value = module.networking.vpc_id }
output "eks_cluster_endpoint" { value = module.kubernetes.cluster_endpoint }
output "gpu_nodepool_arn" { value = module.gpu_nodepool.node_group_arn }
output "iot_policy_arn" { value = module.iot_gateway.iot_policy_arn }
output "kafka_bootstrap_brokers" { value = module.kafka.bootstrap_brokers_tls }
output "mlops_aurora_endpoint" { value = module.mlops_platform.aurora_endpoint }
output "feast_redis_endpoint" { value = module.feature_store.redis_endpoint }
output "offline_store_bucket" { value = module.feature_store.offline_store_bucket }
