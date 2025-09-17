# ProspectForge Disaster Recovery Procedures

## Table of Contents
1. [Overview](#overview)
2. [Recovery Objectives](#recovery-objectives)
3. [Disaster Scenarios](#disaster-scenarios)
4. [Recovery Procedures](#recovery-procedures)
5. [Testing Procedures](#testing-procedures)
6. [Contact Information](#contact-information)

## Overview

This document outlines the disaster recovery (DR) procedures for ProspectForge's multi-cloud backup infrastructure. These procedures ensure business continuity in case of system failures, data loss, or catastrophic events.

## Recovery Objectives

### Recovery Time Objective (RTO)
- **Target**: 4 hours
- **Maximum Acceptable**: 8 hours
- **Critical Services Priority**:
  1. Database (User data)
  2. Application services
  3. Static content
  4. Monitoring/logging

### Recovery Point Objective (RPO)
- **Target**: 1 hour
- **Maximum Acceptable**: 4 hours
- **Backup Frequency**:
  - Database: Every 4 hours
  - Files: Daily
  - Configuration: On change + daily

## Disaster Scenarios

### Scenario 1: Primary Server Failure

**Impact**: Complete loss of primary Lightsail instance

**Recovery Steps**:
1. Activate failover procedures
2. Deploy from latest Azure/GCP backup
3. Update DNS records
4. Verify application functionality

### Scenario 2: Database Corruption

**Impact**: Data integrity issues in production database

**Recovery Steps**:
1. Stop application services
2. Restore database from last known good backup
3. Replay transaction logs if available
4. Validate data integrity
5. Resume services

### Scenario 3: Regional Outage

**Impact**: Complete AWS region unavailability

**Recovery Steps**:
1. Activate cross-cloud failover
2. Deploy to Azure or GCP
3. Restore from multi-cloud backups
4. Update global DNS

### Scenario 4: Security Breach

**Impact**: Compromised systems or data

**Recovery Steps**:
1. Isolate affected systems
2. Assess breach scope
3. Restore from pre-breach backup
4. Apply security patches
5. Reset all credentials
6. Conduct forensic analysis

## Recovery Procedures

### 1. Initial Assessment

```bash
#!/bin/bash
# Run assessment script
/home/mbergo/github/website/lightsail/backup/procedures/assess-disaster.sh

# Check backup availability
azure_status=$(./scripts/azure-backup.sh --check)
gcp_status=$(./scripts/gcp-backup.sh --check)

# Determine recovery path
if [[ "$azure_status" == "available" ]]; then
    recovery_source="azure"
elif [[ "$gcp_status" == "available" ]]; then
    recovery_source="gcp"
else
    echo "CRITICAL: No backup sources available!"
    exit 1
fi
```

### 2. Database Recovery

#### From Azure Backup

```bash
# Download latest database backup from Azure
az storage blob download \
    --account-name prospectforgebackups \
    --container-name prospectforge-backups-database \
    --name "$(az storage blob list \
        --account-name prospectforgebackups \
        --container-name prospectforge-backups-database \
        --query "sort_by([?starts_with(name, '$(hostname)/')], &properties.lastModified)[-1].name" \
        -o tsv)" \
    --file /tmp/database-restore.sql.gz.enc

# Decrypt backup
openssl enc -aes-256-cbc -d \
    -in /tmp/database-restore.sql.gz.enc \
    -out /tmp/database-restore.sql.gz \
    -pass file:/home/mbergo/github/website/lightsail/backup/configs/encryption.key

# Decompress
gunzip /tmp/database-restore.sql.gz

# Restore PostgreSQL
sudo -u postgres psql -c "DROP DATABASE IF EXISTS prospectforge_temp;"
sudo -u postgres psql -c "CREATE DATABASE prospectforge_temp;"
sudo -u postgres psql prospectforge_temp < /tmp/database-restore.sql

# Verify restoration
sudo -u postgres psql prospectforge_temp -c "SELECT COUNT(*) FROM student_applications;"
sudo -u postgres psql prospectforge_temp -c "SELECT COUNT(*) FROM mentor_applications;"

# If verification passes, swap databases
sudo -u postgres psql -c "ALTER DATABASE prospectforge RENAME TO prospectforge_old;"
sudo -u postgres psql -c "ALTER DATABASE prospectforge_temp RENAME TO prospectforge;"
```

#### From GCP Backup

```bash
# Download latest database backup from GCP
latest_backup=$(gsutil ls -l "gs://prospectforge-backups-database/$(hostname)/**" | \
    grep -v "^TOTAL" | sort -k2 -r | head -1 | awk '{print $3}')

gsutil cp "$latest_backup" /tmp/database-restore.sql.gz.enc

# Decrypt and restore (same as Azure process)
openssl enc -aes-256-cbc -d \
    -in /tmp/database-restore.sql.gz.enc \
    -out /tmp/database-restore.sql.gz \
    -pass file:/home/mbergo/github/website/lightsail/backup/configs/encryption.key

gunzip /tmp/database-restore.sql.gz

# Restore to database
sudo -u postgres psql prospectforge < /tmp/database-restore.sql
```

### 3. Application Recovery

```bash
#!/bin/bash
# Application recovery script

# Stop services
sudo systemctl stop nginx
sudo systemctl stop prospectforge-api

# Restore application files from backup
if [[ "$recovery_source" == "azure" ]]; then
    # Download from Azure
    az storage blob download \
        --account-name prospectforgebackups \
        --container-name prospectforge-backups-files \
        --name "$(az storage blob list \
            --account-name prospectforgebackups \
            --container-name prospectforge-backups-files \
            --query "sort_by([?starts_with(name, '$(hostname)/')], &properties.lastModified)[-1].name" \
            -o tsv)" \
        --file /tmp/files-restore.tar.gz.enc
else
    # Download from GCP
    latest_files=$(gsutil ls -l "gs://prospectforge-backups-files/$(hostname)/**" | \
        grep -v "^TOTAL" | sort -k2 -r | head -1 | awk '{print $3}')
    gsutil cp "$latest_files" /tmp/files-restore.tar.gz.enc
fi

# Decrypt
openssl enc -aes-256-cbc -d \
    -in /tmp/files-restore.tar.gz.enc \
    -out /tmp/files-restore.tar.gz \
    -pass file:/home/mbergo/github/website/lightsail/backup/configs/encryption.key

# Extract files
cd /
sudo tar xzf /tmp/files-restore.tar.gz

# Restore permissions
sudo chown -R www-data:www-data /var/www/prospectforge
sudo chmod -R 755 /var/www/prospectforge

# Start services
sudo systemctl start prospectforge-api
sudo systemctl start nginx

# Verify services
curl -f http://localhost/health || exit 1
```

### 4. Configuration Recovery

```bash
#!/bin/bash
# Configuration recovery

# Restore Nginx configuration
sudo cp /backup/nginx/* /etc/nginx/sites-available/
sudo nginx -t && sudo systemctl reload nginx

# Restore SSL certificates (if not using Let's Encrypt auto-renewal)
sudo cp -r /backup/letsencrypt/* /etc/letsencrypt/

# Restore system services
sudo cp /backup/systemd/* /etc/systemd/system/
sudo systemctl daemon-reload

# Restore cron jobs
sudo cp /backup/cron/* /etc/cron.d/
sudo systemctl restart cron
```

### 5. DNS Failover

```bash
#!/bin/bash
# DNS failover to backup infrastructure

# Get new server IP
NEW_IP=$(curl -s http://checkip.amazonaws.com)

# Update Cloudflare DNS (example)
curl -X PUT "https://api.cloudflare.com/client/v4/zones/${ZONE_ID}/dns_records/${RECORD_ID}" \
    -H "Authorization: Bearer ${CF_API_TOKEN}" \
    -H "Content-Type: application/json" \
    --data "{
        \"type\":\"A\",
        \"name\":\"prospectforge.com\",
        \"content\":\"${NEW_IP}\",
        \"ttl\":120,
        \"proxied\":true
    }"

# Verify DNS propagation
dig prospectforge.com @8.8.8.8
```

## Testing Procedures

### Monthly DR Test

```bash
#!/bin/bash
# Monthly DR test script
/home/mbergo/github/website/lightsail/backup/tests/dr-test.sh

# Test components:
# 1. Backup integrity verification
# 2. Restore to test environment
# 3. Application functionality tests
# 4. Performance benchmarks
# 5. Rollback procedures

# Generate test report
./generate-dr-report.sh > /var/log/dr-test-$(date +%Y%m).log
```

### Quarterly Full Failover Test

1. **Schedule maintenance window** (4 hours)
2. **Notify stakeholders**
3. **Execute full failover to Azure/GCP**
4. **Run comprehensive tests**
5. **Document findings**
6. **Fail back to primary**
7. **Post-mortem review**

## Recovery Validation

### Database Validation

```sql
-- Check data integrity
SELECT COUNT(*) as student_count FROM student_applications;
SELECT COUNT(*) as mentor_count FROM mentor_applications;
SELECT MAX(created_at) as last_entry FROM student_applications;

-- Verify relationships
SELECT COUNT(*) FROM student_applications sa
JOIN mentor_applications ma ON sa.matched_mentor_id = ma.id;

-- Check for corruption
ANALYZE;
REINDEX DATABASE prospectforge;
```

### Application Validation

```bash
#!/bin/bash
# Application validation tests

# Health checks
curl -f http://localhost/health
curl -f http://localhost/api/status

# Functional tests
npm test
pytest tests/

# Performance tests
ab -n 1000 -c 10 http://localhost/

# Security scan
nikto -h http://localhost
```

## Contact Information

### Emergency Contacts

| Role | Name | Phone | Email |
|------|------|-------|-------|
| DevOps Lead | John Smith | +1-555-0100 | devops@prospectforge.com |
| Database Admin | Jane Doe | +1-555-0101 | dba@prospectforge.com |
| Security Team | Security | +1-555-0102 | security@prospectforge.com |
| Cloud Architect | Bob Johnson | +1-555-0103 | cloud@prospectforge.com |

### Vendor Support

- **AWS Support**: 1-800-xxx-xxxx (Premium Support)
- **Azure Support**: 1-800-xxx-xxxx (Professional Direct)
- **GCP Support**: 1-800-xxx-xxxx (Production Support)
- **Cloudflare**: 1-800-xxx-xxxx (Enterprise)

## Recovery Checklist

### Pre-Recovery
- [ ] Assess disaster scope
- [ ] Notify incident response team
- [ ] Document timeline
- [ ] Identify recovery source (Azure/GCP)
- [ ] Prepare recovery environment

### During Recovery
- [ ] Stop affected services
- [ ] Restore database
- [ ] Restore application files
- [ ] Restore configuration
- [ ] Update DNS if needed
- [ ] Verify SSL certificates
- [ ] Test application functionality

### Post-Recovery
- [ ] Comprehensive testing
- [ ] Monitor for 24 hours
- [ ] Document lessons learned
- [ ] Update procedures
- [ ] Schedule post-mortem
- [ ] Communicate with stakeholders

## Automation Scripts

All recovery procedures can be executed automatically:

```bash
# Full automated recovery
/home/mbergo/github/website/lightsail/backup/procedures/auto-recover.sh \
    --source [azure|gcp] \
    --type [full|database|files|config] \
    --verify true \
    --notify ops@prospectforge.com
```

## Document Revision History

- v1.0.0 - Initial disaster recovery procedures
- Last Updated: $(date)
- Next Review: Quarterly