output "node_group_arn" {
  description = "The ARN of the EKS Node Group"
  value       = aws_eks_node_group.gpu.arn
}

output "node_group_id" {
  value = aws_eks_node_group.gpu.id
}
