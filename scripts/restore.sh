#!/usr/bin/env bash

set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${PROJECT_ROOT}/.env"
R2_BUCKET_NAME="${R2_BUCKET_NAME:-automated-backups}"

TEMP_DIR=""
MONGORESTORE_CONFIG=""

cleanup() {
    if [[ -n "${TEMP_DIR}" && -d "${TEMP_DIR}" ]]; then
        rm -rf "${TEMP_DIR}"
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

for command in aws mongorestore tar gzip python3; do
    command -v "${command}" >/dev/null 2>&1 || error "${command} is not installed."
done

: "${MONGODB_URI:?MONGODB_URI is not set}"
: "${MONGODB_USERNAME:?MONGODB_USERNAME is not set}"
: "${MONGODB_DATABASE:?MONGODB_DATABASE is not set}"
: "${R2_ACCESS_KEY_ID:?R2_ACCESS_KEY_ID is not set}"
: "${R2_SECRET_ACCESS_KEY:?R2_SECRET_ACCESS_KEY is not set}"
: "${R2_ENDPOINT_URL:?R2_ENDPOINT_URL is not set}"

if [[ "$#" -ne 1 ]]; then
    error "Usage: $0 <backup-archive.tar.gz>"
fi

ARCHIVE_NAME="$1"

if [[ "${ARCHIVE_NAME}" == */* || "${ARCHIVE_NAME}" != *.tar.gz ]]; then
    error "Provide a valid .tar.gz archive filename without a directory path."
fi

export AWS_ACCESS_KEY_ID="${R2_ACCESS_KEY_ID}"
export AWS_SECRET_ACCESS_KEY="${R2_SECRET_ACCESS_KEY}"
export AWS_DEFAULT_REGION="auto"

TEMP_DIR="$(mktemp -d)"

ARCHIVE_PATH="${TEMP_DIR}/${ARCHIVE_NAME}"
EXTRACT_DIR="${TEMP_DIR}/extracted"

echo "Downloading backup from Cloudflare R2..."

aws s3 cp \
    "s3://${R2_BUCKET_NAME}/${ARCHIVE_NAME}" \
    "${ARCHIVE_PATH}" \
    --endpoint-url "${R2_ENDPOINT_URL}"

echo "Checking archive integrity..."

gzip -t "${ARCHIVE_PATH}" || error "Backup archive is corrupted."

mkdir -p "${EXTRACT_DIR}"

tar -xzf "${ARCHIVE_PATH}" -C "${EXTRACT_DIR}"

RESTORE_SOURCE="${EXTRACT_DIR}/${MONGODB_DATABASE}"

[[ -d "${RESTORE_SOURCE}" ]] || error "Database directory not found in backup archive."

echo
echo "Restore confirmation required."
echo "Database: ${MONGODB_DATABASE}"
echo "Archive: ${ARCHIVE_NAME}"
echo "WARNING: Existing collections will be dropped before restoration."
echo

read -r -p "Type RESTORE to continue: " CONFIRMATION

if [[ "${CONFIRMATION}" != "RESTORE" ]]; then
    echo "Restore cancelled."
    exit 0
fi

MONGORESTORE_ARGS=(
    "--uri=${MONGODB_URI}"
    "--username=${MONGODB_USERNAME}"
    "--authenticationDatabase=admin"
    "--nsInclude=${MONGODB_DATABASE}.*"
    "--drop"
)

if [[ -n "${MONGODB_PASSWORD:-}" ]]; then
    MONGORESTORE_CONFIG="${TEMP_DIR}/mongorestore.yml"

    printf 'password: %s\n' "$(printf '%s' "${MONGODB_PASSWORD}" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))')" > "${MONGORESTORE_CONFIG}"
    chmod 600 "${MONGORESTORE_CONFIG}"

    MONGORESTORE_ARGS+=(--config="${MONGORESTORE_CONFIG}")
fi

echo "Starting MongoDB restore..."

mongorestore \
    "${MONGORESTORE_ARGS[@]}" \
    "${RESTORE_SOURCE}"

echo "Database restored successfully."
