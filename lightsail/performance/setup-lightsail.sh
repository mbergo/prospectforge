#!/bin/bash

# ProspectForge AWS Lightsail Setup Script
# Optimizes server for maximum performance

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
PROJECT_DIR="/var/www/html"
LOG_FILE="/var/log/lightsail-setup.log"

# Function to log messages
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
    log "$1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
    log "WARNING: $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    log "ERROR: $1"
}

# Check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root (use sudo)"
        exit 1
    fi
}

# Update system packages
update_system() {
    print_status "Updating system packages..."
    apt update && apt upgrade -y
    apt autoremove -y
    apt autoclean
}

# Install required packages
install_packages() {
    print_status "Installing required packages..."

    # Essential packages
    apt install -y curl wget git unzip htop iotop nginx certbot python3-certbot-nginx

    # Node.js 18 LTS
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
    apt install -y nodejs

    # PM2 globally
    npm install -g pm2

    # Performance monitoring tools
    apt install -y sysstat iftop nethogs

    print_status "Packages installed successfully"
}

# Configure Nginx
configure_nginx() {
    print_status "Configuring Nginx..."

    # Backup original config
    cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.backup

    # Copy optimized config
    cp nginx.conf /etc/nginx/nginx.conf

    # Test Nginx configuration
    if nginx -t; then
        print_status "Nginx configuration is valid"
        systemctl restart nginx
        systemctl enable nginx
    else
        print_error "Nginx configuration is invalid"
        cp /etc/nginx/nginx.conf.backup /etc/nginx/nginx.conf
        exit 1
    fi
}

# Setup SSL certificates
setup_ssl() {
    print_status "Setting up SSL certificates..."

    # Replace with your actual domain
    local domain="prospectforge.com"

    if [ ! -z "$domain" ] && [ "$domain" != "prospectforge.com" ]; then
        certbot --nginx -d "$domain" -d "www.$domain" --non-interactive --agree-tos --email admin@"$domain"
    else
        print_warning "SSL setup skipped - update domain in script"
    fi
}

# Optimize system performance
optimize_system() {
    print_status "Optimizing system performance..."

    # Increase file limits
    echo "* soft nofile 65535" >> /etc/security/limits.conf
    echo "* hard nofile 65535" >> /etc/security/limits.conf
    echo "root soft nofile 65535" >> /etc/security/limits.conf
    echo "root hard nofile 65535" >> /etc/security/limits.conf

    # Optimize kernel parameters
    cat >> /etc/sysctl.conf << EOF

# ProspectForge Performance Optimizations
net.core.somaxconn = 65535
net.core.rmem_default = 262144
net.core.rmem_max = 16777216
net.core.wmem_default = 262144
net.core.wmem_max = 16777216
net.ipv4.tcp_rmem = 4096 65536 16777216
net.ipv4.tcp_wmem = 4096 65536 16777216
net.ipv4.tcp_congestion_control = bbr
net.ipv4.tcp_max_syn_backlog = 30000
net.ipv4.tcp_max_tw_buckets = 2000000
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 10
net.ipv4.tcp_slow_start_after_idle = 0
vm.swappiness = 10
EOF

    sysctl -p

    # Setup swap if not exists (for small instances)
    if ! swapon --show | grep -q "/swapfile"; then
        print_status "Creating swap file..."
        fallocate -l 1G /swapfile
        chmod 600 /swapfile
        mkswap /swapfile
        swapon /swapfile
        echo '/swapfile none swap sw 0 0' >> /etc/fstab
    fi
}

# Setup project directory
setup_project() {
    print_status "Setting up project directory..."

    # Create directory structure
    mkdir -p "$PROJECT_DIR"
    mkdir -p "$PROJECT_DIR/data"
    mkdir -p "$PROJECT_DIR/logs"
    mkdir -p /var/log/pm2

    # Set proper permissions
    chown -R www-data:www-data "$PROJECT_DIR"
    chmod -R 755 "$PROJECT_DIR"

    # Copy performance configurations
    cp package.json "$PROJECT_DIR/"
    cp server.js "$PROJECT_DIR/"
    cp ecosystem.config.js "$PROJECT_DIR/"

    # Install Node.js dependencies
    cd "$PROJECT_DIR"
    npm install --production

    print_status "Project setup complete"
}

# Setup PM2
setup_pm2() {
    print_status "Setting up PM2..."

    cd "$PROJECT_DIR"

    # Setup PM2 startup script
    pm2 startup systemd -u www-data --hp /var/www

    # Start applications
    sudo -u www-data pm2 start ecosystem.config.js --env production

    # Save PM2 configuration
    sudo -u www-data pm2 save

    print_status "PM2 setup complete"
}

# Setup monitoring
setup_monitoring() {
    print_status "Setting up monitoring..."

    # Copy monitoring script
    cp performance-monitor.sh /usr/local/bin/
    chmod +x /usr/local/bin/performance-monitor.sh

    # Setup cron job for monitoring
    echo "*/5 * * * * /usr/local/bin/performance-monitor.sh monitor" | crontab -

    # Setup logrotate for performance logs
    cat > /etc/logrotate.d/prospectforge << EOF
/var/log/performance-monitor.log {
    daily
    rotate 30
    compress
    delaycompress
    missingok
    notifempty
    create 644 root root
}

/var/log/pm2/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    create 644 www-data www-data
    postrotate
        pm2 reloadLogs
    endscript
}
EOF

    print_status "Monitoring setup complete"
}

# Setup firewall
setup_firewall() {
    print_status "Configuring firewall..."

    # Install UFW if not present
    apt install -y ufw

    # Reset firewall
    ufw --force reset

    # Default policies
    ufw default deny incoming
    ufw default allow outgoing

    # Allow SSH
    ufw allow ssh

    # Allow HTTP and HTTPS
    ufw allow 80/tcp
    ufw allow 443/tcp

    # Allow Node.js app (if needed for direct access)
    ufw allow 3000/tcp

    # Enable firewall
    ufw --force enable

    print_status "Firewall configured"
}

# Final optimizations
final_optimizations() {
    print_status "Applying final optimizations..."

    # Clear caches
    sync && echo 3 > /proc/sys/vm/drop_caches

    # Restart services
    systemctl restart nginx
    systemctl restart cron

    # Generate initial performance report
    /usr/local/bin/performance-monitor.sh report

    print_status "Final optimizations complete"
}

# Main installation function
main() {
    print_status "Starting ProspectForge Lightsail optimization..."
    print_status "Logfile: $LOG_FILE"

    check_root
    update_system
    install_packages
    optimize_system
    setup_project
    configure_nginx
    setup_ssl
    setup_pm2
    setup_monitoring
    setup_firewall
    final_optimizations

    print_status "==================================="
    print_status "ProspectForge optimization complete!"
    print_status "==================================="
    echo
    print_status "Next steps:"
    echo "1. Update your domain in the Nginx configuration"
    echo "2. Run SSL setup: certbot --nginx -d yourdomain.com"
    echo "3. Test the application: curl http://localhost:3000/health"
    echo "4. Monitor performance: /usr/local/bin/performance-monitor.sh monitor"
    echo "5. View PM2 status: pm2 status"
    echo
    print_status "Performance monitoring will run every 5 minutes via cron"
    print_status "Check logs at: $LOG_FILE"
}

# Run main function
main "$@"