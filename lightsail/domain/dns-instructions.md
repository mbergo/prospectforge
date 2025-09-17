# DNS Configuration Instructions for pf.wfservices.dev

## Overview
Configure DNS records to point pf.wfservices.dev to your AWS Lightsail instance at IP: **3.233.166.164**

## Required DNS Records

### A Records (IPv4)
Create the following A records in your DNS provider (wfservices.dev zone):

```
Name: pf
Type: A
Value: 3.233.166.164
TTL: 300 (5 minutes) - for initial setup, increase to 3600 later

Name: www.pf
Type: A
Value: 3.233.166.164
TTL: 300 (5 minutes) - for initial setup, increase to 3600 later
```

### Alternative CNAME Setup (if preferred)
If you prefer to use CNAME for www subdomain:

```
Name: pf
Type: A
Value: 3.233.166.164
TTL: 300

Name: www.pf
Type: CNAME
Value: pf.wfservices.dev
TTL: 300
```

## DNS Provider-Specific Instructions

### Cloudflare
1. Log into Cloudflare dashboard
2. Select your `wfservices.dev` domain
3. Go to DNS → Records
4. Add A record:
   - **Name**: `pf`
   - **IPv4 address**: `3.233.166.164`
   - **Proxy status**: DNS only (gray cloud) - initially
   - **TTL**: Auto
5. Add A record for www:
   - **Name**: `www.pf`
   - **IPv4 address**: `3.233.166.164`
   - **Proxy status**: DNS only (gray cloud) - initially
   - **TTL**: Auto

**Important**: Start with "DNS only" mode. After SSL is working, you can enable Cloudflare proxy (orange cloud) for additional security and performance.

### AWS Route 53
1. Open Route 53 console
2. Go to Hosted zones → wfservices.dev
3. Create A record:
   - **Record name**: `pf`
   - **Record type**: A
   - **Value**: `3.233.166.164`
   - **TTL**: 300
4. Create A record for www:
   - **Record name**: `www.pf`
   - **Record type**: A
   - **Value**: `3.233.166.164`
   - **TTL**: 300

### GoDaddy
1. Log into GoDaddy account
2. Go to My Products → DNS
3. Select wfservices.dev domain
4. Add A record:
   - **Host**: `pf`
   - **Points to**: `3.233.166.164`
   - **TTL**: 1/2 hour
5. Add A record for www:
   - **Host**: `www.pf`
   - **Points to**: `3.233.166.164`
   - **TTL**: 1/2 hour

### Namecheap
1. Log into Namecheap account
2. Domain List → Manage for wfservices.dev
3. Advanced DNS tab
4. Add A record:
   - **Host**: `pf`
   - **Value**: `3.233.166.164`
   - **TTL**: 5 min
5. Add A record for www:
   - **Host**: `www.pf`
   - **Value**: `3.233.166.164`
   - **TTL**: 5 min

### Google Domains
1. Log into Google Domains
2. Select wfservices.dev domain
3. Go to DNS tab
4. Custom resource records section:
5. Add A record:
   - **Name**: `pf`
   - **Type**: A
   - **TTL**: 5 minutes
   - **Data**: `3.233.166.164`
6. Add A record for www:
   - **Name**: `www.pf`
   - **Type**: A
   - **TTL**: 5 minutes
   - **Data**: `3.233.166.164`

## Verification Commands

### Check DNS Propagation
```bash
# Check A record for main domain
dig pf.wfservices.dev A +short

# Check A record for www subdomain
dig www.pf.wfservices.dev A +short

# Check from multiple DNS servers
dig @8.8.8.8 pf.wfservices.dev A +short
dig @1.1.1.1 pf.wfservices.dev A +short
dig @208.67.222.222 pf.wfservices.dev A +short

# Check DNS propagation globally
nslookup pf.wfservices.dev
nslookup www.pf.wfservices.dev
```

### Online Tools
- **DNS Checker**: https://dnschecker.org/
- **What's My DNS**: https://whatsmydns.net/
- **DNS Propagation Checker**: https://www.dnswatch.info/

### Expected Results
Both commands should return: `3.233.166.164`

```bash
$ dig pf.wfservices.dev A +short
3.233.166.164

$ dig www.pf.wfservices.dev A +short
3.233.166.164
```

## Propagation Timeline

| Time | Status |
|------|--------|
| 0-5 minutes | Local DNS updates |
| 5-30 minutes | ISP DNS servers update |
| 30 minutes - 2 hours | Regional DNS propagation |
| 2-24 hours | Global DNS propagation |
| 24-48 hours | Complete worldwide propagation |

## Pre-SSL Test

Before running SSL setup, verify the domain resolves:

```bash
# Test HTTP connection (should work after DNS propagation)
curl -I http://pf.wfservices.dev

# Test if Nginx responds
curl -H "Host: pf.wfservices.dev" http://3.233.166.164
```

## Troubleshooting

### DNS Not Resolving
1. **Check TTL**: Wait for TTL expiration before expecting changes
2. **Verify Records**: Ensure A records are correctly configured
3. **DNS Cache**: Clear local DNS cache:
   ```bash
   # Linux
   sudo systemctl flush-dns

   # macOS
   sudo dscacheutil -flushcache

   # Windows
   ipconfig /flushdns
   ```

### Partial Propagation
- DNS propagation can take up to 48 hours globally
- Use online DNS checkers to monitor progress
- Test from different locations/networks

### Wrong IP Resolution
- Double-check A record values in DNS provider
- Ensure you're editing the correct domain zone
- Wait for TTL expiration after making changes

## Security Considerations

### Cloudflare Users
After SSL is working:
1. Enable Cloudflare proxy (orange cloud)
2. Set SSL/TLS mode to "Full (strict)"
3. Enable security features:
   - Always Use HTTPS
   - HSTS
   - Security headers

### TTL Recommendations
- **Initial Setup**: 300 seconds (5 minutes) for quick changes
- **Production**: 3600 seconds (1 hour) for stability
- **High Traffic**: 86400 seconds (24 hours) for performance

## Post-Setup Verification

After DNS propagation and SSL setup:

```bash
# Test HTTPS redirect
curl -I http://pf.wfservices.dev
# Should return 301 redirect to HTTPS

# Test SSL certificate
curl -I https://pf.wfservices.dev
# Should return 200 with valid SSL

# Test www redirect
curl -I https://www.pf.wfservices.dev
# Should redirect to non-www HTTPS version
```

## Next Steps

1. **Configure DNS records** using instructions above
2. **Wait for propagation** (5-30 minutes minimum)
3. **Verify resolution** using dig/nslookup commands
4. **Run SSL setup script** once DNS is working
5. **Test HTTPS functionality** and security headers

For additional support, check the AWS Lightsail networking documentation or contact your DNS provider's support team.