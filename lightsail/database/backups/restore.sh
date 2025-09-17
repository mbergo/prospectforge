#!/bin/bash
# ProspectForge Database Restore Script
# Restore PostgreSQL database from S3 backup

set -euo pipefail

# Configuration
DB_HOST="ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="prospectforge"
DB_USER="${DB_USER:-dbadmin}"
DB_PASSWORD="${DB_PASSWORD:-ADMIN_PASSWORD_HERE}"

# Restore configuration
RESTORE_DIR="/tmp/prospectforge-restore"
S3_BUCKET="${BACKUP_S3_BUCKET:-prospectforge-backups}"
S3_PREFIX="database-backups"
AWS_REGION="${AWS_REGION:-us-east-1}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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
        DEBUG) echo -e "${BLUE}[DEBUG]${NC} $message" ;;
    esac
}

# Check dependencies
check_dependencies() {
    log INFO "Checking dependencies..."

    if ! command -v psql &> /dev/null; then
        log ERROR "psql is not installed or not in PATH"
        exit 1
    fi

    if ! command -v aws &> /dev/null; then
        log ERROR "AWS CLI is not installed or not in PATH"
        exit 1
    fi

    if ! command -v gunzip &> /dev/null; then
        log ERROR "gunzip is not installed or not in PATH"
        exit 1
    fi

    log INFO "All dependencies satisfied"
}

# List available backups
list_backups() {
    log INFO "Listing available backups from S3..."

    aws s3 ls "s3://$S3_BUCKET/$S3_PREFIX/" \
        --region "$AWS_REGION" \
        --human-readable \
        --summarize | \
    grep "prospectforge_backup_" | \
    sort -k1,2 -r | \
    head -20

    log INFO "Showing latest 20 backups (newest first)"
}

# Download backup from S3
download_backup() {
    local backup_file=$1
    local local_file="$RESTORE_DIR/$backup_file"

    log INFO "Creating restore directory: $RESTORE_DIR"
    mkdir -p "$RESTORE_DIR"

    log INFO "Downloading backup: $backup_file"

    if ! aws s3 cp "s3://$S3_BUCKET/$S3_PREFIX/$backup_file" "$local_file" \
                  --region "$AWS_REGION"; then
        log ERROR "Failed to download backup file"
        exit 1
    fi

    echo "$local_file"
}

# Verify backup file
verify_backup() {
    local backup_file=$1

    log INFO "Verifying backup file integrity..."

    if [[ ! -f "$backup_file" ]]; then
        log ERROR "Backup file does not exist: $backup_file"
        exit 1
    fi

    # Test gzip integrity
    if ! gunzip -t "$backup_file"; then
        log ERROR "Backup file integrity check failed"
        exit 1
    fi

    # Check if backup contains expected content
    if ! zcat "$backup_file" | head -20 | grep -q "PostgreSQL database dump"; then
        log ERROR "Backup file does not appear to be a valid PostgreSQL dump"
        exit 1
    fi

    log INFO "Backup file verification passed"
}

# Test database connection
test_connection() {
    log INFO "Testing database connection..."

    export PGPASSWORD="$DB_PASSWORD"

    if ! psql --host="$DB_HOST" \
              --port="$DB_PORT" \
              --username="$DB_USER" \
              --dbname="postgres" \
              --command="SELECT version();" \
              --quiet 2>/dev/null; then
        log ERROR "Failed to connect to database"
        exit 1
    fi

    log INFO "Database connection successful"
}

# Create backup of current database
backup_current_db() {
    local backup_name="pre_restore_backup_$(date +%Y%m%d_%H%M%S).sql"
    local backup_path="$RESTORE_DIR/$backup_name"

    log WARN "Creating backup of current database before restore..."

    export PGPASSWORD="$DB_PASSWORD"

    if ! pg_dump --host="$DB_HOST" \
                 --port="$DB_PORT" \
                 --username="$DB_USER" \
                 --dbname="$DB_NAME" \
                 --format=plain \
                 --no-owner \
                 --no-privileges \
                 --file="$backup_path"; then
        log ERROR "Failed to create pre-restore backup"
        exit 1
    fi

    log INFO "Pre-restore backup created: $backup_path"
    echo "$backup_path"
}

# Drop and recreate database
recreate_database() {
    log WARN "Dropping and recreating database: $DB_NAME"

    export PGPASSWORD="$DB_PASSWORD"

    # Terminate existing connections
    psql --host="$DB_HOST" \
         --port="$DB_PORT" \
         --username="$DB_USER" \
         --dbname="postgres" \
         --command="SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '$DB_NAME' AND pid <> pg_backend_pid();" \
         --quiet || true

    # Drop database
    psql --host="$DB_HOST" \
         --port="$DB_PORT" \
         --username="$DB_USER" \
         --dbname="postgres" \
         --command="DROP DATABASE IF EXISTS $DB_NAME;" \
         --quiet

    # Create database
    psql --host="$DB_HOST" \
         --port="$DB_PORT" \
         --username="$DB_USER" \
         --dbname="postgres" \
         --command="CREATE DATABASE $DB_NAME;" \
         --quiet

    log INFO "Database recreated successfully"
}

# Restore database from backup
restore_database() {
    local backup_file=$1

    log INFO "Restoring database from backup..."

    export PGPASSWORD="$DB_PASSWORD"

    # Restore database
    if ! zcat "$backup_file" | psql --host="$DB_HOST" \
                                   --port="$DB_PORT" \
                                   --username="$DB_USER" \
                                   --dbname="$DB_NAME" \
                                   --quiet; then
        log ERROR "Failed to restore database"
        exit 1
    fi

    log INFO "Database restored successfully"
}

# Verify restore
verify_restore() {
    log INFO "Verifying database restore..."

    export PGPASSWORD="$DB_PASSWORD"

    # Check if tables exist
    local table_count=$(psql --host="$DB_HOST" \
                            --port="$DB_PORT" \
                            --username="$DB_USER" \
                            --dbname="$DB_NAME" \
                            --tuples-only \
                            --command="SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';" \
                            --quiet | tr -d ' ')

    if [[ "$table_count" -lt 5 ]]; then
        log ERROR "Restore verification failed: expected tables not found"
        exit 1
    fi

    # Check if data exists
    local data_count=$(psql --host="$DB_HOST" \
                           --port="$DB_PORT" \
                           --username="$DB_USER" \
                           --dbname="$DB_NAME" \
                           --tuples-only \
                           --command="SELECT COUNT(*) FROM system_config;" \
                           --quiet | tr -d ' ')

    if [[ "$data_count" -lt 1 ]]; then
        log ERROR "Restore verification failed: expected data not found"
        exit 1
    fi

    log INFO "Database restore verification passed"
    log INFO "Tables: $table_count, Configuration entries: $data_count"
}

# Interactive restore process
interactive_restore() {
    log INFO "=== ProspectForge Database Restore ==="
    log INFO "This will restore the database from a backup file"
    log WARN "WARNING: This will completely replace the current database!"

    # List available backups
    echo ""
    list_backups
    echo ""

    # Get backup file name
    read -p "Enter backup filename to restore: " backup_filename

    if [[ -z "$backup_filename" ]]; then
        log ERROR "No backup filename provided"
        exit 1
    fi

    # Confirm restore
    echo ""
    log WARN "You are about to restore database '$DB_NAME' from backup: $backup_filename"
    log WARN "This will PERMANENTLY DELETE all current data!"
    read -p "Are you sure? Type 'yes' to continue: " confirm

    if [[ "$confirm" != "yes" ]]; then
        log INFO "Restore cancelled by user"
        exit 0
    fi

    # Perform restore
    log INFO "Starting restore process..."

    local backup_file=$(download_backup "$backup_filename")
    verify_backup "$backup_file"

    # Create pre-restore backup
    local pre_restore_backup=$(backup_current_db)

    # Perform restore
    recreate_database
    restore_database "$backup_file"
    verify_restore

    log INFO "Restore completed successfully!"
    log INFO "Pre-restore backup saved as: $pre_restore_backup"

    # Cleanup
    rm -f "$backup_file"
}

# Point-in-time restore
pitr_restore() {
    local timestamp=$1

    log INFO "Point-in-time restore to: $timestamp"

    # Find backup closest to specified time
    local backup_file=$(aws s3 ls "s3://$S3_BUCKET/$S3_PREFIX/" \
                           --region "$AWS_REGION" | \
                       grep "prospectforge_backup_" | \
                       awk -v target="$timestamp" '
                       {
                           backup_time = substr($4, 20, 8) substr($4, 29, 6)
                           if (backup_time <= target) {
                               print $4
                           }
                       }' | \
                       tail -1)

    if [[ -z "$backup_file" ]]; then
        log ERROR "No backup found for timestamp: $timestamp"
        exit 1
    fi

    log INFO "Selected backup: $backup_file"

    # Perform restore
    local local_backup=$(download_backup "$backup_file")
    verify_backup "$local_backup"
    backup_current_db
    recreate_database
    restore_database "$local_backup"
    verify_restore

    log INFO "Point-in-time restore completed!"

    # Cleanup
    rm -f "$local_backup"
}

# Dry run mode
dry_run() {
    local backup_filename=$1

    log INFO "=== DRY RUN MODE ==="
    log INFO "This will simulate a restore without making changes"

    # Download and verify backup
    local backup_file=$(download_backup "$backup_filename")
    verify_backup "$backup_file"

    # Show backup content summary
    log INFO "Backup content summary:"
    zcat "$backup_file" | grep -E "^(CREATE TABLE|INSERT INTO)" | head -20

    log INFO "Dry run completed - no changes made to database"

    # Cleanup
    rm -f "$backup_file"
}

# Main function
main() {
    case "${1:-help}" in
        list)
            check_dependencies
            list_backups
            ;;
        restore)
            check_dependencies
            test_connection
            interactive_restore
            ;;
        pitr)
            if [[ -z "${2:-}" ]]; then
                log ERROR "Please specify timestamp (YYYYMMDD_HHMMSS)"
                exit 1
            fi
            check_dependencies
            test_connection
            pitr_restore "$2"
            ;;
        dry-run)
            if [[ -z "${2:-}" ]]; then
                log ERROR "Please specify backup filename"
                exit 1
            fi
            check_dependencies
            dry_run "$2"
            ;;
        help|*)
            echo "ProspectForge Database Restore Tool"
            echo ""
            echo "Usage: $0 {list|restore|pitr|dry-run}"
            echo ""
            echo "Commands:"
            echo "  list                    - List available backups"
            echo "  restore                 - Interactive restore from backup"
            echo "  pitr <timestamp>        - Point-in-time restore (YYYYMMDD_HHMMSS)"
            echo "  dry-run <filename>      - Simulate restore without changes"
            echo ""
            echo "Examples:"
            echo "  $0 list"
            echo "  $0 restore"
            echo "  $0 pitr 20240917_120000"
            echo "  $0 dry-run prospectforge_backup_20240917_120000.sql.gz"
            echo ""
            echo "Environment Variables:"
            echo "  DB_USER                 - Database username (default: dbadmin)"
            echo "  DB_PASSWORD             - Database password"
            echo "  BACKUP_S3_BUCKET        - S3 bucket name"
            echo "  AWS_REGION              - AWS region (default: us-east-1)"
            ;;
    esac
}

# Run main function
main "$@"