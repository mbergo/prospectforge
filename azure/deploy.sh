#!/bin/bash

# ProspectForge Azure Deployment Script
# This script deploys the ProspectForge website to Azure using the most cost-effective options
# Total estimated cost: <$1/month for demo usage

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}═══════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}     ProspectForge Azure Deployment - FOR GLORY!           ${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════${NC}"

# Configuration Variables
RESOURCE_GROUP="rg-prospectforge-demo"
LOCATION="eastus"  # Best for free tier availability
UNIQUE_SUFFIX=$(date +%s | tail -c 6)  # Last 6 digits of timestamp for uniqueness
STORAGE_ACCOUNT="stprospectforge${UNIQUE_SUFFIX}"
FUNCTION_APP="func-prospectforge-api-${UNIQUE_SUFFIX}"
COSMOS_ACCOUNT="cosmos-prospectforge-${UNIQUE_SUFFIX}"
COSMOS_DB="ProspectForgeDB"

echo -e "\n${YELLOW}📋 Deployment Configuration:${NC}"
echo "  Resource Group: $RESOURCE_GROUP"
echo "  Location: $LOCATION"
echo "  Storage Account: $STORAGE_ACCOUNT"
echo "  Function App: $FUNCTION_APP"
echo "  Cosmos Account: $COSMOS_ACCOUNT"

# Check if Azure CLI is installed
if ! command -v az &> /dev/null; then
    echo -e "${RED}❌ Azure CLI is not installed. Please install it first.${NC}"
    echo "Visit: https://docs.microsoft.com/en-us/cli/azure/install-azure-cli"
    exit 1
fi

# Check if logged in to Azure
echo -e "\n${YELLOW}🔐 Checking Azure login status...${NC}"
if ! az account show &> /dev/null; then
    echo -e "${YELLOW}Please login to Azure:${NC}"
    az login
fi

# Display current subscription
SUBSCRIPTION=$(az account show --query name -o tsv)
echo -e "${GREEN}✓ Using subscription: $SUBSCRIPTION${NC}"

# Ask for confirmation
read -p "Do you want to proceed with deployment? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Deployment cancelled.${NC}"
    exit 1
fi

# Step 1: Create Resource Group
echo -e "\n${YELLOW}1️⃣ Creating Resource Group...${NC}"
az group create \
  --name $RESOURCE_GROUP \
  --location $LOCATION \
  --output none
echo -e "${GREEN}✓ Resource Group created${NC}"

# Step 2: Create Storage Account with Static Website
echo -e "\n${YELLOW}2️⃣ Creating Storage Account for static website hosting...${NC}"
az storage account create \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION \
  --sku Standard_LRS \
  --kind StorageV2 \
  --https-only true \
  --min-tls-version TLS1_2 \
  --output none
echo -e "${GREEN}✓ Storage Account created${NC}"

# Enable static website hosting
echo -e "${YELLOW}   Enabling static website hosting...${NC}"
az storage blob service-properties update \
  --account-name $STORAGE_ACCOUNT \
  --static-website \
  --404-document "404.html" \
  --index-document "index.html" \
  --output none
echo -e "${GREEN}✓ Static website hosting enabled${NC}"

# Step 3: Create Cosmos DB (Serverless for cost optimization)
echo -e "\n${YELLOW}3️⃣ Creating Cosmos DB Account (Serverless)...${NC}"
az cosmosdb create \
  --name $COSMOS_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --locations regionName=$LOCATION \
  --capabilities EnableServerless \
  --default-consistency-level Session \
  --backup-policy-type Continuous \
  --output none
echo -e "${GREEN}✓ Cosmos DB Account created${NC}"

# Create Database
echo -e "${YELLOW}   Creating database...${NC}"
az cosmosdb sql database create \
  --account-name $COSMOS_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --name $COSMOS_DB \
  --output none
echo -e "${GREEN}✓ Database created${NC}"

# Create Containers
echo -e "${YELLOW}   Creating student_applications container...${NC}"
az cosmosdb sql container create \
  --account-name $COSMOS_ACCOUNT \
  --database-name $COSMOS_DB \
  --resource-group $RESOURCE_GROUP \
  --name "student_applications" \
  --partition-key-path "/email" \
  --output none

echo -e "${YELLOW}   Creating mentor_applications container...${NC}"
az cosmosdb sql container create \
  --account-name $COSMOS_ACCOUNT \
  --database-name $COSMOS_DB \
  --resource-group $RESOURCE_GROUP \
  --name "mentor_applications" \
  --partition-key-path "/email" \
  --output none
echo -e "${GREEN}✓ Containers created${NC}"

# Step 4: Create Function App
echo -e "\n${YELLOW}4️⃣ Creating Function App (Consumption Plan)...${NC}"
az functionapp create \
  --resource-group $RESOURCE_GROUP \
  --consumption-plan-location $LOCATION \
  --runtime node \
  --runtime-version 20 \
  --functions-version 4 \
  --name $FUNCTION_APP \
  --storage-account $STORAGE_ACCOUNT \
  --os-type Linux \
  --output none
echo -e "${GREEN}✓ Function App created${NC}"

# Step 5: Configure Function App
echo -e "\n${YELLOW}5️⃣ Configuring Function App settings...${NC}"

# Get Cosmos DB connection string
COSMOS_CONNECTION=$(az cosmosdb keys list \
  --name $COSMOS_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --type connection-strings \
  --query connectionStrings[0].connectionString \
  --output tsv)

# Get Cosmos DB key
COSMOS_KEY=$(az cosmosdb keys list \
  --name $COSMOS_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --query primaryMasterKey \
  --output tsv)

# Set Function App settings
az functionapp config appsettings set \
  --name $FUNCTION_APP \
  --resource-group $RESOURCE_GROUP \
  --settings \
    "CosmosDBConnection=$COSMOS_CONNECTION" \
    "CosmosDBKey=$COSMOS_KEY" \
    "CosmosDBEndpoint=https://${COSMOS_ACCOUNT}.documents.azure.com:443/" \
    "DATABASE_NAME=$COSMOS_DB" \
    "WEBSITE_NODE_DEFAULT_VERSION=~18" \
  --output none
echo -e "${GREEN}✓ Function App configured${NC}"

# Step 6: Configure CORS
echo -e "\n${YELLOW}6️⃣ Configuring CORS for Function App...${NC}"

# Get storage URL
STORAGE_URL=$(az storage account show \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --query primaryEndpoints.web \
  --output tsv)

# Remove trailing slash if present
STORAGE_URL=${STORAGE_URL%/}

# Add CORS origins
az functionapp cors add \
  --name $FUNCTION_APP \
  --resource-group $RESOURCE_GROUP \
  --allowed-origins "$STORAGE_URL" "http://localhost:8000" "http://localhost:3000" \
  --output none
echo -e "${GREEN}✓ CORS configured${NC}"

# Step 7: Upload Website Files
echo -e "\n${YELLOW}7️⃣ Uploading website files...${NC}"

# Get storage key
STORAGE_KEY=$(az storage account keys list \
  --account-name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --query "[0].value" \
  --output tsv)

# Get Function App URL
FUNCTION_URL="https://${FUNCTION_APP}.azurewebsites.net/api"

# Create config.js with API endpoint
cat > ../js/config.js << EOF
// Azure API Configuration
window.API_CONFIG = {
    BASE_URL: '${FUNCTION_URL}',
    ENDPOINTS: {
        STUDENT_APPLICATIONS: '${FUNCTION_URL}/student-applications',
        MENTOR_APPLICATIONS: '${FUNCTION_URL}/mentor-applications',
        UPDATE_APPLICATION: '${FUNCTION_URL}/update-application'
    }
};
EOF
echo -e "${GREEN}✓ Config file created${NC}"

# Upload HTML files
echo -e "${YELLOW}   Uploading HTML files...${NC}"
az storage blob upload-batch \
  --source .. \
  --destination '$web' \
  --account-name $STORAGE_ACCOUNT \
  --account-key "$STORAGE_KEY" \
  --pattern "*.html" \
  --overwrite \
  --output none

# Upload CSS files
echo -e "${YELLOW}   Uploading CSS files...${NC}"
az storage blob upload-batch \
  --source ../css \
  --destination '$web/css' \
  --account-name $STORAGE_ACCOUNT \
  --account-key "$STORAGE_KEY" \
  --overwrite \
  --output none

# Upload JS files
echo -e "${YELLOW}   Uploading JavaScript files...${NC}"
az storage blob upload-batch \
  --source ../js \
  --destination '$web/js' \
  --account-name $STORAGE_ACCOUNT \
  --account-key "$STORAGE_KEY" \
  --overwrite \
  --output none

echo -e "${GREEN}✓ Website files uploaded${NC}"

# Step 8: Deploy Azure Functions
echo -e "\n${YELLOW}8️⃣ Deploying Azure Functions...${NC}"
cd api
npm install
func azure functionapp publish $FUNCTION_APP --javascript
cd ..
echo -e "${GREEN}✓ Functions deployed${NC}"

# Step 9: Enable Application Insights (Optional)
echo -e "\n${YELLOW}9️⃣ Setting up Application Insights...${NC}"
INSIGHTS_KEY=$(az monitor app-insights component create \
  --app prospectforge-insights \
  --location $LOCATION \
  --resource-group $RESOURCE_GROUP \
  --query instrumentationKey \
  --output tsv 2>/dev/null || echo "")

if [ ! -z "$INSIGHTS_KEY" ]; then
    az functionapp config appsettings set \
      --name $FUNCTION_APP \
      --resource-group $RESOURCE_GROUP \
      --settings "APPINSIGHTS_INSTRUMENTATIONKEY=$INSIGHTS_KEY" \
      --output none
    echo -e "${GREEN}✓ Application Insights configured${NC}"
else
    echo -e "${YELLOW}⚠ Application Insights setup skipped${NC}"
fi

# Display deployment summary
echo -e "\n${GREEN}═══════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}🎉 Deployment Complete!${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════${NC}"
echo -e "\n📋 ${YELLOW}Deployment Summary:${NC}"
echo -e "  ${GREEN}Website URL:${NC} $STORAGE_URL"
echo -e "  ${GREEN}API URL:${NC} $FUNCTION_URL"
echo -e "  ${GREEN}Resource Group:${NC} $RESOURCE_GROUP"
echo -e "  ${GREEN}Storage Account:${NC} $STORAGE_ACCOUNT"
echo -e "  ${GREEN}Function App:${NC} $FUNCTION_APP"
echo -e "  ${GREEN}Cosmos DB:${NC} $COSMOS_ACCOUNT"

# Cost estimation
echo -e "\n💰 ${YELLOW}Estimated Monthly Cost:${NC}"
echo -e "  Storage Account: ${GREEN}$0.00${NC} (5GB free)"
echo -e "  Azure Functions: ${GREEN}$0.00${NC} (1M requests free)"
echo -e "  Cosmos DB: ${GREEN}~$0.25${NC} (Serverless, minimal usage)"
echo -e "  ${GREEN}Total: <$1/month${NC} for demo usage"

# Next steps
echo -e "\n📝 ${YELLOW}Next Steps:${NC}"
echo "  1. Test the website at: $STORAGE_URL"
echo "  2. Monitor Function logs: az webapp log tail --name $FUNCTION_APP --resource-group $RESOURCE_GROUP"
echo "  3. View Cosmos DB data: Azure Portal > Cosmos DB > Data Explorer"
echo "  4. Configure custom domain (optional)"

# Save deployment info
cat > deployment-info.json << EOF
{
  "websiteUrl": "$STORAGE_URL",
  "apiUrl": "$FUNCTION_URL",
  "resourceGroup": "$RESOURCE_GROUP",
  "storageAccount": "$STORAGE_ACCOUNT",
  "functionApp": "$FUNCTION_APP",
  "cosmosAccount": "$COSMOS_ACCOUNT",
  "database": "$COSMOS_DB",
  "deploymentDate": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
}
EOF
echo -e "\n${GREEN}✓ Deployment info saved to deployment-info.json${NC}"

echo -e "\n${GREEN}🚀 ProspectForge is now live on Azure!${NC}"