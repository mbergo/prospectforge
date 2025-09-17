#!/bin/bash

# Complete Command List for pf.wfservices.dev Domain Setup
# Execute these commands in sequence for complete domain configuration

set -euo pipefail

cat << 'EOF'
# ============================================================
# COMPLETE SETUP COMMANDS FOR pf.wfservices.dev
# ============================================================

# STEP 1: DNS CONFIGURATION (Do this FIRST in your DNS provider)
# ============================================================
# Create these DNS records in your wfservices.dev zone:
#
# A Record:     pf          → 3.233.166.164
# A Record:     www.pf      → 3.233.166.164
#
# Wait 5-30 minutes for DNS propagation before proceeding!

# STEP 2: VERIFY DNS PROPAGATION
# ============================================================
EOF

echo '# Verify DNS is working (run locally or from any machine):'
echo 'dig pf.wfservices.dev A +short'
echo 'dig www.pf.wfservices.dev A +short'
echo '# Both should return: 3.233.166.164'
echo

cat << 'EOF'
# STEP 3: UPLOAD FILES TO LIGHTSAIL INSTANCE
# ============================================================
EOF

echo '# From your local machine, upload all configuration files:'
echo 'scp -i ~/.ssh/your-lightsail-key.pem *.sh *.conf *.md ubuntu@3.233.166.164:~/domain-setup/'

cat << 'EOF'

# STEP 4: CONNECT TO LIGHTSAIL AND PREPARE
# ============================================================
EOF

echo '# SSH to your Lightsail instance:'
echo 'ssh -i ~/.ssh/your-lightsail-key.pem ubuntu@3.233.166.164'
echo
echo '# Once connected, run these commands:'

cat << 'EOF'
# Create directory and move files
mkdir -p ~/domain-setup
cd ~/domain-setup

# Make scripts executable
chmod +x *.sh

# Verify files are present
ls -la

# STEP 5: RUN COMPLETE DOMAIN SETUP
# ============================================================
# This single command does everything:
# - Verifies DNS configuration
# - Installs and configures Nginx
# - Obtains SSL certificates
# - Configures security headers
# - Sets up automatic renewals
# - Applies security hardening

sudo ./setup-domain.sh

# STEP 6: VERIFY EVERYTHING IS WORKING
# ============================================================
# Run comprehensive tests
./test-domain.sh

# STEP 7: MANUAL VERIFICATION COMMANDS
# ============================================================
# Test HTTP to HTTPS redirect
curl -I http://pf.wfservices.dev

# Test HTTPS connectivity
curl -I https://pf.wfservices.dev

# Test www to non-www redirect
curl -I https://www.pf.wfservices.dev

# Check SSL certificate
openssl s_client -servername pf.wfservices.dev -connect pf.wfservices.dev:443 -brief

# Verify certificate auto-renewal
sudo certbot renew --dry-run

# Check Nginx status
sudo systemctl status nginx

# View access logs
sudo tail -n 20 /var/log/nginx/pf.wfservices.dev.access.log

# View error logs
sudo tail -n 20 /var/log/nginx/pf.wfservices.dev.error.log

# STEP 8: DEPLOY YOUR APPLICATION
# ============================================================
# Copy your ProspectForge application files
sudo cp -r /path/to/your/prospectforge/* /var/www/prospectforge/

# Set proper permissions
sudo chown -R www-data:www-data /var/www/prospectforge
sudo chmod -R 755 /var/www/prospectforge

# Restart Nginx to ensure everything is working
sudo systemctl restart nginx

# Final test
curl https://pf.wfservices.dev

# STEP 9: OPTIONAL - ADVANCED TESTING
# ============================================================
# Test SSL rating (external)
echo "Check SSL rating at: https://www.ssllabs.com/ssltest/analyze.html?d=pf.wfservices.dev"

# Test performance (external)
echo "Check performance at: https://pagespeed.web.dev/report?url=https://pf.wfservices.dev"

# Test security headers (external)
echo "Check security headers at: https://securityheaders.com/?q=pf.wfservices.dev"

# ONGOING MAINTENANCE COMMANDS
# ============================================================
# Check certificate status
sudo certbot certificates

# Manual certificate renewal (if needed)
sudo certbot renew

# Backup SSL certificates
sudo /usr/local/bin/backup-ssl-pf.wfservices.dev.sh

# Check Nginx configuration
sudo nginx -t

# Reload Nginx configuration
sudo systemctl reload nginx

# Monitor real-time access logs
sudo tail -f /var/log/nginx/pf.wfservices.dev.access.log

# Check disk usage
df -h

# Check system resources
htop

# TROUBLESHOOTING COMMANDS
# ============================================================
# If SSL setup fails, check these:

# Verify DNS is resolving correctly
nslookup pf.wfservices.dev

# Check if ports are open
sudo netstat -tlnp | grep :80
sudo netstat -tlnp | grep :443

# Test Nginx configuration
sudo nginx -t

# Check Nginx error logs
sudo tail -n 50 /var/log/nginx/error.log

# Check Let's Encrypt logs
sudo tail -n 50 /var/log/letsencrypt/letsencrypt.log

# Verify firewall settings
sudo ufw status

# Check fail2ban status
sudo fail2ban-client status

# Test certificate manually
echo | openssl s_client -servername pf.wfservices.dev -connect pf.wfservices.dev:443 2>/dev/null | openssl x509 -noout -text

# SECURITY AUDIT COMMANDS
# ============================================================
# Check for security issues
sudo lynis audit system

# Check open ports
sudo nmap -sS -O localhost

# Check running services
sudo systemctl list-units --type=service --state=running

# Check users with sudo access
sudo grep -Po '^sudo.+:\K.*$' /etc/group

# Check SSH configuration
sudo sshd -T

# PERFORMANCE MONITORING
# ============================================================
# Monitor server resources
sudo iotop
sudo htop

# Check Nginx performance
sudo nginx -s reload

# Monitor connections
sudo ss -tuln

# Check response times
curl -w "@curl-format.txt" -o /dev/null -s https://pf.wfservices.dev

# BACKUP COMMANDS
# ============================================================
# Backup entire Nginx configuration
sudo tar -czf nginx-backup-$(date +%Y%m%d).tar.gz /etc/nginx/

# Backup SSL certificates
sudo tar -czf ssl-backup-$(date +%Y%m%d).tar.gz /etc/letsencrypt/

# Backup website files
sudo tar -czf website-backup-$(date +%Y%m%d).tar.gz /var/www/prospectforge/

# Create complete system backup
sudo tar -czf complete-backup-$(date +%Y%m%d).tar.gz /etc/nginx/ /etc/letsencrypt/ /var/www/prospectforge/

EOF

cat << 'EOF'

# ============================================================
# QUICK REFERENCE COMMANDS
# ============================================================

# Essential daily commands:
sudo systemctl status nginx              # Check Nginx status
sudo certbot certificates               # Check SSL certificates
./test-domain.sh                        # Run all tests
curl -I https://pf.wfservices.dev      # Quick connectivity test

# Emergency restart commands:
sudo systemctl restart nginx           # Restart Nginx
sudo systemctl restart fail2ban        # Restart security service
sudo ufw reload                        # Reload firewall

# Log monitoring:
sudo tail -f /var/log/nginx/pf.wfservices.dev.access.log
sudo tail -f /var/log/nginx/pf.wfservices.dev.error.log
sudo tail -f /var/log/letsencrypt/renewal.log

# ============================================================
# SUCCESS INDICATORS
# ============================================================

# If everything is working correctly, you should see:
# ✓ dig pf.wfservices.dev returns 3.233.166.164
# ✓ https://pf.wfservices.dev loads correctly
# ✓ http://pf.wfservices.dev redirects to HTTPS
# ✓ www.pf.wfservices.dev redirects to non-www
# ✓ SSL certificate is valid and trusted
# ✓ Security headers are present
# ✓ test-domain.sh passes all tests

EOF

echo
echo "# ============================================================"
echo "# EXECUTION SUMMARY"
echo "# ============================================================"
echo "# 1. Configure DNS records first (A records for pf and www.pf)"
echo "# 2. Wait for DNS propagation (5-30 minutes)"
echo "# 3. Upload files to Lightsail instance"
echo "# 4. SSH to instance and run: sudo ./setup-domain.sh"
echo "# 5. Verify with: ./test-domain.sh"
echo "# 6. Deploy your application files"
echo "# 7. Test everything is working"
echo "#"
echo "# Your site will be live at: https://pf.wfservices.dev"
echo "# ============================================================"