#!/bin/bash
# ProspectForge Automated Backup Setup
# Configure cron jobs for automated database backups

set -euo pipefail

# Configuration
SCRIPT_DIR="/home/mbergo/github/website/lightsail/database/backups"
BACKUP_SCRIPT="$SCRIPT_DIR/backup.sh"
LOG_DIR="/var/log"
CRON_LOG="$LOG_DIR/prospectforge-backup-cron.log"

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log() {
    local level=$1
    shift
    local message="$*"

    case $level in
        INFO)  echo -e "${GREEN}[INFO]${NC} $message" ;;
        WARN)  echo -e "${YELLOW}[WARN]${NC} $message" ;;
        ERROR) echo -e "${RED}[ERROR]${NC} $message" ;;
    esac
}

# Check if running as root
check_permissions() {
    if [[ $EUID -ne 0 ]]; then
        log ERROR "This script must be run as root for cron setup"
        log INFO "Please run: sudo $0"
        exit 1
    fi
}

# Create log directory and files
setup_logging() {
    log INFO "Setting up logging..."

    # Create log file if it doesn't exist
    touch "$CRON_LOG"
    chown root:root "$CRON_LOG"
    chmod 644 "$CRON_LOG"

    # Setup logrotate for backup logs
    cat > /etc/logrotate.d/prospectforge-backup << 'EOF'
/var/log/prospectforge-backup.log
/var/log/prospectforge-backup-cron.log {
    daily
    missingok
    rotate 30
    compress
    delaycompress
    notifempty
    copytruncate
    su root root
}
EOF

    log INFO "Logging configured successfully"
}

# Install cron job
install_cron() {
    local schedule=$1
    log INFO "Installing cron job with schedule: $schedule"

    # Backup existing crontab
    crontab -l > /tmp/crontab.backup 2>/dev/null || true

    # Remove existing ProspectForge backup jobs
    crontab -l 2>/dev/null | grep -v "prospectforge.*backup" > /tmp/crontab.new || true

    # Add new cron job
    cat >> /tmp/crontab.new << EOF

# ProspectForge Database Backup
# Automated backup with S3 upload and cleanup
$schedule cd $SCRIPT_DIR && ./backup.sh >> $CRON_LOG 2>&1
EOF

    # Install new crontab
    crontab /tmp/crontab.new

    # Clean up
    rm -f /tmp/crontab.new

    log INFO "Cron job installed successfully"
}

# Test backup script
test_backup() {
    log INFO "Testing backup script..."

    if [[ ! -f "$BACKUP_SCRIPT" ]]; then
        log ERROR "Backup script not found: $BACKUP_SCRIPT"
        exit 1
    fi

    if [[ ! -x "$BACKUP_SCRIPT" ]]; then
        log ERROR "Backup script is not executable: $BACKUP_SCRIPT"
        exit 1
    fi

    # Test dependencies and connection
    if cd "$SCRIPT_DIR" && ./backup.sh test; then
        log INFO "Backup script test passed"
    else
        log ERROR "Backup script test failed"
        exit 1
    fi
}

# Show current cron jobs
show_cron() {
    log INFO "Current cron jobs:"
    echo "===================="
    crontab -l | grep -A 5 -B 5 "prospectforge" || log WARN "No ProspectForge cron jobs found"
    echo ""
}

# Remove cron jobs
remove_cron() {
    log WARN "Removing ProspectForge backup cron jobs..."

    # Backup existing crontab
    crontab -l > /tmp/crontab.backup 2>/dev/null || true

    # Remove ProspectForge backup jobs
    crontab -l 2>/dev/null | grep -v "prospectforge.*backup" > /tmp/crontab.new || true

    # Install cleaned crontab
    crontab /tmp/crontab.new

    # Clean up
    rm -f /tmp/crontab.new

    log INFO "Cron jobs removed successfully"
}

# Setup environment file for cron
setup_environment() {
    log INFO "Setting up environment for cron jobs..."

    # Create environment file for cron
    cat > /etc/cron.d/prospectforge-backup-env << 'EOF'
# Environment variables for ProspectForge backup
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
SHELL=/bin/bash

# Database credentials (override in /etc/environment or systemd if needed)
# DB_USER=prospectforge_app
# DB_PASSWORD=PF_App_2024!Secure

# AWS configuration
# AWS_REGION=us-east-1
# BACKUP_S3_BUCKET=prospectforge-backups
# BACKUP_RETENTION_DAYS=90

# Notification settings (optional)
# SLACK_WEBHOOK_URL=https://hooks.slack.com/...
# EMAIL_NOTIFICATION=admin@prospectforge.com
EOF

    chmod 644 /etc/cron.d/prospectforge-backup-env

    log INFO "Environment configuration created: /etc/cron.d/prospectforge-backup-env"
    log WARN "Please edit the environment file to set your credentials!"
}

# Interactive setup
interactive_setup() {
    log INFO "=== ProspectForge Backup Automation Setup ==="
    echo ""

    # Check prerequisites
    test_backup

    echo ""
    log INFO "Select backup schedule:"
    echo "1) Daily at 2:00 AM (recommended for production)"
    echo "2) Daily at 3:00 AM"
    echo "3) Twice daily (2:00 AM and 2:00 PM)"
    echo "4) Every 6 hours"
    echo "5) Custom schedule"
    echo "6) Show current cron jobs"
    echo "7) Remove existing cron jobs"
    echo ""

    read -p "Enter your choice (1-7): " choice

    case $choice in
        1)
            install_cron "0 2 * * *"
            ;;
        2)
            install_cron "0 3 * * *"
            ;;
        3)
            install_cron "0 2,14 * * *"
            ;;
        4)
            install_cron "0 */6 * * *"
            ;;
        5)
            echo ""
            log INFO "Enter custom cron schedule (e.g., '0 2 * * *' for daily at 2 AM):"
            read -p "Schedule: " custom_schedule
            if [[ -n "$custom_schedule" ]]; then
                install_cron "$custom_schedule"
            else
                log ERROR "No schedule provided"
                exit 1
            fi
            ;;
        6)
            show_cron
            exit 0
            ;;
        7)
            remove_cron
            exit 0
            ;;
        *)
            log ERROR "Invalid choice"
            exit 1
            ;;
    esac

    # Setup additional components
    setup_logging
    setup_environment

    echo ""
    log INFO "=== Setup Complete ==="
    log INFO "✓ Cron job installed"
    log INFO "✓ Logging configured"
    log INFO "✓ Environment template created"
    echo ""
    log WARN "Next steps:"
    log WARN "1. Edit /etc/cron.d/prospectforge-backup-env with your credentials"
    log WARN "2. Ensure AWS CLI is configured with appropriate permissions"
    log WARN "3. Create S3 bucket for backups if it doesn't exist"
    log WARN "4. Test the backup manually: cd $SCRIPT_DIR && ./backup.sh"
    echo ""
    show_cron
}

# Manual cron installation
manual_install() {
    local schedule="$1"
    check_permissions
    test_backup
    install_cron "$schedule"
    setup_logging
    setup_environment

    log INFO "Manual installation complete"
    log INFO "Schedule: $schedule"
    show_cron
}

# Main function
main() {
    case "${1:-interactive}" in
        interactive)
            check_permissions
            interactive_setup
            ;;
        install)
            if [[ -z "${2:-}" ]]; then
                log ERROR "Please specify cron schedule"
                log INFO "Example: $0 install '0 2 * * *'"
                exit 1
            fi
            manual_install "$2"
            ;;
        remove)
            check_permissions
            remove_cron
            ;;
        show)
            show_cron
            ;;
        test)
            test_backup
            ;;
        help|*)
            echo "ProspectForge Backup Automation Setup"
            echo ""
            echo "Usage: $0 {interactive|install|remove|show|test}"
            echo ""
            echo "Commands:"
            echo "  interactive           - Interactive setup (default)"
            echo "  install '<schedule>'  - Install cron job with custom schedule"
            echo "  remove               - Remove all ProspectForge backup cron jobs"
            echo "  show                 - Show current cron jobs"
            echo "  test                 - Test backup script"
            echo ""
            echo "Examples:"
            echo "  sudo $0                           # Interactive setup"
            echo "  sudo $0 install '0 2 * * *'       # Daily at 2 AM"
            echo "  sudo $0 install '0 */6 * * *'     # Every 6 hours"
            echo "  sudo $0 remove                    # Remove cron jobs"
            echo "  $0 test                           # Test backup script"
            echo ""
            echo "Common cron schedules:"
            echo "  '0 2 * * *'    - Daily at 2:00 AM"
            echo "  '0 */6 * * *'  - Every 6 hours"
            echo "  '0 2,14 * * *' - Twice daily (2 AM and 2 PM)"
            echo "  '0 2 * * 0'    - Weekly on Sunday at 2 AM"
            ;;
    esac
}

# Run main function
main "$@"