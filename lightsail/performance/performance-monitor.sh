#!/bin/bash

# ProspectForge Performance Monitoring Script
# Monitors server performance, logs metrics, and sends alerts

# Configuration
LOG_FILE="/var/log/performance-monitor.log"
ALERT_EMAIL="admin@prospectforge.com"
ALERT_THRESHOLD_CPU=80
ALERT_THRESHOLD_MEMORY=85
ALERT_THRESHOLD_DISK=90
ALERT_THRESHOLD_RESPONSE_TIME=2000

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to log with timestamp
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Function to send alert (requires mailutils)
send_alert() {
    local subject="$1"
    local message="$2"

    if command -v mail >/dev/null 2>&1; then
        echo "$message" | mail -s "$subject" "$ALERT_EMAIL"
    fi

    log_message "ALERT: $subject - $message"
}

# Function to check CPU usage
check_cpu() {
    local cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | awk -F'%' '{print $1}')
    cpu_usage=${cpu_usage%.*} # Remove decimal part

    echo "CPU Usage: ${cpu_usage}%"

    if [ "$cpu_usage" -gt "$ALERT_THRESHOLD_CPU" ]; then
        send_alert "High CPU Usage Alert" "CPU usage is ${cpu_usage}%, which exceeds threshold of ${ALERT_THRESHOLD_CPU}%"
        return 1
    fi
    return 0
}

# Function to check memory usage
check_memory() {
    local memory_info=$(free | grep Mem)
    local total_memory=$(echo $memory_info | awk '{print $2}')
    local used_memory=$(echo $memory_info | awk '{print $3}')
    local memory_usage=$(( (used_memory * 100) / total_memory ))

    echo "Memory Usage: ${memory_usage}%"

    if [ "$memory_usage" -gt "$ALERT_THRESHOLD_MEMORY" ]; then
        send_alert "High Memory Usage Alert" "Memory usage is ${memory_usage}%, which exceeds threshold of ${ALERT_THRESHOLD_MEMORY}%"
        return 1
    fi
    return 0
}

# Function to check disk usage
check_disk() {
    local disk_usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')

    echo "Disk Usage: ${disk_usage}%"

    if [ "$disk_usage" -gt "$ALERT_THRESHOLD_DISK" ]; then
        send_alert "High Disk Usage Alert" "Disk usage is ${disk_usage}%, which exceeds threshold of ${ALERT_THRESHOLD_DISK}%"
        return 1
    fi
    return 0
}

# Function to check response time
check_response_time() {
    local start_time=$(date +%s%3N)
    local response=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/health)
    local end_time=$(date +%s%3N)
    local response_time=$((end_time - start_time))

    echo "Response Time: ${response_time}ms (HTTP: $response)"

    if [ "$response_time" -gt "$ALERT_THRESHOLD_RESPONSE_TIME" ]; then
        send_alert "Slow Response Time Alert" "Response time is ${response_time}ms, which exceeds threshold of ${ALERT_THRESHOLD_RESPONSE_TIME}ms"
        return 1
    fi

    if [ "$response" != "200" ]; then
        send_alert "HTTP Error Alert" "Health check returned HTTP status $response"
        return 1
    fi

    return 0
}

# Function to check PM2 processes
check_pm2() {
    if command -v pm2 >/dev/null 2>&1; then
        local pm2_status=$(pm2 list | grep -c "online")
        local pm2_total=$(pm2 list | grep -c "prospectforge")

        echo "PM2 Processes: $pm2_status/$pm2_total online"

        if [ "$pm2_status" -lt "$pm2_total" ]; then
            send_alert "PM2 Process Alert" "Only $pm2_status out of $pm2_total PM2 processes are online"
            return 1
        fi
    else
        echo "PM2 not installed"
    fi
    return 0
}

# Function to check Nginx status
check_nginx() {
    if systemctl is-active --quiet nginx; then
        echo "Nginx: Running"
    else
        echo "Nginx: Not running"
        send_alert "Nginx Down Alert" "Nginx service is not running"
        return 1
    fi
    return 0
}

# Function to get performance metrics
get_performance_metrics() {
    echo "=== Performance Metrics $(date) ==="

    # System load
    echo "Load Average: $(uptime | awk -F'load average:' '{print $2}')"

    # Network connections
    echo "Active Connections: $(netstat -an | grep :80 | grep ESTABLISHED | wc -l)"

    # Nginx access log stats (last hour)
    if [ -f "/var/log/nginx/access.log" ]; then
        local hour_ago=$(date -d '1 hour ago' '+%d/%b/%Y:%H')
        local requests_last_hour=$(grep "$hour_ago" /var/log/nginx/access.log | wc -l)
        echo "Requests Last Hour: $requests_last_hour"
    fi

    # Database connections (if applicable)
    # echo "DB Connections: $(ps aux | grep -c postgres)"

    echo "================================"
}

# Function to optimize system
optimize_system() {
    echo "Running system optimizations..."

    # Clear page cache
    sync && echo 1 > /proc/sys/vm/drop_caches

    # Restart PM2 if memory usage is high
    local memory_usage=$(free | grep Mem | awk '{printf "%.0f", ($3/$2) * 100}')
    if [ "$memory_usage" -gt "90" ]; then
        echo "High memory usage detected. Restarting PM2..."
        pm2 restart all
    fi

    # Clean old log files
    find /var/log -name "*.log" -type f -mtime +7 -delete 2>/dev/null || true

    echo "Optimizations complete."
}

# Function to generate report
generate_report() {
    local report_file="/tmp/performance-report-$(date +%Y%m%d-%H%M%S).txt"

    {
        echo "ProspectForge Performance Report"
        echo "Generated: $(date)"
        echo "======================================"
        echo

        get_performance_metrics
        echo

        echo "=== Health Checks ==="
        check_cpu
        check_memory
        check_disk
        check_response_time
        check_pm2
        check_nginx
        echo

        echo "=== System Information ==="
        echo "Uptime: $(uptime -p)"
        echo "Kernel: $(uname -r)"
        echo "Processes: $(ps aux | wc -l)"
        echo

        echo "=== Nginx Status ==="
        if command -v nginx >/dev/null 2>&1; then
            nginx -t 2>&1
        fi
        echo

        echo "=== PM2 Status ==="
        if command -v pm2 >/dev/null 2>&1; then
            pm2 list
        fi

    } > "$report_file"

    echo "Report generated: $report_file"
}

# Main execution
main() {
    local action="${1:-monitor}"

    case "$action" in
        "monitor")
            log_message "Starting performance monitoring..."

            # Run all checks
            local alerts=0

            check_cpu || ((alerts++))
            check_memory || ((alerts++))
            check_disk || ((alerts++))
            check_response_time || ((alerts++))
            check_pm2 || ((alerts++))
            check_nginx || ((alerts++))

            if [ "$alerts" -eq 0 ]; then
                echo -e "${GREEN}All checks passed ✓${NC}"
                log_message "All performance checks passed"
            else
                echo -e "${RED}$alerts alerts detected${NC}"
                log_message "$alerts performance alerts detected"
            fi
            ;;

        "metrics")
            get_performance_metrics
            ;;

        "optimize")
            optimize_system
            ;;

        "report")
            generate_report
            ;;

        *)
            echo "Usage: $0 {monitor|metrics|optimize|report}"
            echo "  monitor  - Run all performance checks"
            echo "  metrics  - Display current performance metrics"
            echo "  optimize - Run system optimizations"
            echo "  report   - Generate detailed performance report"
            exit 1
            ;;
    esac
}

# Check if running as root for some operations
if [[ $EUID -ne 0 ]] && [[ "$1" == "optimize" ]]; then
    echo "Warning: Some optimizations require root privileges"
fi

# Execute main function
main "$@"