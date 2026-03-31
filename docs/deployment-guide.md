# Deployment Guide: Predictive Maintenance MLOps Platform

## Prerequisites

- **Terraform:** v1.6.0+
- **AWS CLI:** Authenticated with Administrator privileges.
- **Python:** 3.11 with `kfp` (Kubeflow Pipelines SDK) installed.

---

## 🏗️ 1. Infrastructure Deployment

```bash
cd terraform/aws

# Initialize the S3 backend and providers
terraform init

# Plan the AWS deployment (Note: GPU nodes may incur charges up to $8/hr per node)
terraform plan -var-file=environments/dev.tfvars -out=tfplan

# Apply the plan
terraform apply tfplan
```

*Provisioning EKS with Spot GPU nodes and Aurora Serverless v2 takes approximately 30-40 minutes.*

---

## 🧠 2. MLOps Component Deployment (Kubernetes)

Once the EKS cluster is ready:

```bash
# Update Kubeconfig
aws eks update-kubeconfig --name predictive-maintenance-dev-eks --region us-east-1

# Deploy Kubeflow/Feast namespaces and definitions
kubectl apply -k kubernetes/base

# Wait for Triton Server to come online
kubectl get pods -n mlops -l app=triton-server -w
```

---

## 🚀 3. Deploy Machine Learning Pipeline

1. **Feature Engineering**: Start the Spark structured streaming job to write to the Redis Feast Online store.
   ```bash
   spark-submit ml-pipelines/feature-engineering/streaming-job.py
   ```
2. **Train PyTorch Model**: Trigger the Kubeflow training task which fetches features, spins up Karpenter GPU nodes, trains for 10 epochs, and logs the artifact to AWS S3.
   ```bash
   cd scripts/
   ./trigger-training.sh "v1.0.0"
   ```

3. **Inference**: Once the model artifact is available in S3, the Triton Inference Server will dynamically load it and serve inferences to the Anomaly Detection FastAPI container.
