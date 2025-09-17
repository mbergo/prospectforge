#!/bin/bash

# Monitoring and Alerting Setup for ProspectForge
# This script sets up comprehensive monitoring, logging, and alerting

set -euo pipefail

# Configuration
DOMAIN=${1:-"localhost"}
ALERT_EMAIL=${2:-"admin@$DOMAIN"}
SLACK_WEBHOOK=${3:-""}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}"
    exit 1
}

info() {
    echo -e "${BLUE}[INFO] $1${NC}"
}

log "Setting up monitoring and alerting for ProspectForge..."

# Install monitoring tools
log "Installing monitoring tools..."
sudo apt update
sudo apt install -y \
    htop \
    iotop \
    nethogs \
    ncdu \
    netstat-nat \
    sysstat \
    logwatch \
    mailutils \
    postfix

# Configure Postfix for email alerts (minimal configuration)
log "Configuring Postfix for email alerts..."
sudo debconf-set-selections <<< "postfix postfix/mailname string $DOMAIN"
sudo debconf-set-selections <<< "postfix postfix/main_mailer_type string 'Internet Site'"
sudo DEBIAN_FRONTEND=noninteractive dpkg-reconfigure postfix

# Create comprehensive monitoring script
log "Creating comprehensive monitoring script..."
sudo tee /usr/local/bin/prospectforge-monitor > /dev/null <<EOF
#!/bin/bash

# ProspectForge Comprehensive Monitoring Script
# This script performs various health checks and sends alerts

# Configuration
DOMAIN="$DOMAIN"
ALERT_EMAIL="$ALERT_EMAIL"
SLACK_WEBHOOK="$SLACK_WEBHOOK"
LOG_FILE="/var/log/prospectforge-monitor.log"
STATE_DIR="/var/lib/prospectforge-monitor"
ALERT_COOLDOWN=3600  # 1 hour cooldown between same alerts

# Create state directory
mkdir -p "\$STATE_DIR"

# Logging function
log_message() {
    echo "[\$(date +'%Y-%m-%d %H:%M:%S')] \$1" | tee -a "\$LOG_FILE"
}

# Send email alert
send_email_alert() {
    local subject="\$1"
    local message="\$2"
    local priority="\$3"  # high, medium, low

    echo "\$message" | mail -s "[\$priority] ProspectForge Alert: \$subject" "\$ALERT_EMAIL" 2>/dev/null || true
}

# Send Slack alert
send_slack_alert() {
    local message="\$1"
    local priority="\$2"

    if [[ -n "\$SLACK_WEBHOOK" ]]; then
        local color="#ff0000"  # red for high
        case "\$priority" in
            "medium") color="#ffaa00" ;;  # orange
            "low") color="#00ff00" ;;     # green
        esac

        curl -X POST -H 'Content-type: application/json' \\
            --data "{\"attachments\":[{\"color\":\"\$color\",\"text\":\"\$message\"}]}" \\
            "\$SLACK_WEBHOOK" 2>/dev/null || true
    fi
}

# Check if alert was recently sent
check_alert_cooldown() {
    local alert_type="\$1"
    local cooldown_file="\$STATE_DIR/\$alert_type.last"

    if [[ -f "\$cooldown_file" ]]; then
        local last_alert=\$(cat "\$cooldown_file")
        local current_time=\$(date +%s)
        local time_diff=\$((current_time - last_alert))

        if [[ \$time_diff -lt \$ALERT_COOLDOWN ]]; then
            return 1  # Still in cooldown
        fi
    fi

    echo \$(date +%s) > "\$cooldown_file"
    return 0  # Can send alert
}

# Send alert with cooldown
send_alert() {
    local alert_type="\$1"
    local subject="\$2"
    local message="\$3"
    local priority="\$4"

    if check_alert_cooldown "\$alert_type"; then
        log_message "ALERT [\$priority]: \$subject"
        send_email_alert "\$subject" "\$message" "\$priority"
        send_slack_alert "\$message" "\$priority"
    fi
}

# Check API health
check_api_health() {
    local max_retries=3
    local retry_count=0

    while [[ \$retry_count -lt \$max_retries ]]; do
        if timeout 10 curl -s -f http://localhost:3001/health > /dev/null; then
            log_message "API health check: OK"
            return 0
        fi
        retry_count=\$((retry_count + 1))
        sleep 2
    done

    log_message "API health check: FAILED"
    send_alert "api_down" "API Service Down" "The ProspectForge API is not responding after \$max_retries attempts. Please check the service status." "high"
    return 1
}

# Check Nginx health
check_nginx_health() {
    if systemctl is-active --quiet nginx; then
        if timeout 10 curl -s -f "http://localhost" > /dev/null; then
            log_message "Nginx health check: OK"
            return 0
        else
            log_message "Nginx health check: Service running but not responding"
            send_alert "nginx_not_responding" "Nginx Not Responding" "Nginx service is running but not responding to requests." "high"
            return 1
        fi
    else
        log_message "Nginx health check: FAILED - Service not running"
        send_alert "nginx_down" "Nginx Service Down" "Nginx service is not running." "high"
        return 1
    fi
}

# Check SSL certificate expiration
check_ssl_expiration() {
    if [[ "\$DOMAIN" != "localhost" ]]; then
        local cert_info=\$(echo | openssl s_client -servername "\$DOMAIN" -connect "\$DOMAIN:443" 2>/dev/null | openssl x509 -noout -dates 2>/dev/null)
        if [[ -n "\$cert_info" ]]; then
            local expiry_date=\$(echo "\$cert_info" | grep "notAfter" | cut -d= -f2)
            local expiry_timestamp=\$(date -d "\$expiry_date" +%s)
            local current_timestamp=\$(date +%s)
            local days_until_expiry=\$(( (expiry_timestamp - current_timestamp) / 86400 ))

            if [[ \$days_until_expiry -lt 7 ]]; then
                send_alert "ssl_expiring" "SSL Certificate Expiring Soon" "SSL certificate for \$DOMAIN expires in \$days_until_expiry days." "high"
            elif [[ \$days_until_expiry -lt 30 ]]; then
                send_alert "ssl_expiring_30" "SSL Certificate Expiring in 30 Days" "SSL certificate for \$DOMAIN expires in \$days_until_expiry days." "medium"
            fi

            log_message "SSL certificate expires in \$days_until_expiry days"
        fi
    fi
}

# Check disk space
check_disk_space() {
    local usage=\$(df / | awk 'NR==2 {print \$5}' | sed 's/%//')
    log_message "Disk usage: \${usage}%"

    if [[ \$usage -gt 90 ]]; then
        send_alert "disk_space_critical" "Critical Disk Space" "Disk usage is at \${usage}%. Immediate action required." "high"
    elif [[ \$usage -gt 80 ]]; then
        send_alert "disk_space_warning" "High Disk Space Usage" "Disk usage is at \${usage}%. Consider cleaning up." "medium"
    fi
}

# Check memory usage
check_memory_usage() {
    local mem_usage=\$(free | awk 'NR==2{printf "%.0f", \$3*100/\$2}')
    log_message "Memory usage: \${mem_usage}%"

    if [[ \$mem_usage -gt 90 ]]; then
        send_alert "memory_critical" "Critical Memory Usage" "Memory usage is at \${mem_usage}%. System may become unstable." "high"
    elif [[ \$mem_usage -gt 80 ]]; then
        send_alert "memory_warning" "High Memory Usage" "Memory usage is at \${mem_usage}%." "medium"
    fi
}

# Check CPU load
check_cpu_load() {
    local load_avg=\$(uptime | awk -F'load average:' '{print \$2}' | awk '{print \$1}' | sed 's/,//')
    local cpu_count=\$(nproc)
    local load_percentage=\$(echo "\$load_avg \$cpu_count" | awk '{printf "%.0f", (\$1/\$2)*100}')

    log_message "CPU load: \$load_avg (\\${load_percentage}% of capacity)"

    if [[ \$load_percentage -gt 90 ]]; then
        send_alert "cpu_critical" "Critical CPU Load" "CPU load is at \${load_percentage}% (\$load_avg on \$cpu_count cores)." "high"
    elif [[ \$load_percentage -gt 80 ]]; then
        send_alert "cpu_warning" "High CPU Load" "CPU load is at \${load_percentage}% (\$load_avg on \$cpu_count cores)." "medium"
    fi
}

# Check PM2 processes
check_pm2_processes() {
    local pm2_status=\$(sudo -u prospectforge pm2 jlist 2>/dev/null | jq -r '.[].pm2_env.status' 2>/dev/null || echo "error")

    if [[ "\$pm2_status" == "online" ]]; then
        log_message "PM2 processes: OK"
    else
        log_message "PM2 processes: FAILED"
        send_alert "pm2_down" "PM2 Process Issues" "One or more PM2 processes are not running properly." "high"
    fi
}

# Check database connectivity (if MongoDB is configured)
check_database_connectivity() {
    # This would need to be customized based on your database setup
    log_message "Database connectivity check: Skipped (configure if using external DB)"
}

# Generate daily report
generate_daily_report() {
    local report_file="/tmp/prospectforge-daily-report.txt"

    cat > "\$report_file" <<REPORT
ProspectForge Daily System Report
Generated: \$(date)
Domain: \$DOMAIN

=== SYSTEM STATUS ===
Uptime: \$(uptime -p)
Load Average: \$(uptime | awk -F'load average:' '{print \$2}')
Memory Usage: \$(free -h | awk 'NR==2{printf "%s/%s (%.2f%%)", \$3,\$2,\$3*100/\$2}')
Disk Usage: \$(df -h / | awk 'NR==2{printf "%s/%s (%s)", \$3,\$2,\$5}')

=== SERVICE STATUS ===
Nginx: \$(systemctl is-active nginx)
PM2: \$(sudo -u prospectforge pm2 status --no-color 2>/dev/null | head -5 || echo "Error checking PM2")

=== TRAFFIC SUMMARY ===
\$(tail -1000 /var/log/nginx/prospectforge_ssl_access.log 2>/dev/null | awk '{print \$1}' | sort | uniq -c | sort -nr | head -10 || echo "No traffic data available")

=== RECENT ERRORS ===
\$(tail -20 /var/log/nginx/prospectforge_ssl_error.log 2>/dev/null || echo "No recent errors")

=== SECURITY EVENTS ===
\$(sudo fail2ban-client status 2>/dev/null | grep "jail list" || echo "Fail2ban status unavailable")

REPORT

    if [[ -f "\$report_file" ]]; then
        send_email_alert "Daily System Report" "\$(cat \$report_file)" "low"
        rm "\$report_file"
    fi
}

# Main monitoring function
main() {
    log_message "Starting monitoring check"

    # Perform all health checks
    check_api_health
    check_nginx_health
    check_ssl_expiration
    check_disk_space
    check_memory_usage
    check_cpu_load
    check_pm2_processes
    check_database_connectivity

    # Generate daily report if it's the right time
    local hour=\$(date +%H)
    if [[ "\$hour" == "06" ]]; then  # 6 AM daily report
        generate_daily_report
    fi

    log_message "Monitoring check completed"
}

# Run the monitoring
main "\$@"
EOF

sudo chmod +x /usr/local/bin/prospectforge-monitor

# Create log analysis script
log "Creating log analysis script..."
sudo tee /usr/local/bin/prospectforge-logs > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Log Analysis Script

show_help() {
    echo "ProspectForge Log Analysis Tool"
    echo ""
    echo "Usage: prospectforge-logs [OPTION]"
    echo ""
    echo "Options:"
    echo "  --api           Show API logs"
    echo "  --nginx         Show Nginx access logs"
    echo "  --nginx-errors  Show Nginx error logs"
    echo "  --system        Show system logs"
    echo "  --pm2           Show PM2 logs"
    echo "  --security      Show security-related logs"
    echo "  --stats         Show traffic statistics"
    echo "  --errors        Show recent errors across all services"
    echo "  --live          Follow logs in real-time"
    echo "  --help          Show this help message"
}

show_api_logs() {
    echo "=== API Logs ==="
    sudo -u prospectforge pm2 logs prospectforge-api --lines 50 --nostream
}

show_nginx_logs() {
    echo "=== Nginx Access Logs (last 50 lines) ==="
    sudo tail -50 /var/log/nginx/prospectforge_ssl_access.log 2>/dev/null || \
    sudo tail -50 /var/log/nginx/access.log 2>/dev/null || \
    echo "No Nginx access logs found"
}

show_nginx_errors() {
    echo "=== Nginx Error Logs (last 20 lines) ==="
    sudo tail -20 /var/log/nginx/prospectforge_ssl_error.log 2>/dev/null || \
    sudo tail -20 /var/log/nginx/error.log 2>/dev/null || \
    echo "No Nginx error logs found"
}

show_system_logs() {
    echo "=== System Logs (last 20 lines) ==="
    sudo journalctl --no-pager -n 20
}

show_pm2_logs() {
    echo "=== PM2 Status ==="
    sudo -u prospectforge pm2 status
    echo ""
    echo "=== PM2 Logs ==="
    sudo -u prospectforge pm2 logs --lines 20 --nostream
}

show_security_logs() {
    echo "=== Fail2ban Status ==="
    sudo fail2ban-client status 2>/dev/null || echo "Fail2ban not available"
    echo ""
    echo "=== Auth Logs (last 10 lines) ==="
    sudo tail -10 /var/log/auth.log 2>/dev/null || echo "No auth logs found"
}

show_stats() {
    echo "=== Traffic Statistics ==="
    echo "Top 10 IP addresses (last 1000 requests):"
    sudo tail -1000 /var/log/nginx/prospectforge_ssl_access.log 2>/dev/null | \
    awk '{print $1}' | sort | uniq -c | sort -nr | head -10 || \
    echo "No traffic data available"

    echo ""
    echo "Top 10 requested pages:"
    sudo tail -1000 /var/log/nginx/prospectforge_ssl_access.log 2>/dev/null | \
    awk '{print $7}' | sort | uniq -c | sort -nr | head -10 || \
    echo "No traffic data available"

    echo ""
    echo "Response codes distribution:"
    sudo tail -1000 /var/log/nginx/prospectforge_ssl_access.log 2>/dev/null | \
    awk '{print $9}' | sort | uniq -c | sort -nr || \
    echo "No traffic data available"
}

show_errors() {
    echo "=== Recent Errors Across All Services ==="
    echo ""
    echo "--- API Errors ---"
    sudo -u prospectforge pm2 logs prospectforge-api --err --lines 10 --nostream 2>/dev/null || echo "No API errors"

    echo ""
    echo "--- Nginx Errors ---"
    sudo tail -10 /var/log/nginx/prospectforge_ssl_error.log 2>/dev/null || \
    sudo tail -10 /var/log/nginx/error.log 2>/dev/null || \
    echo "No Nginx errors"

    echo ""
    echo "--- System Errors ---"
    sudo journalctl --no-pager -p err -n 10 || echo "No system errors"
}

follow_logs() {
    echo "Following logs in real-time (Ctrl+C to exit)..."
    echo "API logs will be shown. Use another terminal for other logs."
    sudo -u prospectforge pm2 logs prospectforge-api --lines 0
}

case "${1:-}" in
    --api)          show_api_logs ;;
    --nginx)        show_nginx_logs ;;
    --nginx-errors) show_nginx_errors ;;
    --system)       show_system_logs ;;
    --pm2)          show_pm2_logs ;;
    --security)     show_security_logs ;;
    --stats)        show_stats ;;
    --errors)       show_errors ;;
    --live)         follow_logs ;;
    --help|*)       show_help ;;
esac
EOF

sudo chmod +x /usr/local/bin/prospectforge-logs

# Create performance monitoring script
log "Creating performance monitoring script..."
sudo tee /usr/local/bin/prospectforge-perf > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Performance Monitoring Script

echo "=== ProspectForge Performance Report ==="
echo "Generated: $(date)"
echo ""

echo "=== System Resources ==="
echo "CPU Usage:"
top -bn1 | grep "Cpu(s)" | awk '{print $2 + $4"%"}'

echo ""
echo "Memory Usage:"
free -h

echo ""
echo "Disk Usage:"
df -h /

echo ""
echo "Network Connections:"
netstat -tuln | grep :80
netstat -tuln | grep :443
netstat -tuln | grep :3001

echo ""
echo "=== Process Information ==="
echo "Top CPU consuming processes:"
ps aux --sort=-%cpu | head -10

echo ""
echo "Top Memory consuming processes:"
ps aux --sort=-%mem | head -10

echo ""
echo "=== PM2 Process Details ==="
sudo -u prospectforge pm2 monit 2>/dev/null || echo "PM2 monitoring unavailable"

echo ""
echo "=== Nginx Status ==="
if command -v nginx &> /dev/null; then
    nginx -v
    echo "Active connections: $(netstat -an | grep :80 | grep ESTABLISHED | wc -l)"
fi

echo ""
echo "=== API Response Time Test ==="
response_time=$(curl -o /dev/null -s -w "%{time_total}" http://localhost:3001/health 2>/dev/null || echo "N/A")
echo "API health endpoint response time: ${response_time}s"

echo ""
echo "=== Recent Performance Patterns ==="
echo "Last 24 hours CPU load average:"
sar -u 1 1 2>/dev/null || echo "sysstat not available"

echo ""
echo "Disk I/O statistics:"
iostat 2>/dev/null | tail -10 || echo "iostat not available"
EOF

sudo chmod +x /usr/local/bin/prospectforge-perf

# Set up log rotation for custom logs
log "Setting up log rotation..."
sudo tee /etc/logrotate.d/prospectforge > /dev/null <<'EOF'
/var/log/prospectforge-monitor.log {
    weekly
    rotate 4
    compress
    delaycompress
    missingok
    notifempty
    create 644 root root
}

/var/log/pm2/*.log {
    weekly
    rotate 4
    compress
    delaycompress
    missingok
    notifempty
    copytruncate
    su prospectforge www-data
}
EOF

# Create monitoring systemd service
log "Creating monitoring systemd service..."
sudo tee /etc/systemd/system/prospectforge-monitoring.service > /dev/null <<'EOF'
[Unit]
Description=ProspectForge Comprehensive Monitoring
After=network.target prospectforge-api.service

[Service]
Type=oneshot
User=root
ExecStart=/usr/local/bin/prospectforge-monitor
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Create monitoring timer
sudo tee /etc/systemd/system/prospectforge-monitoring.timer > /dev/null <<'EOF'
[Unit]
Description=Run ProspectForge monitoring every 5 minutes
Requires=prospectforge-monitoring.service

[Timer]
OnBootSec=5min
OnUnitActiveSec=5min
Unit=prospectforge-monitoring.service

[Install]
WantedBy=timers.target
EOF

# Enable and start monitoring services
log "Enabling monitoring services..."
sudo systemctl daemon-reload
sudo systemctl enable prospectforge-monitoring.timer
sudo systemctl start prospectforge-monitoring.timer

# Create dashboard script
log "Creating dashboard script..."
sudo tee /usr/local/bin/prospectforge-dashboard > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Dashboard - Real-time overview

clear

while true; do
    echo "=================================================================="
    echo "             ProspectForge System Dashboard"
    echo "=================================================================="
    echo "Last updated: $(date)"
    echo ""

    # System overview
    echo "🖥️  SYSTEM OVERVIEW"
    echo "   Uptime: $(uptime -p)"
    echo "   Load: $(uptime | awk -F'load average:' '{print $2}')"
    echo "   Memory: $(free -h | awk 'NR==2{printf "%s/%s (%.1f%%)", $3,$2,$3*100/$2}')"
    echo "   Disk: $(df -h / | awk 'NR==2{printf "%s/%s (%s)", $3,$2,$5}')"
    echo ""

    # Service status
    echo "🔧 SERVICE STATUS"
    nginx_status=$(systemctl is-active nginx)
    api_status=$(curl -s -f http://localhost:3001/health >/dev/null && echo "healthy" || echo "unhealthy")
    pm2_status=$(sudo -u prospectforge pm2 jlist 2>/dev/null | jq -r '.[].pm2_env.status' 2>/dev/null | head -1)

    echo "   Nginx: $nginx_status"
    echo "   API: $api_status"
    echo "   PM2: ${pm2_status:-unknown}"
    echo ""

    # Recent activity
    echo "📊 RECENT ACTIVITY (last 10 requests)"
    sudo tail -10 /var/log/nginx/prospectforge_ssl_access.log 2>/dev/null | \
    awk '{print "   " $4 " " $5 " " $1 " " $7 " " $9}' | \
    sed 's/\[//g' | sed 's/\]//g' || echo "   No recent activity"

    echo ""
    echo "Press Ctrl+C to exit, or wait 30 seconds for refresh..."

    sleep 30
    clear
done
EOF

sudo chmod +x /usr/local/bin/prospectforge-dashboard

# Create alerting configuration file
log "Creating alerting configuration..."
sudo tee /etc/prospectforge/monitoring.conf > /dev/null <<EOF
# ProspectForge Monitoring Configuration

# Email settings
ALERT_EMAIL="$ALERT_EMAIL"
SMTP_SERVER="localhost"

# Slack webhook (optional)
SLACK_WEBHOOK="$SLACK_WEBHOOK"

# Thresholds
CPU_WARNING=80
CPU_CRITICAL=90
MEMORY_WARNING=80
MEMORY_CRITICAL=90
DISK_WARNING=80
DISK_CRITICAL=90

# Cooldown periods (seconds)
ALERT_COOLDOWN=3600
CRITICAL_ALERT_COOLDOWN=1800

# Monitoring intervals
HEALTH_CHECK_INTERVAL=300  # 5 minutes
PERFORMANCE_CHECK_INTERVAL=3600  # 1 hour
EOF

sudo mkdir -p /etc/prospectforge
sudo chown root:root /etc/prospectforge/monitoring.conf
sudo chmod 644 /etc/prospectforge/monitoring.conf

log "✅ Monitoring and alerting setup completed!"
echo ""
echo "Monitoring Tools Installed:"
echo "- Comprehensive monitoring: /usr/local/bin/prospectforge-monitor"
echo "- Log analysis: /usr/local/bin/prospectforge-logs"
echo "- Performance monitoring: /usr/local/bin/prospectforge-perf"
echo "- Real-time dashboard: /usr/local/bin/prospectforge-dashboard"
echo ""
echo "Monitoring Configuration:"
echo "- Alert email: $ALERT_EMAIL"
echo "- Monitoring interval: 5 minutes"
echo "- Daily reports: 6 AM"
echo "- Log rotation: Weekly"
echo ""
echo "Usage Examples:"
echo "- View all logs: prospectforge-logs --help"
echo "- Check performance: prospectforge-perf"
echo "- Live dashboard: prospectforge-dashboard"
echo "- Manual monitoring: prospectforge-monitor"
echo ""
echo "Monitoring Status:"
sudo systemctl status prospectforge-monitoring.timer --no-pager