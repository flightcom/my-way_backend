#!/bin/bash
set -e  # stoppe le script en cas d'erreur
set -o pipefail

REGION="europe-west1"
CLUSTER="osrm-cluster"

echo "🚀 Starting GKE OSRM infrastructure setup..."

# --- Wait for ongoing GKE operations ---
echo "⏳ Checking for ongoing GKE operations..."
while gcloud container operations list --region=$REGION --filter="STATUS=RUNNING" | grep -q RUNNING; do
  echo "   ⚙️ Waiting for GKE operations to complete..."
  sleep 20
done
echo "✅ No running GKE operations detected."

# --- 1️⃣ Create node pools ---
echo "🔧 Creating node pools..."

# Pool léger pour osrm-routed + fetch
gcloud container node-pools create osrm-default-pool \
  --cluster=$CLUSTER \
  --region=$REGION \
  --machine-type=e2-small \
  --num-nodes=1 \
  --enable-autoscaling --min-nodes=1 --max-nodes=2 \
  --disk-type=pd-standard --disk-size=20GB

# Pool hautes performances pour osrm-prep
gcloud container node-pools create osrm-prep-pool \
  --cluster=$CLUSTER \
  --region=$REGION \
  --machine-type=e2-highmem-8 \
  --num-nodes=1 \
  --enable-autoscaling --min-nodes=0 --max-nodes=1 \
  --disk-type=pd-standard --disk-size=100GB

echo "✅ Node pools created:"
gcloud container node-pools list --cluster=$CLUSTER --region=$REGION

# --- 2️⃣ Create persistent volume ---
echo "💾 Creating PersistentVolumeClaim..."
kubectl apply -f osrm-data-pvc.yaml

# --- 3️⃣ Fetch PBF data ---
echo "🌍 Fetching PBF file..."
kubectl apply -f fetch-pbf-job.yaml
kubectl wait --for=condition=complete job/fetch-pbf --timeout=600s
echo "✅ PBF download completed."

# --- 4️⃣ Create configmap for profile ---
echo "🧩 Creating ConfigMap for OSRM profile..."
kubectl create configmap osrm-profile --from-file=../osrm-data/profiles/running.lua --dry-run=client -o yaml | kubectl apply -f -

# --- 5️⃣ Run OSRM prep job ---
echo "🧮 Running OSRM prep job..."
kubectl apply -f osrm-prep-job.yaml
kubectl wait --for=condition=complete job/osrm-prep --timeout=7200s
echo "✅ OSRM data preparation completed."

# --- 6️⃣ Deploy OSRM routed service ---
echo "🚗 Deploying OSRM routed service..."
kubectl apply -f osrm-routed-deployment.yaml
kubectl apply -f osrm-service.yaml

# --- 7️⃣ Show status ---
kubectl get pods -o wide
kubectl get svc

echo "🎉 Setup complete! OSRM service is running."
