import os
import json
import logging
from fastapi import FastAPI, BackgroundTasks
from pydantic import BaseModel

import tritonclient.http as triton_http

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("anomaly-detection")

app = FastAPI(title="Anomaly Detection Inference API")

TRITON_SERVER_URL = os.getenv("TRITON_SERVER_URL", "localhost:8000")
MODEL_NAME = "equipment_failure_v1"

# In production, cache the triton client
triton_client = triton_http.InferenceServerClient(url=TRITON_SERVER_URL)

class InferenceRequest(BaseModel):
    machine_id: str
    avg_vibration_1m: float
    max_vibration_1m: float
    avg_temp_1m: float
    max_temp_1m: float
    avg_pressure_1m: float

def predict_anomaly(features: list) -> float:
    """Sends inference request to Triton server."""
    import numpy as np
    
    # Format input for Triton (Assuming the model expects a [1, 5] FP32 tensor)
    input_data = np.array([features], dtype=np.float32)
    inputs = [triton_http.InferInput("INPUT__0", input_data.shape, "FP32")]
    inputs[0].set_data_from_numpy(input_data)
    
    try:
        results = triton_client.infer(model_name=MODEL_NAME, inputs=inputs)
        # Assuming the model returns a score in OUTPUT__0
        score = results.as_numpy("OUTPUT__0")[0][0]
        return float(score)
    except Exception as e:
        logger.error(f"Inference failed: {e}")
        return -1.0

def alert_if_anomalous(machine_id: str, score: float):
    if score > 0.85:
        logger.critical(f"ANOMALY DETECTED for {machine_id}! Score: {score:.4f}. Dispatching maintenance ticket.")
        # E.g., Push to PagerDuty / Kafka topic for alerts

@app.post("/predict")
async def detect(req: InferenceRequest, background_tasks: BackgroundTasks):
    feature_vector = [
        req.avg_vibration_1m,
        req.max_vibration_1m,
        req.avg_temp_1m,
        req.max_temp_1m,
        req.avg_pressure_1m
    ]
    
    score = predict_anomaly(feature_vector)
    
    # Process alerts asynchronously
    background_tasks.add_task(alert_if_anomalous, req.machine_id, score)
    
    return {"machine_id": req.machine_id, "anomaly_score": score}

@app.get("/health")
async def health():
    if triton_client.is_server_live():
        return {"status": "ok", "triton": "live"}
    return {"status": "degraded", "triton": "unreachable"}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8080)
