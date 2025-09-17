#!/bin/bash
# Advanced UFW Firewall Configuration for ProspectForge
# Run as root: sudo bash ufw-rules.sh

set -euo pipefail

echo "=== Configuring Advanced UFW Firewall ==="

# Reset UFW to defaults
ufw --force reset

# Set default policies (deny all incoming, allow outgoing)
ufw default deny incoming
ufw default allow outgoing

# Allow SSH with rate limiting (max 6 attempts per 30 seconds)
ufw limit ssh comment 'SSH with rate limiting'

# Allow HTTP/HTTPS
ufw allow 80/tcp comment 'HTTP'
ufw allow 443/tcp comment 'HTTPS'

# Allow specific outbound for package updates
ufw allow out 53 comment 'DNS'
ufw allow out 123 comment 'NTP'

# Geographic blocking - Block common attack sources
# China, Russia, North Korea ranges (sample - expand as needed)
ufw deny from 1.2.4.0/22 comment 'Block CN range 1'
ufw deny from 14.0.0.0/8 comment 'Block CN range 2'
ufw deny from 37.140.192.0/18 comment 'Block RU range 1'
ufw deny from 46.36.96.0/19 comment 'Block RU range 2'

# Block known bad actor IPs
ufw deny from 185.220.101.0/24 comment 'Block Tor exit nodes'
ufw deny from 198.98.51.0/24 comment 'Block known scanner range'

# Application-specific rules
ufw allow from any to any port 80,443 proto tcp comment 'Web traffic only'

# Log denied connections
ufw logging on

# Enable UFW
ufw --force enable

echo "✅ UFW Firewall configured successfully"
echo "📊 Current status:"
ufw status numbered