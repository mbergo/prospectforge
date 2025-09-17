# Security Deployment Commands for ProspectForge

## Quick Deployment (5 minutes)

### 1. Upload Security Configs
```bash
# From your local machine
cd /home/mbergo/github/website
scp -r lightsail/security ubuntu@3.233.166.164:/tmp/
```

### 2. Deploy Security Stack
```bash
# SSH to server and run deployment
ssh ubuntu@3.233.166.164
sudo bash /tmp/security/deploy-security.sh
```

### 3. Setup SSL Certificate
```bash
# Install Certbot and get certificate
sudo apt install certbot python3-certbot-nginx -y
sudo certbot --nginx -d pf.wfservices.dev
sudo systemctl restart nginx
```

### 4. Verify Deployment
```bash
# Check all services are running
sudo systemctl status ufw fail2ban nginx ssh
sudo ufw status numbered
sudo fail2ban-client status
```

## Individual Component Deployment

### Firewall Only
```bash
sudo bash /tmp/security/firewall/ufw-rules.sh
```

### SSH Hardening Only
```bash
sudo cp /tmp/security/ssh/sshd_config_secure /etc/ssh/sshd_config
sudo cp /tmp/security/ssh/ssh_banner /etc/ssh/ssh_banner
sudo sshd -t && sudo systemctl restart ssh
```

### Fail2Ban Only
```bash
sudo apt install fail2ban -y
sudo cp /tmp/security/fail2ban/jail.local /etc/fail2ban/jail.local
sudo cp /tmp/security/fail2ban/filters/nginx-badbots.conf /etc/fail2ban/filter.d/
sudo systemctl restart fail2ban
```

### Nginx Security Only
```bash
sudo cp /tmp/security/nginx/*.conf /etc/nginx/conf.d/
sudo nginx -t && sudo systemctl restart nginx
```

### Monitoring Only
```bash
sudo mkdir -p /opt/security/scripts
sudo cp /tmp/security/monitoring/*.sh /opt/security/scripts/
sudo chmod +x /opt/security/scripts/*.sh
(crontab -l; echo "*/5 * * * * /opt/security/scripts/security-monitor.sh") | crontab -
```

## Post-Deployment Verification

### Security Status Check
```bash
# Check firewall
sudo ufw status numbered

# Check SSH config
sudo sshd -t

# Check Fail2Ban
sudo fail2ban-client status sshd

# Check Nginx
sudo nginx -t
curl -I https://pf.wfservices.dev

# Check monitoring
sudo /opt/security/scripts/security-monitor.sh
sudo /opt/security/scripts/log-analyzer.sh
```

### Security Testing
```bash
# Test rate limiting (run from external machine)
for i in {1..50}; do curl -I https://pf.wfservices.dev; sleep 0.1; done

# Test SSH security
ssh-keyscan 3.233.166.164

# Test SSL/TLS (if available)
openssl s_client -connect pf.wfservices.dev:443 -servername pf.wfservices.dev
```

## Configuration Customization

### Update Email Alerts
```bash
# Edit monitoring script
sudo nano /opt/security/scripts/security-monitor.sh
# Change: ALERT_EMAIL="your-email@domain.com"

# Edit Fail2Ban
sudo nano /etc/fail2ban/jail.local
# Change: destemail = your-email@domain.com
```

### Adjust Rate Limits
```bash
# Edit Nginx rate limiting
sudo nano /etc/nginx/conf.d/rate-limiting.conf
# Modify: rate=30r/m (requests per minute)

sudo nginx -t && sudo systemctl restart nginx
```

### Modify Firewall Rules
```bash
# Add custom rules
sudo ufw allow from TRUSTED_IP to any port 22 comment 'Trusted admin access'
sudo ufw deny from MALICIOUS_IP comment 'Known bad actor'

# Show current rules
sudo ufw status numbered

# Delete rule by number
sudo ufw delete 5
```

### Update SSH Security
```bash
# Change SSH port (optional)
sudo nano /etc/ssh/sshd_config
# Change: Port 2222

# Update firewall for new port
sudo ufw allow 2222/tcp comment 'SSH custom port'
sudo ufw delete allow 22/tcp

sudo sshd -t && sudo systemctl restart ssh
```

## Maintenance Commands

### Daily Maintenance
```bash
# Check security alerts
sudo tail -f /var/log/security-monitor.log

# Review Fail2Ban activity
sudo fail2ban-client status sshd
sudo tail /var/log/fail2ban.log

# Check system resources
df -h
free -h
uptime
```

### Weekly Maintenance
```bash
# Update security packages
sudo apt update && sudo apt upgrade -y

# Rotate logs
sudo logrotate -f /etc/logrotate.conf

# Check for rootkits
sudo rkhunter --update && sudo rkhunter --check

# Review security reports
ls -la /var/log/security-reports/
```

### Emergency Procedures

#### Block IP Immediately
```bash
# Via UFW
sudo ufw deny from MALICIOUS_IP

# Via Fail2Ban
sudo fail2ban-client set sshd banip MALICIOUS_IP
```

#### Unblock Legitimate IP
```bash
# Via UFW
sudo ufw delete deny from LEGITIMATE_IP

# Via Fail2Ban
sudo fail2ban-client set sshd unbanip LEGITIMATE_IP
```

#### Emergency SSH Access Recovery
```bash
# If locked out, use Lightsail console
# 1. Access AWS Lightsail console
# 2. Connect via browser terminal
# 3. Fix SSH config or firewall rules

# Reset SSH to defaults (emergency only)
sudo cp /opt/security/backups/sshd_config.backup /etc/ssh/sshd_config
sudo systemctl restart ssh
```

#### Disable Security Features (Emergency)
```bash
# Disable firewall (emergency only)
sudo ufw disable

# Stop Fail2Ban
sudo systemctl stop fail2ban

# Remove rate limiting
sudo rm /etc/nginx/conf.d/rate-limiting.conf
sudo systemctl restart nginx
```

## Rollback Procedures

### Complete Rollback
```bash
# Restore configurations
sudo cp /opt/security/backups/sshd_config.backup /etc/ssh/sshd_config
sudo cp /opt/security/backups/jail.conf.backup /etc/fail2ban/jail.conf
sudo cp -r /opt/security/backups/nginx.backup/* /etc/nginx/

# Restart services
sudo systemctl restart ssh fail2ban nginx

# Disable UFW
sudo ufw disable
```

### Partial Rollback
```bash
# SSH only
sudo cp /opt/security/backups/sshd_config.backup /etc/ssh/sshd_config
sudo systemctl restart ssh

# Nginx only
sudo rm /etc/nginx/conf.d/security-*.conf
sudo systemctl restart nginx
```

## Monitoring & Alerts Setup

### Email Configuration
```bash
# Install mail utilities
sudo apt install mailutils postfix -y

# Test email alerts
echo "Test security alert" | mail -s "Security Test" your-email@domain.com
```

### Log Monitoring
```bash
# Watch security logs in real-time
sudo tail -f /var/log/auth.log /var/log/nginx/access.log /var/log/fail2ban.log

# Search for specific events
sudo grep "Failed password" /var/log/auth.log | tail -20
sudo grep "banned" /var/log/fail2ban.log | tail -10
```

### Performance Monitoring
```bash
# Monitor system performance
watch 'uptime; free -h; df -h'

# Monitor network connections
watch 'netstat -tn | grep ESTABLISHED | wc -l'

# Monitor nginx status
curl -s http://localhost/nginx_status
```

---
**Note**: Always test configurations in a staging environment first. Keep backups of original configurations before making changes.