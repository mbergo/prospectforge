# 🚀 ProspectForge Azure Deployment Guide

## 📋 Overview

This guide provides complete instructions for deploying ProspectForge to Azure using the most cost-effective options suitable for a demo environment. The deployment uses Azure's free tiers where possible, resulting in a total monthly cost of **less than $1** for minimal usage.

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────┐
│                  Azure Cloud                         │
│                                                      │
│  ┌────────────────────────────────────────────┐     │
│  │ Azure Static Web Apps / Storage Account    │     │
│  │ - HTML, CSS, JavaScript files              │     │
│  │ - Cost: $0.00 (5GB free tier)              │     │
│  └────────────────┬───────────────────────────┘     │
│                   │                                  │
│  ┌────────────────▼───────────────────────────┐     │
│  │ Azure Functions (Consumption Plan)         │     │
│  │ - RESTful API endpoints                    │     │
│  │ - Cost: $0.00 (1M requests free)           │     │
│  └────────────────┬───────────────────────────┘     │
│                   │                                  │
│  ┌────────────────▼───────────────────────────┐     │
│  │ Cosmos DB (Serverless)                     │     │
│  │ - NoSQL database for applications          │     │
│  │ - Cost: ~$0.25/month (minimal usage)       │     │
│  └────────────────────────────────────────────┘     │
│                                                      │
│  ┌────────────────────────────────────────────┐     │
│  │ Application Insights (Optional)            │     │
│  │ - Monitoring and analytics                 │     │
│  │ - Cost: $0.00 (5GB free)                   │     │
│  └────────────────────────────────────────────┘     │
└─────────────────────────────────────────────────────┘
```

## 💰 Cost Breakdown

| Service | Tier | Monthly Cost |
|---------|------|--------------|
| Storage Account | Standard LRS | **$0.00** |
| Azure Functions | Consumption | **$0.00** |
| Cosmos DB | Serverless | **~$0.25** |
| Application Insights | Basic | **$0.00** |
| **TOTAL** | | **<$1/month** |

## 📦 Prerequisites

1. **Azure Account**: [Create free account](https://azure.microsoft.com/free/)
2. **Azure CLI**: [Install Azure CLI](https://docs.microsoft.com/cli/azure/install-azure-cli)
3. **Node.js 18+**: [Download Node.js](https://nodejs.org/)
4. **Azure Functions Core Tools**: Install with `npm install -g azure-functions-core-tools@4`

## 🚀 Quick Start Deployment

### Option 1: Automated Script (Recommended)

```bash
# Clone the repository
git clone <your-repo-url>
cd website

# Make deploy script executable
chmod +x azure/deploy.sh

# Run deployment
cd azure
./deploy.sh
```

The script will:
1. Create all Azure resources
2. Configure Cosmos DB with containers
3. Deploy Azure Functions
4. Upload website files
5. Configure CORS and settings
6. Provide deployment URLs

### Option 2: Manual Deployment

#### Step 1: Set Variables
```bash
RESOURCE_GROUP="rg-prospectforge-demo"
LOCATION="eastus"
STORAGE_ACCOUNT="stprospectforge$(date +%s | tail -c 6)"
FUNCTION_APP="func-prospectforge-api"
COSMOS_ACCOUNT="cosmos-prospectforge"
```

#### Step 2: Create Resources
```bash
# Resource Group
az group create --name $RESOURCE_GROUP --location $LOCATION

# Storage Account with Static Website
az storage account create \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION \
  --sku Standard_LRS \
  --kind StorageV2

az storage blob service-properties update \
  --account-name $STORAGE_ACCOUNT \
  --static-website \
  --index-document "index.html"

# Cosmos DB
az cosmosdb create \
  --name $COSMOS_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --capabilities EnableServerless

# Function App
az functionapp create \
  --resource-group $RESOURCE_GROUP \
  --consumption-plan-location $LOCATION \
  --runtime node \
  --runtime-version 18 \
  --functions-version 4 \
  --name $FUNCTION_APP \
  --storage-account $STORAGE_ACCOUNT
```

#### Step 3: Deploy Functions
```bash
cd azure/api
npm install
func azure functionapp publish $FUNCTION_APP
```

#### Step 4: Upload Website
```bash
az storage blob upload-batch \
  --source . \
  --destination '$web' \
  --account-name $STORAGE_ACCOUNT \
  --pattern "*.html"

az storage blob upload-batch \
  --source ./css \
  --destination '$web/css' \
  --account-name $STORAGE_ACCOUNT

az storage blob upload-batch \
  --source ./js \
  --destination '$web/js' \
  --account-name $STORAGE_ACCOUNT
```

## 🔧 Configuration

### Environment Variables

Add these to your Function App configuration:

```bash
az functionapp config appsettings set \
  --name $FUNCTION_APP \
  --resource-group $RESOURCE_GROUP \
  --settings \
    "CosmosDBConnection=<your-connection-string>" \
    "DATABASE_NAME=ProspectForgeDB" \
    "WEBSITE_NODE_DEFAULT_VERSION=~18"
```

### CORS Settings

```bash
az functionapp cors add \
  --name $FUNCTION_APP \
  --resource-group $RESOURCE_GROUP \
  --allowed-origins "<your-storage-url>"
```

### GitHub Secrets (for CI/CD)

Add these secrets to your GitHub repository:

- `AZURE_FUNCTIONAPP_PUBLISH_PROFILE`: Download from Azure Portal
- `AZURE_STORAGE_ACCOUNT`: Your storage account name
- `AZURE_STORAGE_KEY`: Storage account key

## 🔄 Continuous Deployment

### GitHub Actions

The repository includes `.github/workflows/azure-deploy.yml` for automated deployment:

1. Push to `main` branch triggers deployment
2. Functions are built and deployed
3. Static files are uploaded to storage
4. Deployment status shown in GitHub Actions tab

### Local Development

```bash
# Start Functions locally
cd azure/api
npm install
func start

# In another terminal, start local web server
cd ..
python3 -m http.server 8000

# Access at http://localhost:8000
```

## 📊 API Endpoints

### Student Applications
- `GET /api/student-applications` - List applications (paginated)
- `POST /api/student-applications` - Create new application

### Mentor Applications
- `GET /api/mentor-applications` - List applications (paginated)
- `POST /api/mentor-applications` - Create new application

### Update Application
- `PATCH /api/applications/{type}/{id}` - Update status/notes

### Query Parameters
- `page`: Page number (default: 1)
- `limit`: Items per page (default: 10)
- `search`: Search term for name/email
- `status`: Filter by status (pending/reviewed/accepted/rejected)

## 🔍 Monitoring

### Application Insights
```bash
# View real-time logs
az webapp log tail \
  --name $FUNCTION_APP \
  --resource-group $RESOURCE_GROUP
```

### Cosmos DB Metrics
- Azure Portal > Cosmos DB > Metrics
- Monitor RU consumption and request rates

## 🛠️ Troubleshooting

### Common Issues

1. **CORS Errors**
   ```bash
   # Add your domain to CORS
   az functionapp cors add \
     --name $FUNCTION_APP \
     --resource-group $RESOURCE_GROUP \
     --allowed-origins "http://localhost:8000"
   ```

2. **Function App Not Starting**
   ```bash
   # Check logs
   func azure functionapp logstream $FUNCTION_APP
   ```

3. **Cosmos DB Connection Issues**
   - Verify connection string in Function App settings
   - Check firewall rules in Cosmos DB

4. **Static Website 404**
   - Ensure index.html is set as index document
   - Check file upload completed successfully

## 🧹 Cleanup

To remove all resources and avoid charges:

```bash
# Delete entire resource group
az group delete --name $RESOURCE_GROUP --yes --no-wait
```

## 📚 Additional Resources

- [Azure Static Web Apps Docs](https://docs.microsoft.com/azure/static-web-apps/)
- [Azure Functions JavaScript Guide](https://docs.microsoft.com/azure/azure-functions/functions-reference-node)
- [Cosmos DB Serverless](https://docs.microsoft.com/azure/cosmos-db/serverless)
- [Azure CLI Reference](https://docs.microsoft.com/cli/azure/)

## 🤝 Support

For issues or questions:
1. Check the troubleshooting section above
2. Review Azure Portal diagnostics
3. Open an issue in the repository
4. Contact Azure Support for platform issues

## 🎉 Success Indicators

Your deployment is successful when:
- ✅ Website loads at the Storage URL
- ✅ API endpoints respond at Function App URL
- ✅ Forms submit successfully
- ✅ Admin dashboard shows applications
- ✅ Total monthly cost remains under $1

---

**FOR GLORY!** 🚀 Your ProspectForge platform is now live on Azure!