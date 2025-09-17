#!/bin/bash

################################################################################
# ProspectForge Old Backup Cleanup Script
# Manages retention policies across local and cloud storage
################################################################################

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../configs/backup.env"

LOG_FILE="/var/log/prospectforge-backup/cleanup-$(date +%Y%m%d).log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "${LOG_FILE}"
}

################################################################################
# Local Cleanup
################################################################################

cleanup_local_backups() {
    log "[INFO] Cleaning up local backups older than ${BACKUP_RETENTION_DAYS} days..."

    local deleted_count=0
    local freed_space=0

    # Calculate space before cleanup
    local space_before=$(du -sb /var/backups/prospectforge 2>/dev/null | cut -f1)

    # Clean up old backup files
    while IFS= read -r -d '' file; do
        local file_size=$(stat -c%s "${file}")
        rm -f "${file}"
        ((deleted_count++))
        ((freed_space+=file_size))
        log "[DELETE] Removed: ${file} ($(numfmt --to=iec ${file_size}))"
    done < <(find /var/backups/prospectforge -type f \( -name "*.enc" -o -name "*.gz" -o -name "*.tar" \) -mtime +${BACKUP_RETENTION_DAYS} -print0)

    # Calculate space after cleanup
    local space_after=$(du -sb /var/backups/prospectforge 2>/dev/null | cut -f1)
    local total_freed=$((space_before - space_after))

    log "[SUCCESS] Local cleanup completed: ${deleted_count} files, $(numfmt --to=iec ${total_freed}) freed"
}

################################################################################
# Azure Cleanup
################################################################################

cleanup_azure_backups() {
    log "[INFO] Cleaning up Azure backups..."

    if [[ -z "${AZURE_STORAGE_ACCOUNT:-}" ]]; then
        log "[SKIP] Azure not configured"
        return 0
    fi

    # Calculate cutoff date
    local cutoff_date=$(date -d "${BACKUP_RETENTION_DAYS} days ago" '+%Y-%m-%dT%H:%M:%SZ')

    local deleted_count=0

    for container_type in database files config; do
        local container="${AZURE_CONTAINER_PREFIX}-${container_type}"

        # List old blobs
        local old_blobs=$(az storage blob list \
            --account-name "${AZURE_STORAGE_ACCOUNT}" \
            --container-name "${container}" \
            --query "[?properties.lastModified < '${cutoff_date}'].name" \
            -o tsv 2>/dev/null || echo "")

        if [[ -n "${old_blobs}" ]]; then
            while IFS= read -r blob_name; do
                az storage blob delete \
                    --account-name "${AZURE_STORAGE_ACCOUNT}" \
                    --container-name "${container}" \
                    --name "${blob_name}" 2>/dev/null

                if [[ $? -eq 0 ]]; then
                    ((deleted_count++))
                    log "[DELETE] Azure: ${container}/${blob_name}"
                fi
            done <<< "${old_blobs}"
        fi
    done

    log "[SUCCESS] Azure cleanup completed: ${deleted_count} blobs deleted"
}

################################################################################
# GCP Cleanup
################################################################################

cleanup_gcp_backups() {
    log "[INFO] Cleaning up GCP backups..."

    if ! command -v gsutil &>/dev/null; then
        log "[SKIP] GCP tools not installed"
        return 0
    fi

    local deleted_count=0
    local cutoff_timestamp=$(date -d "${BACKUP_RETENTION_DAYS} days ago" +%s)

    for backup_type in database files config; do
        local bucket="${GCP_BUCKET_PREFIX}-${backup_type}"

        # List and delete old objects
        gsutil ls -l "gs://${bucket}/**" 2>/dev/null | \
            grep -v "^TOTAL" | \
            while read -r size date time url; do
                if [[ "${url}" == gs://* ]]; then
                    # Parse date and convert to timestamp
                    local file_timestamp=$(date -d "${date} ${time}" +%s 2>/dev/null || echo 0)

                    if [[ ${file_timestamp} -lt ${cutoff_timestamp} && ${file_timestamp} -gt 0 ]]; then
                        gsutil rm "${url}" 2>/dev/null
                        if [[ $? -eq 0 ]]; then
                            ((deleted_count++))
                            log "[DELETE] GCP: ${url}"
                        fi
                    fi
                fi
            done
    done

    log "[SUCCESS] GCP cleanup completed: ${deleted_count} objects deleted"
}

################################################################################
# Archive Management
################################################################################

archive_important_backups() {
    log "[INFO] Archiving important backups..."

    # Archive monthly backups (keep first backup of each month)
    local archive_dir="/var/backups/prospectforge/archive"
    mkdir -p "${archive_dir}"

    # Find first backup of each month
    for month_dir in $(find /var/backups/prospectforge -type d -name "20[0-9][0-9][0-9][0-9]" | sort -u); do
        local first_backup=$(find "${month_dir}" -type f \( -name "*.enc" -o -name "*.gz" \) | sort | head -1)

        if [[ -n "${first_backup}" ]]; then
            local archive_name="${archive_dir}/$(basename "${month_dir}")-monthly.tar.gz"

            if [[ ! -f "${archive_name}" ]]; then
                tar czf "${archive_name}" "${first_backup}"
                log "[ARCHIVE] Created monthly archive: ${archive_name}"
            fi
        fi
    done

    log "[SUCCESS] Archiving completed"
}

################################################################################
# Storage Analysis
################################################################################

analyze_storage() {
    log "[INFO] Analyzing backup storage..."

    echo "=========================================" | tee -a "${LOG_FILE}"
    echo "BACKUP STORAGE ANALYSIS" | tee -a "${LOG_FILE}"
    echo "=========================================" | tee -a "${LOG_FILE}"

    # Local storage
    echo "" | tee -a "${LOG_FILE}"
    echo "LOCAL STORAGE:" | tee -a "${LOG_FILE}"
    echo "--------------" | tee -a "${LOG_FILE}"

    for backup_type in database files config archive; do
        local dir="/var/backups/prospectforge/${backup_type}"
        if [[ -d "${dir}" ]]; then
            local size=$(du -sh "${dir}" 2>/dev/null | cut -f1)
            local count=$(find "${dir}" -type f | wc -l)
            printf "  %-10s: %6s (%d files)\n" "${backup_type}" "${size}" "${count}" | tee -a "${LOG_FILE}"
        fi
    done

    local total_size=$(du -sh /var/backups/prospectforge 2>/dev/null | cut -f1)
    echo "--------------" | tee -a "${LOG_FILE}"
    echo "  Total: ${total_size}" | tee -a "${LOG_FILE}"

    # Disk usage
    echo "" | tee -a "${LOG_FILE}"
    echo "DISK USAGE:" | tee -a "${LOG_FILE}"
    df -h /var/backups | tee -a "${LOG_FILE}"

    # Azure storage (if configured)
    if [[ -n "${AZURE_STORAGE_ACCOUNT:-}" ]]; then
        echo "" | tee -a "${LOG_FILE}"
        echo "AZURE STORAGE:" | tee -a "${LOG_FILE}"
        echo "--------------" | tee -a "${LOG_FILE}"

        for container_type in database files config; do
            local container="${AZURE_CONTAINER_PREFIX}-${container_type}"
            local blob_count=$(az storage blob list \
                --account-name "${AZURE_STORAGE_ACCOUNT}" \
                --container-name "${container}" \
                --query "length(@)" -o tsv 2>/dev/null || echo "0")
            printf "  %-10s: %d blobs\n" "${container_type}" "${blob_count}" | tee -a "${LOG_FILE}"
        done
    fi

    # GCP storage (if configured)
    if command -v gsutil &>/dev/null; then
        echo "" | tee -a "${LOG_FILE}"
        echo "GCP STORAGE:" | tee -a "${LOG_FILE}"
        echo "--------------" | tee -a "${LOG_FILE}"

        for backup_type in database files config; do
            local bucket="${GCP_BUCKET_PREFIX}-${backup_type}"
            local object_count=$(gsutil ls "gs://${bucket}" 2>/dev/null | wc -l)
            printf "  %-10s: %d objects\n" "${backup_type}" "${object_count}" | tee -a "${LOG_FILE}"
        done
    fi

    echo "=========================================" | tee -a "${LOG_FILE}"
}

################################################################################
# Optimization
################################################################################

optimize_storage() {
    log "[INFO] Optimizing backup storage..."

    # Compress uncompressed backups
    find /var/backups/prospectforge -type f -name "*.sql" -o -name "*.tar" | while read -r file; do
        if [[ ! -f "${file}.gz" ]]; then
            log "[COMPRESS] Compressing ${file}..."
            gzip -9 "${file}"
        fi
    done

    # Remove empty directories
    find /var/backups/prospectforge -type d -empty -delete

    # Deduplicate identical files (using hardlinks)
    if command -v fdupes &>/dev/null; then
        fdupes -r -1 -L /var/backups/prospectforge 2>/dev/null || true
    fi

    log "[SUCCESS] Storage optimization completed"
}

################################################################################
# Report Generation
################################################################################

generate_cleanup_report() {
    local report_file="/var/log/prospectforge-backup/cleanup-report-$(date +%Y%m%d).json"

    cat > "${report_file}" <<EOF
{
    "cleanup_date": "$(date -Iseconds)",
    "retention_days": ${BACKUP_RETENTION_DAYS},
    "storage_analysis": {
        "local": {
            "total_size": "$(du -sh /var/backups/prospectforge 2>/dev/null | cut -f1)",
            "file_count": $(find /var/backups/prospectforge -type f | wc -l),
            "oldest_backup": "$(find /var/backups/prospectforge -type f -printf '%T+ %p\n' | sort | head -1 | cut -d' ' -f1)",
            "newest_backup": "$(find /var/backups/prospectforge -type f -printf '%T+ %p\n' | sort -r | head -1 | cut -d' ' -f1)"
        }
    },
    "next_cleanup": "$(date -d tomorrow +%Y-%m-%d) 04:00:00"
}
EOF

    log "[SUCCESS] Cleanup report generated: ${report_file}"
}

################################################################################
# Main
################################################################################

main() {
    log "========================================="
    log "Backup Cleanup Started"
    log "========================================="

    # Perform cleanup
    cleanup_local_backups
    cleanup_azure_backups
    cleanup_gcp_backups

    # Archive important backups
    archive_important_backups

    # Optimize storage
    optimize_storage

    # Analyze storage
    analyze_storage

    # Generate report
    generate_cleanup_report

    log "========================================="
    log "Backup Cleanup Completed"
    log "========================================="
}

main "$@"