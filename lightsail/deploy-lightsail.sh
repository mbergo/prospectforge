#!/bin/bash
set -e

# AWS Lightsail Deployment Script for ProspectForge
# Deploy to Ubuntu 22.04 with PostgreSQL

echo "🚀 Starting AWS Lightsail Deployment for ProspectForge"

# Configuration
INSTANCE_NAME="prospectforge-web"
DB_NAME="prospectforge-db"
REGION="us-east-1"
BLUEPRINT_ID="ubuntu_22_04"
BUNDLE_ID="nano_3_0"  # 512 MB RAM, 1 vCPU, 20 GB SSD
DB_BUNDLE_ID="micro_2_0"
KEY_PAIR_NAME="prospectforge-key"
ZONE="us-east-1a"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}Step 1: Creating SSH Key Pair${NC}"
KEY_RESULT=$(aws lightsail create-key-pair \
    --key-pair-name $KEY_PAIR_NAME \
    --region $REGION \
    --output json 2>/dev/null) || echo "Using existing key pair"

# Extract and save private key if created
if [ ! -z "$KEY_RESULT" ]; then
    echo "$KEY_RESULT" | jq -r '.privateKeyBase64' | base64 -d > prospectforge.pem
    chmod 600 prospectforge.pem
    echo -e "${GREEN}✓ SSH key saved to prospectforge.pem${NC}"
fi

echo -e "${GREEN}Step 2: Creating Lightsail Instance${NC}"
INSTANCE_RESULT=$(aws lightsail create-instances \
    --instance-names $INSTANCE_NAME \
    --availability-zone $ZONE \
    --blueprint-id $BLUEPRINT_ID \
    --bundle-id $BUNDLE_ID \
    --key-pair-name $KEY_PAIR_NAME \
    --user-data file://user-data.sh \
    --tags "key=project,value=prospectforge" \
    --region $REGION \
    --output json)

echo $INSTANCE_RESULT | jq '.'
INSTANCE_ID=$(echo $INSTANCE_RESULT | jq -r '.operations[0].resourceName')

echo -e "${GREEN}Step 3: Creating PostgreSQL Database${NC}"
DB_RESULT=$(aws lightsail create-relational-database \
    --relational-database-name $DB_NAME \
    --relational-database-blueprint-id "postgres_15" \
    --relational-database-bundle-id $DB_BUNDLE_ID \
    --master-database-name "prospectforge" \
    --master-username "dbadmin" \
    --availability-zone $ZONE \
    --publicly-accessible \
    --tags "key=project,value=prospectforge" \
    --region $REGION \
    --output json)

echo $DB_RESULT | jq '.'

echo -e "${GREEN}Step 4: Opening ports for web traffic${NC}"
aws lightsail open-instance-public-ports \
    --instance-name $INSTANCE_NAME \
    --port-info "fromPort=80,toPort=80,protocol=tcp" \
    --region $REGION

aws lightsail open-instance-public-ports \
    --instance-name $INSTANCE_NAME \
    --port-info "fromPort=443,toPort=443,protocol=tcp" \
    --region $REGION

aws lightsail open-instance-public-ports \
    --instance-name $INSTANCE_NAME \
    --port-info "fromPort=3000,toPort=3000,protocol=tcp" \
    --region $REGION

echo -e "${GREEN}Step 5: Waiting for instance to be running${NC}"
while true; do
    STATE=$(aws lightsail get-instance-state \
        --instance-name $INSTANCE_NAME \
        --region $REGION \
        --query 'state.name' \
        --output text)

    if [ "$STATE" == "running" ]; then
        echo -e "${GREEN}✓ Instance is running!${NC}"
        break
    fi
    echo "Current state: $STATE - waiting..."
    sleep 10
done

echo -e "${GREEN}Step 6: Getting instance IP${NC}"
INSTANCE_IP=$(aws lightsail get-instance \
    --instance-name $INSTANCE_NAME \
    --region $REGION \
    --query 'instance.publicIpAddress' \
    --output text)

echo -e "${YELLOW}Instance IP: $INSTANCE_IP${NC}"

echo -e "${GREEN}Step 7: Waiting for database to be available${NC}"
while true; do
    DB_STATE=$(aws lightsail get-relational-database \
        --relational-database-name $DB_NAME \
        --region $REGION \
        --query 'relationalDatabase.state' \
        --output text 2>/dev/null || echo "creating")

    if [ "$DB_STATE" == "available" ]; then
        echo -e "${GREEN}✓ Database is available!${NC}"
        break
    fi
    echo "Database state: $DB_STATE - waiting..."
    sleep 30
done

echo -e "${GREEN}Step 8: Getting database endpoint${NC}"
DB_ENDPOINT=$(aws lightsail get-relational-database \
    --relational-database-name $DB_NAME \
    --region $REGION \
    --query 'relationalDatabase.endpoint.address' \
    --output text)

DB_PORT=$(aws lightsail get-relational-database \
    --relational-database-name $DB_NAME \
    --region $REGION \
    --query 'relationalDatabase.endpoint.port' \
    --output text)

echo -e "${YELLOW}Database Endpoint: $DB_ENDPOINT:$DB_PORT${NC}"

echo -e "${GREEN}Step 9: Creating static IP${NC}"
aws lightsail allocate-static-ip \
    --static-ip-name "prospectforge-ip" \
    --region $REGION

aws lightsail attach-static-ip \
    --static-ip-name "prospectforge-ip" \
    --instance-name $INSTANCE_NAME \
    --region $REGION

STATIC_IP=$(aws lightsail get-static-ip \
    --static-ip-name "prospectforge-ip" \
    --region $REGION \
    --query 'staticIp.ipAddress' \
    --output text)

echo -e "${YELLOW}Static IP: $STATIC_IP${NC}"

# Save configuration for later use
cat > deployment-config.json <<EOF
{
  "instance_name": "$INSTANCE_NAME",
  "instance_ip": "$STATIC_IP",
  "database_name": "$DB_NAME",
  "database_endpoint": "$DB_ENDPOINT",
  "database_port": "$DB_PORT",
  "region": "$REGION",
  "deployed_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF

echo -e "${GREEN}✅ Deployment Complete!${NC}"
echo -e "${YELLOW}Access your application at: http://$STATIC_IP${NC}"
echo -e "${YELLOW}SSH: ssh -i lightsail/prospectforge.pem ubuntu@$STATIC_IP${NC}"
echo ""
echo "Next steps:"
echo "1. Wait 2-3 minutes for user-data script to complete"
echo "2. Access the application at http://$STATIC_IP"
echo "3. Configure domain name if desired"