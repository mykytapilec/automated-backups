#!/usr/bin/env bash

set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${PROJECT_ROOT}/.env"
BACKUP_DIR="${PROJECT_ROOT}/backups"
ARCHIVE_DIR="${BACKUP_DIR}/archives"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"

R2_BUCKET_NAME="${R2_BUCKET_NAME:-automated-backups}"

TEMP_DIR=""
ARCHIVE_PATH=""
ARCHIVE_CREATED=0

cleanup() {
    local exit_code=$?

    if [[ -n "${TEMP_DIR}" && -d "${TEMP_DIR}" ]]; then
        rm -rf "${TEMP_DIR}"
    fi

    if [[ "${exit_code}" -ne 0 && "${ARCHIVE_CREATED}" -eq 0 && -n "${ARCHIVE_PATH}" && -f "${ARCHIVE_PATH}" ]]; then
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

for command in mongodump tar aws python3; do
    command -v "${command}" >/dev/null 2>&1 || error "${command} is not installed."
done

: "${MONGODB_URI:?MONGODB_URI is not set}"
: "${MONGODB_USERNAME:?MONGODB_USERNAME is not set}"
: "${MONGODB_DATABASE:?MONGODB_DATABASE is not set}"
: "${R2_ACCESS_KEY_ID:?R2_ACCESS_KEY_ID is not set}"
: "${R2_SECRET_ACCESS_KEY:?R2_SECRET_ACCESS_KEY is not set}"
: "${R2_ENDPOINT_URL:?R2_ENDPOINT_URL is not set}"

export AWS_ACCESS_KEY_ID="${R2_ACCESS_KEY_ID}"
export AWS_SECRET_ACCESS_KEY="${R2_SECRET_ACCESS_KEY}"
export AWS_DEFAULT_REGION="auto"

mkdir -p "${ARCHIVE_DIR}"

TEMP_DIR="$(mktemp -d)"

MONGODUMP_CONFIG="${TEMP_DIR}/mongodump.yml"

MONGODUMP_ARGS=(
    "--uri=${MONGODB_URI}"
    "--username=${MONGODB_USERNAME}"
    "--authenticationDatabase=admin"
    "--db=${MONGODB_DATABASE}"
    "--out=${TEMP_DIR}"
)

if [[ -n "${MONGODB_PASSWORD:-}" ]]; then
    printf 'password: %s\n' "$(printf '%s' "${MONGODB_PASSWORD}" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))')" > "${MONGODUMP_CONFIG}"
    chmod 600 "${MONGODUMP_CONFIG}"

    MONGODUMP_ARGS+=(--config="${MONGODUMP_CONFIG}")
fi

echo "Starting MongoDB backup..."

mongodump "${MONGODUMP_ARGS[@]}"

ARCHIVE_PATH="${ARCHIVE_DIR}/${MONGODB_DATABASE}_${TIMESTAMP}.tar.gz"

tar -czf "${ARCHIVE_PATH}" -C "${TEMP_DIR}" "${MONGODB_DATABASE}"

ARCHIVE_CREATED=1

echo "Backup archive created successfully."
echo "Archive: ${ARCHIVE_PATH}"

echo "Uploading backup to Cloudflare R2..."

aws s3 cp \
    "${ARCHIVE_PATH}" \
    "s3://${R2_BUCKET_NAME}/$(basename "${ARCHIVE_PATH}")" \
    --endpoint-url "${R2_ENDPOINT_URL}"

echo "Backup uploaded successfully."
