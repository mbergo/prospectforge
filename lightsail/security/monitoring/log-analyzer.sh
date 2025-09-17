#!/bin/bash
# Advanced Log Analysis Script for ProspectForge Security
# Generate security reports from logs

set -euo pipefail

REPORT_DIR="/var/log/security-reports"
NGINX_LOG="/var/log/nginx/access.log"
AUTH_LOG="/var/log/auth.log"
FAIL2BAN_LOG="/var/log/fail2ban.log"

# Create report directory
mkdir -p "$REPORT_DIR"

# Generate daily security report
generate_daily_report() {
    local report_file="$REPORT_DIR/security-report-$(date +%Y%m%d).txt"
    local date_filter=$(date '+%d/%b/%Y')

    cat > "$report_file" << EOF
SECURITY REPORT - $(date '+%Y-%m-%d %H:%M:%S')
================================================

NGINX ACCESS ANALYSIS
---------------------
Total requests: $(grep "$date_filter" "$NGINX_LOG" | wc -l)
Unique IPs: $(grep "$date_filter" "$NGINX_LOG" | awk '{print $1}' | sort -u | wc -l)
4xx errors: $(grep "$date_filter" "$NGINX_LOG" | grep -E ' 4[0-9]{2} ' | wc -l)
5xx errors: $(grep "$date_filter" "$NGINX_LOG" | grep -E ' 5[0-9]{2} ' | wc -l)

TOP 10 IP ADDRESSES BY REQUEST COUNT:
$(grep "$date_filter" "$NGINX_LOG" | awk '{print $1}' | sort | uniq -c | sort -nr | head -10)

SUSPICIOUS REQUEST PATTERNS:
$(grep "$date_filter" "$NGINX_LOG" | grep -iE "(sql|xss|script|eval|exec|\.php|\.asp|admin|wp-)" | head -20)

SSH ACCESS ANALYSIS
-------------------
Total SSH attempts: $(grep "$(date '+%b %d')" "$AUTH_LOG" | grep "sshd" | wc -l)
Failed logins: $(grep "$(date '+%b %d')" "$AUTH_LOG" | grep "Failed password" | wc -l)
Successful logins: $(grep "$(date '+%b %d')" "$AUTH_LOG" | grep "Accepted password\|Accepted publickey" | wc -l)

TOP FAILED LOGIN SOURCES:
$(grep "$(date '+%b %d')" "$AUTH_LOG" | grep "Failed password" | awk '{print $11}' | sort | uniq -c | sort -nr | head -10)

FAIL2BAN ACTIVITY
-----------------
Bans today: $(grep "$(date '+%Y-%m-%d')" "$FAIL2BAN_LOG" | grep "Ban " | wc -l)
Currently banned: $(fail2ban-client status sshd | grep "Currently banned" | awk '{print $4}')

RECENTLY BANNED IPs:
$(grep "$(date '+%Y-%m-%d')" "$FAIL2BAN_LOG" | grep "Ban " | tail -10)

SYSTEM METRICS
--------------
Current load: $(uptime | awk -F'load average:' '{print $2}')
Disk usage: $(df -h / | tail -1 | awk '{print $5}')
Memory usage: $(free -h | grep Mem | awk '{print $3"/"$2}')
Active connections: $(netstat -tn | grep ESTABLISHED | wc -l)

SECURITY RECOMMENDATIONS
------------------------
EOF

    # Add specific recommendations based on analysis
    if [ "$(grep "$date_filter" "$NGINX_LOG" | grep -iE "(sql|xss|script)" | wc -l)" -gt 10 ]; then
        echo "⚠️  HIGH: Detected potential SQL/XSS attack attempts - Review and strengthen input validation" >> "$report_file"
    fi

    if [ "$(grep "$(date '+%b %d')" "$AUTH_LOG" | grep "Failed password" | wc -l)" -gt 50 ]; then
        echo "⚠️  MEDIUM: High number of SSH failures - Consider changing SSH port or implementing geographic blocking" >> "$report_file"
    fi

    echo "✅ Daily security report generated: $report_file"
}

# Analyze attack patterns
analyze_attack_patterns() {
    echo "=== ATTACK PATTERN ANALYSIS ==="

    echo "Most common attack vectors:"
    grep -iE "(sql|xss|script|eval|exec|\.php|\.asp|admin|wp-)" "$NGINX_LOG" | \
        awk '{print $7}' | sort | uniq -c | sort -nr | head -10

    echo "Geographic distribution of attacks:"
    grep -E ' 4[0-9]{2} ' "$NGINX_LOG" | awk '{print $1}' | sort -u | \
        while read ip; do
            country=$(geoiplookup "$ip" 2>/dev/null | awk -F': ' '{print $2}' | head -1)
            echo "$ip - $country"
        done | sort | uniq -c | sort -nr | head -10
}

# Check for anomalies
detect_anomalies() {
    echo "=== ANOMALY DETECTION ==="

    # Unusual request spikes
    local avg_requests
    avg_requests=$(grep "$(date -d '1 day ago' '+%d/%b/%Y')" "$NGINX_LOG" | wc -l)
    local today_requests
    today_requests=$(grep "$(date '+%d/%b/%Y')" "$NGINX_LOG" | wc -l)

    if [ "$today_requests" -gt $((avg_requests * 2)) ]; then
        echo "⚠️  ANOMALY: Request volume spike detected (today: $today_requests, avg: $avg_requests)"
    fi

    # Unusual user agents
    echo "Suspicious User Agents:"
    grep "$(date '+%d/%b/%Y')" "$NGINX_LOG" | \
        awk -F'"' '{print $6}' | grep -iE "(bot|crawl|scan|hack|exploit)" | \
        sort | uniq -c | sort -nr | head -5
}

# Main execution
main() {
    echo "Starting security log analysis..."

    generate_daily_report
    analyze_attack_patterns
    detect_anomalies

    echo "Security analysis completed. Check $REPORT_DIR for detailed reports."
}

# Run if executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi