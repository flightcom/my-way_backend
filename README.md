# my_way_backend (Docker + OSRM foot)

This backend is containerized with Docker Compose and includes an OSRM routing service configured for the `foot` profile, suitable for generating running routes.

## Prerequisites

- Docker Engine and either Docker Compose V2 (`docker compose`) or legacy `docker-compose`.

## Configuration

Environment variables are stored in `.env` at the repo root:

- `PBF_URL` - URL to an OSM PBF extract (default: Monaco for fast tests). Pick a region from https://download.geofabrik.de/.
- `OSRM_HTTP_PORT` - Host port to expose OSRM (default: `5000`).

## Services

- `osrm-prep` - One-off job that downloads the PBF, runs `osrm-extract` with `foot.lua`, then partitions and customizes the dataset (MLD).
- `osrm` - Long-running OSRM HTTP server with healthcheck.

Data is kept in the named Docker volume `osrm-data` so that you don't need to reprocess on every start.

## Usage

Make the helper script executable once:

```bash
chmod +x scripts/manage.sh
```

Start everything (pull images, prepare data, run server):

```bash
scripts/manage.sh up
```

Stop services:

```bash
scripts/manage.sh down
```

Only (re)prepare the OSRM dataset:

```bash
scripts/manage.sh prep
```

Tail logs:

```bash
scripts/manage.sh logs
```

Show status:

```bash
scripts/manage.sh ps
```

Remove containers and the data volume (careful, full reset):

```bash
scripts/manage.sh clean
```

## Testing the OSRM API

Once the server is up and healthy, test a simple nearest query:

```bash
curl "http://localhost:5000/nearest/v1/foot/13.388860,52.517037"
```

Calculate a walking route between two coordinates (replace with your region’s coords):

```bash
curl "http://localhost:5000/route/v1/foot/13.38886,52.517037;13.397634,52.529407?overview=false&alternatives=false&steps=true"
```

## Using Multiple Regional Files

The backend now supports processing multiple regional PBF files automatically. Simply place all your `.osm.pbf` files in the `osrm-data/` directory.

### Processing all regions

```bash
# The osrm-prep service will automatically find and process all .pbf files
docker compose up osrm-prep
```

The script will:
- Find all `.osm.pbf` files in `osrm-data/`
- Process each one (extract, partition, customize)
- Skip already processed files (checks for `.osrm` file)

### Selecting which region to serve

By default, the OSRM server uses the first `.osrm` file found. To specify a region, set `OSRM_REGION` in `.env`:

```env
# Use Île-de-France region
OSRM_REGION=ile-de-france-251002
```

Then start the server:

```bash
docker compose up osrm
```

## Notes

- The compose file uses `osrm/osrm-backend:latest`. For reproducibility you can pin a specific tag.
- The `osrm` service uses `--algorithm mld` which matches the `partition`/`customize` steps.
- Healthcheck pings the `/nearest` endpoint to ensure the HTTP server is ready.

## Processing Large OSM Files (France)

Processing the entire France OSM file requires significant resources and time:

- **Memory**: 4-8GB RAM minimum
- **Processing time**: 30-60 minutes depending on your machine
- **Disk space**: ~10GB for the processed data

### Recommended Method: Native Processing (Outside Docker)

For large files like France, Docker's memory limits can cause the container to be killed by the OOM killer. Use the native processing script instead:

```bash
# First, ensure the PBF file is downloaded
docker compose up fetch-pbf

# Then process the data natively (more reliable for large files)
./scripts/process_osrm_native.sh

# Finally, start only the OSRM server
docker compose up osrm
```

This runs each OSRM step (`extract`, `partition`, `customize`) in separate short-lived containers, avoiding memory issues.

### Alternative: Docker Compose (for smaller regions)

The `osrm-prep` service works well for smaller regions but may fail for France:

```bash
docker compose up
```

**Important**: Make sure Docker Desktop has enough resources:
1. Open Docker Desktop → Settings → Resources
2. Set Memory to at least 8GB
3. Set CPUs to at least 4 cores

If processing still fails, consider using a smaller region (e.g., Île-de-France instead of all of France).
