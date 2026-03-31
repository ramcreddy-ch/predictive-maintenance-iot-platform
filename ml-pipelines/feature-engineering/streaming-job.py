import os
from pyspark.sql import SparkSession
from pyspark.sql.functions import from_json, col, window, avg, max, min, current_timestamp
from pyspark.sql.types import StructType, StructField, StringType, DoubleType

# ─── Configuration ──────────────────────────────────────────────────────────

KAFKA_BOOTSTRAP_SERVERS = os.getenv("KAFKA_BOOTSTRAP_SERVERS", "localhost:9092")
INPUT_TOPIC = os.getenv("INPUT_TOPIC", "iot-telemetry-raw")
FEAST_REDIS_HOST = os.getenv("FEAST_REDIS_HOST", "localhost")

# Telemetry Schema
telemetry_schema = StructType([
    StructField("machine_id", StringType(), True),
    StructField("vibration_hz", DoubleType(), True),
    StructField("temperature_c", DoubleType(), True),
    StructField("pressure_psi", DoubleType(), True),
    StructField("timestamp", StringType(), True)
])

# ─── Spark Session ──────────────────────────────────────────────────────────

spark = SparkSession.builder \
    .appName("Feast_IoT_Feature_Engineering") \
    .config("spark.jars.packages", "org.apache.spark:spark-sql-kafka-0-10_2.12:3.4.1") \
    .getOrCreate()

# ─── Ingestion from Kafka ───────────────────────────────────────────────────

df_raw = spark \
    .readStream \
    .format("kafka") \
    .option("kafka.bootstrap.servers", KAFKA_BOOTSTRAP_SERVERS) \
    .option("subscribe", INPUT_TOPIC) \
    .option("startingOffsets", "latest") \
    .load()

# Parse JSON values
df_parsed = df_raw.selectExpr("CAST(value AS STRING)") \
    .select(from_json(col("value"), telemetry_schema).alias("data")) \
    .select("data.*") \
    .withColumn("event_time", col("timestamp").cast("timestamp")) \
    .withWatermark("event_time", "2 minutes")

# ─── Feature Engineering (Tumbling Windows) ─────────────────────────────────

# Calculate 1-minute aggregations for the Feast Feature Store
df_features = df_parsed.groupBy(
    window(col("event_time"), "1 minute"),
    col("machine_id")
).agg(
    avg("vibration_hz").alias("avg_vibration_1m"),
    max("vibration_hz").alias("max_vibration_1m"),
    avg("temperature_c").alias("avg_temp_1m"),
    max("temperature_c").alias("max_temp_1m"),
    avg("pressure_psi").alias("avg_pressure_1m")
).withColumn("feature_timestamp", current_timestamp())

# ─── Write to Feast Online Store (Redis) ────────────────────────────────────

# In a real cluster environment, we would use spark-redis package
# or Feast's Kafka/Spark ingestion sink. For demonstration, we simply
# output the engineered features to the console (or Kafka topic for Feast to consume).

def write_to_redis_mock(df, epoch_id):
    """
    Simulates writing the aggregated DataFrame to Feast Online Store (Redis).
    In a real implementation: feast.data_source.KafkaSource or Redis sink.
    """
    print(f"--- Batch {epoch_id} --- Sink to Feast Redis at {FEAST_REDIS_HOST}")
    df.show(truncate=False)

query = df_features \
    .writeStream \
    .foreachBatch(write_to_redis_mock) \
    .outputMode("update") \
    .start()

query.awaitTermination()
