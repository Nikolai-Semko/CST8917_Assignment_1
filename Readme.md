# Azure Durable Functions - Image Metadata Processing Pipeline

## 📋 Assignment Details
- **Course**: CST8917 - Serverless Applications
- **Assignment**: 1 - Durable Workflow for Image Metadata Processing
- **Demo Video**: [https://youtu.be/kZuJQfKIIho](https://youtu.be/kZuJQfKIIho)

## 🎯 Project Overview

This project implements a serverless image metadata processing pipeline using Azure Durable Functions in Python. The system automatically triggers when images are uploaded to Azure Blob Storage, extracts comprehensive metadata using Python's PIL library, and stores the results in Azure SQL Database.

### Key Features
- ✅ Automatic blob trigger for image uploads
- ✅ Durable orchestration workflow
- ✅ Metadata extraction (dimensions, format, file size)
- ✅ Persistent storage in Azure SQL Database
- ✅ Support for JPG, PNG, and GIF formats
- ✅ Application Insights monitoring
- ✅ RESTful status checking endpoint

## 🏗️ Architecture

```
┌─────────────────┐     ┌──────────────────┐     ┌──────────────────┐
│  Blob Storage   │────▶│  Blob Trigger    │────▶│   Orchestrator   │
│ (images-input)  │     │    Function      │     │     Function     │
└─────────────────┘     └──────────────────┘     └────────┬─────────┘
                                                           │
                                                           ▼
                                              ┌────────────────────────┐
                                              │  Extract Metadata      │
                                              │  Activity Function     │
                                              └────────────┬───────────┘
                                                           │
                                                           ▼
                                              ┌────────────────────────┐
                                              │   Store Metadata       │
                                              │  Activity Function     │
                                              └────────────┬───────────┘
                                                           │
                                                           ▼
                                              ┌────────────────────────┐
                                              │   Azure SQL Database   │
                                              │   (ImageMetadataDB)    │
                                              └────────────────────────┘
```

## 📁 Project Structure

```
CST8917_Assignment_1/
│
├── function_app.py           # Main application with all functions
├── requirements.txt          # Python dependencies
├── host.json                # Azure Functions host configuration
├── local.settings.json      # Local configuration (not in repo)
├── .gitignore              # Git ignore file
├── README.md               # This file
│
├── test-images/            # Test images directory
│   ├── small_red.jpg
│   ├── medium_blue.png
│   ├── large_gradient.jpg
│   └── simple.gif
│
└── scripts/                # Utility scripts
    ├── deploy.sh          # Deployment script
    ├── test_solution.py   # Testing script
    ├── create_test_images.py  # Generate test images
    └── verify_deployment.py   # Verify Azure resources
```

## 🚀 Deployed Azure Resources

| Resource Type | Name | Purpose |
|--------------|------|---------|
| **Resource Group** | `rg-image-processor` | Container for all resources |
| **Storage Account** | `stimgproc15146` | Blob storage for images |
| **Blob Container** | `images-input` | Input container for image uploads |
| **SQL Server** | `sql-img-15146.database.windows.net` | Database server |
| **SQL Database** | `ImageMetadataDB` | Stores image metadata |
| **Function App** | `func-img-15146` | Hosts durable functions |
| **Application Insights** | `func-img-15146` | Monitoring and logging |

## 💻 Implementation Details

### Functions Implemented

1. **Blob Trigger Function** (`blob_trigger_client`)
   - Triggers on new blob uploads to `images-input` container
   - Validates file extensions (.jpg, .png, .gif)
   - Starts orchestration with image data

2. **Orchestrator Function** (`orchestrator_function`)
   - Coordinates the workflow
   - Calls activity functions in sequence
   - Handles error states and returns results

3. **Extract Metadata Activity** (`extract_metadata_activity`)
   - Uses PIL (Python Imaging Library) to extract:
     - File name and size (KB)
     - Image dimensions (width × height)
     - Image format (JPEG, PNG, GIF)
     - Color mode (RGB, RGBA, etc.)
     - Processing timestamp

4. **Store Metadata Activity** (`store_metadata_activity`)
   - Connects to Azure SQL Database using pyodbc
   - Creates table if not exists
   - Inserts metadata records
   - Handles connection failures gracefully

5. **HTTP Status Endpoint** (`check_status`)
   - REST endpoint for checking orchestration status
   - Returns instance details and execution results

### Database Schema

```sql
CREATE TABLE ImageMetadata (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    FileName NVARCHAR(255),
    FileSizeKB FLOAT,
    Width INT,
    Height INT,
    Format NVARCHAR(50),
    Mode NVARCHAR(50),
    BlobUrl NVARCHAR(500),
    ProcessedAt DATETIME,
    CreatedAt DATETIME DEFAULT GETDATE()
)
```

## 🛠️ Setup Instructions

### Prerequisites
- Python 3.8+ installed
- Azure subscription
- Azure CLI installed
- Azure Functions Core Tools v4

### Local Development Setup

1. **Clone the repository**
```bash
git clone https://github.com/[your-username]/CST8917_Assignment_1.git
cd CST8917_Assignment_1
```

2. **Create virtual environment**
```bash
python -m venv venv
source venv/Scripts/activate  # On Windows Git Bash
# source venv/bin/activate    # On Linux/Mac
```

3. **Install dependencies**
```bash
pip install -r requirements.txt
```

4. **Configure local settings**
Create `local.settings.json` with your connection strings:
```json
{
  "IsEncrypted": false,
  "Values": {
    "AzureWebJobsStorage": "UseDevelopmentStorage=true",
    "FUNCTIONS_WORKER_RUNTIME": "python",
    "StorageConnectionString": "[Your Storage Connection String]",
    "SqlConnectionString": "[Your SQL Connection String]"
  }
}
```

5. **Run locally**
```bash
func start
```

### Azure Deployment

1. **Login to Azure**
```bash
az login
```

2. **Run deployment script**
```bash
chmod +x deploy.sh
./deploy.sh
```

3. **Deploy function code**
```bash
func azure functionapp publish func-img-15146 --python
```

## 🧪 Testing

### Create Test Images
```bash
python create_test_images.py
```

### Upload Test Image via Azure CLI
```bash
az storage blob upload \
  --account-name stimgproc15146 \
  --container-name images-input \
  --name test.jpg \
  --file ./test-images/small_red.jpg \
  --auth-mode key
```

### Run Automated Tests
```bash
python test_solution.py
```

### Verify Deployment
```bash
python verify_deployment.py
```

### Check Database Records
```sql
-- Connect to Azure SQL Database and run:
SELECT * FROM ImageMetadata ORDER BY CreatedAt DESC;
```

## 📊 Monitoring

### Application Insights
- **Direct Link**: [Azure Portal - Application Insights](https://portal.azure.com/#resource/subscriptions/100148d9-6e2a-4efd-b476-267627a09dfa/resourceGroups/rg-image-processor/providers/microsoft.insights/components/func-img-15146/overview)
- View real-time metrics
- Query logs with KQL
- Monitor function execution traces

### Function App Monitoring
- **Function App URL**: https://func-img-15146.azurewebsites.net
- Check individual function invocations
- View execution history and duration
- Monitor failures and exceptions

### Sample KQL Queries
```kusto
// View all function executions
traces 
| where cloud_RoleName == "func-img-15146"
| order by timestamp desc
| take 100

// Check for errors
exceptions
| where cloud_RoleName == "func-img-15146"
| order by timestamp desc
```

## 🎥 Demo Video Highlights

The [demo video](https://youtu.be/kZuJQfKIIho) showcases:
1. **Azure Resources Overview** - All deployed components in Azure Portal
2. **Code Walkthrough** - Explanation of the durable functions pattern
3. **Live Demonstration** - Real-time image processing workflow
4. **Database Verification** - Metadata successfully stored in SQL
5. **Multiple Format Support** - Testing with JPG, PNG, and GIF files

## 🔍 Key Learning Outcomes

Through this assignment, I successfully:
- ✅ Implemented Azure Durable Functions orchestration patterns
- ✅ Integrated blob triggers for event-driven processing
- ✅ Used activity functions for discrete, reusable tasks
- ✅ Connected to Azure SQL Database from serverless functions
- ✅ Handled binary data processing in cloud functions
- ✅ Implemented proper error handling and logging
- ✅ Deployed a complete serverless solution to Azure

## 🚨 Important Notes

### Security Considerations
- Connection strings are stored in Azure Function App settings
- SQL Server firewall configured to allow Azure services
- Local settings file excluded from version control
- Consider using Managed Identity for production deployments

### Cost Management
- Using consumption plan for Function App (pay-per-execution)
- SQL Database on Basic tier (S0) for minimal cost
- Storage account using Standard LRS redundancy
- Remember to delete resources after grading to avoid charges

### Limitations
- Maximum file size: 100MB (Function timeout limit)
- Supported formats: JPG, PNG, GIF only
- Processing time varies based on image size
- Concurrent executions limited to 10 (configurable)

## 📝 Future Enhancements

Potential improvements for production deployment:
- Add image thumbnail generation
- Implement virus scanning
- Add content moderation using Azure Cognitive Services
- Store images in different tiers based on access patterns
- Implement retry policies for transient failures
- Add support for more image formats (WebP, AVIF)
- Implement batch processing for multiple images

## 🤝 Acknowledgments

- Azure Functions documentation for durable patterns
- Python PIL library for image processing capabilities
- Azure SQL Database for reliable metadata storage
- Course instructor for assignment requirements and guidance

## 📜 License

This project is submitted as coursework for CST8917 at Algonquin College.

---

**Submitted by**: Student #93823  
**Submission Date**: August 16, 2025  
**GitHub Repository**: [Current Repository]  
**Demo Video**: [https://youtu.be/kZuJQfKIIho](https://youtu.be/kZuJQfKIIho)

---

*For any questions or issues, please refer to the demo video or contact through Brightspace.*