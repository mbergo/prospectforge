# ProspectForge AWS Lightsail Performance Optimization

Complete performance optimization suite for ProspectForge running on AWS Lightsail. This configuration includes Nginx optimization, Node.js clustering with PM2, CDN setup, and comprehensive monitoring.

## 🚀 Quick Start

### 1. Deploy to Lightsail Server
```bash
# Run the automated deployment script
./deploy-optimizations.sh

# Or with custom settings
./deploy-optimizations.sh --host YOUR_IP --user ubuntu --key ~/.ssh/your-key.pem
```

### 2. Manual Server Setup (Alternative)
```bash
# Copy files to server and run setup
scp -r . ubuntu@3.233.166.164:/tmp/performance/
ssh ubuntu@3.233.166.164
sudo /tmp/performance/setup-lightsail.sh
```

## 📁 Configuration Files

### Core Performance Files
- **`nginx.conf`** - Optimized Nginx configuration with caching, compression, and security
- **`server.js`** - Express.js server with performance middleware
- **`ecosystem.config.js`** - PM2 cluster configuration for maximum CPU utilization
- **`package.json`** - Node.js dependencies and performance scripts

### Monitoring & Testing
- **`performance-monitor.sh`** - Real-time performance monitoring and alerting
- **`benchmark.js`** - Comprehensive performance testing suite
- **`load-test.yml`** - Artillery load testing configuration

### Deployment & Setup
- **`setup-lightsail.sh`** - Complete server optimization setup
- **`deploy-optimizations.sh`** - Automated deployment script
- **`cloudfront-config.json`** - AWS CloudFront CDN configuration

## 🔧 Performance Optimizations

### Nginx Optimizations
- **Gzip & Brotli Compression**: Reduces file sizes by 60-80%
- **Static Asset Caching**: 1-year cache for CSS/JS/images
- **HTTP/2 Support**: Multiplexed connections for faster loading
- **Rate Limiting**: Protects against DDoS and abuse
- **Security Headers**: HSTS, CSP, and other security enhancements

### Node.js Optimizations
- **PM2 Cluster Mode**: Utilizes all CPU cores for maximum throughput
- **Memory Management**: Auto-restart on memory threshold
- **Compression Middleware**: Gzip response compression
- **Security Middleware**: Helmet.js for security headers
- **Request Optimization**: Connection pooling and timeouts

### System-Level Optimizations
- **Kernel Parameters**: TCP optimizations for high-traffic handling
- **File Limits**: Increased file descriptor limits
- **Swap Configuration**: Optimized swap settings for low-memory scenarios
- **Network Tuning**: BBR congestion control and buffer optimizations

## 📊 Performance Monitoring

### Automated Monitoring
```bash
# Monitor every 5 minutes (set up automatically)
*/5 * * * * /usr/local/bin/performance-monitor.sh monitor

# Manual monitoring commands
./performance-monitor.sh monitor    # Run all checks
./performance-monitor.sh metrics    # Show current metrics
./performance-monitor.sh optimize   # Run optimizations
./performance-monitor.sh report     # Generate detailed report
```

### Performance Benchmarking
```bash
# Run comprehensive benchmark
node benchmark.js http://3.233.166.164:3000

# Load testing with Artillery
npm run test:load

# PM2 monitoring
pm2 monit
```

### Key Metrics Tracked
- **CPU Usage**: Alert if > 80%
- **Memory Usage**: Alert if > 85%
- **Disk Usage**: Alert if > 90%
- **Response Time**: Alert if > 2000ms
- **Process Health**: PM2 process monitoring
- **Request Rate**: Nginx access log analysis

## 🌐 CDN Configuration

### AWS CloudFront Setup
1. Create CloudFront distribution
2. Use `cloudfront-config.json` as configuration template
3. Set origin to your Lightsail IP: `3.233.166.164`
4. Configure caching behaviors for optimal performance

### Cache Strategy
- **Static Assets**: 1 year cache (CSS, JS, images)
- **HTML Pages**: 1 hour cache with validation
- **API Endpoints**: No cache for dynamic content
- **Fonts**: 1 year cache with CORS headers

## 🔒 Security Features

### Nginx Security
- Rate limiting (10 req/s for API, 1 req/s general)
- Security headers (HSTS, CSP, X-Frame-Options)
- Hidden server tokens
- SSL/TLS optimization (TLS 1.2+)

### Application Security
- Helmet.js security middleware
- CORS configuration
- Input validation and sanitization
- Error handling and logging

## 📈 Expected Performance Improvements

### Before Optimization (Typical Static Hosting)
- Page Load Time: 3-5 seconds
- Time to First Byte: 800-1200ms
- Concurrent Users: 50-100
- Asset Size: Full uncompressed files

### After Optimization
- Page Load Time: 0.8-1.5 seconds (60-70% improvement)
- Time to First Byte: 200-400ms (70-80% improvement)
- Concurrent Users: 500-1000 (5-10x improvement)
- Asset Size: 30-40% reduction via compression

### Performance Targets
- **Load Time**: < 2 seconds for 95% of requests
- **TTFB**: < 500ms for all pages
- **Uptime**: 99.9%+ availability
- **Throughput**: 1000+ requests/minute
- **Error Rate**: < 1% for all requests

## 🚨 Troubleshooting

### Common Issues

#### Server Not Responding
```bash
# Check services
ssh ubuntu@3.233.166.164 'pm2 status'
ssh ubuntu@3.233.166.164 'sudo systemctl status nginx'

# Restart services
ssh ubuntu@3.233.166.164 'pm2 restart all'
ssh ubuntu@3.233.166.164 'sudo systemctl restart nginx'
```

#### High Memory Usage
```bash
# Check memory usage
ssh ubuntu@3.233.166.164 'free -h'

# Restart PM2 with optimizations
ssh ubuntu@3.233.166.164 'pm2 restart all --update-env'
```

#### Slow Response Times
```bash
# Check performance metrics
ssh ubuntu@3.233.166.164 '/usr/local/bin/performance-monitor.sh metrics'

# Run optimization
ssh ubuntu@3.233.166.164 'sudo /usr/local/bin/performance-monitor.sh optimize'
```

### Log Locations
- **Nginx Access**: `/var/log/nginx/access.log`
- **Nginx Error**: `/var/log/nginx/error.log`
- **PM2 Logs**: `/var/log/pm2/prospectforge-*.log`
- **Performance Monitor**: `/var/log/performance-monitor.log`
- **System Setup**: `/var/log/lightsail-setup.log`

## 🔄 Maintenance

### Regular Tasks
```bash
# Weekly performance report
ssh ubuntu@3.233.166.164 '/usr/local/bin/performance-monitor.sh report'

# Update Node.js dependencies
ssh ubuntu@3.233.166.164 'cd /var/www/html && npm update'

# Restart services monthly
ssh ubuntu@3.233.166.164 'pm2 restart all && sudo systemctl restart nginx'

# Clean old logs
ssh ubuntu@3.233.166.164 'sudo find /var/log -name "*.log" -type f -mtime +30 -delete'
```

### SSL Certificate Renewal
```bash
# Setup auto-renewal (done automatically)
ssh ubuntu@3.233.166.164 'sudo certbot renew --dry-run'
```

## 📊 Performance Monitoring Dashboard

### PM2 Web Monitoring
```bash
# Install PM2 web interface
ssh ubuntu@3.233.166.164 'pm2 install pm2-server-monit'

# Access at: http://3.233.166.164:9615
```

### Custom Metrics Endpoint
Visit `http://3.233.166.164:3000/api/metrics` for real-time performance data:
```json
{
  "timestamp": "2025-01-17T12:00:00.000Z",
  "uptime": 86400,
  "memory": {
    "rss": "45 MB",
    "heapTotal": "35 MB",
    "heapUsed": "28 MB"
  },
  "cpu": {...},
  "pid": 1234
}
```

## 🎯 Next Steps

1. **Deploy**: Run `./deploy-optimizations.sh`
2. **Monitor**: Check `/usr/local/bin/performance-monitor.sh monitor`
3. **Test**: Run `node benchmark.js http://3.233.166.164:3000`
4. **Scale**: Setup CloudFront CDN for global performance
5. **Secure**: Configure SSL with `certbot --nginx`

## 📞 Support

For issues or questions:
- Check logs: `/var/log/performance-monitor.log`
- Run diagnostics: `./performance-monitor.sh report`
- Review metrics: `http://3.233.166.164:3000/api/metrics`