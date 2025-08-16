-- SQL Script to create the ImageMetadata table
-- Run this in Azure SQL Database if the table isn't created automatically

-- Create the table if it doesn't exist
IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='ImageMetadata' AND xtype='U')
BEGIN
    CREATE TABLE ImageMetadata (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        FileName NVARCHAR(255) NOT NULL,
        FileSizeKB FLOAT NOT NULL,
        Width INT NOT NULL,
        Height INT NOT NULL,
        Format NVARCHAR(50),
        Mode NVARCHAR(50),
        BlobUrl NVARCHAR(500),
        ProcessedAt DATETIME NOT NULL,
        CreatedAt DATETIME DEFAULT GETDATE()
    );
    
    PRINT 'Table ImageMetadata created successfully';
END
ELSE
BEGIN
    PRINT 'Table ImageMetadata already exists';
END
GO

-- Create an index on FileName for faster queries
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_ImageMetadata_FileName')
BEGIN
    CREATE INDEX IX_ImageMetadata_FileName ON ImageMetadata(FileName);
    PRINT 'Index IX_ImageMetadata_FileName created';
END
GO

-- Create an index on ProcessedAt for time-based queries
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_ImageMetadata_ProcessedAt')
BEGIN
    CREATE INDEX IX_ImageMetadata_ProcessedAt ON ImageMetadata(ProcessedAt DESC);
    PRINT 'Index IX_ImageMetadata_ProcessedAt created';
END
GO

-- Sample query to verify table structure
SELECT 
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'ImageMetadata'
ORDER BY ORDINAL_POSITION;

-- Sample query to check recent records
SELECT TOP 10 
    Id,
    FileName,
    FileSizeKB,
    CONCAT(Width, 'x', Height) as Dimensions,
    Format,
    ProcessedAt,
    CreatedAt
FROM ImageMetadata
ORDER BY CreatedAt DESC;