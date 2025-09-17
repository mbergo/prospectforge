#!/bin/bash
# Security Monitoring Script for ProspectForge
# Run via cron: */5 * * * * /opt/security/security-monitor.sh

set -euo pipefail

LOG_FILE="/var/log/security-monitor.log"
ALERT_EMAIL="admin@wfservices.dev"
MAX_FAILED_LOGINS=10
MAX_LOAD=2.0

# Logging function
log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# Send alert email
send_alert() {
    local subject="$1"
    local message="$2"
    echo "$message" | mail -s "SECURITY ALERT: $subject" "$ALERT_EMAIL" 2>/dev/null || true
    log_message "ALERT: $subject - $message"
}

# Check for failed SSH login attempts
check_ssh_failures() {
    local failed_count
    failed_count=$(grep "Failed password" /var/log/auth.log | grep "$(date '+%b %d')" | wc -l)

    if [ "$failed_count" -gt "$MAX_FAILED_LOGINS" ]; then
        send_alert "High SSH Failures" "Detected $failed_count failed SSH login attempts today"
    fi
}

# Check system load
check_system_load() {
    local current_load
    current_load=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $1}' | sed 's/,//')

    if (( $(echo "$current_load > $MAX_LOAD" | bc -l) )); then
        send_alert "High System Load" "Current load: $current_load (threshold: $MAX_LOAD)"
    fi
}

# Check disk usage
check_disk_usage() {
    local disk_usage
    disk_usage=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')

    if [ "$disk_usage" -gt 85 ]; then
        send_alert "High Disk Usage" "Disk usage at $disk_usage%"
    fi
}

# Check for suspicious network connections
check_network_connections() {
    local suspicious_connections
    suspicious_connections=$(netstat -tn | grep ESTABLISHED | wc -l)

    if [ "$suspicious_connections" -gt 100 ]; then
        send_alert "High Connection Count" "Unusual number of connections: $suspicious_connections"
    fi
}

# Check fail2ban status
check_fail2ban() {
    if ! systemctl is-active --quiet fail2ban; then
        send_alert "Fail2ban Down" "Fail2ban service is not running"
    fi

    # Check for recently banned IPs
    local banned_today
    banned_today=$(fail2ban-client status sshd | grep "Currently banned" | awk '{print $4}')

    if [ "$banned_today" -gt 5 ]; then
        send_alert "High Ban Activity" "Currently banned IPs: $banned_today"
    fi
}

# Check for rootkit indicators
check_rootkit_indicators() {
    # Simple checks for common rootkit files
    local suspicious_files=(
        "/tmp/.hidden"
        "/var/tmp/.X11-unix"
        "/usr/bin/kthreadd"
        "/usr/sbin/in.telnetd"
    )

    for file in "${suspicious_files[@]}"; do
        if [ -f "$file" ]; then
            send_alert "Suspicious File Detected" "Found potential rootkit file: $file"
        fi
    done
}

# Check file integrity (simple version)
check_critical_files() {
    local critical_files=(
        "/etc/passwd"
        "/etc/shadow"
        "/etc/sudoers"
        "/etc/ssh/sshd_config"
    )

    for file in "${critical_files[@]}"; do
        if [ -f "${file}.backup" ]; then
            if ! cmp -s "$file" "${file}.backup"; then
                send_alert "Critical File Modified" "File $file has been modified"
                cp "$file" "${file}.backup.$(date +%s)"
            fi
        else
            cp "$file" "${file}.backup"
        fi
    done
}

# Main monitoring routine
main() {
    log_message "Starting security monitoring check"

    check_ssh_failures
    check_system_load
    check_disk_usage
    check_network_connections
    check_fail2ban
    check_rootkit_indicators
    check_critical_files

    log_message "Security monitoring check completed"
}

# Run main function
main