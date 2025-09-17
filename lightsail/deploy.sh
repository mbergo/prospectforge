#!/bin/bash

# ProspectForge AWS Lightsail Deployment Script
# This script automates the complete deployment of ProspectForge on AWS Lightsail Ubuntu 22.04
#
# Prerequisites:
# - Fresh AWS Lightsail Ubuntu 22.04 instance
# - Domain name pointed to the instance (for SSL)
# - Git repository access
#
# Usage: ./deploy.sh [domain_name] [mongodb_connection_string]
# Example: ./deploy.sh prospectforge.com "mongodb+srv://user:pass@cluster.mongodb.net/prospectforge"

set -euo pipefail

# Configuration
DOMAIN=${1:-""}
MONGODB_URI=${2:-""}
APP_USER="prospectforge"
APP_DIR="/var/www/prospectforge"
LOG_FILE="/var/log/prospectforge-deploy.log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}" | tee -a "$LOG_FILE"
    exit 1
}

warn() {
    echo -e "${YELLOW}[WARNING] $1${NC}" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}[INFO] $1${NC}" | tee -a "$LOG_FILE"
}

# Check if running as root
if [[ $EUID -eq 0 ]]; then
    error "This script should not be run as root. Run as ubuntu user with sudo privileges."
fi

# Validate inputs
if [[ -z "$DOMAIN" ]]; then
    error "Domain name is required. Usage: ./deploy.sh domain.com [mongodb_uri]"
fi

log "Starting ProspectForge deployment for domain: $DOMAIN"

# Update system packages
log "Updating system packages..."
sudo apt update && sudo apt upgrade -y

# Install essential packages
log "Installing essential packages..."
sudo apt install -y \
    curl \
    wget \
    git \
    ufw \
    unattended-upgrades \
    fail2ban \
    htop \
    tree \
    nginx \
    certbot \
    python3-certbot-nginx

# Install Node.js 20 (LTS)
log "Installing Node.js 20..."
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install -y nodejs

# Verify Node.js installation
node_version=$(node --version)
npm_version=$(npm --version)
log "Node.js version: $node_version, npm version: $npm_version"

# Install PM2 globally
log "Installing PM2 process manager..."
sudo npm install -g pm2

# Create application user
log "Creating application user: $APP_USER"
if ! id "$APP_USER" &>/dev/null; then
    sudo useradd -m -s /bin/bash "$APP_USER"
    sudo usermod -aG www-data "$APP_USER"
fi

# Create application directory
log "Setting up application directory: $APP_DIR"
sudo mkdir -p "$APP_DIR"
sudo chown -R "$APP_USER:www-data" "$APP_DIR"

# Clone or update repository
log "Setting up application code..."
if [[ -d "$APP_DIR/.git" ]]; then
    log "Updating existing repository..."
    cd "$APP_DIR"
    sudo -u "$APP_USER" git pull origin main
else
    log "Cloning repository..."
    sudo -u "$APP_USER" git clone https://github.com/mbergo/website.git "$APP_DIR"
fi

cd "$APP_DIR"

# Install Node.js dependencies for API
log "Installing API dependencies..."
cd "$APP_DIR/api-simple"
sudo -u "$APP_USER" npm install --production

# Configure environment variables
log "Setting up environment configuration..."
sudo -u "$APP_USER" tee "$APP_DIR/api-simple/.env" > /dev/null <<EOF
NODE_ENV=production
PORT=3001
DOMAIN=$DOMAIN
DATABASE_URL=${MONGODB_URI:-mongodb://localhost:27017/prospectforge}
EOF

# Update API configuration for production
log "Updating frontend API configuration..."
sudo -u "$APP_USER" tee "$APP_DIR/js/config.js" > /dev/null <<EOF
// Production API Configuration for Lightsail deployment
window.API_CONFIG = {
    // Nginx proxied API URL
    BASE_URL: 'https://$DOMAIN/api',

    ENDPOINTS: {
        STUDENT_APPLICATIONS: '/student-applications',
        MENTOR_APPLICATIONS: '/mentor-applications',
        UPDATE_APPLICATION: '/applications'
    }
};

// Helper function to get full API URL
window.getApiUrl = function(endpoint) {
    const base = window.API_CONFIG.BASE_URL;
    const path = window.API_CONFIG.ENDPOINTS[endpoint];
    return \`\${base}\${path}\`;
};
EOF

# Create PM2 ecosystem file
log "Creating PM2 ecosystem configuration..."
sudo -u "$APP_USER" tee "$APP_DIR/ecosystem.config.js" > /dev/null <<'EOF'
module.exports = {
  apps: [{
    name: 'prospectforge-api',
    script: './api-simple/server.js',
    cwd: '/var/www/prospectforge',
    instances: 1,
    autorestart: true,
    watch: false,
    max_memory_restart: '512M',
    env: {
      NODE_ENV: 'production',
      PORT: 3001
    },
    error_file: '/var/log/pm2/prospectforge-api-error.log',
    out_file: '/var/log/pm2/prospectforge-api-out.log',
    log_file: '/var/log/pm2/prospectforge-api.log',
    time: true
  }]
};
EOF

# Create PM2 log directory
sudo mkdir -p /var/log/pm2
sudo chown -R "$APP_USER:www-data" /var/log/pm2

# Configure Nginx
log "Configuring Nginx..."
sudo tee /etc/nginx/sites-available/prospectforge > /dev/null <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN www.$DOMAIN;

    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # Gzip compression
    gzip on;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml text/javascript;

    # Document root
    root $APP_DIR;
    index index.html;

    # Static files with long cache
    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2|ttf|eot)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files \$uri =404;
    }

    # API proxy to Node.js backend
    location /api/ {
        proxy_pass http://127.0.0.1:3001/api/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        proxy_connect_timeout 30s;
        proxy_send_timeout 30s;
        proxy_read_timeout 30s;
    }

    # Health check endpoint
    location /health {
        proxy_pass http://127.0.0.1:3001/health;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        access_log off;
    }

    # SPA routing - serve index.html for all routes
    location / {
        try_files \$uri \$uri/ /index.html;
    }

    # Security: hide sensitive files
    location ~ /\.(env|git) {
        deny all;
        return 404;
    }

    location ~ /(node_modules|api-simple/node_modules) {
        deny all;
        return 404;
    }
}
EOF

# Enable the site
sudo ln -sf /etc/nginx/sites-available/prospectforge /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default

# Test Nginx configuration
log "Testing Nginx configuration..."
sudo nginx -t || error "Nginx configuration test failed"

# Start and enable services
log "Starting and enabling services..."

# Start PM2 as the app user
sudo -u "$APP_USER" bash -c "cd $APP_DIR && pm2 start ecosystem.config.js"
sudo -u "$APP_USER" pm2 save
sudo -u "$APP_USER" pm2 startup | grep -E '^sudo' | sudo bash

# Restart Nginx
sudo systemctl restart nginx
sudo systemctl enable nginx

# Configure firewall
log "Configuring UFW firewall..."
sudo ufw --force reset
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow 'Nginx Full'
sudo ufw --force enable

# Configure fail2ban
log "Configuring fail2ban..."
sudo tee /etc/fail2ban/jail.local > /dev/null <<'EOF'
[DEFAULT]
bantime = 600
findtime = 600
maxretry = 3

[sshd]
enabled = true

[nginx-http-auth]
enabled = true

[nginx-limit-req]
enabled = true
filter = nginx-limit-req
action = iptables-multiport[name=ReqLimit, port="http,https", protocol=tcp]
logpath = /var/log/nginx/*error.log
maxretry = 10
findtime = 600
bantime = 7200
EOF

sudo systemctl restart fail2ban
sudo systemctl enable fail2ban

# Set up automatic security updates
log "Configuring automatic security updates..."
sudo dpkg-reconfigure -plow unattended-upgrades

# SSL Certificate with Let's Encrypt
log "Setting up SSL certificate with Let's Encrypt..."
sudo certbot --nginx -d "$DOMAIN" -d "www.$DOMAIN" --non-interactive --agree-tos --email "admin@$DOMAIN" --redirect

# Set up automatic SSL renewal
echo "0 12 * * * /usr/bin/certbot renew --quiet" | sudo crontab -

# Create deployment status check script
log "Creating health check script..."
sudo tee /usr/local/bin/prospectforge-health > /dev/null <<'EOF'
#!/bin/bash

echo "=== ProspectForge Health Check ==="
echo "Date: $(date)"
echo ""

# Check Nginx status
echo "Nginx Status:"
systemctl is-active nginx
echo ""

# Check PM2 status
echo "PM2 Status:"
sudo -u prospectforge pm2 status
echo ""

# Check API health
echo "API Health:"
curl -s -o /dev/null -w "%{http_code}" http://localhost:3001/health || echo "API unreachable"
echo ""

# Check disk usage
echo "Disk Usage:"
df -h | grep -E "/(dev/root|/var)"
echo ""

# Check memory usage
echo "Memory Usage:"
free -h
echo ""

# Check SSL certificate expiration
echo "SSL Certificate:"
echo | openssl s_client -servername DOMAIN -connect DOMAIN:443 2>/dev/null | openssl x509 -noout -dates
EOF

sudo sed -i "s/DOMAIN/$DOMAIN/g" /usr/local/bin/prospectforge-health
sudo chmod +x /usr/local/bin/prospectforge-health

# Create backup script
log "Creating backup script..."
sudo tee /usr/local/bin/prospectforge-backup > /dev/null <<EOF
#!/bin/bash

BACKUP_DIR="/home/ubuntu/backups"
DATE=\$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="prospectforge_backup_\$DATE.tar.gz"

mkdir -p "\$BACKUP_DIR"

# Backup application files and PM2 config
tar -czf "\$BACKUP_DIR/\$BACKUP_FILE" \
    -C /var/www prospectforge \
    -C /home prospectforge/.pm2

# Keep only last 7 backups
find "\$BACKUP_DIR" -name "prospectforge_backup_*.tar.gz" -mtime +7 -delete

echo "Backup created: \$BACKUP_DIR/\$BACKUP_FILE"
EOF

sudo chmod +x /usr/local/bin/prospectforge-backup

# Set up daily backup cron job
echo "0 2 * * * /usr/local/bin/prospectforge-backup" | sudo crontab -

# Final status check
log "Running final health check..."
sleep 5

# Check if API is responding
if curl -s -f "http://localhost:3001/health" > /dev/null; then
    log "✅ API is responding"
else
    warn "⚠️  API health check failed - check PM2 logs: sudo -u $APP_USER pm2 logs"
fi

# Check if Nginx is serving the site
if curl -s -f "http://localhost" > /dev/null; then
    log "✅ Nginx is serving the website"
else
    warn "⚠️  Nginx health check failed - check nginx logs: sudo journalctl -u nginx"
fi

# Check SSL certificate
if curl -s -f "https://$DOMAIN" > /dev/null; then
    log "✅ SSL certificate is working"
else
    warn "⚠️  SSL check failed - certificate may still be setting up"
fi

log "🎉 ProspectForge deployment completed!"
echo ""
echo "Next steps:"
echo "1. Visit https://$DOMAIN to verify the site is working"
echo "2. Test the API endpoints at https://$DOMAIN/api/student-applications"
echo "3. Monitor logs with: sudo -u $APP_USER pm2 logs"
echo "4. Run health checks with: sudo /usr/local/bin/prospectforge-health"
echo "5. Configure MongoDB connection if using external database"
echo ""
echo "Useful commands:"
echo "- PM2 status: sudo -u $APP_USER pm2 status"
echo "- PM2 restart: sudo -u $APP_USER pm2 restart prospectforge-api"
echo "- Nginx reload: sudo systemctl reload nginx"
echo "- View logs: sudo journalctl -fu nginx"
echo ""
echo "Security:"
echo "- UFW firewall is enabled (SSH + HTTP/HTTPS only)"
echo "- Fail2ban is configured for SSH and Nginx protection"
echo "- SSL certificate auto-renewal is set up"
echo "- Automatic security updates are enabled"