#!/bin/bash

# SSL Setup Script for ProspectForge with Let's Encrypt
# This script handles SSL certificate setup and renewal automation

set -euo pipefail

# Configuration
DOMAIN=${1:-""}
EMAIL=${2:-"admin@$DOMAIN"}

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

warn() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

info() {
    echo -e "${BLUE}[INFO] $1${NC}"
}

# Validate inputs
if [[ -z "$DOMAIN" ]]; then
    error "Domain name is required. Usage: ./ssl-setup.sh domain.com [email@domain.com]"
fi

log "Setting up SSL certificate for domain: $DOMAIN"

# Ensure Nginx is running
if ! systemctl is-active --quiet nginx; then
    log "Starting Nginx..."
    sudo systemctl start nginx
fi

# Check if domain resolves to this server
log "Checking DNS resolution for $DOMAIN..."
DOMAIN_IP=$(dig +short "$DOMAIN" | head -n1)
SERVER_IP=$(curl -s http://ipinfo.io/ip)

if [[ "$DOMAIN_IP" != "$SERVER_IP" ]]; then
    warn "Domain $DOMAIN resolves to $DOMAIN_IP but server IP is $SERVER_IP"
    warn "SSL certificate generation may fail if DNS is not properly configured"
    read -p "Continue anyway? (y/N): " -r
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Install snapd and certbot if not already installed
if ! command -v certbot &> /dev/null; then
    log "Installing certbot via snap..."
    sudo apt update
    sudo apt install -y snapd
    sudo snap install core; sudo snap refresh core
    sudo snap install --classic certbot
    sudo ln -sf /snap/bin/certbot /usr/bin/certbot
fi

# Create temporary nginx config for certificate generation
log "Creating temporary Nginx configuration for certificate generation..."
sudo tee /etc/nginx/sites-available/temp-ssl > /dev/null <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN www.$DOMAIN;

    root /var/www/prospectforge;

    # Let's Encrypt challenge
    location ^~ /.well-known/acme-challenge/ {
        root /var/www/prospectforge;
        try_files \$uri =404;
    }

    # Temporary redirect for everything else
    location / {
        return 200 'SSL setup in progress...';
        add_header Content-Type text/plain;
    }
}
EOF

# Enable temporary config
sudo ln -sf /etc/nginx/sites-available/temp-ssl /etc/nginx/sites-enabled/temp-ssl
sudo rm -f /etc/nginx/sites-enabled/prospectforge
sudo nginx -t && sudo systemctl reload nginx

# Create webroot directory
sudo mkdir -p /var/www/prospectforge/.well-known/acme-challenge
sudo chown -R www-data:www-data /var/www/prospectforge/.well-known

# Generate SSL certificate
log "Generating SSL certificate with Let's Encrypt..."
if sudo certbot certonly \
    --webroot \
    --webroot-path=/var/www/prospectforge \
    --email "$EMAIL" \
    --agree-tos \
    --no-eff-email \
    --expand \
    -d "$DOMAIN" \
    -d "www.$DOMAIN"; then

    log "✅ SSL certificate generated successfully"
else
    error "SSL certificate generation failed"
fi

# Generate DH parameters for better security
log "Generating DH parameters (this may take a few minutes)..."
if [[ ! -f /etc/nginx/dhparam.pem ]]; then
    sudo openssl dhparam -out /etc/nginx/dhparam.pem 2048
fi

# Create secure SSL configuration
log "Creating secure SSL Nginx configuration..."
sudo tee /etc/nginx/sites-available/prospectforge-ssl > /dev/null <<EOF
# HTTP to HTTPS redirect
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN www.$DOMAIN;

    # Let's Encrypt challenge
    location ^~ /.well-known/acme-challenge/ {
        root /var/www/prospectforge;
        try_files \$uri =404;
    }

    # Redirect everything else to HTTPS
    location / {
        return 301 https://\$server_name\$request_uri;
    }
}

# HTTPS server
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name $DOMAIN www.$DOMAIN;

    # SSL Configuration
    ssl_certificate /etc/letsencrypt/live/$DOMAIN/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/$DOMAIN/privkey.pem;
    ssl_trusted_certificate /etc/letsencrypt/live/$DOMAIN/chain.pem;

    # SSL Security Settings
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305:DHE-RSA-AES128-GCM-SHA256:DHE-RSA-AES256-GCM-SHA384;
    ssl_prefer_server_ciphers off;
    ssl_dhparam /etc/nginx/dhparam.pem;

    # SSL Session Settings
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 1d;
    ssl_session_tickets off;

    # OCSP Stapling
    ssl_stapling on;
    ssl_stapling_verify on;
    resolver 8.8.8.8 8.8.4.4 valid=300s;
    resolver_timeout 5s;

    # Security Headers
    add_header Strict-Transport-Security "max-age=63072000; includeSubDomains; preload" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Content-Security-Policy "default-src 'self'; script-src 'self' 'unsafe-inline' https://fonts.googleapis.com https://cdn.jsdelivr.net https://docs.google.com; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com https://cdn.jsdelivr.net; font-src 'self' https://fonts.gstatic.com; img-src 'self' data: https:; connect-src 'self' https://docs.google.com; frame-src https://docs.google.com;" always;

    # Gzip Compression
    gzip on;
    gzip_vary on;
    gzip_min_length 1024;
    gzip_proxied expired no-cache no-store private must-revalidate auth;
    gzip_types
        text/plain
        text/css
        text/xml
        text/javascript
        application/javascript
        application/json
        application/xml+rss
        application/atom+xml
        image/svg+xml;

    # Document Root
    root /var/www/prospectforge;
    index index.html;

    # Logs
    access_log /var/log/nginx/prospectforge_ssl_access.log;
    error_log /var/log/nginx/prospectforge_ssl_error.log;

    # Rate limiting
    limit_req_zone \$binary_remote_addr zone=api:10m rate=10r/m;
    limit_req_zone \$binary_remote_addr zone=general:10m rate=1r/s;

    # Static files with aggressive caching
    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|webp|woff|woff2|ttf|eot|pdf)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        add_header Vary "Accept-Encoding";
        try_files \$uri =404;
    }

    # HTML files with short cache
    location ~* \.(html|htm)$ {
        expires 5m;
        add_header Cache-Control "public, must-revalidate";
        try_files \$uri \$uri/ /index.html;
    }

    # API proxy to Node.js backend
    location /api/ {
        limit_req zone=api burst=20 nodelay;

        # CORS headers
        add_header Access-Control-Allow-Origin "https://$DOMAIN" always;
        add_header Access-Control-Allow-Methods "GET, POST, PATCH, OPTIONS" always;
        add_header Access-Control-Allow-Headers "Content-Type, Authorization" always;
        add_header Access-Control-Allow-Credentials true always;

        # Handle preflight requests
        if (\$request_method = 'OPTIONS') {
            add_header Access-Control-Allow-Origin "https://$DOMAIN";
            add_header Access-Control-Allow-Methods "GET, POST, PATCH, OPTIONS";
            add_header Access-Control-Allow-Headers "Content-Type, Authorization";
            add_header Access-Control-Max-Age 86400;
            add_header Content-Length 0;
            return 204;
        }

        proxy_pass http://127.0.0.1:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Forwarded-Host \$server_name;
        proxy_cache_bypass \$http_upgrade;

        # Timeouts
        proxy_connect_timeout 30s;
        proxy_send_timeout 30s;
        proxy_read_timeout 30s;
    }

    # Health check endpoint
    location = /health {
        access_log off;
        proxy_pass http://127.0.0.1:3001/health;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }

    # Admin panel with additional security
    location /admin.html {
        limit_req zone=general burst=5 nodelay;
        try_files \$uri =404;
        add_header X-Frame-Options "DENY" always;
        add_header Cache-Control "no-cache, no-store, must-revalidate" always;
    }

    # SPA routing
    location / {
        limit_req zone=general burst=10 nodelay;
        try_files \$uri \$uri/ /index.html;

        location = /index.html {
            add_header Cache-Control "no-cache, must-revalidate";
            expires 0;
        }
    }

    # Security: block access to sensitive files
    location ~ /\.(env|git|gitignore|gitmodules) {
        deny all;
        return 404;
    }

    location ~ /(node_modules|api-simple/node_modules|\.git) {
        deny all;
        return 404;
    }

    location ~ /api-simple/(?!.*\.(js|css|png|jpg|jpeg|gif|ico|svg)).*$ {
        deny all;
        return 404;
    }

    # Block common attack patterns
    location ~ /(wp-admin|wp-login|phpmyadmin|admin|administrator) {
        deny all;
        return 404;
    }

    location ~ \.(sql|conf|config|bak|backup|log)$ {
        deny all;
        return 404;
    }

    location ~ \.php$ {
        deny all;
        return 404;
    }
}
EOF

# Enable the new SSL configuration
log "Enabling SSL Nginx configuration..."
sudo rm -f /etc/nginx/sites-enabled/temp-ssl
sudo ln -sf /etc/nginx/sites-available/prospectforge-ssl /etc/nginx/sites-enabled/prospectforge

# Test and reload Nginx
sudo nginx -t || error "Nginx configuration test failed"
sudo systemctl reload nginx

# Set up automatic renewal
log "Setting up automatic SSL certificate renewal..."

# Create renewal script
sudo tee /usr/local/bin/ssl-renew > /dev/null <<'EOF'
#!/bin/bash

# SSL Certificate Renewal Script
DOMAIN_LIST=$(certbot certificates --quiet | grep "Certificate Name:" | awk '{print $3}')

for domain in $DOMAIN_LIST; do
    echo "[$(date)] Checking certificate renewal for $domain"

    if certbot renew --cert-name "$domain" --quiet; then
        echo "[$(date)] Certificate renewed successfully for $domain"

        # Test nginx configuration
        if nginx -t > /dev/null 2>&1; then
            systemctl reload nginx
            echo "[$(date)] Nginx reloaded successfully"
        else
            echo "[$(date)] ERROR: Nginx configuration test failed after certificate renewal"
            exit 1
        fi
    else
        echo "[$(date)] Certificate renewal failed for $domain"
        exit 1
    fi
done

echo "[$(date)] SSL certificate renewal check completed"
EOF

sudo chmod +x /usr/local/bin/ssl-renew

# Create systemd service for SSL renewal
sudo tee /etc/systemd/system/ssl-renew.service > /dev/null <<'EOF'
[Unit]
Description=SSL Certificate Renewal
After=network.target

[Service]
Type=oneshot
User=root
ExecStart=/usr/local/bin/ssl-renew
StandardOutput=journal
StandardError=journal
EOF

# Create systemd timer for SSL renewal
sudo tee /etc/systemd/system/ssl-renew.timer > /dev/null <<'EOF'
[Unit]
Description=SSL Certificate Renewal Timer
Requires=ssl-renew.service

[Timer]
OnCalendar=daily
RandomizedDelaySec=3600
Persistent=true

[Install]
WantedBy=timers.target
EOF

# Enable and start the renewal timer
sudo systemctl daemon-reload
sudo systemctl enable ssl-renew.timer
sudo systemctl start ssl-renew.timer

# Test SSL certificate
log "Testing SSL certificate..."
sleep 5

if curl -s -f "https://$DOMAIN/health" > /dev/null; then
    log "✅ SSL certificate is working correctly"
else
    warn "⚠️  SSL test failed - the certificate may still be propagating"
fi

# Check SSL rating
log "Checking SSL configuration quality..."
info "You can test your SSL configuration at: https://www.ssllabs.com/ssltest/analyze.html?d=$DOMAIN"

# Display certificate information
log "SSL certificate information:"
sudo certbot certificates

log "🎉 SSL setup completed successfully!"
echo ""
echo "SSL Certificate Details:"
echo "- Domain: $DOMAIN, www.$DOMAIN"
echo "- Email: $EMAIL"
echo "- Auto-renewal: Enabled (daily check)"
echo "- Certificate path: /etc/letsencrypt/live/$DOMAIN/"
echo ""
echo "Next steps:"
echo "1. Test HTTPS: https://$DOMAIN"
echo "2. Verify SSL rating: https://www.ssllabs.com/ssltest/analyze.html?d=$DOMAIN"
echo "3. Check renewal timer: sudo systemctl status ssl-renew.timer"
echo ""
echo "Useful commands:"
echo "- Manual renewal test: sudo certbot renew --dry-run"
echo "- Force renewal: sudo /usr/local/bin/ssl-renew"
echo "- Check certificate status: sudo certbot certificates"
echo "- View renewal logs: sudo journalctl -u ssl-renew"