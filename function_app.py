import azure.functions as func
import azure.durable_functions as df
import logging
import json
import os
from PIL import Image
import io
import pyodbc
from datetime import datetime

# Initialize the Function App
app = df.DFApp(http_auth_level=func.AuthLevel.FUNCTION)

# ====================
# BLOB TRIGGER (Client Function)
# ====================
@app.blob_trigger(
    arg_name="myblob",
    path="images-input/{name}",
    connection="StorageConnectionString"
)
@app.durable_client_input(client_input_binding="client")
async def blob_trigger_client(myblob: func.InputStream, client):
    """
    Blob trigger function that starts the orchestration when a new image is uploaded.
    """
    logging.info(f"Blob trigger activated for: {myblob.name}")
    
    # Check if the file is a valid image type
    file_name = myblob.name.split('/')[-1]
    valid_extensions = ['.jpg', '.jpeg', '.png', '.gif']
    
    if not any(file_name.lower().endswith(ext) for ext in valid_extensions):
        logging.warning(f"Invalid file type for {file_name}. Skipping...")
        return
    
    # Prepare the payload for orchestration
    payload = {
        "file_name": file_name,
        "blob_url": myblob.uri if hasattr(myblob, 'uri') else myblob.name,
        "file_size": len(myblob.read()),
        "blob_data": myblob.read()  # Read blob data to pass to orchestrator
    }
    
    # Reset the stream position after reading
    myblob.read(0)
    
    # Start the orchestration
    instance_id = await client.start_new("orchestrator_function", None, payload)
    
    logging.info(f"Started orchestration with ID = '{instance_id}'.")
    
    return client.create_check_status_response(None, instance_id)

# ====================
# ORCHESTRATOR FUNCTION
# ====================
@app.orchestration_trigger(context_name="context")
def orchestrator_function(context: df.DurableOrchestrationContext):
    """
    Orchestrator function that coordinates the metadata extraction and storage workflow.
    """
    try:
        # Get input data from the blob trigger
        input_data = context.get_input()
        logging.info(f"Orchestrator received data for: {input_data['file_name']}")
        
        # Step 1: Extract metadata from the image
        metadata = yield context.call_activity("extract_metadata_activity", input_data)
        logging.info(f"Metadata extracted: {metadata}")
        
        # Step 2: Store metadata in Azure SQL Database
        result = yield context.call_activity("store_metadata_activity", metadata)
        logging.info(f"Metadata storage result: {result}")
        
        return {
            "status": "success",
            "file_name": input_data['file_name'],
            "metadata": metadata,
            "storage_result": result
        }
        
    except Exception as e:
        logging.error(f"Orchestration failed: {str(e)}")
        return {
            "status": "failed",
            "error": str(e)
        }

# ====================
# ACTIVITY FUNCTION 1: Extract Metadata
# ====================
@app.activity_trigger(input_name="imageData")
def extract_metadata_activity(imageData: dict):
    """
    Activity function that extracts metadata from the image.
    """
    try:
        logging.info(f"Extracting metadata for: {imageData['file_name']}")
        
        # Convert blob data to image
        image_bytes = imageData.get('blob_data')
        if isinstance(image_bytes, str):
            image_bytes = image_bytes.encode()
        
        # Open image using PIL
        image = Image.open(io.BytesIO(image_bytes))
        
        # Extract metadata
        metadata = {
            "file_name": imageData['file_name'],
            "file_size_kb": round(imageData['file_size'] / 1024, 2),  # Convert to KB
            "width": image.width,
            "height": image.height,
            "format": image.format if image.format else "Unknown",
            "mode": image.mode,  # RGB, RGBA, etc.
            "timestamp": datetime.utcnow().isoformat(),
            "blob_url": imageData.get('blob_url', '')
        }
        
        logging.info(f"Metadata extracted successfully: {metadata}")
        return metadata
        
    except Exception as e:
        logging.error(f"Error extracting metadata: {str(e)}")
        raise

# ====================
# ACTIVITY FUNCTION 2: Store Metadata
# ====================
@app.activity_trigger(input_name="metadata")
def store_metadata_activity(metadata: dict):
    """
    Activity function that stores metadata in Azure SQL Database.
    """
    try:
        logging.info(f"Storing metadata for: {metadata['file_name']}")
        
        # Get SQL connection string from environment
        conn_str = os.environ.get('SqlConnectionString')
        
        if not conn_str:
            # For local testing, you might want to just log the data
            logging.warning("No SQL connection string found. Logging metadata instead.")
            return {
                "status": "logged_only",
                "metadata": metadata
            }
        
        # Connect to Azure SQL Database
        with pyodbc.connect(conn_str) as conn:
            cursor = conn.cursor()
            
            # Create table if it doesn't exist
            create_table_query = """
            IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='ImageMetadata' AND xtype='U')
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
            """
            cursor.execute(create_table_query)
            
            # Insert metadata
            insert_query = """
            INSERT INTO ImageMetadata 
            (FileName, FileSizeKB, Width, Height, Format, Mode, BlobUrl, ProcessedAt)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """
            
            cursor.execute(insert_query, (
                metadata['file_name'],
                metadata['file_size_kb'],
                metadata['width'],
                metadata['height'],
                metadata['format'],
                metadata.get('mode', 'Unknown'),
                metadata.get('blob_url', ''),
                datetime.fromisoformat(metadata['timestamp'])
            ))
            
            conn.commit()
            
            logging.info(f"Metadata stored successfully for: {metadata['file_name']}")
            return {
                "status": "stored",
                "file_name": metadata['file_name'],
                "timestamp": metadata['timestamp']
            }
            
    except Exception as e:
        logging.error(f"Error storing metadata: {str(e)}")
        raise

# ====================
# HTTP TRIGGER for Testing (Optional)
# ====================
@app.route(route="status/{instanceId}", methods=["GET"])
@app.durable_client_input(client_input_binding="client")
async def check_status(req: func.HttpRequest, client):
    """
    HTTP endpoint to check the status of an orchestration instance.
    """
    instance_id = req.route_params.get('instanceId')
    
    if not instance_id:
        return func.HttpResponse(
            "Please provide an instance ID in the URL.",
            status_code=400
        )
    
    response = await client.get_status(instance_id)
    
    if response:
        return func.HttpResponse(
            json.dumps({
                "instanceId": response.instance_id,
                "runtimeStatus": response.runtime_status,
                "output": response.output,
                "createdTime": response.created_time.isoformat() if response.created_time else None,
                "lastUpdatedTime": response.last_updated_time.isoformat() if response.last_updated_time else None
            }),
            mimetype="application/json"
        )
    else:
        return func.HttpResponse(
            f"No instance found with ID: {instance_id}",
            status_code=404
        )