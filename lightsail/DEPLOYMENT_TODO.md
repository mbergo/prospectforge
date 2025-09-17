# ProspectForge AWS Lightsail Deployment TODO

## Complete Deployment Checklist

This comprehensive TODO list covers the complete deployment of ProspectForge to AWS Lightsail, from initial setup to production-ready monitoring. Each task includes priority levels, time estimates, and specific commands/actions.

**Priority Levels:**
- 🔴 **Critical**: Essential for basic functionality
- 🟡 **High**: Important for production readiness
- 🟢 **Medium**: Recommended for optimal operation
- 🔵 **Low**: Nice-to-have enhancements

---

## 1. Pre-Deployment Preparations and Checks

### 1.1 AWS Account and Lightsail Setup
- [ ] **🔴 Critical** - Verify AWS account access and billing setup *(5 min)*
  - [ ] Log into AWS Console
  - [ ] Ensure billing is configured
  - [ ] Check service limits for Lightsail
- [ ] **🔴 Critical** - Create Lightsail instance *(10 min)*
  - [ ] Launch Ubuntu 22.04 LTS instance
  - [ ] Minimum: 1GB RAM, 1 vCPU, 20GB SSD (recommended: 2GB RAM, 40GB SSD)
  - [ ] Choose appropriate region (closest to target users)
  - [ ] Download default SSH key pair
- [ ] **🔴 Critical** - Configure static IP *(5 min)*
  - [ ] Attach static IP to instance
  - [ ] Note IP address for DNS configuration

### 1.2 Domain and DNS Configuration
- [ ] **🔴 Critical** - Domain setup *(15 min)*
  - [ ] Purchase/configure domain name
  - [ ] Create A record pointing to Lightsail static IP
  - [ ] Verify DNS propagation: `nslookup your-domain.com`
  - [ ] Create www CNAME record (optional)

### 1.3 Development Environment Preparation
- [ ] **🟡 High** - Local environment setup *(10 min)*
  - [ ] Clone repository: `git clone https://github.com/mbergo/website.git`
  - [ ] Navigate to deployment directory: `cd website/lightsail`
  - [ ] Make scripts executable: `chmod +x *.sh`
  - [ ] Review and customize configuration files if needed

### 1.4 Database Preparation
- [ ] **🔴 Critical** - MongoDB setup *(20 min)*
  - [ ] Set up MongoDB Atlas account (recommended for production)
  - [ ] Create new cluster and database
  - [ ] Configure database user with appropriate permissions
  - [ ] Whitelist Lightsail instance IP in Atlas
  - [ ] Test connection string locally
  - [ ] Document connection string securely

### 1.5 SSH Access Configuration
- [ ] **🔴 Critical** - SSH key setup *(10 min)*
  - [ ] Test SSH access: `ssh -i ~/.ssh/LightsailDefaultKey-region.pem ubuntu@your-ip`
  - [ ] Copy your public key to server: `ssh-copy-id -i ~/.ssh/your-key.pub ubuntu@your-ip`
  - [ ] Test passwordless SSH access
  - [ ] Disable password authentication (done in security script)

---

## 2. AWS Resource Creation Steps

### 2.1 Lightsail Networking
- [ ] **🔴 Critical** - Configure firewall rules *(10 min)*
  - [ ] Open ports in Lightsail console:
    - SSH (22)
    - HTTP (80)
    - HTTPS (443)
  - [ ] Remove any unnecessary open ports
  - [ ] Verify firewall status in Lightsail console

### 2.2 Additional AWS Services (Optional)
- [ ] **🟢 Medium** - CloudWatch integration setup *(15 min)*
  - [ ] Enable CloudWatch metrics for Lightsail instance
  - [ ] Set up basic alarms for CPU, memory, and disk usage
  - [ ] Configure notification endpoints (email/SNS)
- [ ] **🔵 Low** - Route 53 DNS management *(10 min)*
  - [ ] Transfer domain to Route 53 (if desired)
  - [ ] Set up health checks
  - [ ] Configure DNS failover (if using multiple instances)

---

## 3. Server Configuration Tasks

### 3.1 Initial System Setup
- [ ] **🔴 Critical** - Run main deployment script *(30-45 min)*
  ```bash
  ./deploy.sh your-domain.com "mongodb+srv://user:pass@cluster.mongodb.net/prospectforge"
  ```
  - [ ] Script completes without errors
  - [ ] Node.js 20 installed and verified
  - [ ] PM2 process manager installed
  - [ ] Nginx installed and configured
  - [ ] Application user 'prospectforge' created
  - [ ] Repository cloned to `/var/www/prospectforge`

### 3.2 Service Verification
- [ ] **🔴 Critical** - Verify core services *(15 min)*
  - [ ] Check Node.js version: `node --version` (should be v20.x)
  - [ ] Check PM2 status: `sudo -u prospectforge pm2 status`
  - [ ] Check Nginx status: `sudo systemctl status nginx`
  - [ ] Check UFW firewall: `sudo ufw status`
  - [ ] Test API endpoint: `curl http://localhost:3001/health`
  - [ ] Test static file serving: `curl http://your-domain.com`

### 3.3 Environment Configuration
- [ ] **🔴 Critical** - Configure environment variables *(10 min)*
  - [ ] Verify `/var/www/prospectforge/api-simple/.env` exists
  - [ ] Confirm all required variables are set:
    - `NODE_ENV=production`
    - `PORT=3001`
    - `DATABASE_URL=your-mongodb-connection`
    - `DOMAIN=your-domain.com`
  - [ ] Test environment loading: `sudo -u prospectforge pm2 restart prospectforge-api`

---

## 4. Application Deployment Steps

### 4.1 Application Code Deployment
- [ ] **🔴 Critical** - Verify application deployment *(15 min)*
  - [ ] Check application files in `/var/www/prospectforge`
  - [ ] Verify static files are accessible
  - [ ] Test API endpoints:
    ```bash
    curl -X GET http://localhost:3001/api/health
    curl -X GET http://localhost:3001/api/tables/student_applications
    ```
  - [ ] Check application logs: `sudo -u prospectforge pm2 logs prospectforge-api`

### 4.2 Database Connection Testing
- [ ] **🔴 Critical** - Verify database connectivity *(10 min)*
  - [ ] Test MongoDB connection from server
  - [ ] Verify API can read/write to database
  - [ ] Test form submissions through web interface
  - [ ] Check database for test data

### 4.3 Static File Serving
- [ ] **🔴 Critical** - Verify static file configuration *(10 min)*
  - [ ] Test homepage: `curl http://your-domain.com`
  - [ ] Test CSS loading: `curl http://your-domain.com/css/style.css`
  - [ ] Test JavaScript loading: `curl http://your-domain.com/js/main.js`
  - [ ] Verify Nginx proxy to API works
  - [ ] Test form submissions work end-to-end

---

## 5. Security Hardening Tasks

### 5.1 Run Security Hardening Script
- [ ] **🟡 High** - Execute security hardening *(45-60 min)*
  ```bash
  sudo ./security.sh your-domain.com 22 ubuntu
  ```
  - [ ] SSH hardening completed
  - [ ] UFW firewall configured with restrictive rules
  - [ ] Fail2ban installed and configured
  - [ ] Automatic security updates enabled
  - [ ] ClamAV antivirus installed
  - [ ] Rootkit detection tools installed

### 5.2 Security Verification
- [ ] **🟡 High** - Verify security configurations *(20 min)*
  - [ ] Test SSH key-only authentication
  - [ ] Verify root login is disabled
  - [ ] Check firewall rules: `sudo ufw status numbered`
  - [ ] Verify fail2ban is running: `sudo fail2ban-client status`
  - [ ] Test security tools:
    ```bash
    prospectforge-security-status
    prospectforge-security-scan
    ```

### 5.3 Additional Security Measures
- [ ] **🟢 Medium** - Implement additional security *(30 min)*
  - [ ] Configure intrusion detection system
  - [ ] Set up file integrity monitoring
  - [ ] Configure security audit logging
  - [ ] Review and harden file permissions
  - [ ] Test incident response tools: `prospectforge-incident-response --help`

---

## 6. SSL and Domain Setup

### 6.1 SSL Certificate Installation
- [ ] **🔴 Critical** - Install SSL certificate *(20 min)*
  ```bash
  sudo ./ssl-setup.sh your-domain.com admin@your-domain.com
  ```
  - [ ] Let's Encrypt certificate generated
  - [ ] Nginx configured for HTTPS
  - [ ] HTTP to HTTPS redirection working
  - [ ] Strong SSL configuration applied

### 6.2 SSL Verification
- [ ] **🔴 Critical** - Test SSL configuration *(15 min)*
  - [ ] Test HTTPS access: `curl -I https://your-domain.com`
  - [ ] Verify certificate: `openssl s_client -connect your-domain.com:443`
  - [ ] Check SSL rating at [SSL Labs](https://www.ssllabs.com/ssltest/)
  - [ ] Test automatic HTTP to HTTPS redirect
  - [ ] Verify certificate auto-renewal: `sudo certbot renew --dry-run`

### 6.3 Domain Configuration Finalization
- [ ] **🟡 High** - Complete domain setup *(10 min)*
  - [ ] Test www redirect (if configured)
  - [ ] Verify all subdomains work correctly
  - [ ] Update any hardcoded URLs in application
  - [ ] Test email functionality (if applicable)

---

## 7. Testing and Validation Steps

### 7.1 Functional Testing
- [ ] **🔴 Critical** - End-to-end functionality test *(30 min)*
  - [ ] Test homepage loads correctly
  - [ ] Test all navigation links
  - [ ] Test problem explorer functionality
  - [ ] Test student waitlist form submission
  - [ ] Test mentor waitlist form submission
  - [ ] Test admin dashboard access and functionality
  - [ ] Verify form data is stored in database

### 7.2 Performance Testing
- [ ] **🟡 High** - Basic performance validation *(20 min)*
  - [ ] Test page load times
  - [ ] Test API response times
  - [ ] Check server resource usage during normal load
  - [ ] Test with multiple concurrent users (basic load test)
  - [ ] Verify caching is working (static assets)

### 7.3 Security Testing
- [ ] **🟡 High** - Basic security validation *(25 min)*
  - [ ] Test firewall blocks unauthorized ports
  - [ ] Verify fail2ban blocks brute force attempts
  - [ ] Test SQL injection protection (if applicable)
  - [ ] Verify HTTPS-only access
  - [ ] Test for common vulnerabilities (XSS, CSRF)

### 7.4 Browser Compatibility Testing
- [ ] **🟢 Medium** - Cross-browser testing *(15 min)*
  - [ ] Test in Chrome/Chromium
  - [ ] Test in Firefox
  - [ ] Test in Safari (if possible)
  - [ ] Test mobile responsiveness
  - [ ] Verify JavaScript functionality across browsers

---

## 8. Post-Deployment Monitoring Setup

### 8.1 Monitoring System Installation
- [ ] **🟡 High** - Install comprehensive monitoring *(30-40 min)*
  ```bash
  sudo ./monitoring.sh your-domain.com admin@your-domain.com
  ```
  - [ ] Health monitoring scripts installed
  - [ ] Email alerting configured
  - [ ] Performance monitoring enabled
  - [ ] Log analysis tools configured
  - [ ] Daily system reports enabled

### 8.2 Monitoring Verification
- [ ] **🟡 High** - Test monitoring systems *(20 min)*
  - [ ] Test health check: `sudo /usr/local/bin/prospectforge-health`
  - [ ] Test performance monitoring: `prospectforge-perf`
  - [ ] Test log analysis: `prospectforge-logs --help`
  - [ ] Test dashboard: `prospectforge-dashboard`
  - [ ] Verify email alerts are working (test notification)

### 8.3 SystemD Services Setup
- [ ] **🟡 High** - Configure system services *(15 min)*
  ```bash
  sudo ./systemd-services.sh
  ```
  - [ ] SystemD service for API application
  - [ ] Automated health monitoring service
  - [ ] Backup automation service
  - [ ] Log rotation services enabled

### 8.4 Backup System Configuration
- [ ] **🟡 High** - Set up automated backups *(20 min)*
  - [ ] Configure application backup
  - [ ] Set up database backup schedule
  - [ ] Test backup restoration process
  - [ ] Configure backup retention policy
  - [ ] Verify backup storage location and permissions

---

## 9. Documentation and Handover

### 9.1 System Documentation
- [ ] **🟢 Medium** - Create operational documentation *(30 min)*
  - [ ] Document server credentials and access methods
  - [ ] Create troubleshooting guide specific to your setup
  - [ ] Document backup and restore procedures
  - [ ] Record all custom configurations made
  - [ ] Create emergency contact and escalation procedures

### 9.2 Monitoring and Maintenance Schedule
- [ ] **🟢 Medium** - Establish maintenance procedures *(15 min)*
  - [ ] Set up weekly security scan review schedule
  - [ ] Configure monthly performance analysis
  - [ ] Schedule quarterly security updates
  - [ ] Set up SSL certificate renewal verification
  - [ ] Plan backup integrity testing schedule

---

## 10. Optional Enhancements

### 10.1 Advanced Monitoring
- [ ] **🔵 Low** - Slack integration for alerts *(15 min)*
  ```bash
  sudo ./monitoring.sh your-domain.com admin@your-domain.com https://hooks.slack.com/your-webhook
  ```
- [ ] **🔵 Low** - Advanced log analysis setup *(20 min)*
- [ ] **🔵 Low** - Custom dashboard configuration *(30 min)*

### 10.2 Performance Optimization
- [ ] **🔵 Low** - CDN integration setup *(45 min)*
- [ ] **🔵 Low** - Database query optimization *(30 min)*
- [ ] **🔵 Low** - Advanced caching strategies *(40 min)*

### 10.3 Scaling Preparation
- [ ] **🔵 Low** - Load balancer configuration research *(20 min)*
- [ ] **🔵 Low** - Auto-scaling strategy planning *(30 min)*
- [ ] **🔵 Low** - Database clustering options analysis *(25 min)*

---

## Quick Command Reference

### Essential Management Commands
```bash
# Service Status
sudo systemctl status nginx
sudo -u prospectforge pm2 status
sudo systemctl status prospectforge-api

# Service Restart
sudo systemctl restart nginx
sudo -u prospectforge pm2 restart prospectforge-api

# Health Checks
sudo /usr/local/bin/prospectforge-health
prospectforge-security-status
prospectforge-perf

# Logs
sudo -u prospectforge pm2 logs prospectforge-api
sudo journalctl -u nginx -f
prospectforge-logs --tail 100

# SSL Management
sudo certbot certificates
sudo certbot renew --dry-run
sudo /usr/local/bin/ssl-renew

# Security
prospectforge-security-scan
sudo fail2ban-client status
sudo ufw status
```

### Emergency Procedures
```bash
# Emergency lockdown
prospectforge-incident-response --emergency-lockdown

# Service recovery
sudo systemctl restart nginx
sudo -u prospectforge pm2 restart all
sudo systemctl restart fail2ban

# Check system resources
htop
df -h
prospectforge-perf
```

---

## Estimated Total Time

**Critical Tasks (Minimum Viable Deployment):** ~4-5 hours
**High Priority Tasks (Production Ready):** +2-3 hours
**Medium Priority Tasks (Optimized):** +2-3 hours
**Low Priority Tasks (Enhanced):** +3-4 hours

**Total for Complete Implementation:** 8-12 hours

---

## Success Criteria

### Deployment is considered successful when:
- [ ] Website loads correctly via HTTPS
- [ ] All forms submit and store data properly
- [ ] Admin dashboard functions correctly
- [ ] SSL certificate is valid and auto-renewing
- [ ] Security hardening is complete and tested
- [ ] Monitoring and alerting are operational
- [ ] Backup system is configured and tested
- [ ] All services start automatically on system reboot

### Production-ready criteria:
- [ ] 99.9% uptime monitoring configured
- [ ] Security scans show no critical vulnerabilities
- [ ] Performance metrics meet baseline requirements
- [ ] All logs are properly managed and rotated
- [ ] Incident response procedures are documented and tested

---

**Note:** This checklist is based on the existing deployment scripts in the `/lightsail/` directory. Always review and test each step in a staging environment before applying to production.