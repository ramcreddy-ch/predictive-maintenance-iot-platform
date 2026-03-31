import os
import json
import logging
from typing import Dict, Any
from fastapi import FastAPI, Request
from pydantic import BaseModel
from confluent_kafka import Producer

# Setup Logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("telemetry-ingestion")

app = FastAPI(title="IoT Telemetry Ingestion API")

# Setup Kafka Producer
KAFKA_SERVERS = os.getenv("KAFKA_BOOTSTRAP_SERVERS", "localhost:9092")
TOPIC = os.getenv("RAW_KAFKA_TOPIC", "iot-telemetry-raw")

producer_conf = {
    'bootstrap.servers': KAFKA_SERVERS,
    'client.id': 'telemetry-ingestion-api'
}
producer = None

@app.on_event("startup")
async def startup_event():
    global producer
    try:
        producer = Producer(producer_conf)
        logger.info(f"Connected to Kafka at {KAFKA_SERVERS}")
    except Exception as e:
        logger.error(f"Failed configuring Kafka: {e}")

@app.on_event("shutdown")
async def shutdown_event():
    if producer:
        producer.flush(10.0)

class TelemetryPayload(BaseModel):
    machine_id: str
    vibration_hz: float
    temperature_c: float
    pressure_psi: float
    timestamp: str

def delivery_report(err, msg):
    if err is not None:
        logger.error(f'Message delivery failed: {err}')

@app.post("/ingest")
async def ingest_telemetry(payload: TelemetryPayload):
    if not producer:
        return {"error": "Kafka not connected"}, 500
        
    data = payload.dict()
    key = data["machine_id"]
    
    producer.produce(
        TOPIC,
        key=key.encode('utf-8'),
        value=json.dumps(data).encode('utf-8'),
        on_delivery=delivery_report
    )
    producer.poll(0)
    
    return {"status": "ok", "machine_id": key}

@app.get("/health")
async def health_check():
    return {"status": "healthy"}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8080)
