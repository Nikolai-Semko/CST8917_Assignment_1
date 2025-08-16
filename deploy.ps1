# Azure Deployment Script for Image Metadata Processor
# Run this script with: .\deploy.ps1

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName = "rg-image-processor",
    
    [Parameter(Mandatory=$true)]
    [string]$Location = "canadacentral",
    
    [Parameter(Mandatory=$true)]
    [string]$UniqueId  # Add a unique identifier to ensure globally unique names
)

# Variables
$StorageAccountName = "stimg$UniqueId"
$SqlServerName = "sql-img-$UniqueId"
$DatabaseName = "ImageMetadataDB"
$FunctionAppName = "func-img-$UniqueId"
$SqlAdminUser = "sqladmin"
$SqlAdminPassword = "P@ssw0rd123!" # Change this!

Write-Host "Starting deployment..." -ForegroundColor Green

# 1. Create Resource Group
Write-Host "Creating Resource Group..." -ForegroundColor Yellow
az group create --name $ResourceGroupName --location $Location

# 2. Create Storage Account
Write-Host "Creating Storage Account..." -ForegroundColor Yellow
az storage account create `
    --name $StorageAccountName `
    --resource-group $ResourceGroupName `
    --location $Location `
    --sku Standard_LRS

# Get Storage Connection String
$StorageConnString = az storage account show-connection-string `
    --name $StorageAccountName `
    --resource-group $ResourceGroupName `
    --query connectionString `
    --output tsv

# 3. Create Blob Container
Write-Host "Creating Blob Container..." -ForegroundColor Yellow
az storage container create `
    --name images-input `
    --connection-string $StorageConnString

# 4. Create SQL Server
Write-Host "Creating SQL Server..." -ForegroundColor Yellow
az sql server create `
    --name $SqlServerName `
    --resource-group $ResourceGroupName `
    --location $Location `
    --admin-user $SqlAdminUser `
    --admin-password $SqlAdminPassword

# 5. Create SQL Database
Write-Host "Creating SQL Database..." -ForegroundColor Yellow
az sql db create `
    --resource-group $ResourceGroupName `
    --server $SqlServerName `
    --name $DatabaseName `
    --service-objective S0

# 6. Configure Firewall for Azure Services
Write-Host "Configuring SQL Firewall..." -ForegroundColor Yellow
az sql server firewall-rule create `
    --resource-group $ResourceGroupName `
    --server $SqlServerName `
    --name AllowAzureServices `
    --start-ip-address 0.0.0.0 `
    --end-ip-address 0.0.0.0

# Get SQL Connection String
$SqlConnString = "Server=tcp:$SqlServerName.database.windows.net,1433;Initial Catalog=$DatabaseName;Persist Security Info=False;User ID=$SqlAdminUser;Password=$SqlAdminPassword;MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"

# 7. Create Function App
Write-Host "Creating Function App..." -ForegroundColor Yellow
az functionapp create `
    --resource-group $ResourceGroupName `
    --consumption-plan-location $Location `
    --runtime python `
    --runtime-version 3.9 `
    --functions-version 4 `
    --name $FunctionAppName `
    --storage-account $StorageAccountName `
    --os-type Linux

# 8. Configure Function App Settings
Write-Host "Configuring Function App Settings..." -ForegroundColor Yellow
az functionapp config appsettings set `
    --name $FunctionAppName `
    --resource-group $ResourceGroupName `
    --settings `
        "StorageConnectionString=$StorageConnString" `
        "SqlConnectionString=$SqlConnString" `
        "FUNCTIONS_WORKER_RUNTIME=python"

# 9. Deploy Function Code
Write-Host "Deploying Function Code..." -ForegroundColor Yellow
func azure functionapp publish $FunctionAppName --python

Write-Host "================================" -ForegroundColor Green
Write-Host "Deployment Complete!" -ForegroundColor Green
Write-Host "================================" -ForegroundColor Green
Write-Host ""
Write-Host "Resources Created:" -ForegroundColor Cyan
Write-Host "  Resource Group: $ResourceGroupName"
Write-Host "  Storage Account: $StorageAccountName"
Write-Host "  SQL Server: $SqlServerName"
Write-Host "  Database: $DatabaseName"
Write-Host "  Function App: $FunctionAppName"
Write-Host ""
Write-Host "Function App URL: https://$FunctionAppName.azurewebsites.net" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next Steps:" -ForegroundColor Yellow
Write-Host "1. Upload an image to the 'images-input' container"
Write-Host "2. Check Function App logs in Azure Portal"
Write-Host "3. Query the ImageMetadata table in SQL Database"