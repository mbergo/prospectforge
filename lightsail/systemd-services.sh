#!/bin/bash

# SystemD Service Configuration Script for ProspectForge
# This script creates and configures systemd services for better process management
# Run this script after the main deployment

set -euo pipefail

# Configuration
APP_USER="prospectforge"
APP_DIR="/var/www/prospectforge"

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

log "Setting up SystemD services for ProspectForge..."

# Create systemd service for ProspectForge API
log "Creating systemd service for ProspectForge API..."
sudo tee /etc/systemd/system/prospectforge-api.service > /dev/null <<EOF
[Unit]
Description=ProspectForge API Server
Documentation=https://github.com/mbergo/website
After=network.target
Wants=network.target

[Service]
Type=forking
User=$APP_USER
Group=www-data
WorkingDirectory=$APP_DIR

# PM2 commands
ExecStart=/usr/bin/pm2 start ecosystem.config.js --env production
ExecReload=/usr/bin/pm2 reload ecosystem.config.js --env production
ExecStop=/usr/bin/pm2 stop ecosystem.config.js

# Process management
Restart=always
RestartSec=10
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=prospectforge-api

# Security settings
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=strict
ReadWritePaths=$APP_DIR /var/log/pm2 /home/$APP_USER/.pm2

# Resource limits
LimitNOFILE=65536
LimitNPROC=32768

# Environment
Environment=NODE_ENV=production
Environment=PATH=/usr/bin:/usr/local/bin
Environment=PM2_HOME=/home/$APP_USER/.pm2

[Install]
WantedBy=multi-user.target
EOF

# Create systemd service for monitoring and health checks
log "Creating systemd service for health monitoring..."
sudo tee /etc/systemd/system/prospectforge-monitor.service > /dev/null <<EOF
[Unit]
Description=ProspectForge Health Monitor
After=prospectforge-api.service
Requires=prospectforge-api.service

[Service]
Type=oneshot
User=root
ExecStart=/usr/local/bin/prospectforge-health-check
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Create timer for periodic health checks
log "Creating systemd timer for periodic health checks..."
sudo tee /etc/systemd/system/prospectforge-monitor.timer > /dev/null <<EOF
[Unit]
Description=Run ProspectForge health check every 5 minutes
Requires=prospectforge-monitor.service

[Timer]
OnBootSec=5min
OnUnitActiveSec=5min
Unit=prospectforge-monitor.service

[Install]
WantedBy=timers.target
EOF

# Create backup service
log "Creating systemd service for automated backups..."
sudo tee /etc/systemd/system/prospectforge-backup.service > /dev/null <<EOF
[Unit]
Description=ProspectForge Backup Service
After=prospectforge-api.service

[Service]
Type=oneshot
User=$APP_USER
Group=www-data
ExecStart=/usr/local/bin/prospectforge-backup
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Create timer for daily backups
log "Creating systemd timer for daily backups..."
sudo tee /etc/systemd/system/prospectforge-backup.timer > /dev/null <<EOF
[Unit]
Description=Run ProspectForge backup daily at 2 AM
Requires=prospectforge-backup.service

[Timer]
OnCalendar=daily
Persistent=true
RandomizedDelaySec=300
Unit=prospectforge-backup.service

[Install]
WantedBy=timers.target
EOF

# Create log rotation service
log "Creating systemd service for log rotation..."
sudo tee /etc/systemd/system/prospectforge-logrotate.service > /dev/null <<EOF
[Unit]
Description=ProspectForge Log Rotation
After=prospectforge-api.service

[Service]
Type=oneshot
User=root
ExecStart=/usr/local/bin/prospectforge-logrotate
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Create timer for weekly log rotation
log "Creating systemd timer for log rotation..."
sudo tee /etc/systemd/system/prospectforge-logrotate.timer > /dev/null <<EOF
[Unit]
Description=Run ProspectForge log rotation weekly
Requires=prospectforge-logrotate.service

[Timer]
OnCalendar=weekly
Persistent=true
Unit=prospectforge-logrotate.service

[Install]
WantedBy=timers.target
EOF

# Create enhanced health check script
log "Creating enhanced health check script..."
sudo tee /usr/local/bin/prospectforge-health-check > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Health Check and Auto-Healing Script
HEALTH_LOG="/var/log/prospectforge-health.log"
APP_USER="prospectforge"
MAX_RETRIES=3

log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" | tee -a "$HEALTH_LOG"
}

check_api() {
    local retry_count=0
    while [ $retry_count -lt $MAX_RETRIES ]; do
        if curl -s -f -m 10 http://localhost:3001/health > /dev/null; then
            return 0
        fi
        retry_count=$((retry_count + 1))
        sleep 2
    done
    return 1
}

check_nginx() {
    systemctl is-active --quiet nginx
}

check_disk_space() {
    local usage=$(df / | awk 'NR==2 {print $5}' | sed 's/%//')
    [ "$usage" -lt 90 ]
}

check_memory() {
    local mem_usage=$(free | awk 'NR==2{printf "%.0f", $3*100/$2}')
    [ "$mem_usage" -lt 85 ]
}

# Perform health checks
api_healthy=true
nginx_healthy=true
disk_healthy=true
memory_healthy=true

if ! check_api; then
    log "ERROR: API health check failed"
    api_healthy=false

    # Try to restart the API service
    log "Attempting to restart ProspectForge API..."
    sudo -u "$APP_USER" pm2 restart prospectforge-api
    sleep 10

    if check_api; then
        log "SUCCESS: API service restarted and healthy"
        api_healthy=true
    else
        log "CRITICAL: API service restart failed"
        # Send alert (implement notification system as needed)
    fi
fi

if ! check_nginx; then
    log "ERROR: Nginx is not running"
    nginx_healthy=false

    # Try to restart Nginx
    log "Attempting to restart Nginx..."
    systemctl restart nginx
    sleep 5

    if check_nginx; then
        log "SUCCESS: Nginx restarted successfully"
        nginx_healthy=true
    else
        log "CRITICAL: Nginx restart failed"
    fi
fi

if ! check_disk_space; then
    log "WARNING: Disk usage is above 90%"
    disk_healthy=false

    # Clean up old logs and backups
    find /var/log -name "*.log.*" -mtime +7 -delete 2>/dev/null || true
    find /home/ubuntu/backups -name "*.tar.gz" -mtime +14 -delete 2>/dev/null || true
fi

if ! check_memory; then
    log "WARNING: Memory usage is above 85%"
    memory_healthy=false
fi

# Overall health status
if $api_healthy && $nginx_healthy && $disk_healthy && $memory_healthy; then
    log "SUCCESS: All health checks passed"
    exit 0
else
    log "WARNING: Some health checks failed"
    exit 1
fi
EOF

# Create log rotation script
log "Creating log rotation script..."
sudo tee /usr/local/bin/prospectforge-logrotate > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Log Rotation Script
LOG_DIR="/var/log/pm2"
NGINX_LOG_DIR="/var/log/nginx"
RETENTION_DAYS=30

# Rotate PM2 logs
if [ -d "$LOG_DIR" ]; then
    find "$LOG_DIR" -name "*.log" -size +50M -exec truncate -s 0 {} \;
    find "$LOG_DIR" -name "*.log.*" -mtime +$RETENTION_DAYS -delete
fi

# Rotate Nginx logs (let logrotate handle this, but clean old compressed logs)
if [ -d "$NGINX_LOG_DIR" ]; then
    find "$NGINX_LOG_DIR" -name "*.gz" -mtime +$RETENTION_DAYS -delete
fi

# Rotate ProspectForge health logs
if [ -f "/var/log/prospectforge-health.log" ]; then
    if [ $(stat -f%z "/var/log/prospectforge-health.log" 2>/dev/null || stat -c%s "/var/log/prospectforge-health.log") -gt 10485760 ]; then
        cp /var/log/prospectforge-health.log /var/log/prospectforge-health.log.old
        truncate -s 0 /var/log/prospectforge-health.log
    fi
fi

echo "[$(date)] Log rotation completed"
EOF

# Make scripts executable
sudo chmod +x /usr/local/bin/prospectforge-health-check
sudo chmod +x /usr/local/bin/prospectforge-logrotate

# Reload systemd daemon
log "Reloading systemd daemon..."
sudo systemctl daemon-reload

# Enable services
log "Enabling systemd services..."
sudo systemctl enable prospectforge-api.service
sudo systemctl enable prospectforge-monitor.timer
sudo systemctl enable prospectforge-backup.timer
sudo systemctl enable prospectforge-logrotate.timer

# Start timers
log "Starting systemd timers..."
sudo systemctl start prospectforge-monitor.timer
sudo systemctl start prospectforge-backup.timer
sudo systemctl start prospectforge-logrotate.timer

# Show status
log "SystemD services configuration completed!"
echo ""
echo "Service status:"
sudo systemctl list-timers | grep prospectforge
echo ""
echo "Useful commands:"
echo "- Check API service: sudo systemctl status prospectforge-api"
echo "- View health logs: sudo journalctl -u prospectforge-monitor"
echo "- View backup logs: sudo journalctl -u prospectforge-backup"
echo "- Manual health check: sudo /usr/local/bin/prospectforge-health-check"
echo "- Manual backup: sudo systemctl start prospectforge-backup"
EOF