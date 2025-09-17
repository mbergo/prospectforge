#!/bin/bash
# ProspectForge Database Connection Information
# Display all database endpoints and connection details

set -euo pipefail

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Database details from AWS Lightsail
DB_HOST="ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="prospectforge"
DB_REGION="us-east-1"
DB_ZONE="us-east-1a"
DB_ENGINE="PostgreSQL 15.14"

echo -e "${BOLD}=== ProspectForge Database Configuration ===${NC}\n"

# Database Instance Information
echo -e "${GREEN}Database Instance:${NC}"
echo -e "  Host:              $DB_HOST"
echo -e "  Port:              $DB_PORT"
echo -e "  Database:          $DB_NAME"
echo -e "  Engine:            $DB_ENGINE"
echo -e "  Region:            $DB_REGION"
echo -e "  Availability Zone: $DB_ZONE"
echo ""

# Connection Strings
echo -e "${GREEN}Connection Strings:${NC}"
echo ""

echo -e "${BLUE}Application User (Read/Write):${NC}"
echo -e "  User: prospectforge_app"
echo -e "  Connection String:"
echo -e "    postgresql://prospectforge_app:PF_App_2024!Secure@$DB_HOST:$DB_PORT/$DB_NAME?sslmode=require"
echo ""

echo -e "${BLUE}Readonly User (Analytics):${NC}"
echo -e "  User: prospectforge_readonly"
echo -e "  Connection String:"
echo -e "    postgresql://prospectforge_readonly:PF_Read_2024!Analytics@$DB_HOST:$DB_PORT/$DB_NAME?sslmode=require"
echo ""

echo -e "${BLUE}Admin User (Database Administration):${NC}"
echo -e "  User: dbadmin"
echo -e "  Connection String:"
echo -e "    postgresql://dbadmin:ADMIN_PASSWORD_HERE@$DB_HOST:$DB_PORT/$DB_NAME?sslmode=require"
echo -e "  ${YELLOW}Note: Replace ADMIN_PASSWORD_HERE with actual admin password${NC}"
echo ""

# Node.js Configuration
echo -e "${GREEN}Node.js Integration:${NC}"
echo ""
echo -e "${BLUE}Database Module:${NC}"
echo -e "  const { database } = require('./lightsail/database/config/database');"
echo ""
echo -e "${BLUE}Environment Variables:${NC}"
echo -e "  DB_USER=prospectforge_app"
echo -e "  DB_PASSWORD=PF_App_2024!Secure"
echo -e "  DB_READONLY_USER=prospectforge_readonly"
echo -e "  DB_READONLY_PASSWORD=PF_Read_2024!Analytics"
echo -e "  DB_ADMIN_PASSWORD=ADMIN_PASSWORD_HERE"
echo ""

# Quick Commands
echo -e "${GREEN}Quick Commands:${NC}"
echo ""
echo -e "${BLUE}Test Connection:${NC}"
echo -e "  psql \"postgresql://prospectforge_app:PF_App_2024!Secure@$DB_HOST:$DB_PORT/$DB_NAME?sslmode=require\""
echo ""
echo -e "${BLUE}Run Migrations:${NC}"
echo -e "  cd /home/mbergo/github/website/lightsail/database"
echo -e "  node migrations/migrate.js migrate"
echo ""
echo -e "${BLUE}Create Backup:${NC}"
echo -e "  cd /home/mbergo/github/website/lightsail/database"
echo -e "  ./backups/backup.sh"
echo ""
echo -e "${BLUE}Health Check:${NC}"
echo -e "  node -e \"const { database } = require('./config/database'); database.healthCheck().then(console.log);\""
echo ""

# Security Reminder
echo -e "${RED}Security Reminders:${NC}"
echo -e "  • Change default passwords immediately"
echo -e "  • Use environment variables for credentials"
echo -e "  • Enable SSL/TLS for all connections"
echo -e "  • Regularly rotate passwords (90 days)"
echo -e "  • Monitor access logs"
echo -e "  • Configure backup retention policy"
echo ""

# Files Created
echo -e "${GREEN}Database Files Created:${NC}"
echo -e "  📁 /home/mbergo/github/website/lightsail/database/"
echo -e "  ├── init/"
echo -e "  │   ├── 01_create_database.sql      # Database and user setup"
echo -e "  │   ├── 02_create_tables.sql        # Table definitions"
echo -e "  │   ├── 03_create_indexes.sql       # Performance indexes"
echo -e "  │   └── 04_create_triggers.sql      # Audit and validation triggers"
echo -e "  ├── migrations/"
echo -e "  │   ├── 001_initial_schema.sql      # Initial migration"
echo -e "  │   └── migrate.js                  # Migration runner"
echo -e "  ├── seeds/"
echo -e "  │   └── 01_initial_data.sql         # Sample data and configuration"
echo -e "  ├── config/"
echo -e "  │   ├── database.js                 # Node.js database module"
echo -e "  │   └── database-env.example        # Environment template"
echo -e "  ├── backups/"
echo -e "  │   ├── backup.sh                   # Automated backup script"
echo -e "  │   ├── restore.sh                  # Database restore script"
echo -e "  │   └── setup-cron.sh               # Backup automation setup"
echo -e "  └── README.md                       # Complete documentation"
echo ""

echo -e "${BOLD}Next Steps:${NC}"
echo -e "1. Set admin password and update connection strings"
echo -e "2. Run database initialization scripts"
echo -e "3. Configure environment variables for your application"
echo -e "4. Test database connectivity"
echo -e "5. Setup automated backups"
echo ""