#!/bin/bash
# Process OSRM data natively (outside Docker) for large files like France
# This avoids Docker memory limits and OOM killer issues

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DATA_DIR="$PROJECT_ROOT/osrm-data"

echo "🚀 Processing OSRM data natively (outside Docker)"
echo "📁 Data directory: $DATA_DIR"

# Check if PBF file exists
if [ ! -f "$DATA_DIR/france.osm.pbf" ]; then
    echo "❌ ERROR: $DATA_DIR/france.osm.pbf not found"
    echo "Please download it first or run the fetch-pbf service"
    exit 1
fi

# Check if profile exists
if [ ! -f "$DATA_DIR/profiles/foot.lua" ]; then
    echo "❌ ERROR: $DATA_DIR/profiles/foot.lua not found"
    exit 1
fi

echo ""
echo "⚙️  Step 1/3: Running osrm-extract (this will take 20-30 minutes)..."
docker run --rm \
    -v "$DATA_DIR:/data" \
    --platform linux/amd64 \
    osrm/osrm-backend:latest \
    osrm-extract -p /data/profiles/foot.lua /data/france.osm.pbf

echo ""
echo "⚙️  Step 2/3: Running osrm-partition (this will take 10-15 minutes)..."
docker run --rm \
    -v "$DATA_DIR:/data" \
    --platform linux/amd64 \
    osrm/osrm-backend:latest \
    osrm-partition /data/france.osrm

echo ""
echo "⚙️  Step 3/3: Running osrm-customize (this will take 5-10 minutes)..."
docker run --rm \
    -v "$DATA_DIR:/data" \
    --platform linux/amd64 \
    osrm/osrm-backend:latest \
    osrm-customize /data/france.osrm

echo ""
echo "✅ OSRM data processing complete!"
echo "🎉 You can now start the OSRM server with: docker compose up osrm"
