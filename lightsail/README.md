# ProspectForge AWS Lightsail Deployment

Complete deployment automation for ProspectForge on AWS Lightsail Ubuntu 22.04 with comprehensive DevOps best practices.

## 🚀 Quick Start

### Prerequisites
- AWS Lightsail Ubuntu 22.04 instance (minimum 1GB RAM recommended)
- Domain name pointed to your Lightsail instance
- SSH access to the instance
- MongoDB connection string (MongoDB Atlas recommended for production)

### 1. Initial Setup
```bash
# Clone the repository
git clone https://github.com/mbergo/website.git
cd website/lightsail

# Make scripts executable
chmod +x *.sh

# Run the main deployment
./deploy.sh your-domain.com "mongodb+srv://user:pass@cluster.mongodb.net/prospectforge"
```

### 2. Configure Security (Recommended)
```bash
# Run security hardening
sudo ./security.sh your-domain.com 22 ubuntu

# Set up comprehensive monitoring
sudo ./monitoring.sh your-domain.com admin@your-domain.com
```

### 3. Set Up SSL Certificate
```bash
# Configure SSL with Let's Encrypt
sudo ./ssl-setup.sh your-domain.com admin@your-domain.com
```

## 📁 File Structure

```
lightsail/
├── deploy.sh              # Main deployment script
├── nginx.conf              # Production Nginx configuration
├── ecosystem.config.js     # PM2 process management
├── systemd-services.sh     # SystemD service setup
├── ssl-setup.sh            # SSL certificate automation
├── monitoring.sh           # Monitoring and alerting setup
├── security.sh             # Security hardening
└── README.md               # This file
```

## 🔧 Script Details

### `deploy.sh` - Main Deployment Script
The primary deployment script that sets up the entire ProspectForge stack:

**Features:**
- ✅ System package updates and Node.js 20 installation
- ✅ Application user creation and directory setup
- ✅ Git repository cloning and dependency installation
- ✅ Nginx configuration with reverse proxy
- ✅ PM2 process management setup
- ✅ Environment configuration
- ✅ Basic firewall and security setup
- ✅ Health checks and monitoring
- ✅ Automated backup system

**Usage:**
```bash
./deploy.sh domain.com "mongodb://connection-string"
```

**What it installs:**
- Node.js 20 (LTS)
- PM2 process manager
- Nginx web server
- UFW firewall
- Fail2ban intrusion prevention
- Certbot for SSL certificates

### `security.sh` - Security Hardening
Comprehensive security hardening following industry best practices:

**Features:**
- ✅ SSH hardening (key-only auth, custom port option)
- ✅ UFW firewall with restrictive rules
- ✅ Fail2ban with custom filters
- ✅ Automatic security updates
- ✅ System audit logging
- ✅ ClamAV antivirus
- ✅ Rootkit detection
- ✅ Kernel security parameters
- ✅ File permission hardening
- ✅ Incident response tools

**Usage:**
```bash
sudo ./security.sh domain.com [ssh_port] [admin_user]
```

**Security tools created:**
- `prospectforge-security-status` - Security status overview
- `prospectforge-security-scan` - Daily security scanning
- `prospectforge-incident-response` - Emergency response tools

### `ssl-setup.sh` - SSL Certificate Management
Automated SSL certificate setup and renewal with Let's Encrypt:

**Features:**
- ✅ Let's Encrypt certificate generation
- ✅ Automatic renewal setup
- ✅ Strong SSL configuration (A+ rating)
- ✅ HTTP to HTTPS redirection
- ✅ OCSP stapling
- ✅ Security headers

**Usage:**
```bash
sudo ./ssl-setup.sh domain.com admin@domain.com
```

### `monitoring.sh` - Monitoring and Alerting
Comprehensive monitoring and alerting system:

**Features:**
- ✅ Real-time health monitoring
- ✅ Email and Slack alerts
- ✅ Performance monitoring
- ✅ Log analysis tools
- ✅ Traffic statistics
- ✅ Automated log rotation
- ✅ Daily system reports

**Usage:**
```bash
sudo ./monitoring.sh domain.com admin@domain.com [slack_webhook]
```

**Monitoring tools created:**
- `prospectforge-monitor` - Comprehensive health checks
- `prospectforge-logs` - Log analysis and viewing
- `prospectforge-perf` - Performance monitoring
- `prospectforge-dashboard` - Real-time dashboard

### `systemd-services.sh` - Service Management
SystemD service configuration for better process management:

**Features:**
- ✅ SystemD service for API application
- ✅ Automated health monitoring
- ✅ Backup automation
- ✅ Log rotation services
- ✅ Timer-based task execution

**Usage:**
```bash
sudo ./systemd-services.sh
```

## 🏗️ Architecture Overview

```
Internet → Nginx (443/80) → PM2 → Node.js API (3001)
                        ↓
                   Static Files (/var/www/prospectforge)
                        ↓
                   MongoDB (External)
```

### Components:
- **Nginx**: Web server, SSL termination, static file serving, API proxy
- **PM2**: Process manager for Node.js applications
- **Node.js API**: Backend API server (Express.js with MongoDB)
- **Static Files**: Frontend React/HTML files
- **MongoDB**: Database (recommended: MongoDB Atlas)

## 🔐 Security Features

### Network Security
- UFW firewall with minimal open ports (22, 80, 443)
- Fail2ban with custom filters for Nginx and API
- Rate limiting on API endpoints
- DDoS protection through Nginx configuration

### Application Security
- SSH key-only authentication
- Root login disabled
- Strong SSL/TLS configuration
- Security headers (HSTS, CSP, etc.)
- File permission hardening

### Monitoring Security
- System audit logging
- Intrusion detection
- Antivirus scanning
- Rootkit detection
- Real-time alerting

## 📊 Monitoring and Alerting

### Health Checks
- API endpoint responsiveness
- Nginx service status
- SSL certificate expiration
- Disk space usage
- Memory and CPU utilization
- PM2 process status

### Alerting
- Email notifications for critical issues
- Slack integration (optional)
- Alert cooldown to prevent spam
- Escalation based on severity levels

### Reports
- Daily system reports
- Security scan summaries
- Performance metrics
- Traffic analysis

## 🛠️ Management Commands

### Service Management
```bash
# Check API status
sudo systemctl status prospectforge-api
sudo -u prospectforge pm2 status

# Restart services
sudo systemctl restart nginx
sudo -u prospectforge pm2 restart prospectforge-api

# View logs
sudo -u prospectforge pm2 logs prospectforge-api
sudo journalctl -u nginx -f
```

### Monitoring Commands
```bash
# Check overall health
sudo /usr/local/bin/prospectforge-health

# View security status
prospectforge-security-status

# Check performance
prospectforge-perf

# View logs
prospectforge-logs --help

# Real-time dashboard
prospectforge-dashboard
```

### Security Commands
```bash
# Security scan
prospectforge-security-scan

# View banned IPs
prospectforge-incident-response --list-banned

# Emergency lockdown
prospectforge-incident-response --emergency-lockdown

# Check firewall status
sudo ufw status
```

### Backup and Maintenance
```bash
# Manual backup
sudo /usr/local/bin/prospectforge-backup

# Security maintenance
sudo /usr/local/bin/prospectforge-security-maintenance

# SSL certificate renewal
sudo /usr/local/bin/ssl-renew
```

## 🔄 Automated Tasks

### Daily (Automated)
- Security scans and intrusion detection
- Health monitoring and alerting
- Log rotation and cleanup
- System updates check
- SSL certificate renewal check

### Weekly (Automated)
- Security maintenance
- Database integrity checks
- Performance optimization
- Long-term log archival

### Manual (As Needed)
- Application updates
- Configuration changes
- Emergency response
- Scaling operations

## 🚨 Troubleshooting

### Common Issues

#### API Not Responding
```bash
# Check PM2 status
sudo -u prospectforge pm2 status

# View API logs
sudo -u prospectforge pm2 logs prospectforge-api

# Restart API
sudo -u prospectforge pm2 restart prospectforge-api
```

#### Nginx Issues
```bash
# Check Nginx status
sudo systemctl status nginx

# Test configuration
sudo nginx -t

# View error logs
sudo tail -f /var/log/nginx/error.log
```

#### SSL Certificate Issues
```bash
# Check certificate status
sudo certbot certificates

# Test renewal
sudo certbot renew --dry-run

# Manual renewal
sudo /usr/local/bin/ssl-renew
```

#### High Resource Usage
```bash
# Check system resources
prospectforge-perf

# View top processes
htop

# Check disk usage
df -h
ncdu /var
```

### Emergency Procedures

#### Security Incident
```bash
# Activate emergency lockdown
prospectforge-incident-response --emergency-lockdown

# Investigate suspicious activity
prospectforge-incident-response --investigate

# Ban suspicious IP
prospectforge-incident-response --ban-ip 192.168.1.100
```

#### Service Recovery
```bash
# Restart all services
sudo systemctl restart nginx
sudo -u prospectforge pm2 restart all
sudo systemctl restart fail2ban

# Check service status
sudo /usr/local/bin/prospectforge-health
```

## 📈 Performance Optimization

### Nginx Optimizations
- Gzip compression enabled
- Static file caching with long expiry
- Connection pooling to API
- Rate limiting for protection

### Node.js Optimizations
- PM2 cluster mode for multi-core usage
- Memory limits to prevent leaks
- Process restart on memory threshold
- Health monitoring and auto-recovery

### Database Optimizations
- MongoDB Atlas recommended for production
- Connection pooling
- Index optimization
- Regular backup automation

## 🔧 Customization

### Environment Variables
Edit `/var/www/prospectforge/api-simple/.env`:
```bash
NODE_ENV=production
PORT=3001
DATABASE_URL=mongodb://your-connection-string
DOMAIN=your-domain.com
```

### Nginx Configuration
Modify `/etc/nginx/sites-available/prospectforge` for custom settings:
- Rate limiting adjustments
- Additional security headers
- Custom error pages
- Additional proxy configurations

### Monitoring Thresholds
Edit `/etc/prospectforge/monitoring.conf`:
```bash
CPU_WARNING=80
CPU_CRITICAL=90
MEMORY_WARNING=80
MEMORY_CRITICAL=90
DISK_WARNING=80
DISK_CRITICAL=90
```

## 🆘 Support and Maintenance

### Regular Maintenance Checklist
- [ ] Weekly security scans review
- [ ] Monthly performance analysis
- [ ] Quarterly security updates
- [ ] SSL certificate renewal verification
- [ ] Backup integrity testing
- [ ] Log analysis for trends

### Professional Support
For production deployments, consider:
- Database backup strategies
- Load balancer configuration
- CDN integration
- Advanced monitoring solutions
- Disaster recovery planning

## 📚 Additional Resources

- [AWS Lightsail Documentation](https://docs.aws.amazon.com/lightsail/)
- [Nginx Configuration Best Practices](https://nginx.org/en/docs/)
- [PM2 Production Guide](https://pm2.keymetrics.io/docs/usage/deployment/)
- [Let's Encrypt Documentation](https://letsencrypt.org/docs/)
- [MongoDB Atlas Setup](https://docs.atlas.mongodb.com/)

---

**Note**: This deployment configuration is optimized for small to medium-scale applications. For high-traffic production environments, consider additional scaling strategies such as load balancers, CDN integration, and database clusters.