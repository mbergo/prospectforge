# ProspectForge Performance Optimization - Deployment Commands

## 🚀 Quick Deployment (Recommended)

### One-Command Deployment
```bash
cd /home/mbergo/github/website/lightsail/performance
./deploy-optimizations.sh
```

### Custom Deployment
```bash
# With custom IP/user
./deploy-optimizations.sh --host YOUR_LIGHTSAIL_IP --user ubuntu

# With SSH key
./deploy-optimizations.sh --host 3.233.166.164 --user ubuntu --key ~/.ssh/lightsail-key.pem
```

## 🔧 Manual Server Setup

### 1. Copy Files to Server
```bash
# Copy all performance files
scp -r /home/mbergo/github/website/lightsail/performance ubuntu@3.233.166.164:/tmp/

# Copy main website
scp -r /home/mbergo/github/website/*.html /home/mbergo/github/website/css /home/mbergo/github/website/js ubuntu@3.233.166.164:/tmp/website/
```

### 2. SSH to Server and Setup
```bash
ssh ubuntu@3.233.166.164

# Run full setup script
sudo /tmp/performance/setup-lightsail.sh

# Or manual setup steps:
```

### 3. Manual Setup Steps
```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Node.js 18
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt install -y nodejs

# Install PM2
sudo npm install -g pm2

# Install Nginx
sudo apt install -y nginx

# Setup project directory
sudo mkdir -p /var/www/html
sudo cp -r /tmp/website/* /var/www/html/
sudo cp /tmp/performance/server.js /var/www/html/
sudo cp /tmp/performance/package.json /var/www/html/
sudo cp /tmp/performance/ecosystem.config.js /var/www/html/
sudo chown -R www-data:www-data /var/www/html

# Install Node dependencies
cd /var/www/html
sudo npm install --production

# Configure Nginx
sudo cp /tmp/performance/nginx.conf /etc/nginx/nginx.conf
sudo nginx -t && sudo systemctl restart nginx

# Setup PM2
sudo -u www-data pm2 start ecosystem.config.js --env production
sudo -u www-data pm2 save
pm2 startup systemd -u www-data --hp /var/www

# Setup monitoring
sudo cp /tmp/performance/performance-monitor.sh /usr/local/bin/
sudo chmod +x /usr/local/bin/performance-monitor.sh
echo "*/5 * * * * /usr/local/bin/performance-monitor.sh monitor" | sudo crontab -
```

## 📊 Performance Testing Commands

### Local Testing (from your machine)
```bash
cd /home/mbergo/github/website/lightsail/performance

# Run benchmark against server
node benchmark.js http://3.233.166.164:3000

# Load testing with Artillery (if installed)
npm install -g artillery
artillery run load-test.yml

# Quick response time test
curl -w "@-" -o /dev/null -s http://3.233.166.164 <<< "
time_namelookup:    %{time_namelookup}\n
time_connect:       %{time_connect}\n
time_starttransfer: %{time_starttransfer}\n
time_total:         %{time_total}\n
speed_download:     %{speed_download}\n"
```

### Server-Side Testing
```bash
ssh ubuntu@3.233.166.164

# Performance monitoring
/usr/local/bin/performance-monitor.sh monitor

# System metrics
/usr/local/bin/performance-monitor.sh metrics

# Generate full report
/usr/local/bin/performance-monitor.sh report

# PM2 status
pm2 status
pm2 monit

# Nginx status
sudo systemctl status nginx
sudo nginx -t
```

## 🔍 Monitoring Commands

### Real-time Monitoring
```bash
# Monitor all systems
ssh ubuntu@3.233.166.164 '/usr/local/bin/performance-monitor.sh monitor'

# Watch PM2 processes
ssh ubuntu@3.233.166.164 'pm2 monit'

# Watch system resources
ssh ubuntu@3.233.166.164 'htop'

# Watch network connections
ssh ubuntu@3.233.166.164 'watch "netstat -an | grep :80 | wc -l"'

# Watch Nginx access logs
ssh ubuntu@3.233.166.164 'sudo tail -f /var/log/nginx/access.log'

# Watch PM2 logs
ssh ubuntu@3.233.166.164 'pm2 logs --lines 50'
```

### Performance Metrics
```bash
# Check response time
curl -w "%{time_total}\n" -o /dev/null -s http://3.233.166.164

# Check server health
curl -s http://3.233.166.164:3000/health | jq

# Check server metrics
curl -s http://3.233.166.164:3000/api/metrics | jq

# Test concurrent requests
for i in {1..10}; do curl -w "%{time_total}\n" -o /dev/null -s http://3.233.166.164 & done; wait
```

## 🚨 Troubleshooting Commands

### Service Issues
```bash
# Restart all services
ssh ubuntu@3.233.166.164 'pm2 restart all && sudo systemctl restart nginx'

# Check service status
ssh ubuntu@3.233.166.164 'pm2 status && sudo systemctl status nginx'

# View error logs
ssh ubuntu@3.233.166.164 'pm2 logs --err --lines 50'
ssh ubuntu@3.233.166.164 'sudo tail -50 /var/log/nginx/error.log'

# Memory issues
ssh ubuntu@3.233.166.164 'free -h && ps aux --sort=-%mem | head -10'

# Disk space issues
ssh ubuntu@3.233.166.164 'df -h && du -sh /var/log/* | sort -hr'
```

### Performance Issues
```bash
# Clear caches
ssh ubuntu@3.233.166.164 'sudo sync && echo 3 | sudo tee /proc/sys/vm/drop_caches'

# Restart with optimization
ssh ubuntu@3.233.166.164 'sudo /usr/local/bin/performance-monitor.sh optimize'

# Check network connectivity
ping 3.233.166.164
traceroute 3.233.166.164
```

## 🔒 SSL Setup Commands

### Certbot SSL (Free Let's Encrypt)
```bash
ssh ubuntu@3.233.166.164

# Install certbot
sudo apt install certbot python3-certbot-nginx

# Get SSL certificate (replace domain)
sudo certbot --nginx -d prospectforge.com -d www.prospectforge.com

# Test auto-renewal
sudo certbot renew --dry-run

# Manual renewal
sudo certbot renew
```

## 🌐 CloudFront CDN Setup

### AWS CLI Commands (if AWS CLI is configured)
```bash
# Create CloudFront distribution
aws cloudfront create-distribution --distribution-config file:///home/mbergo/github/website/lightsail/performance/cloudfront-config.json

# List distributions
aws cloudfront list-distributions

# Get distribution details
aws cloudfront get-distribution --id YOUR_DISTRIBUTION_ID
```

### Manual CloudFront Setup
1. Go to AWS CloudFront Console
2. Create Distribution
3. Origin Domain: `3.233.166.164`
4. Use settings from `cloudfront-config.json`
5. Deploy and update DNS

## 📈 Performance Baseline

### Expected Results After Optimization

| Metric | Before | After | Improvement |
|--------|--------|--------|-------------|
| Page Load Time | 3-5s | 0.8-1.5s | 60-70% |
| Time to First Byte | 800-1200ms | 200-400ms | 70-80% |
| Concurrent Users | 50-100 | 500-1000 | 5-10x |
| Asset Size | 100% | 30-40% | 60-70% reduction |
| Uptime | 99% | 99.9%+ | Higher reliability |

### Benchmark Targets
- **Load Time**: < 2 seconds (95th percentile)
- **TTFB**: < 500ms
- **Throughput**: 1000+ req/min
- **Error Rate**: < 1%
- **CPU Usage**: < 80%
- **Memory Usage**: < 85%

## ✅ Verification Commands

### Post-Deployment Checks
```bash
# 1. Basic connectivity
curl -I http://3.233.166.164

# 2. Service health
curl http://3.233.166.164:3000/health

# 3. Performance metrics
curl http://3.233.166.164:3000/api/metrics

# 4. Page load test
time curl -o /dev/null -s http://3.233.166.164

# 5. Compression test
curl -H "Accept-Encoding: gzip" -I http://3.233.166.164/css/style.css

# 6. Cache headers test
curl -I http://3.233.166.164/js/main.js

# 7. Security headers test
curl -I http://3.233.166.164 | grep -E "(X-Frame|X-Content|Strict-Transport)"

# 8. PM2 cluster test
ssh ubuntu@3.233.166.164 'pm2 list | grep online'

# 9. Nginx configuration test
ssh ubuntu@3.233.166.164 'sudo nginx -t'

# 10. Performance monitoring test
ssh ubuntu@3.233.166.164 '/usr/local/bin/performance-monitor.sh monitor'
```

## 📝 Notes

- Replace `3.233.166.164` with your actual Lightsail IP
- Update domain names in configurations before SSL setup
- Monitor logs during first 24 hours after deployment
- Run performance tests during off-peak hours
- Keep backups of configuration files
- Test all functionality after deployment