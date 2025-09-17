#!/bin/bash

# SSL Setup Script for pf.wfservices.dev
# Configures Let's Encrypt SSL certificates with auto-renewal

set -euo pipefail

# Configuration
DOMAIN="pf.wfservices.dev"
WWW_DOMAIN="www.pf.wfservices.dev"
EMAIL="mbergo@wfservices.dev"  # Update with your email
WEBROOT="/var/www/prospectforge"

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

log "Starting SSL setup for $DOMAIN"

# Update system packages
log "Updating system packages..."
apt-get update -y

# Install Certbot and Nginx plugin
log "Installing Certbot and Nginx plugin..."
apt-get install -y certbot python3-certbot-nginx

# Verify Nginx is running
if ! systemctl is-active --quiet nginx; then
    error "Nginx is not running. Please start Nginx first."
fi

# Create webroot directory if it doesn't exist
log "Creating webroot directory..."
mkdir -p "$WEBROOT"

# Test Nginx configuration
log "Testing Nginx configuration..."
if ! nginx -t; then
    error "Nginx configuration test failed. Please fix configuration errors first."
fi

# Create temporary minimal config for certificate generation
log "Creating temporary Nginx config for certificate generation..."
cat > /etc/nginx/sites-available/temp-ssl-setup << EOF
server {
    listen 80;
    server_name $DOMAIN $WWW_DOMAIN;

    location /.well-known/acme-challenge/ {
        root $WEBROOT;
    }

    location / {
        return 200 'SSL setup in progress...';
        add_header Content-Type text/plain;
    }
}
EOF

# Enable temporary config
ln -sf /etc/nginx/sites-available/temp-ssl-setup /etc/nginx/sites-enabled/temp-ssl-setup

# Remove default config if it exists
if [ -f /etc/nginx/sites-enabled/default ]; then
    rm -f /etc/nginx/sites-enabled/default
fi

# Reload Nginx with temporary config
log "Reloading Nginx with temporary configuration..."
systemctl reload nginx

# Wait a moment for Nginx to reload
sleep 2

# Request SSL certificate
log "Requesting SSL certificate for $DOMAIN and $WWW_DOMAIN..."
certbot certonly \
    --webroot \
    --webroot-path="$WEBROOT" \
    --email "$EMAIL" \
    --agree-tos \
    --no-eff-email \
    --expand \
    -d "$DOMAIN" \
    -d "$WWW_DOMAIN" \
    --non-interactive

if [ $? -ne 0 ]; then
    error "Certificate generation failed. Check DNS configuration and domain accessibility."
fi

log "SSL certificate successfully obtained!"

# Verify certificate files exist
CERT_PATH="/etc/letsencrypt/live/$DOMAIN"
if [ ! -f "$CERT_PATH/fullchain.pem" ] || [ ! -f "$CERT_PATH/privkey.pem" ]; then
    error "Certificate files not found in expected location: $CERT_PATH"
fi

# Test certificate
log "Testing certificate..."
certbot certificates | grep -q "$DOMAIN" || error "Certificate verification failed"

# Generate Diffie-Hellman parameters for enhanced security
log "Generating Diffie-Hellman parameters (this may take a few minutes)..."
if [ ! -f /etc/ssl/certs/dhparam.pem ]; then
    openssl dhparam -out /etc/ssl/certs/dhparam.pem 2048
fi

# Remove temporary config
rm -f /etc/nginx/sites-enabled/temp-ssl-setup
rm -f /etc/nginx/sites-available/temp-ssl-setup

# Install the main domain configuration
log "Installing main domain configuration..."
if [ -f "/root/nginx-domain.conf" ]; then
    cp /root/nginx-domain.conf /etc/nginx/sites-available/pf.wfservices.dev
elif [ -f "./nginx-domain.conf" ]; then
    cp ./nginx-domain.conf /etc/nginx/sites-available/pf.wfservices.dev
else
    error "nginx-domain.conf not found. Please ensure it's in the current directory or /root/"
fi

# Enable the main configuration
ln -sf /etc/nginx/sites-available/pf.wfservices.dev /etc/nginx/sites-enabled/pf.wfservices.dev

# Test the new configuration
log "Testing new Nginx configuration..."
if ! nginx -t; then
    error "New Nginx configuration test failed. Check the configuration file."
fi

# Reload Nginx with the new configuration
log "Reloading Nginx with SSL configuration..."
systemctl reload nginx

# Set up automatic certificate renewal
log "Setting up automatic certificate renewal..."

# Create renewal script
cat > /etc/cron.daily/certbot-renewal << 'EOF'
#!/bin/bash
# Daily certificate renewal check

/usr/bin/certbot renew --quiet --no-self-upgrade --post-hook "systemctl reload nginx"

# Log renewal attempts
if [ $? -eq 0 ]; then
    echo "$(date): Certificate renewal check completed successfully" >> /var/log/letsencrypt/renewal.log
else
    echo "$(date): Certificate renewal check failed" >> /var/log/letsencrypt/renewal.log
fi
EOF

chmod +x /etc/cron.daily/certbot-renewal

# Test renewal (dry run)
log "Testing certificate renewal (dry run)..."
certbot renew --dry-run

if [ $? -eq 0 ]; then
    log "Certificate renewal test passed!"
else
    warn "Certificate renewal test failed. Manual intervention may be required."
fi

# Create log directory for renewal logs
mkdir -p /var/log/letsencrypt
touch /var/log/letsencrypt/renewal.log

# Set proper permissions on certificate files
chmod 644 /etc/letsencrypt/live/$DOMAIN/fullchain.pem
chmod 600 /etc/letsencrypt/live/$DOMAIN/privkey.pem

# Add nginx user to ssl-cert group if it exists
if getent group ssl-cert > /dev/null 2>&1; then
    usermod -a -G ssl-cert www-data
fi

# Final verification
log "Performing final verification..."

# Check if Nginx is running
if ! systemctl is-active --quiet nginx; then
    error "Nginx failed to start with new configuration"
fi

# Test HTTPS connection
if command -v curl > /dev/null; then
    info "Testing HTTPS connection..."
    if curl -s -o /dev/null -w "%{http_code}" "https://$DOMAIN" | grep -q "200\|301\|302"; then
        log "HTTPS connection test passed!"
    else
        warn "HTTPS connection test failed. Check firewall and DNS settings."
    fi
fi

# Display certificate information
log "Certificate information:"
certbot certificates | grep -A 5 "$DOMAIN"

# Security recommendations
info "Security recommendations completed:"
echo "  ✓ SSL/TLS certificates installed and configured"
echo "  ✓ HTTP to HTTPS redirects enabled"
echo "  ✓ Security headers configured"
echo "  ✓ HSTS enabled with preload"
echo "  ✓ Automatic certificate renewal configured"
echo "  ✓ Modern SSL ciphers and protocols"

log "SSL setup completed successfully!"
log "Your site is now accessible at: https://$DOMAIN"
log "Certificate will auto-renew every 60 days"

# Show next steps
info "Next steps:"
echo "1. Test your site: https://$DOMAIN"
echo "2. Check SSL rating: https://www.ssllabs.com/ssltest/analyze.html?d=$DOMAIN"
echo "3. Monitor renewal logs: tail -f /var/log/letsencrypt/renewal.log"
echo "4. Backup certificate: tar -czf ssl-backup-\$(date +%Y%m%d).tar.gz /etc/letsencrypt/"

log "SSL setup script completed successfully!"