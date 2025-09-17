#!/bin/bash

################################################################################
# ProspectForge Database-Only Backup Script
# Lightweight script for frequent database backups
################################################################################

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../configs/backup.env"

BACKUP_DIR="/var/backups/prospectforge/database"
DATE=$(date +%Y%m%d-%H%M%S)
LOG_FILE="/var/log/prospectforge-backup/database-$(date +%Y%m%d).log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "${LOG_FILE}"
}

################################################################################
# Database Backup
################################################################################

backup_database() {
    log "[INFO] Starting database backup..."

    # Create backup directory
    mkdir -p "${BACKUP_DIR}"

    local backup_file="${BACKUP_DIR}/db-${DATE}.sql"

    # PostgreSQL backup
    if [[ "${DB_TYPE}" == "postgresql" ]]; then
        if systemctl is-active --quiet postgresql; then
            PGPASSWORD="${DB_PASSWORD}" pg_dump \
                -h "${DB_HOST}" \
                -p "${DB_PORT}" \
                -U "${DB_USER}" \
                -d "${DB_NAME}" \
                -f "${backup_file}" \
                --no-owner \
                --no-privileges \
                --clean \
                --if-exists \
                --format=custom \
                --compress=9 \
                --verbose 2>&1 | tee -a "${LOG_FILE}"

            log "[SUCCESS] PostgreSQL backup completed"
        else
            log "[ERROR] PostgreSQL is not running"
            return 1
        fi
    fi

    # MySQL/MariaDB backup
    if [[ "${DB_TYPE}" == "mysql" ]]; then
        if systemctl is-active --quiet mysql || systemctl is-active --quiet mariadb; then
            mysqldump \
                -h "${DB_HOST}" \
                -P "${DB_PORT}" \
                -u "${DB_USER}" \
                -p"${DB_PASSWORD}" \
                --single-transaction \
                --routines \
                --triggers \
                --events \
                --add-drop-database \
                --databases "${DB_NAME}" | gzip -9 > "${backup_file}.gz"

            backup_file="${backup_file}.gz"
            log "[SUCCESS] MySQL backup completed"
        else
            log "[ERROR] MySQL/MariaDB is not running"
            return 1
        fi
    fi

    # SQLite backup
    if [[ "${DB_TYPE}" == "sqlite" ]]; then
        if [[ -f "${DB_PATH}" ]]; then
            sqlite3 "${DB_PATH}" ".backup '${backup_file}'"
            gzip -9 "${backup_file}"
            backup_file="${backup_file}.gz"
            log "[SUCCESS] SQLite backup completed"
        else
            log "[ERROR] SQLite database not found: ${DB_PATH}"
            return 1
        fi
    fi

    # Encrypt backup
    if [[ "${BACKUP_ENCRYPTION}" == "true" ]]; then
        log "[INFO] Encrypting backup..."
        openssl enc -aes-256-cbc -salt \
            -in "${backup_file}" \
            -out "${backup_file}.enc" \
            -pass file:"${SCRIPT_DIR}/../configs/encryption.key"
        rm -f "${backup_file}"
        backup_file="${backup_file}.enc"
    fi

    # Upload to clouds
    upload_to_clouds "${backup_file}"

    log "[SUCCESS] Database backup completed: ${backup_file}"
}

################################################################################
# Cloud Upload
################################################################################

upload_to_clouds() {
    local file=$1

    # Upload to Azure
    if [[ -n "${AZURE_STORAGE_ACCOUNT:-}" ]]; then
        log "[INFO] Uploading to Azure..."
        "${SCRIPT_DIR}/azure-backup.sh" perform_azure_backup "database" "" "$(basename "${file}")" || \
            log "[WARNING] Azure upload failed"
    fi

    # Upload to GCP
    if command -v gcloud &>/dev/null; then
        log "[INFO] Uploading to GCP..."
        "${SCRIPT_DIR}/gcp-backup.sh" perform_gcp_backup "database" "" "$(basename "${file}")" || \
            log "[WARNING] GCP upload failed"
    fi
}

################################################################################
# Cleanup
################################################################################

cleanup_old_backups() {
    log "[INFO] Cleaning up old database backups..."

    # Clean local backups older than 7 days
    find "${BACKUP_DIR}" -type f -name "db-*.sql*" -mtime +7 -delete

    log "[SUCCESS] Cleanup completed"
}

################################################################################
# Main
################################################################################

main() {
    log "========================================="
    log "Database Backup Started"
    log "========================================="

    backup_database
    cleanup_old_backups

    log "========================================="
    log "Database Backup Completed"
    log "========================================="
}

main "$@"