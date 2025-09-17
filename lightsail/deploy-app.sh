#!/bin/bash
# Deploy application to Lightsail instance

INSTANCE_IP="98.80.254.33"
KEY_FILE="prospectforge.pem"

echo "📦 Deploying ProspectForge application to Lightsail instance..."

# Wait for SSH to be available
echo "Waiting for SSH to be ready..."
for i in {1..30}; do
    ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 -i $KEY_FILE ubuntu@$INSTANCE_IP "echo 'SSH is ready'" 2>/dev/null && break
    echo "Attempt $i/30 - waiting..."
    sleep 10
done

echo "🚀 Syncing application files..."
# Create tarball of the application
cd ..
tar -czf lightsail/prospectforge.tar.gz \
    --exclude=node_modules \
    --exclude=.git \
    --exclude=azure \
    --exclude=lightsail \
    *.html css/ js/ images/ assets/ api-simple/ package.json

cd lightsail

# Upload and extract
scp -o StrictHostKeyChecking=no -i $KEY_FILE prospectforge.tar.gz ubuntu@$INSTANCE_IP:/tmp/
ssh -o StrictHostKeyChecking=no -i $KEY_FILE ubuntu@$INSTANCE_IP << 'DEPLOY_SCRIPT'
set -e

echo "📂 Extracting application files..."
sudo rm -rf /var/www/prospectforge/*
sudo tar -xzf /tmp/prospectforge.tar.gz -C /var/www/prospectforge/
sudo chown -R www-data:www-data /var/www/prospectforge

echo "📦 Installing Node.js dependencies..."
cd /var/www/prospectforge/api-simple
sudo npm install --production

echo "🔧 Creating environment configuration..."
# We'll update this with database credentials later
sudo tee .env > /dev/null << EOF
NODE_ENV=production
PORT=3000
DATABASE_URL=postgresql://dbadmin:password@localhost:5432/prospectforge
EOF

echo "🚀 Setting up PM2..."
sudo npm install -g pm2

# Create PM2 ecosystem file
sudo tee /var/www/prospectforge/ecosystem.config.js > /dev/null << 'PM2_CONFIG'
module.exports = {
  apps: [{
    name: 'prospectforge-api',
    script: './api-simple/server-pg.js',
    cwd: '/var/www/prospectforge',
    instances: 2,
    exec_mode: 'cluster',
    env: {
      NODE_ENV: 'production',
      PORT: 3000
    },
    error_file: '/var/log/pm2/error.log',
    out_file: '/var/log/pm2/out.log',
    time: true,
    watch: false
  }]
};
PM2_CONFIG

echo "🌐 Updating Nginx configuration..."
sudo tee /etc/nginx/sites-available/prospectforge > /dev/null << 'NGINX_CONF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    root /var/www/prospectforge;
    index index.html;

    # Security headers
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-XSS-Protection "1; mode=block" always;

    # Gzip compression
    gzip on;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml application/xml+rss text/javascript;

    # Static files with caching
    location / {
        try_files $uri $uri/ /index.html;
        expires 1h;
        add_header Cache-Control "public";
    }

    # CSS and JS with longer cache
    location ~* \.(css|js)$ {
        expires 1d;
        add_header Cache-Control "public";
    }

    # Images with even longer cache
    location ~* \.(jpg|jpeg|png|gif|ico|svg)$ {
        expires 7d;
        add_header Cache-Control "public";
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
        add_header 'Access-Control-Allow-Methods' 'GET, POST, PUT, PATCH, DELETE, OPTIONS' always;
        add_header 'Access-Control-Allow-Headers' 'Accept,Authorization,Cache-Control,Content-Type,DNT,If-Modified-Since,Keep-Alive,Origin,Range,User-Agent,X-Requested-With' always;

        if ($request_method = 'OPTIONS') {
            return 204;
        }
    }
}
NGINX_CONF

echo "🔄 Restarting services..."
sudo nginx -t && sudo systemctl reload nginx

# Start PM2 (will use PostgreSQL once available)
cd /var/www/prospectforge
sudo pm2 delete all 2>/dev/null || true
# sudo pm2 start ecosystem.config.js
# sudo pm2 save
# sudo pm2 startup systemd -u www-data --hp /var/www

echo "✅ Application deployed successfully!"
echo "Note: API will be started once database is ready"

DEPLOY_SCRIPT

echo "✅ Deployment complete!"
echo "🌐 Access the application at: http://$INSTANCE_IP"