# Domain Configuration for pf.wfservices.dev

Complete AWS Lightsail domain setup for ProspectForge with SSL, security headers, and monitoring.

## Quick Setup

```bash
# 1. Configure DNS first (see dns-instructions.md)
# 2. Wait for DNS propagation (5-30 minutes)
# 3. Run the complete setup
sudo ./setup-domain.sh

# 4. Test everything is working
./test-domain.sh
```

## Files Overview

| File | Purpose |
|------|---------|
| `setup-domain.sh` | Complete automated domain setup |
| `ssl-setup.sh` | SSL certificate installation and configuration |
| `nginx-domain.conf` | Production Nginx configuration |
| `test-domain.sh` | Comprehensive testing suite |
| `dns-instructions.md` | DNS configuration guide |

## Prerequisites

1. **AWS Lightsail Instance**: Running at IP `3.233.166.164`
2. **Domain Access**: Control over `wfservices.dev` DNS
3. **Email**: Valid email for Let's Encrypt notifications
4. **Ports**: 80 and 443 open in Lightsail firewall

## Step-by-Step Setup

### 1. DNS Configuration

Follow instructions in `dns-instructions.md` to create:
- A record: `pf.wfservices.dev` → `3.233.166.164`
- A record: `www.pf.wfservices.dev` → `3.233.166.164`

**Verify DNS propagation:**
```bash
dig pf.wfservices.dev A +short
# Should return: 3.233.166.164
```

### 2. Upload Configuration Files

```bash
# Copy files to your Lightsail instance
scp -i your-key.pem *.sh *.conf ubuntu@3.233.166.164:~
scp -i your-key.pem dns-instructions.md ubuntu@3.233.166.164:~
```

### 3. Run Setup Script

```bash
# SSH to your instance
ssh -i your-key.pem ubuntu@3.233.166.164

# Make scripts executable
chmod +x *.sh

# Run complete setup (requires sudo)
sudo ./setup-domain.sh
```

### 4. Verify Installation

```bash
# Test all functionality
./test-domain.sh

# Check specific components
curl -I https://pf.wfservices.dev
sudo certbot certificates
sudo systemctl status nginx
```

## Configuration Details

### Nginx Features
- **HTTPS redirect**: All HTTP traffic redirected to HTTPS
- **WWW redirect**: www.pf.wfservices.dev → pf.wfservices.dev
- **Security headers**: HSTS, CSP, X-Frame-Options, etc.
- **Compression**: Gzip enabled for static assets
- **Caching**: Optimized cache headers for performance
- **API proxy**: Backend API routing to port 3000

### SSL Configuration
- **Let's Encrypt**: Free SSL certificates
- **Auto-renewal**: Automatic certificate renewal
- **Modern protocols**: TLS 1.2 and 1.3 only
- **Strong ciphers**: Secure cipher suite selection
- **OCSP stapling**: Enhanced certificate validation

### Security Features
- **HSTS**: Strict Transport Security with preload
- **CSP**: Content Security Policy for XSS protection
- **Headers**: Complete security header suite
- **Fail2ban**: Intrusion prevention system
- **Firewall**: UFW configured for web traffic only

## Monitoring & Maintenance

### Certificate Management
```bash
# Check certificate status
sudo certbot certificates

# Manual renewal (automatic via cron)
sudo certbot renew

# Backup certificates
sudo /usr/local/bin/backup-ssl-pf.wfservices.dev.sh
```

### Log Monitoring
```bash
# Access logs
sudo tail -f /var/log/nginx/pf.wfservices.dev.access.log

# Error logs
sudo tail -f /var/log/nginx/pf.wfservices.dev.error.log

# SSL renewal logs
sudo tail -f /var/log/letsencrypt/renewal.log
```

### Performance Monitoring
```bash
# Nginx status
sudo systemctl status nginx

# Check response times
curl -w "@curl-format.txt" -o /dev/null -s https://pf.wfservices.dev

# Test SSL configuration
openssl s_client -servername pf.wfservices.dev -connect pf.wfservices.dev:443
```

## Troubleshooting

### DNS Issues
```bash
# Check DNS propagation
dig pf.wfservices.dev A +short
dig @8.8.8.8 pf.wfservices.dev A +short

# Test from multiple locations
nslookup pf.wfservices.dev
```

### SSL Issues
```bash
# Check certificate
sudo certbot certificates

# Test SSL handshake
openssl s_client -connect pf.wfservices.dev:443

# Renew if needed
sudo certbot renew --force-renewal
```

### Nginx Issues
```bash
# Test configuration
sudo nginx -t

# Check status
sudo systemctl status nginx

# Restart if needed
sudo systemctl restart nginx
```

### Connectivity Issues
```bash
# Test ports
telnet 3.233.166.164 80
telnet 3.233.166.164 443

# Check firewall
sudo ufw status
```

## File Locations

| Item | Location |
|------|----------|
| Nginx config | `/etc/nginx/sites-available/pf.wfservices.dev` |
| SSL certificates | `/etc/letsencrypt/live/pf.wfservices.dev/` |
| Web files | `/var/www/prospectforge/` |
| Access logs | `/var/log/nginx/pf.wfservices.dev.access.log` |
| Error logs | `/var/log/nginx/pf.wfservices.dev.error.log` |
| Backup script | `/usr/local/bin/backup-ssl-pf.wfservices.dev.sh` |

## Security Checklist

- [x] HTTPS redirect enabled
- [x] Strong SSL configuration
- [x] Security headers configured
- [x] Server version hidden
- [x] Firewall configured
- [x] Fail2ban enabled
- [x] Certificate auto-renewal
- [x] Access logging enabled
- [x] Backup scripts created

## Performance Optimization

- [x] Gzip compression enabled
- [x] Static asset caching
- [x] HTTP/2 enabled
- [x] OCSP stapling configured
- [x] Optimized SSL session handling

## Compliance Features

- [x] GDPR-friendly (no tracking by default)
- [x] Accessibility headers
- [x] Modern security standards
- [x] PCI-friendly SSL configuration

## Next Steps

1. **Deploy Application**: Copy ProspectForge files to `/var/www/prospectforge/`
2. **Test Functionality**: Verify forms, API endpoints, and user flows
3. **Monitor Performance**: Set up uptime monitoring and alerting
4. **Backup Strategy**: Implement regular backups of application data
5. **SSL Rating**: Check SSL Labs rating for A+ score

## Support

For issues or questions:
1. Check the test results from `test-domain.sh`
2. Review error logs in `/var/log/nginx/`
3. Verify DNS configuration with `dig` commands
4. Test SSL with `openssl s_client`

## Maintenance Schedule

- **Daily**: Automated certificate renewal check
- **Weekly**: SSL certificate backup
- **Monthly**: Review access logs and security
- **Quarterly**: Update system packages and security audit