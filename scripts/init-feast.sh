#!/bin/bash
# Initializes the Feast Feature Store registry
# Usage: ./init-feast.sh

set -e

echo "🗄️ Initializing Feast Feature Store Registry"

# Feast requires a feature_store.yaml configured with S3 & Redis
cat <<EOF > feature_store.yaml
project: predictive_maintenance
registry: s3://predictive-maintenance-dev-feast-offline/registry/feast.pb
provider: aws
online_store:
  type: redis
  connection_string: $(FEAST_REDIS_HOST):6379,password=$(FEAST_REDIS_PASS)
offline_store:
  type: s3
  s3_endpoint_override: ""
EOF

# Feast commands to apply features based on repository definitions
# feast apply

echo "✅ Feast initialized. Feature definitions can now be applied."
