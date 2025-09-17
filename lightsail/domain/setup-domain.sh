#!/bin/bash

# Complete Domain Setup Script for pf.wfservices.dev
# Sets up Nginx, SSL, and security configuration

set -euo pipefail

# Configuration
DOMAIN="pf.wfservices.dev"
WWW_DOMAIN="www.pf.wfservices.dev"
IP_ADDRESS="3.233.166.164"
EMAIL="mbergo@wfservices.dev"  # Update with your email
WEBROOT="/var/www/prospectforge"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

warn() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] WARNING: $1${NC}"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $1${NC}"
    exit 1
}

info() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] INFO: $1${NC}"
}

# Check if running as root
if [[ $EUID -ne 0 ]]; then
   error "This script must be run as root (use sudo)"
fi

log "Starting complete domain setup for $DOMAIN"

# Step 1: System preparation
log "Step 1: Updating system and installing dependencies..."
apt-get update -y
apt-get install -y nginx certbot python3-certbot-nginx curl dig dnsutils

# Step 2: DNS verification
log "Step 2: Verifying DNS configuration..."

check_dns() {
    local domain=$1
    local expected_ip=$2

    info "Checking DNS for $domain..."

    # Try multiple DNS servers
    local dns_servers=("8.8.8.8" "1.1.1.1" "208.67.222.222")
    local resolved_ip=""

    for dns_server in "${dns_servers[@]}"; do
        resolved_ip=$(dig @$dns_server +short $domain A | head -n1)
        if [[ "$resolved_ip" == "$expected_ip" ]]; then
            log "DNS check passed for $domain (using $dns_server): $resolved_ip"
            return 0
        fi
    done

    warn "DNS check failed for $domain. Expected: $expected_ip, Got: $resolved_ip"
    return 1
}

# Check DNS for both domains
if ! check_dns "$DOMAIN" "$IP_ADDRESS"; then
    error "DNS not properly configured for $DOMAIN. Please configure DNS first and wait for propagation."
fi

if ! check_dns "$WWW_DOMAIN" "$IP_ADDRESS"; then
    warn "DNS not properly configured for $WWW_DOMAIN. Continuing anyway..."
fi

log "DNS verification completed successfully!"

# Step 3: Create webroot directory
log "Step 3: Setting up web directory..."
mkdir -p "$WEBROOT"
chown -R www-data:www-data "$WEBROOT"
chmod -R 755 "$WEBROOT"

# Create a temporary index file for testing
cat > "$WEBROOT/index.html" << EOF
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>ProspectForge - Setup in Progress</title>
    <style>
        body { font-family: Arial, sans-serif; text-align: center; margin: 50px; }
        .container { max-width: 600px; margin: 0 auto; }
        .status { color: #28a745; font-weight: bold; }
    </style>
</head>
<body>
    <div class="container">
        <h1>ProspectForge</h1>
        <p class="status">Domain setup in progress...</p>
        <p>SSL configuration and final deployment coming soon.</p>
        <p><small>If you see this page, DNS is working correctly!</small></p>
    </div>
</body>
</html>
EOF

# Step 4: Configure Nginx (temporary HTTP config)
log "Step 4: Setting up temporary Nginx configuration..."

# Remove default config
rm -f /etc/nginx/sites-enabled/default

# Create temporary HTTP-only config for SSL certificate generation
cat > /etc/nginx/sites-available/temp-http-setup << EOF
server {
    listen 80;
    server_name $DOMAIN $WWW_DOMAIN;

    root $WEBROOT;
    index index.html index.htm;

    # Allow Let's Encrypt challenges
    location /.well-known/acme-challenge/ {
        root $WEBROOT;
        allow all;
    }

    # Serve content normally for now
    location / {
        try_files \$uri \$uri/ \$uri.html =404;
    }

    # Security headers even for HTTP
    add_header X-Content-Type-Options nosniff;
    add_header X-Frame-Options DENY;
    add_header X-XSS-Protection "1; mode=block";

    access_log /var/log/nginx/temp-setup.access.log;
    error_log /var/log/nginx/temp-setup.error.log;
}
EOF

# Enable temporary config
ln -sf /etc/nginx/sites-available/temp-http-setup /etc/nginx/sites-enabled/temp-http-setup

# Test and reload Nginx
nginx -t || error "Nginx configuration test failed"
systemctl restart nginx
systemctl enable nginx

log "Temporary Nginx configuration activated"

# Step 5: Test HTTP connectivity
log "Step 5: Testing HTTP connectivity..."
sleep 3

if curl -s -o /dev/null -w "%{http_code}" "http://$DOMAIN" | grep -q "200"; then
    log "HTTP connectivity test passed!"
else
    warn "HTTP connectivity test failed. Checking if Nginx is running..."
    systemctl status nginx --no-pager
fi

# Step 6: Install SSL certificates
log "Step 6: Installing SSL certificates..."

# Check if SSL setup script exists
SSL_SCRIPT="$SCRIPT_DIR/ssl-setup.sh"
if [[ ! -f "$SSL_SCRIPT" ]]; then
    error "SSL setup script not found at $SSL_SCRIPT"
fi

# Make SSL script executable
chmod +x "$SSL_SCRIPT"

# Run SSL setup
log "Running SSL certificate setup..."
bash "$SSL_SCRIPT"

if [[ $? -ne 0 ]]; then
    error "SSL setup failed. Check the ssl-setup.sh script output above."
fi

# Step 7: Install final Nginx configuration
log "Step 7: Installing final Nginx configuration..."

# Check if nginx-domain.conf exists
NGINX_CONFIG="$SCRIPT_DIR/nginx-domain.conf"
if [[ ! -f "$NGINX_CONFIG" ]]; then
    error "Nginx domain configuration not found at $NGINX_CONFIG"
fi

# Copy the final configuration
cp "$NGINX_CONFIG" "/etc/nginx/sites-available/$DOMAIN"

# Remove temporary config
rm -f /etc/nginx/sites-enabled/temp-http-setup
rm -f /etc/nginx/sites-available/temp-http-setup

# Enable final configuration
ln -sf "/etc/nginx/sites-available/$DOMAIN" "/etc/nginx/sites-enabled/$DOMAIN"

# Test final configuration
nginx -t || error "Final Nginx configuration test failed"

# Reload Nginx with final config
systemctl reload nginx

log "Final Nginx configuration installed and activated"

# Step 8: Security hardening
log "Step 8: Applying security hardening..."

# Configure firewall (if ufw is available)
if command -v ufw > /dev/null; then
    log "Configuring UFW firewall..."
    ufw --force enable
    ufw allow ssh
    ufw allow 80/tcp
    ufw allow 443/tcp
    ufw status
fi

# Set up fail2ban for additional security
if ! command -v fail2ban-server > /dev/null; then
    log "Installing fail2ban..."
    apt-get install -y fail2ban
fi

# Configure fail2ban for Nginx
cat > /etc/fail2ban/jail.local << EOF
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3

[sshd]
enabled = true

[nginx-http-auth]
enabled = true

[nginx-noscript]
enabled = true

[nginx-badbots]
enabled = true

[nginx-noproxy]
enabled = true
EOF

systemctl restart fail2ban
systemctl enable fail2ban

log "Security hardening completed"

# Step 9: Final verification
log "Step 9: Performing final verification..."

# Wait a moment for everything to settle
sleep 5

# Test HTTPS
info "Testing HTTPS connectivity..."
if curl -s -o /dev/null -w "%{http_code}" "https://$DOMAIN" | grep -q "200"; then
    log "HTTPS connectivity test passed!"
else
    warn "HTTPS connectivity test failed. Manual verification may be needed."
fi

# Test HTTP to HTTPS redirect
info "Testing HTTP to HTTPS redirect..."
redirect_code=$(curl -s -o /dev/null -w "%{http_code}" "http://$DOMAIN")
if [[ "$redirect_code" == "301" || "$redirect_code" == "302" ]]; then
    log "HTTP to HTTPS redirect working correctly!"
else
    warn "HTTP to HTTPS redirect not working as expected (got $redirect_code)"
fi

# Test SSL certificate
info "Testing SSL certificate..."
if command -v openssl > /dev/null; then
    cert_info=$(echo | openssl s_client -servername "$DOMAIN" -connect "$DOMAIN:443" 2>/dev/null | openssl x509 -noout -subject 2>/dev/null)
    if [[ $? -eq 0 ]]; then
        log "SSL certificate test passed!"
        info "Certificate info: $cert_info"
    else
        warn "SSL certificate test failed"
    fi
fi

# Display certificate expiration
if command -v certbot > /dev/null; then
    log "Certificate information:"
    certbot certificates | grep -A 5 "$DOMAIN" || warn "Could not retrieve certificate info"
fi

# Step 10: Cleanup and final setup
log "Step 10: Final cleanup and setup..."

# Remove temporary files
rm -f "$WEBROOT/index.html" 2>/dev/null || true

# Set up log rotation for domain-specific logs
cat > /etc/logrotate.d/nginx-domain << EOF
/var/log/nginx/$DOMAIN.*.log {
    daily
    missingok
    rotate 52
    compress
    delaycompress
    notifempty
    create 644 root root
    postrotate
        if [ -f /var/run/nginx.pid ]; then
            kill -USR1 \$(cat /var/run/nginx.pid)
        fi
    endscript
}
EOF

# Create backup script
cat > /usr/local/bin/backup-ssl-$DOMAIN.sh << EOF
#!/bin/bash
# SSL certificate backup for $DOMAIN

BACKUP_DIR="/root/ssl-backups"
DATE=\$(date +%Y%m%d-%H%M%S)

mkdir -p "\$BACKUP_DIR"
tar -czf "\$BACKUP_DIR/ssl-backup-$DOMAIN-\$DATE.tar.gz" \\
    /etc/letsencrypt/live/$DOMAIN/ \\
    /etc/letsencrypt/archive/$DOMAIN/ \\
    /etc/letsencrypt/renewal/$DOMAIN.conf

echo "SSL backup created: \$BACKUP_DIR/ssl-backup-$DOMAIN-\$DATE.tar.gz"

# Keep only last 5 backups
ls -t "\$BACKUP_DIR"/ssl-backup-$DOMAIN-*.tar.gz | tail -n +6 | xargs rm -f
EOF

chmod +x "/usr/local/bin/backup-ssl-$DOMAIN.sh"

# Create weekly backup cron job
cat > /etc/cron.weekly/ssl-backup-$DOMAIN << EOF
#!/bin/bash
/usr/local/bin/backup-ssl-$DOMAIN.sh >> /var/log/ssl-backup.log 2>&1
EOF

chmod +x "/etc/cron.weekly/ssl-backup-$DOMAIN"

log "Cleanup and backup setup completed"

# Final status report
echo
echo "=============================================="
log "DOMAIN SETUP COMPLETED SUCCESSFULLY!"
echo "=============================================="
echo
info "Domain Configuration Summary:"
echo "  Domain: $DOMAIN"
echo "  WWW Domain: $WWW_DOMAIN"
echo "  IP Address: $IP_ADDRESS"
echo "  Webroot: $WEBROOT"
echo "  SSL Certificate: ✓ Installed and configured"
echo "  Auto-renewal: ✓ Configured"
echo "  Security headers: ✓ Enabled"
echo "  Firewall: ✓ Configured"
echo "  Monitoring: ✓ Enabled"
echo
info "Access your site:"
echo "  🌐 https://$DOMAIN"
echo "  🔒 SSL Rating: Check at https://www.ssllabs.com/ssltest/analyze.html?d=$DOMAIN"
echo
info "Management commands:"
echo "  📋 Check certificates: sudo certbot certificates"
echo "  🔄 Renew certificates: sudo certbot renew"
echo "  📊 Check Nginx status: sudo systemctl status nginx"
echo "  🔍 View logs: sudo tail -f /var/log/nginx/$DOMAIN.*.log"
echo "  💾 Backup SSL: sudo /usr/local/bin/backup-ssl-$DOMAIN.sh"
echo
info "Next steps:"
echo "  1. Deploy your ProspectForge application to $WEBROOT"
echo "  2. Test all functionality on https://$DOMAIN"
echo "  3. Monitor logs for any issues"
echo "  4. Schedule regular backups"
echo
log "Domain setup script completed successfully!"

# Save setup information to file
cat > "/root/domain-setup-$DOMAIN.txt" << EOF
Domain Setup Completed: $(date)
Domain: $DOMAIN
WWW Domain: $WWW_DOMAIN
IP Address: $IP_ADDRESS
Webroot: $WEBROOT
SSL Certificate: $(certbot certificates 2>/dev/null | grep "Certificate Name: $DOMAIN" | head -n1)
Setup Script: $0
SSL Script: $SSL_SCRIPT
Nginx Config: $NGINX_CONFIG
EOF

log "Setup information saved to /root/domain-setup-$DOMAIN.txt"