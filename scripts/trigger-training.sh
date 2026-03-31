#!/bin/bash
# Triggers the Kubeflow training pipeline manually
# Usage: ./trigger-training.sh <pipeline_version>

set -e

PIPELINE_VERSION=${1:-"v1.0.0"}
NAMESPACE="mlops"

echo "🤖 Triggering Predictive Maintenance Training Pipeline: ${PIPELINE_VERSION}"

# Assuming kubeflow pipelines REST API is exposed or port-forwarded
KFP_HOST="http://localhost:8080/pipeline"
PIPELINE_ID=$(curl -s "${KFP_HOST}/apis/v1beta1/pipelines" | jq -r '.pipelines[0].id')

if [ -z "$PIPELINE_ID" ] || [ "$PIPELINE_ID" == "null" ]; then
    echo "❌ Error: Could not find pipeline. Ensure it is uploaded to Kubeflow."
    exit 1
fi

echo "Pipeline ID: $PIPELINE_ID"
echo "Submitting Run..."

RUN_PAYLOAD=$(cat <<EOF
{
  "name": "Manual-Run-${PIPELINE_VERSION}-$(date +%s)",
  "pipeline_spec": {
    "pipeline_id": "${PIPELINE_ID}"
  }
}
EOF
)

curl -s -X POST "${KFP_HOST}/apis/v1beta1/runs" \
    -H "Content-Type: application/json" \
    -d "$RUN_PAYLOAD" | jq .

echo "✅ Training job submitted. GPU nodes will be provisioned by Karpenter."
