#!/bin/bash

# Security Hardening Script for ProspectForge on AWS Lightsail
# This script implements comprehensive security measures

set -euo pipefail

# Configuration
DOMAIN=${1:-"localhost"}
SSH_PORT=${2:-22}
ADMIN_USER=${3:-"ubuntu"}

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

log "Starting security hardening for ProspectForge..."

# Update system packages
log "Updating system packages for security..."
sudo apt update && sudo apt upgrade -y

# Install security tools
log "Installing security tools..."
sudo apt install -y \
    fail2ban \
    ufw \
    rkhunter \
    chkrootkit \
    aide \
    auditd \
    lynis \
    clamav \
    clamav-daemon \
    unattended-upgrades \
    apt-listchanges

# Configure automatic security updates
log "Configuring automatic security updates..."
sudo tee /etc/apt/apt.conf.d/50unattended-upgrades > /dev/null <<'EOF'
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}-security";
    "${distro_id}ESMApps:${distro_codename}-apps-security";
    "${distro_id}ESM:${distro_codename}-infra-security";
};

Unattended-Upgrade::DevRelease "false";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
Unattended-Upgrade::Remove-New-Unused-Dependencies "true";
Unattended-Upgrade::Automatic-Reboot "false";
Unattended-Upgrade::Automatic-Reboot-Time "02:00";

Unattended-Upgrade::Mail "root";
Unattended-Upgrade::MailOnlyOnError "true";
EOF

sudo tee /etc/apt/apt.conf.d/20auto-upgrades > /dev/null <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "1";
APT::Periodic::AutocleanInterval "7";
APT::Periodic::Unattended-Upgrade "1";
EOF

# Configure UFW firewall
log "Configuring UFW firewall..."
sudo ufw --force reset
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow SSH on custom port if specified
if [[ "$SSH_PORT" != "22" ]]; then
    sudo ufw allow "$SSH_PORT/tcp" comment 'SSH on custom port'
else
    sudo ufw allow ssh
fi

# Allow HTTP and HTTPS
sudo ufw allow 80/tcp comment 'HTTP'
sudo ufw allow 443/tcp comment 'HTTPS'

# Rate limiting for SSH
sudo ufw limit ssh comment 'Rate limit SSH'

# Enable UFW
sudo ufw --force enable

# Configure fail2ban
log "Configuring fail2ban..."
sudo tee /etc/fail2ban/jail.local > /dev/null <<EOF
[DEFAULT]
# Default settings
bantime = 3600
findtime = 600
maxretry = 3
backend = systemd
destemail = admin@$DOMAIN
sender = fail2ban@$DOMAIN
mta = sendmail
action = %(action_mwl)s

# SSH protection
[sshd]
enabled = true
port = ssh
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 3600

# Nginx HTTP Auth
[nginx-http-auth]
enabled = true
filter = nginx-http-auth
logpath = /var/log/nginx/error.log
maxretry = 3
bantime = 3600

# Nginx request limiting
[nginx-req-limit]
enabled = true
filter = nginx-req-limit
logpath = /var/log/nginx/error.log
maxretry = 10
findtime = 600
bantime = 7200

# Nginx bad requests
[nginx-badbots]
enabled = true
filter = nginx-badbots
logpath = /var/log/nginx/access.log
maxretry = 2
bantime = 86400

# Node.js API protection
[nodejs-api]
enabled = true
filter = nodejs-api
logpath = /var/log/pm2/prospectforge-api-error.log
maxretry = 5
findtime = 300
bantime = 1800
EOF

# Create custom fail2ban filters
log "Creating custom fail2ban filters..."
sudo tee /etc/fail2ban/filter.d/nginx-req-limit.conf > /dev/null <<'EOF'
[Definition]
failregex = limiting requests, excess: .* by zone .*, client: <HOST>
ignoreregex =
EOF

sudo tee /etc/fail2ban/filter.d/nginx-badbots.conf > /dev/null <<'EOF'
[Definition]
failregex = ^<HOST> -.*"(GET|POST).*HTTP.*".*".*"$
ignoreregex = .*".*(bot|spider|crawler|archiver|scraper|pingdom|uptime|nagios|check).*".*
EOF

sudo tee /etc/fail2ban/filter.d/nodejs-api.conf > /dev/null <<'EOF'
[Definition]
failregex = Error.*client: <HOST>.*
            Invalid.*request.*from.*<HOST>.*
            Rate limit exceeded.*<HOST>.*
ignoreregex =
EOF

# Start and enable fail2ban
sudo systemctl restart fail2ban
sudo systemctl enable fail2ban

# SSH hardening
log "Hardening SSH configuration..."
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup

sudo tee /etc/ssh/sshd_config > /dev/null <<EOF
# ProspectForge SSH Configuration - Security Hardened

# Basic settings
Port $SSH_PORT
Protocol 2
AddressFamily inet

# Authentication
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
ChallengeResponseAuthentication no
UsePAM yes

# Security settings
X11Forwarding no
AllowTcpForwarding no
AllowAgentForwarding no
PermitTunnel no
PermitUserEnvironment no

# Limits
MaxAuthTries 3
MaxSessions 2
MaxStartups 3:30:10
LoginGraceTime 20

# Algorithms - only secure ones
KexAlgorithms curve25519-sha256@libssh.org,ecdh-sha2-nistp521,ecdh-sha2-nistp384,ecdh-sha2-nistp256,diffie-hellman-group16-sha512
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr,aes192-ctr,aes128-ctr
MACs hmac-sha2-256-etm@openssh.com,hmac-sha2-512-etm@openssh.com,hmac-sha2-256,hmac-sha2-512

# Allowed users
AllowUsers $ADMIN_USER prospectforge

# Logging
SyslogFacility AUTH
LogLevel VERBOSE

# Client settings
ClientAliveInterval 300
ClientAliveCountMax 2

# Banner
Banner /etc/ssh/banner
EOF

# Create SSH banner
sudo tee /etc/ssh/banner > /dev/null <<'EOF'
**************************************************************************
*                                                                        *
*                         AUTHORIZED ACCESS ONLY                        *
*                                                                        *
*  This system is for authorized users only. All activity is monitored  *
*  and logged. Unauthorized access is strictly prohibited and will be    *
*  prosecuted to the full extent of the law.                            *
*                                                                        *
**************************************************************************
EOF

# Test SSH configuration and restart
sudo sshd -t || error "SSH configuration test failed"
sudo systemctl restart ssh

# Configure system security limits
log "Configuring system security limits..."
sudo tee -a /etc/security/limits.conf > /dev/null <<'EOF'

# ProspectForge Security Limits
* soft core 0
* hard core 0
* soft nproc 1000
* hard nproc 2000
* soft nofile 8192
* hard nofile 16384
EOF

# Kernel security parameters
log "Configuring kernel security parameters..."
sudo tee /etc/sysctl.d/99-prospectforge-security.conf > /dev/null <<'EOF'
# ProspectForge Kernel Security Configuration

# Network security
net.ipv4.ip_forward = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1

# IPv6 security
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_ra = 0
net.ipv6.conf.default.accept_ra = 0

# Memory protection
kernel.dmesg_restrict = 1
kernel.kptr_restrict = 2
kernel.yama.ptrace_scope = 1

# File system protection
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
fs.suid_dumpable = 0

# Process restrictions
kernel.core_uses_pid = 1
EOF

sudo sysctl -p /etc/sysctl.d/99-prospectforge-security.conf

# Configure file permissions and ownership
log "Setting secure file permissions..."
sudo find /var/www/prospectforge -type f -exec chmod 644 {} \;
sudo find /var/www/prospectforge -type d -exec chmod 755 {} \;
sudo chown -R prospectforge:www-data /var/www/prospectforge

# Secure sensitive files
sudo chmod 600 /var/www/prospectforge/api-simple/.env 2>/dev/null || true
sudo chmod 600 /etc/ssh/sshd_config
sudo chmod 644 /etc/ssh/banner

# Configure auditd for system monitoring
log "Configuring system auditing..."
sudo tee /etc/audit/rules.d/prospectforge.rules > /dev/null <<'EOF'
# ProspectForge Audit Rules

# Monitor authentication
-w /etc/passwd -p wa -k identity
-w /etc/group -p wa -k identity
-w /etc/shadow -p wa -k identity
-w /etc/sudo -p wa -k sudo_changes

# Monitor system configuration
-w /etc/ssh/sshd_config -p wa -k ssh_config
-w /etc/nginx/ -p wa -k nginx_config
-w /etc/ssl/ -p wa -k ssl_config

# Monitor application files
-w /var/www/prospectforge/ -p wa -k app_changes
-w /home/prospectforge/.pm2/ -p wa -k pm2_changes

# Monitor logs
-w /var/log/auth.log -p wa -k auth_log
-w /var/log/nginx/ -p wa -k nginx_log

# Monitor network configuration
-w /etc/hosts -p wa -k network_config
-w /etc/resolv.conf -p wa -k network_config

# System calls to monitor
-a always,exit -F arch=b64 -S execve -k exec_commands
-a always,exit -F arch=b32 -S execve -k exec_commands
EOF

sudo systemctl restart auditd
sudo systemctl enable auditd

# Configure ClamAV antivirus
log "Configuring ClamAV antivirus..."
sudo freshclam
sudo systemctl start clamav-daemon
sudo systemctl enable clamav-daemon

# Create security monitoring script
log "Creating security monitoring script..."
sudo tee /usr/local/bin/prospectforge-security-scan > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Security Scanning Script

REPORT_FILE="/var/log/security-scan-$(date +%Y%m%d).log"
ALERT_EMAIL="admin@DOMAIN_PLACEHOLDER"

log_message() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" | tee -a "$REPORT_FILE"
}

log_message "Starting security scan..."

# Check for rootkits
log_message "Running rootkit scan..."
rkhunter --check --sk --nocolors > /tmp/rkhunter.log 2>&1
if grep -q "Warning" /tmp/rkhunter.log; then
    log_message "WARNING: Rootkit scanner found suspicious activity"
    mail -s "Security Alert: Rootkit scan warnings" "$ALERT_EMAIL" < /tmp/rkhunter.log
fi

# Check for malware
log_message "Running malware scan on web directory..."
clamscan -r /var/www/prospectforge --infected --no-summary > /tmp/clamscan.log 2>&1
if [ $? -ne 0 ]; then
    log_message "WARNING: Malware scanner found infected files"
    mail -s "Security Alert: Malware detected" "$ALERT_EMAIL" < /tmp/clamscan.log
fi

# Check system integrity
log_message "Checking system integrity..."
aide --check > /tmp/aide.log 2>&1 || true
if grep -q "changed" /tmp/aide.log; then
    log_message "INFO: System files have changed (normal for updates)"
    # Only alert on significant changes
    if grep -qE "(added|removed)" /tmp/aide.log; then
        log_message "WARNING: System files added or removed"
        mail -s "Security Alert: System integrity changes" "$ALERT_EMAIL" < /tmp/aide.log
    fi
fi

# Check fail2ban status
log_message "Checking fail2ban status..."
fail2ban-client status > /tmp/fail2ban.log 2>&1
banned_ips=$(fail2ban-client status | grep "Currently banned" | awk '{print $4}')
if [ "$banned_ips" -gt 0 ]; then
    log_message "INFO: Currently $banned_ips IPs are banned by fail2ban"
fi

# Check for suspicious network connections
log_message "Checking network connections..."
netstat -tuln | grep -E ":80|:443|:3001|:22" > /tmp/netstat.log
unusual_connections=$(netstat -tuln | grep -v -E ":80|:443|:3001|:22|:53" | wc -l)
if [ "$unusual_connections" -gt 10 ]; then
    log_message "WARNING: Unusual number of network connections detected"
fi

# Check disk usage for log flooding attacks
log_message "Checking disk usage..."
disk_usage=$(df / | awk 'NR==2 {print $5}' | sed 's/%//')
if [ "$disk_usage" -gt 90 ]; then
    log_message "WARNING: Disk usage is critically high - possible log flooding attack"
fi

# Check for suspicious processes
log_message "Checking running processes..."
suspicious_procs=$(ps aux | grep -v grep | grep -E "(nc|netcat|ncat|socat)" | wc -l)
if [ "$suspicious_procs" -gt 0 ]; then
    log_message "WARNING: Suspicious network tools detected in running processes"
fi

# Clean up temporary files
rm -f /tmp/rkhunter.log /tmp/clamscan.log /tmp/aide.log /tmp/fail2ban.log /tmp/netstat.log

log_message "Security scan completed"

# Compress old log files
find /var/log -name "security-scan-*.log" -mtime +7 -exec gzip {} \;
find /var/log -name "security-scan-*.log.gz" -mtime +30 -delete
EOF

sudo sed -i "s/DOMAIN_PLACEHOLDER/$DOMAIN/g" /usr/local/bin/prospectforge-security-scan
sudo chmod +x /usr/local/bin/prospectforge-security-scan

# Initialize AIDE database
log "Initializing AIDE database (this may take a few minutes)..."
sudo aideinit
sudo mv /var/lib/aide/aide.db.new /var/lib/aide/aide.db

# Create security maintenance script
log "Creating security maintenance script..."
sudo tee /usr/local/bin/prospectforge-security-maintenance > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Security Maintenance Script

echo "Starting security maintenance..."

# Update virus definitions
echo "Updating virus definitions..."
freshclam

# Update rootkit hunter
echo "Updating rootkit hunter database..."
rkhunter --update

# Rotate audit logs
echo "Rotating audit logs..."
auditctl -R /etc/audit/rules.d/prospectforge.rules

# Update AIDE database
echo "Updating AIDE database..."
aide --update
mv /var/lib/aide/aide.db.new /var/lib/aide/aide.db

# Clean old logs
echo "Cleaning old security logs..."
find /var/log -name "security-scan-*.log.gz" -mtime +90 -delete
find /var/log/audit -name "audit.log.*" -mtime +30 -delete

# Check and update fail2ban rules
echo "Reloading fail2ban configuration..."
fail2ban-client reload

echo "Security maintenance completed"
EOF

sudo chmod +x /usr/local/bin/prospectforge-security-maintenance

# Set up automated security tasks
log "Setting up automated security tasks..."

# Daily security scan
echo "0 2 * * * /usr/local/bin/prospectforge-security-scan" | sudo crontab -

# Weekly security maintenance
echo "0 3 * * 0 /usr/local/bin/prospectforge-security-maintenance" | sudo crontab -

# Create security status check script
log "Creating security status check script..."
sudo tee /usr/local/bin/prospectforge-security-status > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Security Status Check

echo "=== ProspectForge Security Status ==="
echo "Generated: $(date)"
echo ""

echo "🔥 FIREWALL STATUS"
ufw status numbered
echo ""

echo "🚫 FAIL2BAN STATUS"
fail2ban-client status
echo ""

echo "🔐 SSH CONFIGURATION"
echo "SSH Port: $(grep "^Port" /etc/ssh/sshd_config | awk '{print $2}')"
echo "Root Login: $(grep "^PermitRootLogin" /etc/ssh/sshd_config | awk '{print $2}')"
echo "Password Auth: $(grep "^PasswordAuthentication" /etc/ssh/sshd_config | awk '{print $2}')"
echo ""

echo "🦠 ANTIVIRUS STATUS"
systemctl is-active clamav-daemon
echo "Last update: $(stat -c %y /var/lib/clamav/daily.cvd 2>/dev/null || echo 'Unknown')"
echo ""

echo "📊 AUDIT STATUS"
auditctl -s | grep enabled
echo ""

echo "🔍 RECENT SECURITY EVENTS"
echo "Failed SSH attempts (last 24h):"
grep "Failed password" /var/log/auth.log | grep "$(date +'%b %d')" | wc -l
echo ""
echo "Banned IPs by fail2ban:"
fail2ban-client banned | wc -l
echo ""

echo "🚨 SYSTEM INTEGRITY"
if [ -f /var/lib/aide/aide.db ]; then
    echo "AIDE database: Initialized"
else
    echo "AIDE database: NOT INITIALIZED"
fi
echo ""

echo "📈 SECURITY SCORE"
score=0
if ufw status | grep -q "Status: active"; then score=$((score + 20)); fi
if systemctl is-active --quiet fail2ban; then score=$((score + 20)); fi
if systemctl is-active --quiet clamav-daemon; then score=$((score + 15)); fi
if grep -q "PasswordAuthentication no" /etc/ssh/sshd_config; then score=$((score + 15)); fi
if grep -q "PermitRootLogin no" /etc/ssh/sshd_config; then score=$((score + 15)); fi
if [ -f /var/lib/aide/aide.db ]; then score=$((score + 15)); fi

echo "Overall Security Score: $score/100"
if [ $score -ge 80 ]; then
    echo "Status: EXCELLENT 🟢"
elif [ $score -ge 60 ]; then
    echo "Status: GOOD 🟡"
else
    echo "Status: NEEDS IMPROVEMENT 🔴"
fi
EOF

sudo chmod +x /usr/local/bin/prospectforge-security-status

# Create incident response script
log "Creating incident response script..."
sudo tee /usr/local/bin/prospectforge-incident-response > /dev/null <<'EOF'
#!/bin/bash

# ProspectForge Incident Response Script

show_help() {
    echo "ProspectForge Incident Response Tool"
    echo ""
    echo "Usage: prospectforge-incident-response [OPTION]"
    echo ""
    echo "Options:"
    echo "  --ban-ip IP         Ban specific IP address"
    echo "  --unban-ip IP       Unban specific IP address"
    echo "  --list-banned       List all banned IPs"
    echo "  --emergency-lockdown Enable emergency lockdown mode"
    echo "  --restore-normal    Restore normal operations"
    echo "  --investigate       Run investigation mode"
    echo "  --help              Show this help message"
}

ban_ip() {
    local ip="$1"
    echo "Banning IP: $ip"
    fail2ban-client set ssh banip "$ip"
    fail2ban-client set nginx-http-auth banip "$ip"
    ufw insert 1 deny from "$ip"
    echo "IP $ip has been banned"
}

unban_ip() {
    local ip="$1"
    echo "Unbanning IP: $ip"
    fail2ban-client set ssh unbanip "$ip"
    fail2ban-client set nginx-http-auth unbanip "$ip"
    ufw delete deny from "$ip"
    echo "IP $ip has been unbanned"
}

list_banned() {
    echo "=== Banned IPs ==="
    echo ""
    echo "Fail2ban banned IPs:"
    fail2ban-client banned
    echo ""
    echo "UFW denied IPs:"
    ufw status numbered | grep DENY
}

emergency_lockdown() {
    echo "🚨 INITIATING EMERGENCY LOCKDOWN"

    # Block all non-essential traffic
    ufw default deny incoming
    ufw default deny outgoing
    ufw allow out 53  # DNS
    ufw allow out 80  # HTTP (for updates)
    ufw allow out 443 # HTTPS (for updates)
    ufw allow ssh     # SSH for administration

    # Stop non-essential services
    systemctl stop prospectforge-api || true

    # Enable aggressive fail2ban settings
    fail2ban-client set DEFAULT bantime 86400  # 24 hours
    fail2ban-client set DEFAULT maxretry 1     # 1 attempt

    echo "🔒 Emergency lockdown activated"
    echo "Only SSH access is allowed"
    echo "Run 'prospectforge-incident-response --restore-normal' to restore"
}

restore_normal() {
    echo "🔄 RESTORING NORMAL OPERATIONS"

    # Restore normal firewall rules
    ufw default deny incoming
    ufw default allow outgoing

    # Restart services
    systemctl start prospectforge-api
    systemctl restart nginx

    # Restore normal fail2ban settings
    fail2ban-client set DEFAULT bantime 3600   # 1 hour
    fail2ban-client set DEFAULT maxretry 3     # 3 attempts

    echo "✅ Normal operations restored"
}

investigate() {
    echo "🕵️ STARTING INVESTIGATION MODE"
    echo ""

    echo "=== Recent Failed Login Attempts ==="
    grep "Failed password" /var/log/auth.log | tail -20
    echo ""

    echo "=== Unusual Network Connections ==="
    netstat -tuln | grep -v -E ":80|:443|:3001|:22|:53"
    echo ""

    echo "=== Recent Web Access Attempts ==="
    tail -50 /var/log/nginx/access.log | grep -E "40[0-9]|50[0-9]"
    echo ""

    echo "=== Top Accessing IPs (last 1000 requests) ==="
    tail -1000 /var/log/nginx/access.log | awk '{print $1}' | sort | uniq -c | sort -nr | head -10
    echo ""

    echo "=== System Process Anomalies ==="
    ps aux --sort=-%cpu | head -10
    echo ""

    echo "=== Disk Usage ==="
    df -h
    echo ""

    echo "Investigation completed. Review the output above for anomalies."
}

case "${1:-}" in
    --ban-ip)       ban_ip "$2" ;;
    --unban-ip)     unban_ip "$2" ;;
    --list-banned)  list_banned ;;
    --emergency-lockdown) emergency_lockdown ;;
    --restore-normal) restore_normal ;;
    --investigate)  investigate ;;
    --help|*)       show_help ;;
esac
EOF

sudo chmod +x /usr/local/bin/prospectforge-incident-response

# Final security check
log "Running final security verification..."
sleep 2

# Check if services are running
services_ok=true
if ! systemctl is-active --quiet fail2ban; then
    warn "Fail2ban is not running"
    services_ok=false
fi

if ! systemctl is-active --quiet ssh; then
    warn "SSH service is not running"
    services_ok=false
fi

if ! ufw status | grep -q "Status: active"; then
    warn "UFW firewall is not active"
    services_ok=false
fi

log "✅ Security hardening completed!"
echo ""
echo "Security Features Implemented:"
echo "- ✅ UFW Firewall with strict rules"
echo "- ✅ Fail2ban with custom filters"
echo "- ✅ SSH hardening with key-only authentication"
echo "- ✅ Automatic security updates"
echo "- ✅ System audit logging"
echo "- ✅ ClamAV antivirus"
echo "- ✅ Rootkit detection"
echo "- ✅ Kernel security parameters"
echo "- ✅ File permission hardening"
echo ""
echo "Security Tools Available:"
echo "- Security status: prospectforge-security-status"
echo "- Security scan: prospectforge-security-scan"
echo "- Incident response: prospectforge-incident-response --help"
echo "- Security maintenance: prospectforge-security-maintenance"
echo ""
echo "Automated Tasks:"
echo "- Daily security scans at 2 AM"
echo "- Weekly security maintenance on Sundays at 3 AM"
echo "- Automatic security updates"
echo "- Log rotation and cleanup"
echo ""
if $services_ok; then
    echo "🟢 All security services are running properly"
else
    echo "🟡 Some security services need attention - check warnings above"
fi
echo ""
echo "IMPORTANT: Save your SSH private key safely!"
echo "Password authentication is now DISABLED."