terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = { source  = "hashicorp/aws", version = "~> 5.30" }
    kubernetes = { source  = "hashicorp/kubernetes", version = "~> 2.24" }
    helm = { source  = "hashicorp/helm", version = "~> 2.12" }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_eks_cluster_auth" "cluster" {
  name = module.kubernetes.cluster_name
}

provider "kubernetes" {
  host                   = module.kubernetes.cluster_endpoint
  cluster_ca_certificate = base64decode(module.kubernetes.cluster_certificate_authority)
  token                  = data.aws_eks_cluster_auth.cluster.token
}

provider "helm" {
  kubernetes {
    host                   = module.kubernetes.cluster_endpoint
    cluster_ca_certificate = base64decode(module.kubernetes.cluster_certificate_authority)
    token                  = data.aws_eks_cluster_auth.cluster.token
  }
}

terraform {
  backend "s3" {
    bucket         = "ramcreddy-ch-terraform-state-us-east-1"
    key            = "predictive-maintenance/dev/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "ramcreddy-ch-terraform-locks"
  }
}
