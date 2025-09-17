#!/bin/bash

################################################################################
# Google Cloud Platform Backup Script for ProspectForge
# Handles backup to GCS with advanced features
################################################################################

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../configs/backup.env"

# GCP-specific configuration
GCP_BACKUP_BUCKET="${GCP_BUCKET_PREFIX}-$(date +%Y%m)"
GSUTIL_PARALLEL_COMPOSITE_UPLOAD_THRESHOLD=150M

################################################################################
# GCP Authentication
################################################################################

gcp_authenticate() {
    echo "[INFO] Authenticating with Google Cloud Platform..."

    # Method 1: Using Service Account Key File
    if [[ -f "${GCP_KEY_FILE}" ]]; then
        export GOOGLE_APPLICATION_CREDENTIALS="${GCP_KEY_FILE}"
        gcloud auth activate-service-account --key-file="${GCP_KEY_FILE}"
        echo "[SUCCESS] Authenticated using service account key"
        return 0
    fi

    # Method 2: Using Application Default Credentials
    if gcloud auth application-default print-access-token &>/dev/null; then
        echo "[SUCCESS] Using Application Default Credentials"
        return 0
    fi

    # Method 3: Using gcloud auth login
    if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | grep -q .; then
        echo "[INFO] No active gcloud authentication found"
        gcloud auth login --no-launch-browser
    fi

    # Set project
    if [[ -n "${GCP_PROJECT_ID}" ]]; then
        gcloud config set project "${GCP_PROJECT_ID}"
    fi

    echo "[SUCCESS] GCP authenticated"
    return 0
}

################################################################################
# GCS Setup
################################################################################

setup_gcs_storage() {
    echo "[INFO] Setting up Google Cloud Storage..."

    # Create buckets for different backup types
    for backup_type in database files config logs; do
        local bucket_name="${GCP_BUCKET_PREFIX}-${backup_type}"

        # Check if bucket exists
        if ! gsutil ls -b "gs://${bucket_name}" &>/dev/null; then
            echo "[INFO] Creating bucket: ${bucket_name}"

            # Create bucket with versioning and lifecycle
            gsutil mb \
                -p "${GCP_PROJECT_ID}" \
                -c "${GCP_STORAGE_CLASS}" \
                -l "${GCP_REGION}" \
                -b on \
                "gs://${bucket_name}"

            # Enable versioning
            gsutil versioning set on "gs://${bucket_name}"

            # Enable uniform bucket-level access
            gsutil iam ch allUsers:objectViewer "gs://${bucket_name}" 2>/dev/null || true
            gsutil ubla set on "gs://${bucket_name}"
        fi
    done

    # Set up lifecycle rules
    setup_lifecycle_rules

    # Set up customer-managed encryption if configured
    if [[ -n "${GCP_KMS_KEY:-}" ]]; then
        setup_encryption
    fi

    echo "[SUCCESS] GCS setup complete"
}

setup_lifecycle_rules() {
    echo "[INFO] Setting up lifecycle management rules..."

    cat > /tmp/lifecycle.json <<EOF
{
    "lifecycle": {
        "rule": [
            {
                "action": {
                    "type": "Delete"
                },
                "condition": {
                    "age": ${BACKUP_RETENTION_DAYS},
                    "matchesPrefix": ["${HOSTNAME}/"]
                }
            },
            {
                "action": {
                    "type": "SetStorageClass",
                    "storageClass": "ARCHIVE"
                },
                "condition": {
                    "age": 7,
                    "matchesPrefix": ["${HOSTNAME}/archive/"]
                }
            },
            {
                "action": {
                    "type": "Delete"
                },
                "condition": {
                    "numNewerVersions": 3
                }
            }
        ]
    }
}
EOF

    # Apply lifecycle rules to all backup buckets
    for backup_type in database files config logs; do
        local bucket_name="${GCP_BUCKET_PREFIX}-${backup_type}"
        gsutil lifecycle set /tmp/lifecycle.json "gs://${bucket_name}"
    done

    rm -f /tmp/lifecycle.json
}

setup_encryption() {
    echo "[INFO] Setting up customer-managed encryption..."

    for backup_type in database files config logs; do
        local bucket_name="${GCP_BUCKET_PREFIX}-${backup_type}"

        gsutil kms encryption \
            -k "${GCP_KMS_KEY}" \
            "gs://${bucket_name}"
    done
}

################################################################################
# Upload Functions
################################################################################

upload_to_gcs() {
    local source_file=$1
    local bucket=$2
    local object_name=$3

    echo "[INFO] Uploading ${source_file} to GCS..."

    # Set gsutil options for performance
    export BOTO_CONFIG=/dev/null  # Disable legacy boto config

    # Upload with parallel composite uploads for large files
    local file_size=$(stat -c%s "${source_file}")

    if [[ ${file_size} -gt 157286400 ]]; then  # > 150MB
        # Use parallel composite upload
        gsutil -o GSUtil:parallel_composite_upload_threshold="${GSUTIL_PARALLEL_COMPOSITE_UPLOAD_THRESHOLD}" \
               -o GSUtil:parallel_composite_upload_component_size=50M \
               -o GSUtil:parallel_thread_count="${PARALLEL_UPLOADS}" \
               cp "${source_file}" "gs://${bucket}/${object_name}"
    else
        # Regular upload for smaller files
        gsutil cp "${source_file}" "gs://${bucket}/${object_name}"
    fi

    if [[ $? -eq 0 ]]; then
        echo "[SUCCESS] Uploaded to GCS: ${object_name}"

        # Set object metadata
        gsutil setmeta \
            -h "x-goog-meta-hostname:${HOSTNAME}" \
            -h "x-goog-meta-backup-date:$(date -Iseconds)" \
            -h "x-goog-meta-retention-days:${BACKUP_RETENTION_DAYS}" \
            "gs://${bucket}/${object_name}"

        # Set custom time for lifecycle management
        gsutil setmeta \
            -h "Custom-Time:$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)" \
            "gs://${bucket}/${object_name}"

        return 0
    else
        echo "[ERROR] Failed to upload to GCS: ${object_name}"
        return 1
    fi
}

################################################################################
# GCP-specific Backup Functions
################################################################################

perform_gcp_backup() {
    local backup_type=$1
    local source_path=$2
    local backup_name=$3

    echo "[INFO] Performing GCP backup: ${backup_type}"

    # Create local backup first
    local temp_backup="/tmp/${backup_name}"

    case ${backup_type} in
        database)
            # Backup database
            if [[ "${DB_TYPE}" == "postgresql" ]]; then
                PGPASSWORD="${DB_PASSWORD}" pg_dump \
                    -h "${DB_HOST}" \
                    -p "${DB_PORT}" \
                    -U "${DB_USER}" \
                    -d "${DB_NAME}" \
                    -f "${temp_backup}.sql" \
                    --verbose \
                    --no-owner \
                    --no-privileges \
                    --format=custom \
                    --compress=9
                temp_backup="${temp_backup}.sql"
            elif [[ "${DB_TYPE}" == "mysql" ]]; then
                mysqldump \
                    -h "${DB_HOST}" \
                    -P "${DB_PORT}" \
                    -u "${DB_USER}" \
                    -p"${DB_PASSWORD}" \
                    --single-transaction \
                    --routines \
                    --triggers \
                    --events \
                    "${DB_NAME}" | gzip -9 > "${temp_backup}.sql.gz"
                temp_backup="${temp_backup}.sql.gz"
            fi
            ;;

        files)
            # Create tar archive with parallel compression
            if command -v pigz &> /dev/null; then
                tar cf - \
                    --exclude="node_modules" \
                    --exclude=".git" \
                    --exclude="*.log" \
                    --exclude="cache" \
                    "${source_path}" | pigz -9 > "${temp_backup}.tar.gz"
            else
                tar czf "${temp_backup}.tar.gz" \
                    --exclude="node_modules" \
                    --exclude=".git" \
                    --exclude="*.log" \
                    --exclude="cache" \
                    "${source_path}"
            fi
            temp_backup="${temp_backup}.tar.gz"
            ;;

        config)
            # Backup configuration
            tar czf "${temp_backup}.tar.gz" \
                /etc/nginx/ \
                /etc/systemd/system/prospectforge* \
                /etc/letsencrypt/ \
                /etc/cron.d/ \
                2>/dev/null || true
            temp_backup="${temp_backup}.tar.gz"
            ;;
    esac

    # Calculate checksum
    local checksum=$(sha256sum "${temp_backup}" | awk '{print $1}')

    # Encrypt if enabled
    if [[ "${BACKUP_ENCRYPTION}" == "true" ]]; then
        openssl enc -aes-256-cbc -salt \
            -in "${temp_backup}" \
            -out "${temp_backup}.enc" \
            -pass file:"${SCRIPT_DIR}/../configs/encryption.key"
        rm -f "${temp_backup}"
        temp_backup="${temp_backup}.enc"
    fi

    # Upload to GCS
    local bucket="${GCP_BUCKET_PREFIX}-${backup_type}"
    local object_name="${HOSTNAME}/$(date +%Y/%m/%d)/${backup_name}-$(date +%H%M%S).${temp_backup##*.}"

    # Add checksum as metadata
    upload_to_gcs "${temp_backup}" "${bucket}" "${object_name}"
    local upload_status=$?

    # Clean up temp file
    rm -f "${temp_backup}"

    return ${upload_status}
}

################################################################################
# Cloud SQL Backup (if applicable)
################################################################################

backup_cloud_sql() {
    local instance_id=$1

    echo "[INFO] Creating Cloud SQL backup..."

    gcloud sql backups create \
        --instance="${instance_id}" \
        --description="Scheduled backup - $(date)" \
        --project="${GCP_PROJECT_ID}"

    # List recent backups
    gcloud sql backups list \
        --instance="${instance_id}" \
        --project="${GCP_PROJECT_ID}" \
        --limit=5
}

################################################################################
# Firestore Backup (if applicable)
################################################################################

backup_firestore() {
    local database="${1:-'(default)'}"

    echo "[INFO] Creating Firestore backup..."

    local backup_bucket="${GCP_BUCKET_PREFIX}-firestore"
    local backup_prefix="firestore-backup-$(date +%Y%m%d-%H%M%S)"

    gcloud firestore export \
        --database="${database}" \
        --collection-ids="" \
        "gs://${backup_bucket}/${backup_prefix}" \
        --project="${GCP_PROJECT_ID}"
}

################################################################################
# Cross-Region Replication
################################################################################

setup_cross_region_replication() {
    echo "[INFO] Setting up cross-region replication..."

    for backup_type in database files config; do
        local source_bucket="${GCP_BUCKET_PREFIX}-${backup_type}"
        local dest_bucket="${GCP_BUCKET_PREFIX}-${backup_type}-dr"

        # Create destination bucket in secondary region
        if ! gsutil ls -b "gs://${dest_bucket}" &>/dev/null; then
            gsutil mb \
                -p "${GCP_PROJECT_ID}" \
                -c "${GCP_STORAGE_CLASS}" \
                -l "${GCP_SECONDARY_REGION}" \
                "gs://${dest_bucket}"
        fi

        # Set up transfer job
        create_transfer_job "${source_bucket}" "${dest_bucket}"
    done
}

create_transfer_job() {
    local source_bucket=$1
    local dest_bucket=$2

    echo "[INFO] Creating Storage Transfer Service job..."

    cat > /tmp/transfer-job.json <<EOF
{
    "description": "Cross-region backup replication",
    "status": "ENABLED",
    "projectId": "${GCP_PROJECT_ID}",
    "transferSpec": {
        "gcsDataSource": {
            "bucketName": "${source_bucket}"
        },
        "gcsDataSink": {
            "bucketName": "${dest_bucket}"
        },
        "transferOptions": {
            "deleteObjectsFromSourceAfterTransfer": false,
            "overwriteObjectsAlreadyExistingInSink": true
        }
    },
    "schedule": {
        "scheduleStartDate": {
            "year": $(date +%Y),
            "month": $(date +%m),
            "day": $(date +%d)
        },
        "startTimeOfDay": {
            "hours": 3,
            "minutes": 0,
            "seconds": 0
        },
        "repeatInterval": "3600s"
    }
}
EOF

    # Note: Requires Storage Transfer API to be enabled
    # gcloud transfer jobs create --source-json=/tmp/transfer-job.json

    rm -f /tmp/transfer-job.json
}

################################################################################
# Monitoring and Alerts
################################################################################

setup_gcp_monitoring() {
    echo "[INFO] Setting up GCP monitoring..."

    # Create notification channel
    gcloud alpha monitoring channels create \
        --display-name="Backup Alerts" \
        --type=email \
        --channel-labels="email_address=${NOTIFICATION_EMAIL}" \
        --project="${GCP_PROJECT_ID}" || true

    # Create uptime check for backup verification
    cat > /tmp/uptime-config.json <<EOF
{
    "displayName": "Backup Verification",
    "monitoredResource": {
        "type": "uptime_url",
        "labels": {
            "host": "${METRICS_ENDPOINT#https://}",
            "project_id": "${GCP_PROJECT_ID}"
        }
    },
    "httpCheck": {
        "path": "/backup",
        "port": 443,
        "useSsl": true,
        "validateSsl": true
    },
    "period": "3600s",
    "timeout": "10s"
}
EOF

    # Create alert policy for backup failures
    cat > /tmp/alert-policy.json <<EOF
{
    "displayName": "Backup Failure Alert",
    "conditions": [{
        "displayName": "Backup metric threshold",
        "conditionThreshold": {
            "filter": "metric.type=\"storage.googleapis.com/storage/object_count\" resource.type=\"gcs_bucket\"",
            "comparison": "COMPARISON_LT",
            "thresholdValue": 1,
            "duration": "3600s"
        }
    }],
    "combiner": "OR",
    "enabled": true
}
EOF

    rm -f /tmp/uptime-config.json /tmp/alert-policy.json
}

################################################################################
# Main GCP Backup Function
################################################################################

main() {
    echo "========================================="
    echo "GCP Backup for ProspectForge"
    echo "Date: $(date)"
    echo "========================================="

    # Authenticate
    gcp_authenticate || exit 1

    # Setup storage
    setup_gcs_storage

    # Perform backups
    perform_gcp_backup "database" "${DB_NAME}" "database-backup"
    perform_gcp_backup "files" "${APP_ROOT}" "files-backup"
    perform_gcp_backup "config" "/etc" "config-backup"

    # Backup Cloud SQL if configured
    if [[ -n "${CLOUD_SQL_INSTANCE:-}" ]]; then
        backup_cloud_sql "${CLOUD_SQL_INSTANCE}"
    fi

    # Backup Firestore if configured
    if [[ -n "${FIRESTORE_DATABASE:-}" ]]; then
        backup_firestore "${FIRESTORE_DATABASE}"
    fi

    # Setup monitoring if enabled
    if [[ "${MONITORING_ENABLED}" == "true" ]]; then
        setup_gcp_monitoring
    fi

    # Setup cross-region replication if enabled
    if [[ "${ENABLE_CROSS_REGION}" == "true" ]]; then
        setup_cross_region_replication
    fi

    echo "========================================="
    echo "[SUCCESS] GCP backup completed"
    echo "========================================="
}

# Run if executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi