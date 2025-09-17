# ProspectForge Multi-Cloud Backup System

## Overview

This comprehensive backup solution provides automated, encrypted, and redundant backups to both Microsoft Azure and Google Cloud Platform. The system ensures business continuity with a Recovery Time Objective (RTO) of 4 hours and Recovery Point Objective (RPO) of 1 hour.

## Features

- **Multi-Cloud Redundancy**: Automatic backup to Azure Blob Storage and Google Cloud Storage
- **Encryption**: AES-256 encryption for all backups
- **Compression**: Automatic compression with gzip/pigz for efficient storage
- **Automated Scheduling**: Cron and systemd timers for regular backups
- **Disaster Recovery**: Comprehensive DR procedures and automated recovery scripts
- **Testing**: Automated restore testing and DR drills
- **Monitoring**: Health checks and alerting via email/Slack
- **Retention Management**: Automatic cleanup based on retention policies

## Directory Structure

```
backup/
├── backup-strategy.sh          # Main backup orchestration script
├── configs/
│   ├── backup.env              # Configuration file
│   └── encryption.key          # Encryption key (auto-generated)
├── scripts/
│   ├── azure-backup.sh         # Azure-specific backup operations
│   ├── gcp-backup.sh          # GCP-specific backup operations
│   ├── database-backup.sh      # Database-only backup script
│   ├── cleanup-old-backups.sh  # Retention management
│   └── setup-backup-automation.sh # Automation setup wizard
├── procedures/
│   └── disaster-recovery.md    # DR procedures documentation
├── tests/
│   └── restore-test.sh         # Automated restore testing
└── README.md                   # This file
```

## Quick Start

### 1. Initial Setup

Run the automation setup script to configure everything:

```bash
sudo ./scripts/setup-backup-automation.sh
```

This will:
- Install required tools (Azure CLI, gcloud, azcopy)
- Create backup user and permissions
- Configure cloud credentials
- Set up automated schedules
- Enable monitoring

### 2. Configure Cloud Credentials

#### Azure Setup
```bash
# Using Service Principal (recommended)
az login --service-principal \
  --username <client-id> \
  --password <client-secret> \
  --tenant <tenant-id>

# Or using Azure CLI interactive
az login
```

#### GCP Setup
```bash
# Using Service Account (recommended)
gcloud auth activate-service-account --key-file=path/to/key.json

# Or using interactive login
gcloud auth login
gcloud config set project YOUR_PROJECT_ID
```

### 3. Run First Backup

Test the system with a manual backup:

```bash
sudo -u prospectforge-backup ./backup-strategy.sh
```

## Backup Schedule

| Type | Schedule | Time | Command |
|------|----------|------|---------|
| Database | Every 4 hours | 00:00, 04:00, 08:00, 12:00, 16:00, 20:00 | `database-backup.sh` |
| Full Backup | Weekly | Sunday 2:00 AM | `backup-strategy.sh --type full` |
| Incremental | Daily | Mon-Sat 2:00 AM | `backup-strategy.sh --type incremental` |
| Azure Sync | Every 6 hours | 00:00, 06:00, 12:00, 18:00 | `azure-backup.sh` |
| GCP Sync | Every 6 hours | 03:00, 09:00, 15:00, 21:00 | `gcp-backup.sh` |
| Cleanup | Daily | 4:00 AM | `cleanup-old-backups.sh` |
| Restore Test | Weekly | Saturday 3:00 AM | `restore-test.sh` |
| DR Test | Monthly | 1st of month 3:00 AM | `dr-test.sh` |

## Management Commands

### Manual Backup Operations

```bash
# Full backup to both clouds
sudo -u prospectforge-backup ./backup-strategy.sh --type full

# Database only
sudo -u prospectforge-backup ./scripts/database-backup.sh

# Azure only
sudo -u prospectforge-backup ./scripts/azure-backup.sh

# GCP only
sudo -u prospectforge-backup ./scripts/gcp-backup.sh
```

### Testing and Validation

```bash
# Test restoration process
sudo -u prospectforge-backup ./tests/restore-test.sh

# Health check
sudo -u prospectforge-backup ./scripts/health-check.sh

# Verify backup integrity
sudo -u prospectforge-backup ./backup-strategy.sh --verify
```

### Monitoring

```bash
# Check backup status
sudo systemctl status prospectforge-backup.timer

# View recent backup logs
sudo journalctl -u prospectforge-backup.service -n 50

# Monitor real-time logs
tail -f /var/log/prospectforge-backup/*.log

# Check cron jobs
sudo crontab -u prospectforge-backup -l
```

### Disaster Recovery

```bash
# Automated recovery from Azure
sudo ./procedures/auto-recover.sh --source azure --type full

# Automated recovery from GCP
sudo ./procedures/auto-recover.sh --source gcp --type full

# Manual database restoration
sudo ./procedures/restore-database.sh --source azure --backup latest
```

## Configuration

Edit `configs/backup.env` to customize:

- **Retention**: `BACKUP_RETENTION_DAYS=30`
- **Encryption**: `BACKUP_ENCRYPTION=true`
- **Compression**: `BACKUP_COMPRESSION=true`
- **Notifications**: `NOTIFICATION_EMAIL=ops@prospectforge.com`
- **Cloud Settings**: Azure and GCP bucket names, regions, storage classes

## Storage Locations

### Local
- Primary: `/var/backups/prospectforge/`
- Database: `/var/backups/prospectforge/database/`
- Files: `/var/backups/prospectforge/files/`
- Config: `/var/backups/prospectforge/config/`

### Azure
- Container Prefix: `prospectforge-backups-{type}`
- Structure: `{hostname}/{year}/{month}/{day}/{backup-file}`
- Redundancy: Geo-redundant storage (GRS)

### GCP
- Bucket Prefix: `prospectforge-backups-{type}`
- Structure: `{hostname}/{year}/{month}/{day}/{backup-file}`
- Storage Class: NEARLINE for cost optimization

## Security

- **Encryption**: All backups are encrypted with AES-256-CBC
- **Key Management**: Encryption keys stored in `/home/mbergo/github/website/lightsail/backup/configs/encryption.key`
- **Access Control**: Dedicated backup user with minimal privileges
- **Cloud Security**: Service principals/accounts with least privilege

## Troubleshooting

### Common Issues

1. **Azure Authentication Failed**
   ```bash
   az login --service-principal --username <id> --password <secret> --tenant <tenant>
   ```

2. **GCP Authentication Failed**
   ```bash
   export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account.json"
   gcloud auth activate-service-account --key-file="${GOOGLE_APPLICATION_CREDENTIALS}"
   ```

3. **Insufficient Disk Space**
   ```bash
   # Check disk usage
   df -h /var/backups

   # Clean old backups
   sudo -u prospectforge-backup ./scripts/cleanup-old-backups.sh
   ```

4. **Backup Failed**
   ```bash
   # Check logs
   tail -100 /var/log/prospectforge-backup/backup-*.log

   # Run health check
   sudo -u prospectforge-backup ./scripts/health-check.sh
   ```

## Performance Optimization

- **Parallel Compression**: Uses pigz for multi-core compression
- **Parallel Uploads**: Concurrent uploads to cloud providers
- **Incremental Backups**: Daily incremental, weekly full
- **Bandwidth Limiting**: Configure `BANDWIDTH_LIMIT` in backup.env

## Monitoring and Alerts

### Email Notifications
Configure `NOTIFICATION_EMAIL` in `configs/backup.env`

### Slack Integration
Set `SLACK_WEBHOOK` in `configs/backup.env`

### Metrics
- Backup size trends
- Duration tracking
- Success/failure rates
- Cloud sync status

## Compliance

- **GDPR**: Encrypted backups with defined retention
- **Data Residency**: Configure regions in backup.env
- **Audit Trail**: All operations logged with timestamps
- **Access Control**: Role-based access via cloud IAM

## Support

For issues or questions:
1. Check logs: `/var/log/prospectforge-backup/`
2. Run health check: `./scripts/health-check.sh`
3. Review DR procedures: `procedures/disaster-recovery.md`
4. Contact: ops@prospectforge.com

## License

Copyright (c) 2024 ProspectForge. All rights reserved.