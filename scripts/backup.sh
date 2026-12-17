#!/usr/bin/env bash

set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${PROJECT_ROOT}/.env"
BACKUP_DIR="${PROJECT_ROOT}/backups"
ARCHIVE_DIR="${BACKUP_DIR}/archives"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"

TEMP_DIR=""
ARCHIVE_PATH=""

cleanup() {
    local exit_code=$?

    if [[ -n "${TEMP_DIR}" && -d "${TEMP_DIR}" ]]; then
        rm -rf "${TEMP_DIR}"
    fi

    if [[ "${exit_code}" -ne 0 && -n "${ARCHIVE_PATH}" && -f "${ARCHIVE_PATH}" ]]; then
        rm -f "${ARCHIVE_PATH}"
    fi
}

trap cleanup EXIT

error() {
    echo "ERROR: $1" >&2
    exit 1
}

if [[ -f "${ENV_FILE}" ]]; then
    set -a
    source "${ENV_FILE}"
    set +a
fi

for command in mongodump tar; do
    command -v "${command}" >/dev/null 2>&1 || error "${command} is not installed."
done

: "${MONGODB_URI:?MONGODB_URI is not set}"
: "${MONGODB_USERNAME:?MONGODB_USERNAME is not set}"
: "${MONGODB_DATABASE:?MONGODB_DATABASE is not set}"

mkdir -p "${ARCHIVE_DIR}"

TEMP_DIR="$(mktemp -d)"

echo "Starting MongoDB backup..."

mongodump \
    --uri="${MONGODB_URI}" \
    --username="${MONGODB_USERNAME}" \
    --authenticationDatabase="admin" \
    --db="${MONGODB_DATABASE}" \
    --out="${TEMP_DIR}"

ARCHIVE_PATH="${ARCHIVE_DIR}/${MONGODB_DATABASE}_${TIMESTAMP}.tar.gz"

tar -czf "${ARCHIVE_PATH}" -C "${TEMP_DIR}" "${MONGODB_DATABASE}"

echo "Backup completed successfully."
echo "Archive: ${ARCHIVE_PATH}"
