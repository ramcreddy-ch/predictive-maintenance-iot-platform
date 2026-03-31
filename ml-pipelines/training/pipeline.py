import kfp
from kfp import dsl
from kfp.components import func_to_container_op

# ─── Component: Fetch Training Data ──────────────────────────────────────────

def fetch_data(offline_store_bucket: str) -> str:
    """Simulates querying Feast offline store (S3) for historical telemetry."""
    import time
    print(f"Connecting to Feast offline store at s3://{offline_store_bucket}...")
    time.sleep(2)
    print("Fetched 1M telemetry records spanning the last 30 days.")
    # Return a dummy path to the dataset parquet file
    return "/tmp/dataset.parquet"

# ─── Component: Train PyTorch Model ──────────────────────────────────────────

def train_model(dataset_path: str, epochs: int, learning_rate: float) -> str:
    """Simulates training a PyTorch Autoencoder for Anomaly Detection."""
    import os
    import torch
    import torch.nn as nn
    import time
    
    print(f"Loading dataset from {dataset_path}...")
    
    # Check for GPU (Nvidia EKS NodePool)
    device = torch.device('cuda' if torch.cuda.is_available() else 'cpu')
    print(f"Using compute device: {device}")
    
    # Dummy Model Architecture (Autoencoder for Vibration Data)
    class AnomalyDetector(nn.Module):
        def __init__(self):
            super().__init__()
            self.encoder = nn.Sequential(
                nn.Linear(128, 64),
                nn.ReLU(),
                nn.Linear(64, 32)
            )
            self.decoder = nn.Sequential(
                nn.Linear(32, 64),
                nn.ReLU(),
                nn.Linear(64, 128)
            )

        def forward(self, x):
            return self.decoder(self.encoder(x))

    model = AnomalyDetector().to(device)
    print(f"Model initialized. Commencing training for {epochs} epochs at LR={learning_rate}...")
    
    for epoch in range(epochs):
        time.sleep(1) # Simulating GPU work
        print(f"Epoch [{epoch+1}/{epochs}], Loss: {0.5 / (epoch + 1):.4f}")
        
    model_path = "/tmp/equipment_failure_v1.pt"
    torch.save(model.state_dict(), model_path)
    print(f"Training complete. Model saved to {model_path}")
    
    return model_path

# ─── Component: Log to MLflow & Triton Registry ──────────────────────────────

def register_model(model_path: str, mlflow_tracking_uri: str, triton_repo_uri: str):
    """Simulates registering the PyTorch model into MLflow and Triton bucket."""
    import time
    print(f"Validating model signature from {model_path}...")
    time.sleep(1)
    
    print(f"Logging to MLflow at {mlflow_tracking_uri}")
    print("Transitioning model stage to 'Staging'.")
    
    print(f"Exporting model to Triton inference format (TorchScript) at {triton_repo_uri}")
    print("Done! Ready for KServe deployment.")

# ─── Kubeflow Pipeline Definition ──────────────────────────────────────────

fetch_data_op = func_to_container_op(fetch_data, base_image="python:3.11-slim")

train_model_op = func_to_container_op(
    train_model, 
    base_image="pytorch/pytorch:2.1.0-cuda11.8-cudnn8-runtime",
    packages_to_install=["mlflow"]
)

register_model_op = func_to_container_op(
    register_model, 
    base_image="python:3.11-slim",
    packages_to_install=["mlflow", "boto3"]
)

@dsl.pipeline(
    name="Predictive Maintenance Training Pipeline",
    description="Fetches IoT telemetry from Feast, trains a PyTorch Autoencoder on GPUs, and exports to MLflow/Triton."
)
def equipment_failure_pipeline(
    offline_store_bucket: str = "predictive-maintenance-dev-feast-offline",
    epochs: int = 10,
    learning_rate: float = 0.001,
    mlflow_tracking_uri: str = "http://mlflow.mlops.svc.cluster.local:5000",
    triton_repo_uri: str = "s3://predictive-maintenance-dev-mlops-artifacts/models/"
):
    # 1. Fetch Data
    task_fetch = fetch_data_op(offline_store_bucket)
    
    # 2. Train Model (Request GPU resources)
    task_train = train_model_op(task_fetch.output, epochs, learning_rate)
    task_train.set_gpu_limit(1) # Requests 1 Nvidia GPU from the EKS NodePool
    task_train.add_node_selector_constraint("workload-type", "mlops")
    task_train.add_toleration({"key": "nvidia.com/gpu", "operator": "Exists", "effect": "NoSchedule"})
    
    # 3. Register Model
    task_register = register_model_op(task_train.output, mlflow_tracking_uri, triton_repo_uri)
    task_register.after(task_train)

if __name__ == "__main__":
    kfp.compiler.Compiler().compile(
        pipeline_func=equipment_failure_pipeline,
        package_path="predictive_maintenance_pipeline.yaml"
    )
    print("Pipeline compiled successfully to predictive_maintenance_pipeline.yaml")
