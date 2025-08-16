# Dockerfile for Azure Functions Python App
# This is optional - use if you want to deploy as a container

# Use the Azure Functions Python base image
FROM mcr.microsoft.com/azure-functions/python:4-python3.9

# Set the working directory
ENV AzureWebJobsScriptRoot=/home/site/wwwroot \
    AzureFunctionsJobHost__Logging__Console__IsEnabled=true

# Copy requirements first for better caching
COPY requirements.txt /
RUN pip install --no-cache-dir -r /requirements.txt

# Copy the function app
COPY . /home/site/wwwroot

# Install additional system dependencies for Pillow if needed
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    libjpeg-dev \
    zlib1g-dev \
    libfreetype6-dev \
    liblcms2-dev \
    libwebp-dev \
    && rm -rf /var/lib/apt/lists/*