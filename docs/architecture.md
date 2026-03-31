# Architecture: Predictive Maintenance & IoT Analytics

## MLOps Platform Overview

The objective of this architecture is to take high-frequency raw telemetry data (vibrations, acoustics, thermals) from edge IoT devices, stream it in real-time, engineer features, train models dynamically on GPU instances, and serve inferences without manual intervention.

---

## Technical Capabilities

1.  **Ingestion & Buffering:** Custom `AWS IoT Core` rules accept MQTT traffic, authenticate devices via x.509 certs, and push payloads down to `Amazon MSK` (Kafka) for durable, temporary buffering.
2.  **Streaming Feature Engineering:** `Apache Flink` (or Spark Streaming) consumes topics and creates tumbling windows (e.g., 1-minute max/min/avg vibrations) and pushes them to `Feast`.
3.  **Feature Store (Feast):**
    *   **Online Store (`Redis` / ElastiCache):** Serves the pre-computed telemetry aggregations at sub-millisecond latency to the anomaly inference API.
    *   **Offline Store (`S3`):** Stores historical telemetry windows as Parquet files for scheduled training runs.
4.  **Model Training (Kubeflow):** KFP pipelines are triggered by an Apache Airflow or Argov Events scheduler.
    *   **Dynamic GPU Provisioning:** EKS leverages `Karpenter` or Managed Node Groups scale-from-zero logic. When Kubeflow requests an `nvidia.com/gpu`, an AWS `g5.xlarge` spot node is instantiated.
    *   **PyTorch Autoencoder:** The model is trained using the Offline S3 features.
5.  **Model Registry (MLflow):** Tracks hyperparameters, loss metrics, and registers the chosen model artifact (converted to TorchScript or ONNX).
6.  **Serving (Triton):** Connected via KServe. The Triton inference server pulls directly from the S3 model artifacts bucket. It batches concurrent incoming requests to maximize GPU utilization.
7.  **Applications:** A lightweight FastAPI service reads Kafka events, enriches them via the Feast Online store, and makes a gRPC call to Triton.
