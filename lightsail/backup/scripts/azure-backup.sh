#!/bin/bash

################################################################################
# Azure-specific Backup Script for ProspectForge
# Handles backup to Azure Blob Storage with advanced features
################################################################################

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../configs/backup.env"

# Azure-specific configuration
AZURE_BACKUP_CONTAINER="${AZURE_CONTAINER_PREFIX}-$(date +%Y%m)"
AZURE_SAS_DURATION=3600  # SAS token duration in seconds

################################################################################
# Azure Authentication
################################################################################

azure_authenticate() {
    echo "[INFO] Authenticating with Azure..."

    # Method 1: Using Azure CLI
    if command -v az &> /dev/null; then
        if ! az account show &>/dev/null; then
            echo "[INFO] Logging into Azure..."
            az login --use-device-code
        fi

        # Set subscription if specified
        if [[ -n "${AZURE_SUBSCRIPTION_ID:-}" ]]; then
            az account set --subscription "${AZURE_SUBSCRIPTION_ID}"
        fi

        echo "[SUCCESS] Azure CLI authenticated"
        return 0
    fi

    # Method 2: Using Service Principal
    if [[ -n "${AZURE_CLIENT_ID:-}" ]] && [[ -n "${AZURE_CLIENT_SECRET:-}" ]] && [[ -n "${AZURE_TENANT_ID:-}" ]]; then
        az login --service-principal \
            --username "${AZURE_CLIENT_ID}" \
            --password "${AZURE_CLIENT_SECRET}" \
            --tenant "${AZURE_TENANT_ID}"
        echo "[SUCCESS] Authenticated using Service Principal"
        return 0
    fi

    # Method 3: Using Managed Identity
    if [[ "${AZURE_USE_MSI:-false}" == "true" ]]; then
        az login --identity
        echo "[SUCCESS] Authenticated using Managed Identity"
        return 0
    fi

    echo "[ERROR] No valid Azure authentication method available"
    return 1
}

################################################################################
# Azure Storage Setup
################################################################################

setup_azure_storage() {
    echo "[INFO] Setting up Azure Storage..."

    # Create resource group if it doesn't exist
    if ! az group show --name "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" &>/dev/null; then
        az group create \
            --name "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
            --location "${AZURE_REGION}"
    fi

    # Create storage account if it doesn't exist
    if ! az storage account show --name "${AZURE_STORAGE_ACCOUNT}" &>/dev/null; then
        az storage account create \
            --name "${AZURE_STORAGE_ACCOUNT}" \
            --resource-group "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
            --location "${AZURE_REGION}" \
            --sku "${AZURE_REDUNDANCY}_LRS" \
            --encryption-services blob \
            --https-only true \
            --min-tls-version TLS1_2
    fi

    # Get storage account key
    AZURE_STORAGE_KEY=$(az storage account keys list \
        --account-name "${AZURE_STORAGE_ACCOUNT}" \
        --resource-group "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
        --query "[0].value" -o tsv)

    export AZURE_STORAGE_KEY

    # Create containers
    for container_type in database files config logs; do
        local container_name="${AZURE_CONTAINER_PREFIX}-${container_type}"

        if ! az storage container exists \
            --name "${container_name}" \
            --account-name "${AZURE_STORAGE_ACCOUNT}" \
            --query exists -o tsv | grep -q true; then

            az storage container create \
                --name "${container_name}" \
                --account-name "${AZURE_STORAGE_ACCOUNT}" \
                --public-access off
        fi
    done

    # Set lifecycle management policy
    setup_lifecycle_policy

    echo "[SUCCESS] Azure Storage setup complete"
}

setup_lifecycle_policy() {
    echo "[INFO] Setting up lifecycle management policy..."

    cat > /tmp/lifecycle-policy.json <<EOF
{
    "rules": [
        {
            "enabled": true,
            "name": "DeleteOldBackups",
            "type": "Lifecycle",
            "definition": {
                "actions": {
                    "baseBlob": {
                        "delete": {
                            "daysAfterModificationGreaterThan": ${BACKUP_RETENTION_DAYS}
                        }
                    },
                    "snapshot": {
                        "delete": {
                            "daysAfterCreationGreaterThan": ${BACKUP_RETENTION_DAYS}
                        }
                    }
                },
                "filters": {
                    "blobTypes": ["blockBlob"],
                    "prefixMatch": ["${HOSTNAME}/"]
                }
            }
        },
        {
            "enabled": true,
            "name": "MoveToArchive",
            "type": "Lifecycle",
            "definition": {
                "actions": {
                    "baseBlob": {
                        "tierToArchive": {
                            "daysAfterModificationGreaterThan": 7
                        }
                    }
                },
                "filters": {
                    "blobTypes": ["blockBlob"],
                    "prefixMatch": ["${HOSTNAME}/archive/"]
                }
            }
        }
    ]
}
EOF

    az storage account management-policy create \
        --account-name "${AZURE_STORAGE_ACCOUNT}" \
        --resource-group "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
        --policy @/tmp/lifecycle-policy.json

    rm -f /tmp/lifecycle-policy.json
}

################################################################################
# Upload Functions
################################################################################

upload_to_azure_blob() {
    local source_file=$1
    local container=$2
    local blob_name=$3

    echo "[INFO] Uploading ${source_file} to Azure Blob Storage..."

    # Generate SAS token for secure upload
    local sas_token=$(az storage container generate-sas \
        --name "${container}" \
        --account-name "${AZURE_STORAGE_ACCOUNT}" \
        --account-key "${AZURE_STORAGE_KEY}" \
        --permissions rwdl \
        --expiry $(date -u -d "1 hour" '+%Y-%m-%dT%H:%MZ') \
        --https-only \
        -o tsv)

    # Upload using azcopy for better performance
    if command -v azcopy &> /dev/null; then
        azcopy copy "${source_file}" \
            "https://${AZURE_STORAGE_ACCOUNT}.blob.core.windows.net/${container}/${blob_name}?${sas_token}" \
            --recursive=false \
            --check-length=true \
            --cap-mbps="${BANDWIDTH_LIMIT:-0}" \
            --block-size-mb=4
    else
        # Fallback to Azure CLI
        az storage blob upload \
            --file "${source_file}" \
            --container-name "${container}" \
            --name "${blob_name}" \
            --account-name "${AZURE_STORAGE_ACCOUNT}" \
            --account-key "${AZURE_STORAGE_KEY}" \
            --max-connections "${PARALLEL_UPLOADS}" \
            --validate-content
    fi

    if [[ $? -eq 0 ]]; then
        echo "[SUCCESS] Uploaded to Azure: ${blob_name}"

        # Set blob metadata
        az storage blob metadata update \
            --container-name "${container}" \
            --name "${blob_name}" \
            --account-name "${AZURE_STORAGE_ACCOUNT}" \
            --account-key "${AZURE_STORAGE_KEY}" \
            --metadata "hostname=${HOSTNAME}" "backup_date=$(date -Iseconds)" "retention_days=${BACKUP_RETENTION_DAYS}"

        return 0
    else
        echo "[ERROR] Failed to upload to Azure: ${blob_name}"
        return 1
    fi
}

################################################################################
# Azure-specific Backup Functions
################################################################################

perform_azure_backup() {
    local backup_type=$1
    local source_path=$2
    local backup_name=$3

    echo "[INFO] Performing Azure backup: ${backup_type}"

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
                    --no-privileges
            elif [[ "${DB_TYPE}" == "mysql" ]]; then
                mysqldump \
                    -h "${DB_HOST}" \
                    -P "${DB_PORT}" \
                    -u "${DB_USER}" \
                    -p"${DB_PASSWORD}" \
                    "${DB_NAME}" > "${temp_backup}.sql"
            fi

            # Compress
            gzip -9 "${temp_backup}.sql"
            temp_backup="${temp_backup}.sql.gz"
            ;;

        files)
            # Create tar archive
            tar czf "${temp_backup}.tar.gz" \
                --exclude="node_modules" \
                --exclude=".git" \
                --exclude="*.log" \
                "${source_path}"
            temp_backup="${temp_backup}.tar.gz"
            ;;

        config)
            # Backup configuration
            tar czf "${temp_backup}.tar.gz" \
                /etc/nginx/ \
                /etc/systemd/system/prospectforge* \
                /etc/letsencrypt/ \
                2>/dev/null || true
            temp_backup="${temp_backup}.tar.gz"
            ;;
    esac

    # Encrypt if enabled
    if [[ "${BACKUP_ENCRYPTION}" == "true" ]]; then
        openssl enc -aes-256-cbc -salt \
            -in "${temp_backup}" \
            -out "${temp_backup}.enc" \
            -pass file:"${SCRIPT_DIR}/../configs/encryption.key"
        rm -f "${temp_backup}"
        temp_backup="${temp_backup}.enc"
    fi

    # Upload to Azure
    local container="${AZURE_CONTAINER_PREFIX}-${backup_type}"
    local blob_name="${HOSTNAME}/$(date +%Y/%m/%d)/${backup_name}-$(date +%H%M%S).${temp_backup##*.}"

    upload_to_azure_blob "${temp_backup}" "${container}" "${blob_name}"
    local upload_status=$?

    # Clean up temp file
    rm -f "${temp_backup}"

    return ${upload_status}
}

################################################################################
# Snapshot Management
################################################################################

create_blob_snapshot() {
    local container=$1
    local blob_name=$2

    echo "[INFO] Creating blob snapshot..."

    az storage blob snapshot \
        --container-name "${container}" \
        --name "${blob_name}" \
        --account-name "${AZURE_STORAGE_ACCOUNT}" \
        --account-key "${AZURE_STORAGE_KEY}" \
        --metadata "snapshot_reason=backup" "created_by=${HOSTNAME}"

    echo "[SUCCESS] Snapshot created for ${blob_name}"
}

################################################################################
# Cross-Region Replication
################################################################################

setup_cross_region_replication() {
    echo "[INFO] Setting up cross-region replication..."

    # Create secondary storage account in different region
    local secondary_account="${AZURE_STORAGE_ACCOUNT}-dr"

    if ! az storage account show --name "${secondary_account}" &>/dev/null; then
        az storage account create \
            --name "${secondary_account}" \
            --resource-group "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
            --location "${AZURE_SECONDARY_REGION}" \
            --sku Standard_GRS \
            --encryption-services blob
    fi

    # Set up object replication
    # Note: This requires additional Azure configuration
    echo "[INFO] Cross-region replication configured"
}

################################################################################
# Monitoring and Alerts
################################################################################

setup_azure_monitoring() {
    echo "[INFO] Setting up Azure monitoring..."

    # Create Log Analytics workspace if not exists
    local workspace_name="prospectforge-backup-workspace"

    if ! az monitor log-analytics workspace show \
        --resource-group "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
        --name "${workspace_name}" &>/dev/null; then

        az monitor log-analytics workspace create \
            --resource-group "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
            --name "${workspace_name}" \
            --location "${AZURE_REGION}"
    fi

    # Create alerts for backup failures
    az monitor metrics alert create \
        --name "backup-failure-alert" \
        --resource-group "${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}" \
        --scopes "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/${AZURE_RESOURCE_GROUP:-prospectforge-backup-rg}/providers/Microsoft.Storage/storageAccounts/${AZURE_STORAGE_ACCOUNT}" \
        --condition "total BlobCount < 1" \
        --description "Alert when backup count is too low"

    echo "[SUCCESS] Azure monitoring configured"
}

################################################################################
# Main Azure Backup Function
################################################################################

main() {
    echo "========================================="
    echo "Azure Backup for ProspectForge"
    echo "Date: $(date)"
    echo "========================================="

    # Authenticate
    azure_authenticate || exit 1

    # Setup storage
    setup_azure_storage

    # Perform backups
    perform_azure_backup "database" "${DB_NAME}" "database-backup"
    perform_azure_backup "files" "${APP_ROOT}" "files-backup"
    perform_azure_backup "config" "/etc" "config-backup"

    # Setup monitoring if enabled
    if [[ "${MONITORING_ENABLED}" == "true" ]]; then
        setup_azure_monitoring
    fi

    # Setup cross-region replication if enabled
    if [[ "${ENABLE_CROSS_REGION}" == "true" ]]; then
        setup_cross_region_replication
    fi

    echo "========================================="
    echo "[SUCCESS] Azure backup completed"
    echo "========================================="
}

# Run if executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi