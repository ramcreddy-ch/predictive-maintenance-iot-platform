# 🤖 Predictive Maintenance & IoT Analytics Platform

[![Terraform](https://img.shields.io/badge/Terraform-v1.6+-623CE4?logo=terraform)](https://terraform.io)
[![AWS](https://img.shields.io/badge/AWS-Multi--AZ-FF9900?logo=amazon-aws)](https://aws.amazon.com)
[![Kubeflow](https://img.shields.io/badge/Kubeflow-1.8-blue?logo=kubeflow)](https://kubeflow.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

> **Enterprise MLOps platform for processing high-frequency IoT telemetry and predicting equipment failures across 50+ global factories.**

Built by [Ramchandra Chintala](https://github.com/ramcreddy-ch) — Senior Platform & MLOps Engineer

---

## 🎯 Business Problem

Unplanned downtime in precision manufacturing costs >$250K/hour per production line. This platform solves that by:
- Ingesting vibration, temperature, and pressure telemetry from 10,000+ machines in real-time.
- Running continuous anomaly detection via streaming ML inference (Triton/KServe).
- Automating model retraining pipelines (Kubeflow + MLflow) when sensor drift occurs.
- Managing GPU compute lifecycle dynamically to optimize cloud costs.

---

## 🏗️ Architecture Overview

```mermaid
graph TD
    IoT[IoT Edge Devices] --> IoTCore[AWS IoT Core / MQTT]
    IoTCore --> Kafka[(Amazon MSK / Kafka)]
    
    subgraph Data Processing
        Kafka --> Flink[Flink Feature Engineering]
        Flink --> Feast[(Feast Feature Store)]
        Kafka --> TimescaleDB[(TimescaleDB Long-Term)]
    end
    
    subgraph MLOps & Training
        Feast --> Kubeflow[Kubeflow Pipelines]
        Kubeflow --> Training[Distributed GPU Training]
        Training --> MLflow[(MLflow Model Registry)]
    end
    
    subgraph Inference & Serving
        Kafka --> Detection[Anomaly Detection Service]
        Detection -.-> Feast
        Detection --> Serving[Triton Inference Server]
        Serving -.-> MLflow
        Detection --> Alerts[Alerting Service]
    end
    
    classDef aws fill:#FF9900,stroke:#232F3E,stroke-width:2px,color:white;
    classDef k8s fill:#326CE5,stroke:#fff,stroke-width:2px,color:white;
    classDef data fill:#336791,stroke:#fff,stroke-width:2px,color:white;
    
    class IoTCore,Kafka,TimescaleDB,MLflow aws;
    class Detection,Serving,Alerting,Kubeflow,Training k8s;
    class Flink,Feast data;
```

---

## 📁 Project Structure

```
.
├── terraform/
│   ├── modules/               # Multi-cloud Terraform modules
│   │   ├── iot-gateway/       # AWS IoT Core / Azure IoT Hub
│   │   ├── mlops-platform/    # SageMaker / Vertex AI configs
│   │   ├── gpu-nodepool/      # EKS GPU instances (p4d, g5)
│   │   ├── feature-store/     # Redis + S3 for Feast
│   │   ├── ... (standard networking, security, storage modules)
│   ├── aws/                   # AWS deployment
│   ├── azure/                 # Azure mapping
│   └── gcp/                   # GCP mapping
├── src/
│   ├── telemetry-ingestion/   # IoT MQTT to Kafka bridge
│   ├── anomaly-detection/     # Inference orchestration API
│   └── model-serving/         # Triton config/plugins
├── ml-pipelines/
│   ├── feature-engineering/   # PySpark / Flink jobs
│   └── training/              # Kubeflow pipeline definitions (PyTorch)
├── kubernetes/
│   ├── base/                  # Core K8s deployments
│   ├── overlays/              # Environment configs
│   └── kubeflow/              # Kubeflow manifests
└── docs/                      # Extensive architecture documentation
```

---

## 🚀 Quick Start

### Prerequisites
- Terraform >= 1.6
- kubectl && helm
- Python 3.11 with `kfp` (Kubeflow Pipelines SDK)

### AWS Deployment
```bash
cd terraform/aws
terraform init
terraform apply -var-file=environments/dev.tfvars
```

---

## 🤖 MLOps Lifecycle

1. **Feature Engineering**: Streaming data is aggregated into 1-minute tumbling windows and synced to Feast (Redis online store, S3 offline store).
2. **Model Training**: Triggered weekly or upon data drift. Kubeflow pulls from Feast offline store and runs distributed PyTorch training on EKS GPU nodepools.
3. **Model Registry**: Champion models are logged to MLflow with signature and latency tests.
4. **Deploy**: CI/CD (GitHub Actions) promotes the approved model to Triton Inference Server using KServe.

---

## 🔒 Security & Data Governance
- Mutual TLS (mTLS) for all IoT device connections via X.509 certificates.
- AWS Secrets Manager + External Secrets Operator for database credentials.
- KMS encryption at rest for raw telemetry data (highly sensitive).

---

## 💰 FinOps & Cost Strategy
- **Karpenter**: Dynamically provisions GPU nodes (`g5.12xlarge`) only when a Kubeflow training job is queued, spinning them down immediately after.
- **Spot Instances**: Used for non-critical stream processing and batch feature engineering.
- **Storage Tiering**: TimescaleDB raw telemetry moved to S3 Glacier after 30 days.

---

## 🤝 Contributing
See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on adding new predictive models or infra patterns.

---

## 📄 License
This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.

---

**Designed and built by [Ramchandra Chintala](https://github.com/ramcreddy-ch)** — Dedicated to building resilient, scalable, and intelligent cloud platforms.
