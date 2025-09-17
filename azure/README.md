# Azure Deployment for ProspectForge

## 🚀 Quick Deploy

```bash
# Make scripts executable
chmod +x deploy.sh switch-to-azure.sh

# Switch to Azure backend
./switch-to-azure.sh

# Deploy to Azure
./deploy.sh
```

## 📁 Directory Structure

```
azure/
├── deploy.sh              # Main deployment script
├── switch-to-azure.sh     # Switch JS files to use Azure
├── api/                   # Azure Functions code
│   ├── package.json       # Node.js dependencies
│   ├── host.json          # Functions configuration
│   ├── shared/            # Shared utilities
│   │   └── cosmos-client.js
│   ├── student-applications/
│   │   ├── function.json
│   │   └── index.js
│   ├── mentor-applications/
│   │   ├── function.json
│   │   └── index.js
│   └── update-application/
│       ├── function.json
│       └── index.js
└── deployment-info.json   # Created after deployment
```

## 💰 Cost Estimate

| Component | Monthly Cost |
|-----------|-------------|
| Storage Account | $0.00 |
| Azure Functions | $0.00 |
| Cosmos DB | ~$0.25 |
| **TOTAL** | **<$1** |

## 🔧 Configuration

After deployment, you'll get:
- **Website URL**: Your static website endpoint
- **API URL**: Azure Functions endpoint
- **Admin Access**: Use `/admin.html` path

## 📊 Database Schema

### Student Applications
- `id`: Unique identifier
- `full_name`: Student name
- `email`: Contact email (unique)
- `university`: School name
- `graduation_year`: Year of graduation
- `application_status`: pending/reviewed/accepted/rejected
- `created_at`: Submission timestamp

### Mentor Applications
- `id`: Unique identifier
- `full_name`: Mentor name
- `email`: Contact email (unique)
- `company`: Company name
- `job_title`: Current position
- `business_problems`: Problems to solve
- `application_status`: pending/reviewed/accepted/rejected
- `created_at`: Submission timestamp

## 🛠️ Local Development

```bash
# Install dependencies
cd api
npm install

# Start Functions locally
func start

# In another terminal, start web server
cd ../..
python3 -m http.server 8000
```

## 🔍 Monitoring

```bash
# View Function logs
az webapp log tail --name <function-app-name> --resource-group rg-prospectforge-demo

# Check Cosmos DB metrics
az cosmosdb show --name <cosmos-name> --resource-group rg-prospectforge-demo
```

## 🧹 Cleanup

```bash
# Remove all Azure resources
az group delete --name rg-prospectforge-demo --yes
```

## 📚 Resources

- [Azure Functions Docs](https://docs.microsoft.com/azure/azure-functions/)
- [Cosmos DB Docs](https://docs.microsoft.com/azure/cosmos-db/)
- [Static Web Apps](https://docs.microsoft.com/azure/static-web-apps/)

---

**FOR GLORY!** 🚀