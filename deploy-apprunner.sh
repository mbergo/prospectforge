#!/bin/bash

# Create apprunner.yaml
cat > apprunner.yaml << 'EOF'
version: 1.0
runtime: nodejs16
build:
  commands:
    build:
      - npm install
run:
  runtime-version: latest
  command: node server.js
  network:
    port: 8080
    env: PORT
  env:
    - name: NODE_ENV
      value: production
EOF

# Create App Runner service
aws apprunner create-service \
  --service-name "prospectforge" \
  --source-configuration '{
    "CodeRepository": {
      "RepositoryUrl": "https://github.com/mbergo/prospectforge",
      "SourceCodeVersion": {
        "Type": "BRANCH",
        "Value": "main"
      },
      "CodeConfiguration": {
        "ConfigurationSource": "API",
        "CodeConfigurationValues": {
          "Runtime": "NODEJS_16",
          "BuildCommand": "npm install",
          "StartCommand": "node server.js",
          "Port": "8080"
        }
      }
    },
    "AutoDeploymentsEnabled": true
  }' \
  --region us-east-1 \
  --output json

echo "App Runner service created!"
