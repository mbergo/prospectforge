#!/bin/bash
# ProspectForge Database Backup Script
# Automated PostgreSQL backup with S3 storage and retention management

set -euo pipefail

# Configuration
DB_HOST="ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="prospectforge"
DB_USER="${DB_USER:-prospectforge_app}"
DB_PASSWORD="${DB_PASSWORD:-PF_App_2024!Secure}"

# Backup configuration
BACKUP_DIR="/tmp/prospectforge-backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="prospectforge_backup_${TIMESTAMP}.sql"
COMPRESSED_FILE="${BACKUP_FILE}.gz"

# S3 configuration
S3_BUCKET="${BACKUP_S3_BUCKET:-prospectforge-backups}"
S3_PREFIX="database-backups"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-90}"

# AWS region
AWS_REGION="${AWS_REGION:-us-east-1}"

# Logging
LOG_FILE="/var/log/prospectforge-backup.log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging function
log() {
    local level=$1
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    case $level in
        INFO)  echo -e "${GREEN}[INFO]${NC} $message" ;;
        WARN)  echo -e "${YELLOW}[WARN]${NC} $message" ;;
        ERROR) echo -e "${RED}[ERROR]${NC} $message" ;;
    esac

    echo "[$timestamp] [$level] $message" >> "$LOG_FILE"
}

# Check dependencies
check_dependencies() {
    log INFO "Checking dependencies..."

    if ! command -v pg_dump &> /dev/null; then
        log ERROR "pg_dump is not installed or not in PATH"
        exit 1
    fi

    if ! command -v aws &> /dev/null; then
        log ERROR "AWS CLI is not installed or not in PATH"
        exit 1
    fi

    if ! command -v gzip &> /dev/null; then
        log ERROR "gzip is not installed or not in PATH"
        exit 1
    fi

    log INFO "All dependencies satisfied"
}

# Create backup directory
create_backup_dir() {
    log INFO "Creating backup directory: $BACKUP_DIR"
    mkdir -p "$BACKUP_DIR"
    cd "$BACKUP_DIR"
}

# Test database connection
test_connection() {
    log INFO "Testing database connection..."

    export PGPASSWORD="$DB_PASSWORD"

    if ! pg_dump --host="$DB_HOST" \
                 --port="$DB_PORT" \
                 --username="$DB_USER" \
                 --dbname="$DB_NAME" \
                 --schema-only \
                 --no-password \
                 --quiet \
                 --file="/dev/null" 2>/dev/null; then
        log ERROR "Failed to connect to database"
        exit 1
    fi

    log INFO "Database connection successful"
}

# Create database backup
create_backup() {
    log INFO "Creating database backup: $BACKUP_FILE"

    export PGPASSWORD="$DB_PASSWORD"

    # Create full backup with schema and data
    if ! pg_dump --host="$DB_HOST" \
                 --port="$DB_PORT" \
                 --username="$DB_USER" \
                 --dbname="$DB_NAME" \
                 --format=plain \
                 --no-owner \
                 --no-privileges \
                 --verbose \
                 --file="$BACKUP_FILE" \
                 --exclude-table=audit_log; then
        log ERROR "Failed to create database backup"
        exit 1
    fi

    # Verify backup file exists and is not empty
    if [[ ! -f "$BACKUP_FILE" ]] || [[ ! -s "$BACKUP_FILE" ]]; then
        log ERROR "Backup file is empty or does not exist"
        exit 1
    fi

    local backup_size=$(du -h "$BACKUP_FILE" | cut -f1)
    log INFO "Backup created successfully (size: $backup_size)"
}

# Compress backup
compress_backup() {
    log INFO "Compressing backup file..."

    if ! gzip "$BACKUP_FILE"; then
        log ERROR "Failed to compress backup file"
        exit 1
    fi

    if [[ ! -f "$COMPRESSED_FILE" ]]; then
        log ERROR "Compressed backup file does not exist"
        exit 1
    fi

    local compressed_size=$(du -h "$COMPRESSED_FILE" | cut -f1)
    log INFO "Backup compressed successfully (size: $compressed_size)"
}

# Upload to S3
upload_to_s3() {
    log INFO "Uploading backup to S3..."

    local s3_path="s3://$S3_BUCKET/$S3_PREFIX/$COMPRESSED_FILE"

    if ! aws s3 cp "$COMPRESSED_FILE" "$s3_path" \
                --region "$AWS_REGION" \
                --storage-class STANDARD_IA \
                --metadata "timestamp=$TIMESTAMP,database=$DB_NAME,host=$DB_HOST"; then
        log ERROR "Failed to upload backup to S3"
        exit 1
    fi

    log INFO "Backup uploaded successfully to: $s3_path"
}

# Clean up old backups
cleanup_old_backups() {
    log INFO "Cleaning up backups older than $RETENTION_DAYS days..."

    # Calculate cutoff date
    local cutoff_date=$(date -d "$RETENTION_DAYS days ago" +%Y%m%d)

    # List and delete old backups from S3
    local old_backups=$(aws s3api list-objects-v2 \
                              --bucket "$S3_BUCKET" \
                              --prefix "$S3_PREFIX/" \
                              --query "Contents[?LastModified<='$(date -d "$RETENTION_DAYS days ago" --iso-8601)'].Key" \
                              --output text \
                              --region "$AWS_REGION")

    if [[ -n "$old_backups" ]]; then
        log INFO "Found old backups to delete:"
        echo "$old_backups" | while read -r backup; do
            if [[ -n "$backup" && "$backup" != "None" ]]; then
                log INFO "Deleting: s3://$S3_BUCKET/$backup"
                aws s3 rm "s3://$S3_BUCKET/$backup" --region "$AWS_REGION"
            fi
        done
    else
        log INFO "No old backups found for cleanup"
    fi

    # Clean up local backup files
    find "$BACKUP_DIR" -name "prospectforge_backup_*.sql.gz" -mtime +1 -delete 2>/dev/null || true
    log INFO "Local cleanup completed"
}

# Verify backup integrity
verify_backup() {
    log INFO "Verifying backup integrity..."

    # Test gzip integrity
    if ! gzip -t "$COMPRESSED_FILE"; then
        log ERROR "Backup file integrity check failed"
        exit 1
    fi

    # Check if backup contains expected content
    if ! zcat "$COMPRESSED_FILE" | head -20 | grep -q "PostgreSQL database dump"; then
        log ERROR "Backup file does not appear to be a valid PostgreSQL dump"
        exit 1
    fi

    log INFO "Backup integrity verified"
}

# Send notification (if configured)
send_notification() {
    local status=$1
    local message=$2

    if [[ -n "${SLACK_WEBHOOK_URL:-}" ]]; then
        curl -X POST -H 'Content-type: application/json' \
             --data "{\"text\":\"ProspectForge Backup $status: $message\"}" \
             "$SLACK_WEBHOOK_URL" || true
    fi

    if [[ -n "${EMAIL_NOTIFICATION:-}" ]]; then
        echo "$message" | mail -s "ProspectForge Backup $status" "$EMAIL_NOTIFICATION" || true
    fi
}

# Main backup function
main() {
    local start_time=$(date +%s)

    log INFO "Starting ProspectForge database backup..."
    log INFO "Timestamp: $TIMESTAMP"
    log INFO "Database: $DB_HOST:$DB_PORT/$DB_NAME"

    # Run backup process
    check_dependencies
    create_backup_dir
    test_connection
    create_backup
    compress_backup
    verify_backup
    upload_to_s3
    cleanup_old_backups

    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    log INFO "Backup completed successfully in ${duration} seconds"
    send_notification "SUCCESS" "Database backup completed in ${duration}s - File: $COMPRESSED_FILE"

    # Clean up local files
    rm -f "$BACKUP_DIR/$COMPRESSED_FILE"
}

# Error handler
error_handler() {
    local exit_code=$?
    log ERROR "Backup failed with exit code: $exit_code"
    send_notification "FAILED" "Database backup failed with exit code: $exit_code"

    # Clean up on error
    rm -f "$BACKUP_DIR/$BACKUP_FILE" "$BACKUP_DIR/$COMPRESSED_FILE" 2>/dev/null || true

    exit $exit_code
}

# Set up error handling
trap error_handler ERR

# Parse command line arguments
case "${1:-backup}" in
    backup)
        main
        ;;
    test)
        check_dependencies
        test_connection
        log INFO "All tests passed"
        ;;
    cleanup)
        cleanup_old_backups
        ;;
    verify)
        if [[ -z "${2:-}" ]]; then
            log ERROR "Please specify backup file to verify"
            exit 1
        fi
        COMPRESSED_FILE="$2"
        verify_backup
        ;;
    *)
        echo "Usage: $0 {backup|test|cleanup|verify <file>}"
        echo "  backup  - Create and upload database backup (default)"
        echo "  test    - Test dependencies and database connection"
        echo "  cleanup - Clean up old backups"
        echo "  verify  - Verify backup file integrity"
        exit 1
        ;;
esac