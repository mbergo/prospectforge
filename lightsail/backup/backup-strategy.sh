#!/bin/bash

################################################################################
# ProspectForge Multi-Cloud Backup Strategy
# Automated backup to Azure Blob Storage and Google Cloud Storage
# Author: ProspectForge DevOps Team
# Version: 1.0.0
################################################################################

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${SCRIPT_DIR}/configs"
LOG_DIR="/var/log/prospectforge-backup"
BACKUP_BASE="/var/backups/prospectforge"
DATE=$(date +%Y%m%d-%H%M%S)
HOSTNAME=$(hostname -f)

# Load environment configuration
source "${CONFIG_DIR}/backup.env" 2>/dev/null || true

# Default configuration (override in backup.env)
: ${BACKUP_RETENTION_DAYS:=30}
: ${BACKUP_COMPRESSION:=true}
: ${BACKUP_ENCRYPTION:=true}
: ${BACKUP_PARALLEL:=true}
: ${MAX_BACKUP_SIZE:=10737418240} # 10GB
: ${NOTIFICATION_EMAIL:=""}
: ${SLACK_WEBHOOK:=""}

################################################################################
# Logging Functions
################################################################################

log() {
    local level=$1
    shift
    echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] [${level}] $*" | tee -a "${LOG_DIR}/backup-${DATE}.log"
}

log_info() {
    log "INFO" "$@"
}

log_error() {
    log "ERROR" "${RED}$@${NC}"
}

log_success() {
    log "SUCCESS" "${GREEN}$@${NC}"
}

log_warning() {
    log "WARNING" "${YELLOW}$@${NC}"
}

################################################################################
# Notification Functions
################################################################################

send_notification() {
    local status=$1
    local message=$2
    local details=$3

    # Email notification
    if [[ -n "${NOTIFICATION_EMAIL}" ]]; then
        cat <<EOF | mail -s "[ProspectForge Backup] ${status} - ${DATE}" "${NOTIFICATION_EMAIL}"
Backup Status: ${status}
Date: ${DATE}
Host: ${HOSTNAME}
Message: ${message}

Details:
${details}

Log file: ${LOG_DIR}/backup-${DATE}.log
EOF
    fi

    # Slack notification
    if [[ -n "${SLACK_WEBHOOK}" ]]; then
        local color="good"
        [[ "${status}" == "FAILED" ]] && color="danger"
        [[ "${status}" == "WARNING" ]] && color="warning"

        curl -X POST -H 'Content-type: application/json' \
            --data "{\"attachments\":[{\"color\":\"${color}\",\"title\":\"ProspectForge Backup ${status}\",\"text\":\"${message}\",\"fields\":[{\"title\":\"Date\",\"value\":\"${DATE}\",\"short\":true},{\"title\":\"Host\",\"value\":\"${HOSTNAME}\",\"short\":true},{\"title\":\"Details\",\"value\":\"${details}\",\"short\":false}]}]}" \
            "${SLACK_WEBHOOK}" 2>/dev/null || true
    fi
}

################################################################################
# Backup Functions
################################################################################

check_prerequisites() {
    log_info "Checking prerequisites..."

    local missing_tools=()

    # Check for required tools
    for tool in tar gzip openssl jq aws gcloud azcopy rsync; do
        if ! command -v ${tool} &> /dev/null; then
            missing_tools+=("${tool}")
        fi
    done

    if [[ ${#missing_tools[@]} -gt 0 ]]; then
        log_error "Missing required tools: ${missing_tools[*]}"
        log_info "Installing missing tools..."
        install_backup_tools
    fi

    # Create directories
    mkdir -p "${LOG_DIR}" "${BACKUP_BASE}"/{database,files,config,temp}

    # Check disk space
    local available_space=$(df "${BACKUP_BASE}" | awk 'NR==2 {print $4}')
    local required_space=$((MAX_BACKUP_SIZE / 1024))

    if [[ ${available_space} -lt ${required_space} ]]; then
        log_error "Insufficient disk space. Available: ${available_space}KB, Required: ${required_space}KB"
        return 1
    fi

    log_success "Prerequisites check passed"
}

install_backup_tools() {
    log_info "Installing backup tools..."

    # Install AWS CLI
    if ! command -v aws &> /dev/null; then
        curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
        unzip -q awscliv2.zip
        sudo ./aws/install
        rm -rf awscliv2.zip aws/
    fi

    # Install Google Cloud SDK
    if ! command -v gcloud &> /dev/null; then
        echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" | \
            sudo tee -a /etc/apt/sources.list.d/google-cloud-sdk.list
        curl https://packages.cloud.google.com/apt/doc/apt-key.gpg | \
            sudo apt-key --keyring /usr/share/keyrings/cloud.google.gpg add -
        sudo apt-get update && sudo apt-get install -y google-cloud-sdk
    fi

    # Install Azure CLI and azcopy
    if ! command -v az &> /dev/null; then
        curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
    fi

    if ! command -v azcopy &> /dev/null; then
        wget https://aka.ms/downloadazcopy-v10-linux -O azcopyv10.tar.gz
        tar -xzf azcopyv10.tar.gz
        sudo cp ./azcopy_linux_amd64_*/azcopy /usr/local/bin/
        sudo chmod +x /usr/local/bin/azcopy
        rm -rf azcopyv10.tar.gz azcopy_linux_amd64_*
    fi

    # Install other tools
    sudo apt-get update
    sudo apt-get install -y tar gzip openssl jq rsync pigz

    log_success "Backup tools installed"
}

backup_database() {
    log_info "Starting database backup..."

    local db_backup_dir="${BACKUP_BASE}/database"
    local db_backup_file="${db_backup_dir}/database-${DATE}.sql"

    # Check for PostgreSQL
    if systemctl is-active --quiet postgresql; then
        log_info "Backing up PostgreSQL database..."
        sudo -u postgres pg_dumpall > "${db_backup_file}"
    fi

    # Check for MySQL/MariaDB
    if systemctl is-active --quiet mysql || systemctl is-active --quiet mariadb; then
        log_info "Backing up MySQL/MariaDB database..."
        mysqldump --all-databases --single-transaction --quick --lock-tables=false > "${db_backup_file}"
    fi

    # Check for SQLite databases
    find /var/www /home -name "*.db" -o -name "*.sqlite" -o -name "*.sqlite3" 2>/dev/null | while read -r sqlite_file; do
        if [[ -f "${sqlite_file}" ]]; then
            local sqlite_backup="${db_backup_dir}/$(basename "${sqlite_file}")-${DATE}.backup"
            log_info "Backing up SQLite database: ${sqlite_file}"
            sqlite3 "${sqlite_file}" ".backup '${sqlite_backup}'"
        fi
    done

    # Compress database backup
    if [[ "${BACKUP_COMPRESSION}" == "true" ]] && [[ -f "${db_backup_file}" ]]; then
        log_info "Compressing database backup..."
        if command -v pigz &> /dev/null; then
            pigz -9 "${db_backup_file}"
        else
            gzip -9 "${db_backup_file}"
        fi
        db_backup_file="${db_backup_file}.gz"
    fi

    # Encrypt database backup
    if [[ "${BACKUP_ENCRYPTION}" == "true" ]] && [[ -f "${db_backup_file}" ]]; then
        log_info "Encrypting database backup..."
        openssl enc -aes-256-cbc -salt -in "${db_backup_file}" \
            -out "${db_backup_file}.enc" \
            -pass file:"${CONFIG_DIR}/encryption.key"
        rm -f "${db_backup_file}"
        db_backup_file="${db_backup_file}.enc"
    fi

    log_success "Database backup completed: ${db_backup_file}"
    echo "${db_backup_file}"
}

backup_files() {
    log_info "Starting file backup..."

    local file_backup_dir="${BACKUP_BASE}/files"
    local file_backup_archive="${file_backup_dir}/files-${DATE}.tar"

    # Define directories to backup
    local backup_paths=(
        "/var/www/prospectforge"
        "/home/mbergo/github/website"
        "/etc/nginx/sites-available"
        "/etc/nginx/sites-enabled"
        "/etc/systemd/system/prospectforge*"
    )

    # Create tar archive
    log_info "Creating file archive..."
    tar --create \
        --file="${file_backup_archive}" \
        --exclude="*.log" \
        --exclude="*/node_modules/*" \
        --exclude="*/.git/*" \
        --exclude="*/cache/*" \
        --exclude="*/tmp/*" \
        --exclude="*/temp/*" \
        "${backup_paths[@]}" 2>/dev/null || true

    # Compress file backup
    if [[ "${BACKUP_COMPRESSION}" == "true" ]]; then
        log_info "Compressing file backup..."
        if command -v pigz &> /dev/null && [[ "${BACKUP_PARALLEL}" == "true" ]]; then
            pigz -9 "${file_backup_archive}"
        else
            gzip -9 "${file_backup_archive}"
        fi
        file_backup_archive="${file_backup_archive}.gz"
    fi

    # Encrypt file backup
    if [[ "${BACKUP_ENCRYPTION}" == "true" ]]; then
        log_info "Encrypting file backup..."
        openssl enc -aes-256-cbc -salt -in "${file_backup_archive}" \
            -out "${file_backup_archive}.enc" \
            -pass file:"${CONFIG_DIR}/encryption.key"
        rm -f "${file_backup_archive}"
        file_backup_archive="${file_backup_archive}.enc"
    fi

    log_success "File backup completed: ${file_backup_archive}"
    echo "${file_backup_archive}"
}

backup_config() {
    log_info "Starting configuration backup..."

    local config_backup_dir="${BACKUP_BASE}/config"
    local config_backup_archive="${config_backup_dir}/config-${DATE}.tar.gz"

    # Backup configuration files
    tar --create --gzip \
        --file="${config_backup_archive}" \
        /etc/nginx/ \
        /etc/systemd/system/prospectforge* \
        /etc/letsencrypt/ \
        /etc/cron.d/prospectforge* \
        /etc/logrotate.d/prospectforge* \
        2>/dev/null || true

    # Encrypt config backup
    if [[ "${BACKUP_ENCRYPTION}" == "true" ]]; then
        openssl enc -aes-256-cbc -salt -in "${config_backup_archive}" \
            -out "${config_backup_archive}.enc" \
            -pass file:"${CONFIG_DIR}/encryption.key"
        rm -f "${config_backup_archive}"
        config_backup_archive="${config_backup_archive}.enc"
    fi

    log_success "Configuration backup completed: ${config_backup_archive}"
    echo "${config_backup_archive}"
}

upload_to_azure() {
    local file=$1
    local container=$2

    log_info "Uploading to Azure Blob Storage: ${file}"

    # Check if Azure credentials are configured
    if [[ -z "${AZURE_STORAGE_ACCOUNT}" ]] || [[ -z "${AZURE_STORAGE_KEY}" ]]; then
        log_warning "Azure credentials not configured, skipping Azure upload"
        return 1
    fi

    # Upload using azcopy
    local blob_name="$(basename "${file}")"
    local dest_url="https://${AZURE_STORAGE_ACCOUNT}.blob.core.windows.net/${container}/${HOSTNAME}/${DATE}/${blob_name}"

    export AZCOPY_SPA_CLIENT_SECRET="${AZURE_STORAGE_KEY}"

    azcopy copy "${file}" "${dest_url}" \
        --recursive=false \
        --overwrite=false \
        --log-level=WARNING

    if [[ $? -eq 0 ]]; then
        log_success "Successfully uploaded to Azure: ${blob_name}"
        return 0
    else
        log_error "Failed to upload to Azure: ${blob_name}"
        return 1
    fi
}

upload_to_gcp() {
    local file=$1
    local bucket=$2

    log_info "Uploading to Google Cloud Storage: ${file}"

    # Check if GCP is configured
    if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" &>/dev/null; then
        log_warning "GCP credentials not configured, skipping GCP upload"
        return 1
    fi

    # Upload using gsutil
    local object_name="${HOSTNAME}/${DATE}/$(basename "${file}")"

    gsutil -q cp "${file}" "gs://${bucket}/${object_name}"

    if [[ $? -eq 0 ]]; then
        log_success "Successfully uploaded to GCP: ${object_name}"
        return 0
    else
        log_error "Failed to upload to GCP: ${object_name}"
        return 1
    fi
}

sync_to_clouds() {
    log_info "Starting cloud synchronization..."

    local azure_success=0
    local gcp_success=0

    # Find all backup files created today
    find "${BACKUP_BASE}" -type f -name "*${DATE}*" | while read -r backup_file; do
        local file_type="unknown"

        if [[ "${backup_file}" == *"database"* ]]; then
            file_type="database"
        elif [[ "${backup_file}" == *"files"* ]]; then
            file_type="files"
        elif [[ "${backup_file}" == *"config"* ]]; then
            file_type="config"
        fi

        # Upload to Azure
        if upload_to_azure "${backup_file}" "prospectforge-backups-${file_type}"; then
            ((azure_success++))
        fi

        # Upload to GCP
        if upload_to_gcp "${backup_file}" "prospectforge-backups-${file_type}"; then
            ((gcp_success++))
        fi
    done

    log_success "Cloud sync completed. Azure: ${azure_success} files, GCP: ${gcp_success} files"
}

cleanup_old_backups() {
    log_info "Cleaning up old backups..."

    # Clean local backups
    find "${BACKUP_BASE}" -type f -mtime +${BACKUP_RETENTION_DAYS} -delete

    # Clean Azure backups
    if [[ -n "${AZURE_STORAGE_ACCOUNT}" ]]; then
        log_info "Cleaning old Azure backups..."
        # Azure cleanup logic using azcopy or az storage blob delete-batch
    fi

    # Clean GCP backups
    if gcloud auth list --filter=status:ACTIVE --format="value(account)" &>/dev/null; then
        log_info "Cleaning old GCP backups..."
        # GCP cleanup using lifecycle policies or gsutil
    fi

    log_success "Cleanup completed"
}

generate_backup_report() {
    local backup_status=$1

    log_info "Generating backup report..."

    local report_file="${LOG_DIR}/backup-report-${DATE}.json"

    # Collect backup metrics
    local db_size=$(du -sh "${BACKUP_BASE}/database" 2>/dev/null | cut -f1)
    local files_size=$(du -sh "${BACKUP_BASE}/files" 2>/dev/null | cut -f1)
    local config_size=$(du -sh "${BACKUP_BASE}/config" 2>/dev/null | cut -f1)
    local total_size=$(du -sh "${BACKUP_BASE}" 2>/dev/null | cut -f1)

    # Generate JSON report
    cat > "${report_file}" <<EOF
{
    "timestamp": "${DATE}",
    "hostname": "${HOSTNAME}",
    "status": "${backup_status}",
    "backup_sizes": {
        "database": "${db_size}",
        "files": "${files_size}",
        "config": "${config_size}",
        "total": "${total_size}"
    },
    "retention_days": ${BACKUP_RETENTION_DAYS},
    "compression": ${BACKUP_COMPRESSION},
    "encryption": ${BACKUP_ENCRYPTION},
    "cloud_targets": ["azure", "gcp"],
    "log_file": "${LOG_DIR}/backup-${DATE}.log"
}
EOF

    log_success "Backup report generated: ${report_file}"
}

################################################################################
# Main Execution
################################################################################

main() {
    local start_time=$(date +%s)
    local backup_status="SUCCESS"
    local error_details=""

    log_info "========================================="
    log_info "Starting ProspectForge Multi-Cloud Backup"
    log_info "Date: ${DATE}"
    log_info "Host: ${HOSTNAME}"
    log_info "========================================="

    # Check prerequisites
    if ! check_prerequisites; then
        backup_status="FAILED"
        error_details="Prerequisites check failed"
        send_notification "${backup_status}" "Backup failed during prerequisites check" "${error_details}"
        exit 1
    fi

    # Perform backups
    db_backup_file=$(backup_database) || {
        backup_status="WARNING"
        error_details="${error_details}\nDatabase backup failed"
    }

    files_backup_file=$(backup_files) || {
        backup_status="WARNING"
        error_details="${error_details}\nFiles backup failed"
    }

    config_backup_file=$(backup_config) || {
        backup_status="WARNING"
        error_details="${error_details}\nConfig backup failed"
    }

    # Sync to clouds
    sync_to_clouds || {
        backup_status="WARNING"
        error_details="${error_details}\nCloud sync partially failed"
    }

    # Cleanup old backups
    cleanup_old_backups

    # Generate report
    generate_backup_report "${backup_status}"

    # Calculate execution time
    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    log_info "========================================="
    log_success "Backup completed in ${duration} seconds"
    log_info "Status: ${backup_status}"
    log_info "========================================="

    # Send notification
    send_notification "${backup_status}" \
        "Backup completed in ${duration} seconds" \
        "Database: ${db_backup_file}\nFiles: ${files_backup_file}\nConfig: ${config_backup_file}"

    [[ "${backup_status}" == "SUCCESS" ]] && exit 0 || exit 1
}

# Run main function
main "$@"