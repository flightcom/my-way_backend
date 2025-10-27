#!/bin/bash
set -e
set -o pipefail

REGION="europe-west1"
CLUSTER="osrm-cluster"

echo "🧹 Stopping and cleaning GKE OSRM infrastructure..."

# --- 1️⃣ Delete Kubernetes resources ---
echo "🗑️ Deleting jobs, deployments and services..."
kubectl delete job fetch-pbf --ignore-not-found
kubectl delete job osrm-prep --ignore-not-found
kubectl delete deployment osrm-routed --ignore-not-found
kubectl delete service osrm-service --ignore-not-found
kubectl delete configmap osrm-profile --ignore-not-found

# --- 2️⃣ (Optional) Delete Persistent Volume ---
read -p "⚠️ Do you want to delete the PVC (this will erase OSRM data)? [y/N] " ANSWER
if [[ "$ANSWER" =~ ^[Yy]$ ]]; then
  kubectl delete pvc osrm-data-pvc --ignore-not-found
  echo "💾 PVC deleted."
else
  echo "💾 PVC kept."
fi

# Wait for any running GKE operations to finish
echo "⏳ Checking for ongoing GKE operations..."
while gcloud container operations list --region=$REGION --filter="STATUS=RUNNING" | grep -q RUNNING; do
  echo "   ⚙️  Waiting for GKE operations to complete..."
  sleep 20
done
echo "✅ No running GKE operations detected."


# --- 3️⃣ Delete node pools ---
echo "🧯 Deleting node pools..."
gcloud container node-pools delete osrm-default-pool \
  --cluster=$CLUSTER \
  --region=$REGION \
  --quiet --async || true

gcloud container node-pools delete osrm-prep-pool \
  --cluster=$CLUSTER \
  --region=$REGION \
  --quiet --async || true

echo "✅ Cleanup complete."
