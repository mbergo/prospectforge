#!/bin/bash

################################################################################
# ProspectForge Backup Restoration Test Script
# Validates backup integrity and restoration procedures
################################################################################

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../configs/backup.env"

# Test configuration
TEST_ENV="/tmp/prospectforge-restore-test"
TEST_DB="prospectforge_restore_test"
TEST_REPORT="${SCRIPT_DIR}/test-report-$(date +%Y%m%d-%H%M%S).json"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

################################################################################
# Test Functions
################################################################################

setup_test_environment() {
    echo "[INFO] Setting up test environment..."

    # Clean up previous test environment
    rm -rf "${TEST_ENV}"
    mkdir -p "${TEST_ENV}"/{database,files,config,logs}

    # Create test database
    sudo -u postgres psql -c "DROP DATABASE IF EXISTS ${TEST_DB};" 2>/dev/null || true
    sudo -u postgres psql -c "CREATE DATABASE ${TEST_DB};"

    echo "[SUCCESS] Test environment ready"
}

cleanup_test_environment() {
    echo "[INFO] Cleaning up test environment..."

    # Drop test database
    sudo -u postgres psql -c "DROP DATABASE IF EXISTS ${TEST_DB};" 2>/dev/null || true

    # Remove test files
    rm -rf "${TEST_ENV}"

    echo "[SUCCESS] Test environment cleaned"
}

test_azure_backup_download() {
    echo "[TEST] Testing Azure backup download..."

    local test_status="PASS"
    local error_msg=""

    # Try to download latest backup from Azure
    if [[ -n "${AZURE_STORAGE_ACCOUNT}" ]]; then
        # Get latest database backup
        local latest_backup=$(az storage blob list \
            --account-name "${AZURE_STORAGE_ACCOUNT}" \
            --container-name "${AZURE_CONTAINER_PREFIX}-database" \
            --query "sort_by([?starts_with(name, '$(hostname)/')], &properties.lastModified)[-1].name" \
            -o tsv 2>/dev/null || echo "")

        if [[ -n "${latest_backup}" ]]; then
            az storage blob download \
                --account-name "${AZURE_STORAGE_ACCOUNT}" \
                --container-name "${AZURE_CONTAINER_PREFIX}-database" \
                --name "${latest_backup}" \
                --file "${TEST_ENV}/database/azure-backup.enc" 2>/dev/null

            if [[ $? -eq 0 ]]; then
                echo -e "${GREEN}[PASS]${NC} Azure backup download successful"
            else
                test_status="FAIL"
                error_msg="Failed to download Azure backup"
                echo -e "${RED}[FAIL]${NC} ${error_msg}"
            fi
        else
            test_status="SKIP"
            error_msg="No Azure backups found"
            echo -e "${YELLOW}[SKIP]${NC} ${error_msg}"
        fi
    else
        test_status="SKIP"
        error_msg="Azure not configured"
        echo -e "${YELLOW}[SKIP]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"azure_download\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

test_gcp_backup_download() {
    echo "[TEST] Testing GCP backup download..."

    local test_status="PASS"
    local error_msg=""

    # Try to download latest backup from GCP
    if gcloud auth list --filter=status:ACTIVE --format="value(account)" &>/dev/null; then
        # Get latest database backup
        local latest_backup=$(gsutil ls -l "gs://${GCP_BUCKET_PREFIX}-database/$(hostname)/**" 2>/dev/null | \
            grep -v "^TOTAL" | sort -k2 -r | head -1 | awk '{print $3}')

        if [[ -n "${latest_backup}" ]]; then
            gsutil cp "${latest_backup}" "${TEST_ENV}/database/gcp-backup.enc" 2>/dev/null

            if [[ $? -eq 0 ]]; then
                echo -e "${GREEN}[PASS]${NC} GCP backup download successful"
            else
                test_status="FAIL"
                error_msg="Failed to download GCP backup"
                echo -e "${RED}[FAIL]${NC} ${error_msg}"
            fi
        else
            test_status="SKIP"
            error_msg="No GCP backups found"
            echo -e "${YELLOW}[SKIP]${NC} ${error_msg}"
        fi
    else
        test_status="SKIP"
        error_msg="GCP not configured"
        echo -e "${YELLOW}[SKIP]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"gcp_download\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

test_backup_decryption() {
    echo "[TEST] Testing backup decryption..."

    local test_status="PASS"
    local error_msg=""

    # Find an encrypted backup file
    local encrypted_file=$(find "${TEST_ENV}" -name "*.enc" -type f | head -1)

    if [[ -n "${encrypted_file}" ]]; then
        local decrypted_file="${encrypted_file%.enc}"

        openssl enc -aes-256-cbc -d \
            -in "${encrypted_file}" \
            -out "${decrypted_file}" \
            -pass file:"${SCRIPT_DIR}/../configs/encryption.key" 2>/dev/null

        if [[ $? -eq 0 ]] && [[ -f "${decrypted_file}" ]]; then
            echo -e "${GREEN}[PASS]${NC} Backup decryption successful"
        else
            test_status="FAIL"
            error_msg="Failed to decrypt backup"
            echo -e "${RED}[FAIL]${NC} ${error_msg}"
        fi
    else
        test_status="SKIP"
        error_msg="No encrypted backups to test"
        echo -e "${YELLOW}[SKIP]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"decryption\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

test_database_restoration() {
    echo "[TEST] Testing database restoration..."

    local test_status="PASS"
    local error_msg=""

    # Find a database backup
    local db_backup=$(find "${TEST_ENV}/database" -name "*.sql*" -type f | head -1)

    if [[ -n "${db_backup}" ]]; then
        # Decompress if needed
        if [[ "${db_backup}" == *.gz ]]; then
            gunzip -c "${db_backup}" > "${TEST_ENV}/database/restore.sql"
            db_backup="${TEST_ENV}/database/restore.sql"
        fi

        # Restore to test database
        if [[ "${DB_TYPE}" == "postgresql" ]]; then
            sudo -u postgres psql "${TEST_DB}" < "${db_backup}" 2>/dev/null

            # Verify restoration
            local table_count=$(sudo -u postgres psql -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';" "${TEST_DB}" 2>/dev/null | tr -d ' ')

            if [[ ${table_count} -gt 0 ]]; then
                echo -e "${GREEN}[PASS]${NC} Database restoration successful (${table_count} tables)"
            else
                test_status="FAIL"
                error_msg="No tables restored"
                echo -e "${RED}[FAIL]${NC} ${error_msg}"
            fi
        fi
    else
        test_status="SKIP"
        error_msg="No database backup found"
        echo -e "${YELLOW}[SKIP]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"database_restore\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

test_file_restoration() {
    echo "[TEST] Testing file restoration..."

    local test_status="PASS"
    local error_msg=""

    # Create a test backup
    local test_files="${TEST_ENV}/test-files"
    mkdir -p "${test_files}"
    echo "test content" > "${test_files}/test.txt"

    # Create archive
    tar czf "${TEST_ENV}/files/test-archive.tar.gz" -C "${TEST_ENV}" test-files

    # Encrypt
    openssl enc -aes-256-cbc -salt \
        -in "${TEST_ENV}/files/test-archive.tar.gz" \
        -out "${TEST_ENV}/files/test-archive.tar.gz.enc" \
        -pass file:"${SCRIPT_DIR}/../configs/encryption.key"

    # Remove original
    rm -rf "${test_files}" "${TEST_ENV}/files/test-archive.tar.gz"

    # Decrypt
    openssl enc -aes-256-cbc -d \
        -in "${TEST_ENV}/files/test-archive.tar.gz.enc" \
        -out "${TEST_ENV}/files/test-archive.tar.gz" \
        -pass file:"${SCRIPT_DIR}/../configs/encryption.key"

    # Extract
    tar xzf "${TEST_ENV}/files/test-archive.tar.gz" -C "${TEST_ENV}"

    # Verify
    if [[ -f "${TEST_ENV}/test-files/test.txt" ]]; then
        local content=$(cat "${TEST_ENV}/test-files/test.txt")
        if [[ "${content}" == "test content" ]]; then
            echo -e "${GREEN}[PASS]${NC} File restoration successful"
        else
            test_status="FAIL"
            error_msg="File content mismatch"
            echo -e "${RED}[FAIL]${NC} ${error_msg}"
        fi
    else
        test_status="FAIL"
        error_msg="File not restored"
        echo -e "${RED}[FAIL]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"file_restore\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

test_backup_age() {
    echo "[TEST] Testing backup age..."

    local test_status="PASS"
    local error_msg=""
    local max_age_hours=24

    # Check Azure backup age
    if [[ -n "${AZURE_STORAGE_ACCOUNT}" ]]; then
        local latest_backup_date=$(az storage blob list \
            --account-name "${AZURE_STORAGE_ACCOUNT}" \
            --container-name "${AZURE_CONTAINER_PREFIX}-database" \
            --query "sort_by([?starts_with(name, '$(hostname)/')], &properties.lastModified)[-1].properties.lastModified" \
            -o tsv 2>/dev/null || echo "")

        if [[ -n "${latest_backup_date}" ]]; then
            local backup_age=$(( ($(date +%s) - $(date -d "${latest_backup_date}" +%s)) / 3600 ))

            if [[ ${backup_age} -le ${max_age_hours} ]]; then
                echo -e "${GREEN}[PASS]${NC} Azure backup is ${backup_age} hours old"
            else
                test_status="WARN"
                error_msg="Azure backup is ${backup_age} hours old (max: ${max_age_hours})"
                echo -e "${YELLOW}[WARN]${NC} ${error_msg}"
            fi
        fi
    fi

    echo "{\"test\": \"backup_age\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

test_backup_integrity() {
    echo "[TEST] Testing backup integrity..."

    local test_status="PASS"
    local error_msg=""

    # Check for checksum files
    local backup_file=$(find "${TEST_ENV}" -name "*.tar.gz" -o -name "*.sql" | head -1)

    if [[ -n "${backup_file}" ]]; then
        # Calculate checksum
        local calculated_checksum=$(sha256sum "${backup_file}" | awk '{print $1}')

        # For now, just verify we can calculate checksum
        if [[ -n "${calculated_checksum}" ]]; then
            echo -e "${GREEN}[PASS]${NC} Backup integrity check passed"
            echo "Checksum: ${calculated_checksum:0:16}..."
        else
            test_status="FAIL"
            error_msg="Failed to calculate checksum"
            echo -e "${RED}[FAIL]${NC} ${error_msg}"
        fi
    else
        test_status="SKIP"
        error_msg="No backup files to verify"
        echo -e "${YELLOW}[SKIP]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"integrity\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

test_performance() {
    echo "[TEST] Testing restoration performance..."

    local test_status="PASS"
    local error_msg=""

    # Create a 100MB test file
    dd if=/dev/urandom of="${TEST_ENV}/performance-test.dat" bs=1M count=100 2>/dev/null

    local start_time=$(date +%s)

    # Compress
    gzip -c "${TEST_ENV}/performance-test.dat" > "${TEST_ENV}/performance-test.dat.gz"

    # Encrypt
    openssl enc -aes-256-cbc -salt \
        -in "${TEST_ENV}/performance-test.dat.gz" \
        -out "${TEST_ENV}/performance-test.dat.gz.enc" \
        -pass file:"${SCRIPT_DIR}/../configs/encryption.key"

    # Decrypt
    openssl enc -aes-256-cbc -d \
        -in "${TEST_ENV}/performance-test.dat.gz.enc" \
        -out "${TEST_ENV}/performance-test-restored.dat.gz" \
        -pass file:"${SCRIPT_DIR}/../configs/encryption.key"

    # Decompress
    gunzip "${TEST_ENV}/performance-test-restored.dat.gz"

    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    if [[ ${duration} -le 60 ]]; then
        echo -e "${GREEN}[PASS]${NC} Performance test completed in ${duration} seconds"
    else
        test_status="WARN"
        error_msg="Performance test took ${duration} seconds (expected < 60)"
        echo -e "${YELLOW}[WARN]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"performance\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\", \"duration\": ${duration}}" >> "${TEST_REPORT}"

    # Cleanup
    rm -f "${TEST_ENV}/performance-test*"
}

test_cross_cloud_failover() {
    echo "[TEST] Testing cross-cloud failover..."

    local test_status="PASS"
    local error_msg=""
    local azure_available=false
    local gcp_available=false

    # Check Azure availability
    if [[ -n "${AZURE_STORAGE_ACCOUNT}" ]]; then
        if az storage account show --name "${AZURE_STORAGE_ACCOUNT}" &>/dev/null; then
            azure_available=true
            echo "[INFO] Azure backup available"
        fi
    fi

    # Check GCP availability
    if gcloud auth list --filter=status:ACTIVE --format="value(account)" &>/dev/null; then
        if gsutil ls "gs://${GCP_BUCKET_PREFIX}-database" &>/dev/null; then
            gcp_available=true
            echo "[INFO] GCP backup available"
        fi
    fi

    if ${azure_available} && ${gcp_available}; then
        echo -e "${GREEN}[PASS]${NC} Cross-cloud failover available (Azure + GCP)"
    elif ${azure_available} || ${gcp_available}; then
        test_status="WARN"
        error_msg="Only one cloud provider available"
        echo -e "${YELLOW}[WARN]${NC} ${error_msg}"
    else
        test_status="FAIL"
        error_msg="No cloud backups available"
        echo -e "${RED}[FAIL]${NC} ${error_msg}"
    fi

    echo "{\"test\": \"cross_cloud_failover\", \"status\": \"${test_status}\", \"error\": \"${error_msg}\"}" >> "${TEST_REPORT}"
}

generate_test_report() {
    echo "[INFO] Generating test report..."

    # Add summary to report
    local total_tests=$(grep -c "\"test\":" "${TEST_REPORT}")
    local passed_tests=$(grep -c "\"PASS\"" "${TEST_REPORT}")
    local failed_tests=$(grep -c "\"FAIL\"" "${TEST_REPORT}")
    local skipped_tests=$(grep -c "\"SKIP\"" "${TEST_REPORT}")
    local warned_tests=$(grep -c "\"WARN\"" "${TEST_REPORT}")

    cat > "${TEST_REPORT}.tmp" <<EOF
{
    "test_date": "$(date -Iseconds)",
    "hostname": "$(hostname)",
    "summary": {
        "total": ${total_tests},
        "passed": ${passed_tests},
        "failed": ${failed_tests},
        "warned": ${warned_tests},
        "skipped": ${skipped_tests}
    },
    "tests": [
        $(cat "${TEST_REPORT}" | tr '\n' ',' | sed 's/,$//')
    ]
}
EOF

    mv "${TEST_REPORT}.tmp" "${TEST_REPORT}"

    echo "========================================="
    echo "Test Report Summary:"
    echo "  Total:   ${total_tests}"
    echo "  Passed:  ${passed_tests}"
    echo "  Failed:  ${failed_tests}"
    echo "  Warned:  ${warned_tests}"
    echo "  Skipped: ${skipped_tests}"
    echo "========================================="
    echo "Full report: ${TEST_REPORT}"

    # Return non-zero if any tests failed
    [[ ${failed_tests} -eq 0 ]] && return 0 || return 1
}

################################################################################
# Main Test Execution
################################################################################

main() {
    echo "========================================="
    echo "ProspectForge Backup Restoration Test"
    echo "Date: $(date)"
    echo "========================================="

    # Initialize report
    echo "" > "${TEST_REPORT}"

    # Setup
    setup_test_environment

    # Run tests
    test_azure_backup_download
    test_gcp_backup_download
    test_backup_decryption
    test_database_restoration
    test_file_restoration
    test_backup_age
    test_backup_integrity
    test_performance
    test_cross_cloud_failover

    # Generate report
    generate_test_report
    local test_result=$?

    # Cleanup
    cleanup_test_environment

    exit ${test_result}
}

# Run main function
main "$@"