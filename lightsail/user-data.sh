#!/bin/bash
# User data script for AWS Lightsail instance initialization
# This runs automatically when the instance starts

set -e
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "🚀 Starting ProspectForge server initialization..."

# Update system
apt-get update
apt-get upgrade -y

# Install required packages
apt-get install -y \
    nginx \
    nodejs \
    npm \
    git \
    postgresql-client \
    certbot \
    python3-certbot-nginx \
    ufw \
    fail2ban \
    build-essential

# Install PM2 globally
npm install -g pm2

# Create application directory
mkdir -p /var/www/prospectforge
cd /var/www/prospectforge

# Clone the repository
git clone https://github.com/mbergo/prospectforge.git . || echo "Repository will be synced later"

# Install Node.js dependencies if package.json exists
if [ -f "api-simple/package.json" ]; then
    cd api-simple
    npm install --production
    cd ..
fi

# Setup PM2 ecosystem file
cat > ecosystem.config.js << 'EOF'
module.exports = {
  apps: [{
    name: 'prospectforge-api',
    script: './api-simple/server-pg.js',
    instances: 'max',
    exec_mode: 'cluster',
    env: {
      NODE_ENV: 'production',
      PORT: 3000
    },
    error_file: '/var/log/pm2/error.log',
    out_file: '/var/log/pm2/out.log',
    log_file: '/var/log/pm2/combined.log',
    time: true
  }]
};
EOF

# Configure UFW firewall
ufw --force enable
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 3000/tcp

# Basic Nginx configuration
cat > /etc/nginx/sites-available/prospectforge << 'NGINX_CONF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    root /var/www/prospectforge;
    index index.html;

    # Static files
    location / {
        try_files $uri $uri/ /index.html;
    }

    # API proxy
    location /api/ {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;

        # CORS headers for demo
        add_header 'Access-Control-Allow-Origin' '*' always;
        add_header 'Access-Control-Allow-Methods' 'GET, POST, PUT, DELETE, OPTIONS' always;
        add_header 'Access-Control-Allow-Headers' 'Accept,Authorization,Cache-Control,Content-Type,DNT,If-Modified-Since,Keep-Alive,Origin,Range,User-Agent,X-Requested-With' always;
    }
}
NGINX_CONF

# Enable the site
ln -sf /etc/nginx/sites-available/prospectforge /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# Test and restart Nginx
nginx -t
systemctl restart nginx

# Create systemd service for PM2
pm2 startup systemd -u ubuntu --hp /home/ubuntu
pm2 save

echo "✅ Server initialization complete!"
echo "📝 Note: Database connection and final application deployment will be configured after instance is running"