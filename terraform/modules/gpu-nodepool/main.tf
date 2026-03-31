###############################################################################
# GPU Node Pool Module — AWS EKS Managed Node Group
# Author: Ramchandra Chintala
# Description: Provisions specialized GPU instances (g5/p4d) with Spot support
#              for Kubeflow training and Triton inference.
###############################################################################

resource "aws_eks_node_group" "gpu" {
  cluster_name    = var.cluster_name
  node_group_name = "${var.project_name}-${var.environment}-gpu-nodes"
  node_role_arn   = var.node_role_arn
  subnet_ids      = var.private_subnet_ids

  ami_type       = "AL2_x86_64_GPU" # Standard EKS GPU optimized AMI
  capacity_type  = var.use_spot ? "SPOT" : "ON_DEMAND"
  instance_types = var.gpu_instance_types

  scaling_config {
    desired_size = var.desired_size
    min_size     = var.min_size
    max_size     = var.max_size
  }

  update_config {
    max_unavailable = 1
  }

  labels = merge(var.tags, {
    "nvidia.com/gpu" = "true"
    "k8s.amazonaws.com/accelerator" = "nvidia-gpu"
    "workload-type"  = "mlops"
  })

  taints {
    key    = "nvidia.com/gpu"
    value  = "true"
    effect = "NO_SCHEDULE" # Only schedule pods that explicitly tolerate this
  }

  lifecycle {
    ignore_changes = [
      scaling_config[0].desired_size, # Let Cluster Autoscaler / Karpenter manage
    ]
  }

  tags = merge(var.tags, {
    Name      = "${var.project_name}-${var.environment}-gpu-nodes"
    Component = "ml-infrastructure"
  })
}
