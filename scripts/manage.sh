#!/usr/bin/env bash
set -euo pipefail

PROJECT_NAME="my_way_backend"
COMPOSE_FILE="docker-compose.yml"
OSRM_DATA_DIR="osrm-data"
DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

usage() {
  cat <<EOF
Manage ${PROJECT_NAME} containers

Usage: $0 <command>

Commands:
  up            Build/pull (if needed), fetch PBF, prepare OSRM data and start services
  down          Stop and remove services (keeps OSRM volume)
  prep          Fetch PBF (if needed) then run the OSRM data preparation job
  build         Build/pull images
  logs          Tail logs from running services
  ps            Show container status
  clean         Remove containers and OSRM volume (DANGEROUS)
  restart       Restart services

Examples:
  $0 up
  $0 down
  PBF_URL=... OSRM_HTTP_PORT=7000 $0 up
EOF
}

require_compose() {
  if ! command -v docker >/dev/null 2>&1; then
    echo "Docker is required but not found" >&2; exit 1
  fi
  if docker compose version >/dev/null 2>&1; then
    COMPOSE="docker compose"
  elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE="docker-compose"
  else
    echo "docker compose or docker-compose is required" >&2; exit 1
  fi
}

cmd=${1:-}
if [[ -z "${cmd}" ]]; then
  usage; exit 1
fi

require_compose

case "${cmd}" in
  up)
    ${COMPOSE} -f "${COMPOSE_FILE}" pull fetch-pbf osrm-prep osrm
    ${COMPOSE} -f "${COMPOSE_FILE}" up --no-start fetch-pbf osrm-prep osrm
    echo "Fetching PBF (if needed)..."
    ${COMPOSE} -f "${COMPOSE_FILE}" run --rm fetch-pbf
    echo "Preparing OSRM dataset..."
    ${COMPOSE} -f "${COMPOSE_FILE}" run --rm osrm-prep
    echo "Starting OSRM server..."
    ${COMPOSE} -f "${COMPOSE_FILE}" up osrm
    ${COMPOSE} -f "${COMPOSE_FILE}" ps
    ;;
  upd)
    ${COMPOSE} -f "${COMPOSE_FILE}" pull fetch-pbf osrm-prep osrm
    ${COMPOSE} -f "${COMPOSE_FILE}" up --no-start fetch-pbf osrm-prep osrm
    echo "Fetching PBF (if needed)..."
    ${COMPOSE} -f "${COMPOSE_FILE}" run --rm fetch-pbf
    echo "Preparing OSRM dataset..."
    ${COMPOSE} -f "${COMPOSE_FILE}" run --rm osrm-prep
    echo "Starting OSRM server..."
    ${COMPOSE} -f "${COMPOSE_FILE}" up -d osrm
    ${COMPOSE} -f "${COMPOSE_FILE}" ps
    ;;
  down)
    ${COMPOSE} -f "${COMPOSE_FILE}" down
    ;;
  prep)
    ${COMPOSE} -f "${COMPOSE_FILE}" pull fetch-pbf osrm-prep
    echo "Fetching PBF (if needed)..."
    ${COMPOSE} -f "${COMPOSE_FILE}" run --rm fetch-pbf
    ${COMPOSE} -f "${COMPOSE_FILE}" run --rm osrm-prep
    ;;
  build)
    ${COMPOSE} -f "${COMPOSE_FILE}" pull fetch-pbf osrm-prep osrm
    ;;
  logs)
    ${COMPOSE} -f "${COMPOSE_FILE}" logs -f --tail=200
    ;;
  ps)
    ${COMPOSE} -f "${COMPOSE_FILE}" ps
    ;;
  clean)
    read -r -p "This will remove containers AND the osrm-data volume. Continue? [y/N] " ans
    if [[ "${ans}" =~ ^[Yy]$ ]]; then
      ${COMPOSE} -f "${COMPOSE_FILE}" down -v
      echo "Removing OSRM data..."
      echo "Deleting ${DIR}/../${OSRM_DATA_DIR}/*.osm*"
      shopt -s nullglob
      rm -rf "${DIR}/../${OSRM_DATA_DIR}"/*.osm*
      echo "Deleting ${DIR}/../${OSRM_DATA_DIR}/*.osrm*"
      rm -rf "${DIR}/../${OSRM_DATA_DIR}"/*.osrm*
      shopt -u nullglob
    else
      echo "Aborted"
    fi
    ;;
  restart)
    ${COMPOSE} -f "${COMPOSE_FILE}" restart
    ;;
  *)
    usage; exit 1
    ;;
esac
