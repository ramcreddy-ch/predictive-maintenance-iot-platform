.PHONY: help init plan apply destroy fmt push-images deploy clean

PROJECT := predictive-maintenance
ENV ?= dev
REGION ?= us-east-1
REGISTRY ?= ghcr.io/ramcreddy-ch

help:
	@echo "🛠️  Predictive Maintenance Platform - Operations Makefile"
	@echo ""
	@echo "Usage: make <target>"
	@echo ""
	@echo "Targets:"
	@echo "  fmt         Format all Terraform code"
	@echo "  init        Initialize Terraform backend"
	@echo "  plan        Plan Terraform changes for $(ENV)"
	@echo "  apply       Apply Terraform changes for $(ENV)"
	@echo "  destroy     Destroy Terraform infrastructure for $(ENV)"
	@echo "  build-img   Build Docker images for inference & metrics"
	@echo "  push-img    Push Docker images to registry"
	@echo "  deploy      Apply Kustomize manifests to EKS"

fmt:
	terraform fmt -recursive terraform/

init:
	cd terraform/aws && terraform init

plan:
	cd terraform/aws && terraform plan -var-file=environments/$(ENV).tfvars -out=tfplan

apply:
	cd terraform/aws && terraform apply tfplan

destroy:
	cd terraform/aws && terraform destroy -var-file=environments/$(ENV).tfvars

build-img:
	docker build -t $(REGISTRY)/anomaly-detection:latest -f src/anomaly-detection/Dockerfile src/anomaly-detection
	docker build -t $(REGISTRY)/telemetry-ingestion:latest -f src/telemetry-ingestion/Dockerfile src/telemetry-ingestion

push-img: build-img
	docker push $(REGISTRY)/anomaly-detection:latest
	docker push $(REGISTRY)/telemetry-ingestion:latest

deploy:
	kubectl apply -k kubernetes/base

clean:
	find . -type d -name ".terraform" -exec rm -rf {} +
	find . -type f -name "terraform.tfstate*" -delete
	find . -type f -name "tfplan" -delete
