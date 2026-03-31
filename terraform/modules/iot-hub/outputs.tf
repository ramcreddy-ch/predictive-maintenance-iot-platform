output "iot_policy_arn" {
  description = "The ARN of the IoT Device Policy"
  value       = aws_iot_policy.factory_device_policy.arn
}

output "iot_rule_arn" {
  description = "The ARN of the Topic Rule to MSK"
  value       = aws_iot_topic_rule.telemetry_to_kafka.arn
}
