#!/bin/bash

# Azure Deployment Script for Image Metadata Processor
# Usage: ./deploy.sh

# Generate a unique suffix (you can change this to any unique value)
UNIQUE_ID=$(date +%s | tail -c 6)  # Last 6 digits of timestamp
# Or use a fixed unique ID like: UNIQUE_ID="93823"  # Your student ID

# Variables - Update these as needed
RESOURCE_GROUP="rg-image-processor"
LOCATION="canadacentral"
STORAGE_ACCOUNT="stimgproc${UNIQUE_ID}"  # e.g., stimgproc93823
SQL_SERVER="sql-img-${UNIQUE_ID}"        # e.g., sql-img-93823
DATABASE_NAME="ImageMetadataDB"
FUNCTION_APP="func-img-${UNIQUE_ID}"     # e.g., func-img-93823
SQL_ADMIN_USER="sqladmin"
SQL_ADMIN_PASSWORD="P@ssw0rd123!"  # CHANGE THIS!

echo "========================================"
echo "Azure Durable Functions Deployment"
echo "========================================"
echo "Unique ID: ${UNIQUE_ID}"
echo "Storage Account: ${STORAGE_ACCOUNT}"
echo "SQL Server: ${SQL_SERVER}"
echo "Function App: ${FUNCTION_APP}"
echo "========================================"
echo ""

# 1. Create Resource Group
echo "Step 1: Creating Resource Group..."
az group create \
  --name ${RESOURCE_GROUP} \
  --location ${LOCATION}

# 2. Create Storage Account
echo ""
echo "Step 2: Creating Storage Account..."
az storage account create \
  --name ${STORAGE_ACCOUNT} \
  --resource-group ${RESOURCE_GROUP} \
  --location ${LOCATION} \
  --sku Standard_LRS

# Get Storage Connection String
echo "Getting storage connection string..."
STORAGE_CONN_STRING=$(az storage account show-connection-string \
  --name ${STORAGE_ACCOUNT} \
  --resource-group ${RESOURCE_GROUP} \
  --query connectionString \
  --output tsv)

# 3. Create Blob Container
echo ""
echo "Step 3: Creating Blob Container 'images-input'..."
az storage container create \
  --name images-input \
  --account-name ${STORAGE_ACCOUNT} \
  --connection-string "${STORAGE_CONN_STRING}"

# 4. Create SQL Server
echo ""
echo "Step 4: Creating SQL Server..."
az sql server create \
  --name ${SQL_SERVER} \
  --resource-group ${RESOURCE_GROUP} \
  --location ${LOCATION} \
  --admin-user ${SQL_ADMIN_USER} \
  --admin-password ${SQL_ADMIN_PASSWORD}

# 5. Create SQL Database
echo ""
echo "Step 5: Creating SQL Database..."
az sql db create \
  --resource-group ${RESOURCE_GROUP} \
  --server ${SQL_SERVER} \
  --name ${DATABASE_NAME} \
  --service-objective S0

# 6. Configure Firewall for Azure Services
echo ""
echo "Step 6: Configuring SQL Firewall..."
az sql server firewall-rule create \
  --resource-group ${RESOURCE_GROUP} \
  --server ${SQL_SERVER} \
  --name AllowAzureServices \
  --start-ip-address 0.0.0.0 \
  --end-ip-address 0.0.0.0

# Optionally, add your current IP for direct access
echo "Adding your current IP to firewall..."
MY_IP=$(curl -s ifconfig.me)
az sql server firewall-rule create \
  --resource-group ${RESOURCE_GROUP} \
  --server ${SQL_SERVER} \
  --name MyIP \
  --start-ip-address ${MY_IP} \
  --end-ip-address ${MY_IP}

# Build SQL Connection String
SQL_CONN_STRING="Server=tcp:${SQL_SERVER}.database.windows.net,1433;Initial Catalog=${DATABASE_NAME};Persist Security Info=False;User ID=${SQL_ADMIN_USER};Password=${SQL_ADMIN_PASSWORD};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"

# 7. Create Function App
echo ""
echo "Step 7: Creating Function App..."
az functionapp create \
  --resource-group ${RESOURCE_GROUP} \
  --consumption-plan-location ${LOCATION} \
  --runtime python \
  --runtime-version 3.9 \
  --functions-version 4 \
  --name ${FUNCTION_APP} \
  --storage-account ${STORAGE_ACCOUNT} \
  --os-type Linux

# 8. Configure Function App Settings
echo ""
echo "Step 8: Configuring Function App Settings..."
az functionapp config appsettings set \
  --name ${FUNCTION_APP} \
  --resource-group ${RESOURCE_GROUP} \
  --settings \
    "StorageConnectionString=${STORAGE_CONN_STRING}" \
    "SqlConnectionString=${SQL_CONN_STRING}" \
    "FUNCTIONS_WORKER_RUNTIME=python"

echo ""
echo "========================================"
echo "Deployment Complete!"
echo "========================================"
echo ""
echo "Resources Created:"
echo "  Resource Group: ${RESOURCE_GROUP}"
echo "  Storage Account: ${STORAGE_ACCOUNT}"
echo "  SQL Server: ${SQL_SERVER}"
echo "  Database: ${DATABASE_NAME}"
echo "  Function App: ${FUNCTION_APP}"
echo ""
echo "Connection Strings:"
echo "  Storage: ${STORAGE_CONN_STRING}"
echo "  SQL: ${SQL_CONN_STRING}"
echo ""
echo "Next Steps:"
echo "1. Update local.settings.json with the connection strings above"
echo "2. Deploy your function code: func azure functionapp publish ${FUNCTION_APP} --python"
echo "3. Upload test images to the 'images-input' container"
echo ""
echo "Function App URL: https://${FUNCTION_APP}.azurewebsites.net"
echo "Azure Portal: https://portal.azure.com"
echo "========================================"