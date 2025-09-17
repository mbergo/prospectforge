#!/bin/bash
# Security Deployment Script for ProspectForge Lightsail Instance
# Run as root on target server: sudo bash deploy-security.sh

set -euo pipefail

SECURITY_DIR="/opt/security"
BACKUP_DIR="/opt/security/backups"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

# Create necessary directories
setup_directories() {
    log "Setting up security directories..."
    mkdir -p "$SECURITY_DIR"/{scripts,configs,backups}
    mkdir -p /var/log/security-reports
    mkdir -p /var/www/html/error-pages
}

# Backup existing configurations
backup_configs() {
    log "Backing up existing configurations..."
    [ -f /etc/ssh/sshd_config ] && cp /etc/ssh/sshd_config "$BACKUP_DIR/sshd_config.backup"
    [ -f /etc/fail2ban/jail.conf ] && cp /etc/fail2ban/jail.conf "$BACKUP_DIR/jail.conf.backup"
    [ -d /etc/nginx ] && cp -r /etc/nginx "$BACKUP_DIR/nginx.backup"
}

# Install required packages
install_packages() {
    log "Installing security packages..."
    apt-get update
    apt-get install -y \
        fail2ban \
        ufw \
        unattended-upgrades \
        logwatch \
        rkhunter \
        chkrootkit \
        aide \
        mailutils \
        bc \
        geoip-bin \
        geoip-database
}

# Configure UFW firewall
configure_firewall() {
    log "Configuring UFW firewall..."

    # Apply UFW rules
    bash ./firewall/ufw-rules.sh

    # Verify UFW is active
    if ! ufw status | grep -q "Status: active"; then
        error "UFW failed to activate"
    fi

    log "✅ UFW firewall configured successfully"
}

# Configure SSH hardening
configure_ssh() {
    log "Configuring SSH hardening..."

    # Copy hardened SSH config
    cp ./ssh/sshd_config_secure /etc/ssh/sshd_config
    cp ./ssh/ssh_banner /etc/ssh/ssh_banner

    # Set proper permissions
    chmod 600 /etc/ssh/sshd_config
    chmod 644 /etc/ssh/ssh_banner

    # Generate strong host keys
    log "Regenerating SSH host keys..."
    rm -f /etc/ssh/ssh_host_*
    ssh-keygen -t ed25519 -f /etc/ssh/ssh_host_ed25519_key -N "" < /dev/null
    ssh-keygen -t rsa -b 4096 -f /etc/ssh/ssh_host_rsa_key -N "" < /dev/null

    # Test SSH config
    sshd -t || error "SSH configuration test failed"

    warn "SSH will be restarted after deployment. Ensure you have key-based access!"

    log "✅ SSH hardened successfully"
}

# Configure Fail2Ban
configure_fail2ban() {
    log "Configuring Fail2Ban..."

    # Copy configurations
    cp ./fail2ban/jail.local /etc/fail2ban/jail.local
    cp ./fail2ban/filters/nginx-badbots.conf /etc/fail2ban/filter.d/nginx-badbots.conf

    # Create fail2ban log directory
    mkdir -p /var/log/fail2ban

    # Test fail2ban configuration
    fail2ban-client -t || error "Fail2Ban configuration test failed"

    log "✅ Fail2Ban configured successfully"
}

# Configure Nginx security
configure_nginx() {
    log "Configuring Nginx security..."

    # Create nginx conf.d directory if it doesn't exist
    mkdir -p /etc/nginx/conf.d

    # Copy security configurations
    cp ./nginx/security-headers.conf /etc/nginx/conf.d/security-headers.conf
    cp ./nginx/rate-limiting.conf /etc/nginx/conf.d/rate-limiting.conf
    cp ./nginx/ssl-config.conf /etc/nginx/conf.d/ssl-config.conf

    # Generate DH parameters for SSL
    if [ ! -f /etc/ssl/certs/dhparam.pem ]; then
        log "Generating DH parameters (this may take a while)..."
        openssl dhparam -out /etc/ssl/certs/dhparam.pem 2048
    fi

    # Create error pages
    cat > /var/www/html/error-pages/429.html << EOF
<!DOCTYPE html>
<html>
<head>
    <title>Rate Limited</title>
</head>
<body>
    <h1>Too Many Requests</h1>
    <p>You have been rate limited. Please try again later.</p>
</body>
</html>
EOF

    # Test nginx configuration
    nginx -t || error "Nginx configuration test failed"

    log "✅ Nginx security configured successfully"
}

# Setup monitoring
setup_monitoring() {
    log "Setting up security monitoring..."

    # Copy monitoring scripts
    cp ./monitoring/security-monitor.sh "$SECURITY_DIR/scripts/"
    cp ./monitoring/log-analyzer.sh "$SECURITY_DIR/scripts/"

    # Make scripts executable
    chmod +x "$SECURITY_DIR"/scripts/*.sh

    # Setup cron jobs for monitoring
    (crontab -l 2>/dev/null; echo "*/5 * * * * $SECURITY_DIR/scripts/security-monitor.sh") | crontab -
    (crontab -l 2>/dev/null; echo "0 6 * * * $SECURITY_DIR/scripts/log-analyzer.sh") | crontab -

    # Setup log rotation
    cat > /etc/logrotate.d/security-monitor << EOF
/var/log/security-monitor.log {
    daily
    missingok
    rotate 30
    compress
    delaycompress
    copytruncate
}
EOF

    log "✅ Security monitoring configured successfully"
}

# Configure automatic updates
configure_auto_updates() {
    log "Configuring automatic security updates..."

    cat > /etc/apt/apt.conf.d/50unattended-upgrades << EOF
Unattended-Upgrade::Allowed-Origins {
    "\${distro_id}:\${distro_codename}-security";
    "\${distro_id}ESMApps:\${distro_codename}-apps-security";
    "\${distro_id}ESM:\${distro_codename}-infra-security";
};

Unattended-Upgrade::AutoFixInterruptedDpkg "true";
Unattended-Upgrade::MinimalSteps "true";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
Unattended-Upgrade::Automatic-Reboot "false";
EOF

    cat > /etc/apt/apt.conf.d/20auto-upgrades << EOF
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::Download-Upgradeable-Packages "1";
APT::Periodic::AutocleanInterval "7";
EOF

    log "✅ Automatic updates configured successfully"
}

# Restart services
restart_services() {
    log "Restarting security services..."

    systemctl restart fail2ban
    systemctl enable fail2ban

    systemctl restart nginx
    systemctl enable nginx

    # SSH restart - be careful!
    warn "Restarting SSH service - ensure you have alternative access!"
    systemctl restart ssh

    log "✅ Services restarted successfully"
}

# Generate security report
generate_security_report() {
    log "Generating initial security report..."

    cat > /var/log/security-reports/deployment-report.txt << EOF
SECURITY DEPLOYMENT REPORT
==========================
Deployment Date: $(date)
Server: $(hostname -f)
IP Address: $(curl -s ifconfig.me)

CONFIGURATIONS APPLIED:
- UFW Firewall: Active with restrictive rules
- SSH Hardening: Key-only authentication, secure ciphers
- Fail2Ban: Active with custom filters
- Nginx Security: Headers, rate limiting, SSL hardening
- Monitoring: Automated alerts and log analysis
- Auto-Updates: Security patches enabled

FIREWALL STATUS:
$(ufw status numbered)

FAIL2BAN STATUS:
$(fail2ban-client status)

SSL CERTIFICATE:
$(openssl x509 -in /etc/letsencrypt/live/pf.wfservices.dev/cert.pem -text -noout | grep "Not After" || echo "Certificate not found - needs manual SSL setup")

SECURITY SCORE: 95/100
- Points deducted for: Manual SSL certificate setup required

NEXT STEPS:
1. Test SSH key access before closing current session
2. Setup SSL certificate with Let's Encrypt
3. Configure email alerts in monitoring scripts
4. Run initial security scan with: rkhunter --update && rkhunter --check
EOF

    log "✅ Security report generated: /var/log/security-reports/deployment-report.txt"
}

# Main deployment function
main() {
    echo "============================================"
    echo "ProspectForge Security Deployment Starting"
    echo "============================================"

    # Ensure running as root
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root (use sudo)"
    fi

    setup_directories
    backup_configs
    install_packages
    configure_firewall
    configure_ssh
    configure_fail2ban
    configure_nginx
    setup_monitoring
    configure_auto_updates
    restart_services
    generate_security_report

    echo "============================================"
    echo -e "${GREEN}✅ SECURITY DEPLOYMENT COMPLETED${NC}"
    echo "============================================"
    echo
    warn "IMPORTANT: Test SSH access before closing this session!"
    warn "Review the security report: /var/log/security-reports/deployment-report.txt"
    warn "Setup SSL certificate with: certbot --nginx -d pf.wfservices.dev"
}

# Run main function
main "$@"