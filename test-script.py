"""
Test script for the Image Metadata Processing Pipeline
This script helps test the solution locally and in Azure
"""

import os
import time
import json
import requests
from azure.storage.blob import BlobServiceClient
from PIL import Image
import io
import pyodbc

class ImageProcessorTester:
    def __init__(self, storage_conn_string, sql_conn_string, function_app_url=None):
        self.storage_conn_string = storage_conn_string
        self.sql_conn_string = sql_conn_string
        self.function_app_url = function_app_url
        self.blob_service_client = BlobServiceClient.from_connection_string(storage_conn_string)
        self.container_name = "images-input"
    
    def create_test_images(self):
        """Create sample test images"""
        print("Creating test images...")
        
        # Create test-images directory if it doesn't exist
        os.makedirs("test-images", exist_ok=True)
        
        # Create a simple test image (red square)
        img = Image.new('RGB', (100, 100), color='red')
        img.save('test-images/test_red.jpg', 'JPEG')
        print("  ✓ Created test_red.jpg")
        
        # Create a PNG image (blue square)
        img = Image.new('RGBA', (200, 150), color='blue')
        img.save('test-images/test_blue.png', 'PNG')
        print("  ✓ Created test_blue.png")
        
        # Create a larger image (green rectangle)
        img = Image.new('RGB', (800, 600), color='green')
        img.save('test-images/test_large.jpg', 'JPEG')
        print("  ✓ Created test_large.jpg")
        
        return ['test-images/test_red.jpg', 'test-images/test_blue.png', 'test-images/test_large.jpg']
    
    def upload_image_to_blob(self, file_path):
        """Upload an image to blob storage"""
        file_name = os.path.basename(file_path)
        print(f"\nUploading {file_name} to blob storage...")
        
        try:
            # Get container client
            container_client = self.blob_service_client.get_container_client(self.container_name)
            
            # Create container if it doesn't exist
            try:
                container_client.create_container()
                print(f"  Created container: {self.container_name}")
            except:
                pass  # Container already exists
            
            # Upload the file
            with open(file_path, 'rb') as data:
                blob_client = container_client.get_blob_client(file_name)
                blob_client.upload_blob(data, overwrite=True)
                print(f"  ✓ Uploaded {file_name} successfully")
                return True
        except Exception as e:
            print(f"  ✗ Error uploading {file_name}: {str(e)}")
            return False
    
    def check_database_records(self):
        """Check if metadata was stored in the database"""
        print("\nChecking database records...")
        
        try:
            with pyodbc.connect(self.sql_conn_string) as conn:
                cursor = conn.cursor()
                
                # Query recent records
                query = """
                SELECT TOP 10 
                    FileName, FileSizeKB, Width, Height, Format, ProcessedAt
                FROM ImageMetadata 
                ORDER BY CreatedAt DESC
                """
                
                cursor.execute(query)
                rows = cursor.fetchall()
                
                if rows:
                    print(f"  Found {len(rows)} recent records:")
                    for row in rows:
                        print(f"    - {row.FileName}: {row.Width}x{row.Height} ({row.Format}), {row.FileSizeKB:.2f} KB")
                else:
                    print("  No records found in database")
                    
                return len(rows) > 0
        except Exception as e:
            print(f"  ✗ Error checking database: {str(e)}")
            return False
    
    def test_http_status_endpoint(self, instance_id):
        """Test the HTTP status endpoint"""
        if not self.function_app_url:
            print("  Skipping HTTP endpoint test (no URL provided)")
            return
        
        print(f"\nChecking orchestration status for instance: {instance_id}")
        
        url = f"{self.function_app_url}/api/status/{instance_id}"
        
        try:
            response = requests.get(url)
            if response.status_code == 200:
                data = response.json()
                print(f"  Status: {data.get('runtimeStatus')}")
                if data.get('output'):
                    print(f"  Output: {json.dumps(data['output'], indent=2)}")
            else:
                print(f"  Status check returned: {response.status_code}")
        except Exception as e:
            print(f"  ✗ Error checking status: {str(e)}")
    
    def run_full_test(self):
        """Run a complete test of the solution"""
        print("=" * 60)
        print("AZURE DURABLE FUNCTIONS - IMAGE PROCESSOR TEST")
        print("=" * 60)
        
        # Step 1: Create test images
        test_images = self.create_test_images()
        
        # Step 2: Upload images to blob storage
        uploaded = []
        for image_path in test_images:
            if self.upload_image_to_blob(image_path):
                uploaded.append(image_path)
        
        if not uploaded:
            print("\n✗ No images were uploaded successfully")
            return False
        
        print(f"\n✓ Successfully uploaded {len(uploaded)} images")
        
        # Step 3: Wait for processing
        print("\nWaiting for functions to process images...")
        for i in range(30, 0, -1):
            print(f"  {i} seconds remaining...", end='\r')
            time.sleep(1)
        print("  Processing time complete.      ")
        
        # Step 4: Check database records
        success = self.check_database_records()
        
        # Step 5: Summary
        print("\n" + "=" * 60)
        if success:
            print("✓ TEST PASSED: Images were processed and metadata stored!")
        else:
            print("✗ TEST FAILED: Check function logs for errors")
        print("=" * 60)
        
        return success

def main():
    """Main test function"""
    
    # Load settings from environment or local.settings.json
    try:
        with open('local.settings.json', 'r') as f:
            settings = json.load(f)
            storage_conn = settings['Values'].get('StorageConnectionString')
            sql_conn = settings['Values'].get('SqlConnectionString')
    except:
        # Fall back to environment variables
        storage_conn = os.environ.get('StorageConnectionString')
        sql_conn = os.environ.get('SqlConnectionString')
    
    if not storage_conn:
        print("Error: StorageConnectionString not found")
        print("Please set it in local.settings.json or environment variables")
        return
    
    if not sql_conn:
        print("Warning: SqlConnectionString not found")
        print("Database checks will be skipped")
        sql_conn = ""  # Empty string to skip DB tests
    
    # Optional: Set function app URL for HTTP endpoint testing
    function_app_url = os.environ.get('FUNCTION_APP_URL')  # e.g., https://func-img-xxx.azurewebsites.net
    
    # Create tester and run tests
    tester = ImageProcessorTester(storage_conn, sql_conn, function_app_url)
    tester.run_full_test()

if __name__ == "__main__":
    main()