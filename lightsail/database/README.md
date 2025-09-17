# ProspectForge Database Configuration

Complete PostgreSQL database setup for the ProspectForge mentorship platform running on AWS Lightsail.

## Database Information

- **Host**: `ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com`
- **Port**: `5432`
- **Database**: `prospectforge`
- **Engine**: PostgreSQL 15.14
- **Region**: us-east-1
- **Availability Zone**: us-east-1a

## Quick Start

### 1. Database Initialization

```bash
# Navigate to database directory
cd /home/mbergo/github/website/lightsail/database

# Run database initialization (as database admin)
psql -h ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com \
     -p 5432 -U dbadmin -d prospectforge \
     -f init/01_create_database.sql

# Create tables, indexes, and triggers
psql -h ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com \
     -p 5432 -U dbadmin -d prospectforge \
     -f init/02_create_tables.sql

psql -h ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com \
     -p 5432 -U dbadmin -d prospectforge \
     -f init/03_create_indexes.sql

psql -h ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com \
     -p 5432 -U dbadmin -d prospectforge \
     -f init/04_create_triggers.sql

# Insert initial data
psql -h ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com \
     -p 5432 -U prospectforge_app -d prospectforge \
     -f seeds/01_initial_data.sql
```

### 2. Node.js Application Setup

```bash
# Install required packages
npm install pg

# Copy environment template
cp config/database-env.example .env

# Edit environment variables
nano .env

# Test database connection
node -e "
const { database } = require('./config/database');
database.healthCheck().then(console.log);
"
```

### 3. Migration Management

```bash
# Run all pending migrations
node migrations/migrate.js migrate

# Check migration status
node migrations/migrate.js status

# Rollback to specific version
node migrations/migrate.js rollback 001_initial_schema
```

## Connection Strings

### Application Connection (Read/Write)
```
postgresql://prospectforge_app:PF_App_2024!Secure@ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com:5432/prospectforge?sslmode=require
```

### Readonly Connection (Analytics)
```
postgresql://prospectforge_readonly:PF_Read_2024!Analytics@ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com:5432/prospectforge?sslmode=require
```

### Admin Connection
```
postgresql://dbadmin:ADMIN_PASSWORD_HERE@ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com:5432/prospectforge?sslmode=require
```

## Database Schema

### Core Tables

| Table | Purpose | Key Features |
|-------|---------|--------------|
| `student_applications` | Student waitlist applications | Full-text search, status tracking |
| `mentor_applications` | Mentor waitlist applications | Expertise arrays, LinkedIn validation |
| `admin_users` | Admin dashboard users | Password hashing, role-based access |
| `problem_submissions` | Problem category tracking | Analytics, session tracking |
| `mentorship_matches` | Future mentor-student pairs | Match scoring, status workflow |
| `application_status_history` | Status change audit trail | Automated tracking via triggers |
| `system_config` | Application configuration | Key-value store for settings |
| `audit_log` | Complete change tracking | JSONB storage, trigger-driven |

### User Roles

- **dbadmin**: Database administrator (full access)
- **prospectforge_app**: Application user (read/write on application tables)
- **prospectforge_readonly**: Analytics user (read-only access)

## Backup and Recovery

### Automated Backups

```bash
# Setup automated daily backups
sudo ./backups/setup-cron.sh

# Manual backup
./backups/backup.sh

# Test backup system
./backups/backup.sh test
```

### Restore Operations

```bash
# List available backups
./backups/restore.sh list

# Interactive restore
./backups/restore.sh restore

# Point-in-time restore
./backups/restore.sh pitr 20240917_120000

# Dry run (test without changes)
./backups/restore.sh dry-run backup_file.sql.gz
```

### Backup Configuration

- **Storage**: AWS S3 bucket `prospectforge-backups`
- **Retention**: 90 days (configurable)
- **Schedule**: Daily at 2:00 AM (recommended)
- **Compression**: gzip compression for space efficiency
- **Verification**: Automatic integrity checks

## Application Integration

### Basic Usage

```javascript
const { database } = require('./lightsail/database/config/database');

// Simple query
const result = await database.query(
    'SELECT * FROM student_applications WHERE status = $1',
    ['pending']
);

// Transaction
await database.transaction(async (client) => {
    await client.query('UPDATE student_applications SET status = $1 WHERE id = $2', ['approved', id]);
    await client.query('INSERT INTO application_status_history (...) VALUES (...)', [...]);
});

// Readonly query (for analytics)
const analytics = await database.queryReadonly(
    'SELECT category, COUNT(*) FROM problem_submissions GROUP BY category'
);
```

### Health Check Endpoint

```javascript
app.get('/health/database', async (req, res) => {
    const health = await database.healthCheck();
    res.json(health);
});
```

## Security Considerations

### Database Security
- **SSL/TLS**: Enforced for all connections
- **Network**: AWS security groups restrict access
- **Authentication**: Strong passwords with rotation policy
- **Audit Trail**: Complete change tracking via triggers
- **Least Privilege**: Role-based access control

### Application Security
- **Input Validation**: Triggers validate email formats and URLs
- **SQL Injection**: Parameterized queries only
- **Connection Pooling**: Prevents connection exhaustion
- **Error Handling**: No sensitive data in error messages

### Password Policy
- Minimum 12 characters
- Mixed case, numbers, special characters
- No dictionary words
- Regular rotation (90 days recommended)

## Monitoring and Maintenance

### Performance Monitoring
- **Query Analysis**: pg_stat_statements extension enabled
- **Connection Monitoring**: Pool status via health check
- **Index Usage**: Monitor via pg_stat_user_indexes
- **Slow Queries**: LOG_STATEMENT = 'all' for troubleshooting

### Maintenance Tasks
- **VACUUM**: Automated via autovacuum
- **ANALYZE**: Automated statistics updates
- **Index Maintenance**: Monitor and rebuild as needed
- **Log Rotation**: Configured via logrotate

## Troubleshooting

### Common Issues

1. **Connection Timeout**
   - Check security groups
   - Verify SSL configuration
   - Test network connectivity

2. **Permission Denied**
   - Verify user credentials
   - Check role permissions
   - Review grants on tables

3. **Migration Failures**
   - Check migration table exists
   - Verify SQL syntax
   - Review error logs

4. **Backup Failures**
   - Verify AWS credentials
   - Check S3 bucket permissions
   - Test database connectivity

### Debug Commands

```bash
# Test database connection
psql "postgresql://prospectforge_app:PASSWORD@HOST:5432/prospectforge?sslmode=require"

# Check table permissions
psql -c "\dp" database_name

# View current connections
psql -c "SELECT * FROM pg_stat_activity;"

# Check migration status
node migrations/migrate.js status
```

## Environment Variables

Required environment variables for production:

```bash
# Database
DB_USER=prospectforge_app
DB_PASSWORD=your_secure_password
DB_READONLY_USER=prospectforge_readonly
DB_READONLY_PASSWORD=your_readonly_password
DB_ADMIN_PASSWORD=your_admin_password

# AWS
AWS_REGION=us-east-1
BACKUP_S3_BUCKET=prospectforge-backups

# Application
NODE_ENV=production
```

## Support

For database-related issues:

1. Check application logs: `/var/log/prospectforge-*.log`
2. Review database logs via AWS Lightsail console
3. Monitor backup logs: `/var/log/prospectforge-backup.log`
4. Use health check endpoints for diagnostics

## Change Log

- **2024-09-17**: Initial database setup and configuration
- Tables created with full audit trail
- Automated backup system implemented
- Migration framework established