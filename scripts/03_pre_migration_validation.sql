-- ============================================================
-- Script: 03_pre_migration_validation.sql
-- Purpose: Validate source DB before migration to Azure SQL
-- Author: Aditya Kunwar
-- Run this on SOURCE SQL Server before migration
-- ============================================================

USE SalesDB;
GO

SET NOCOUNT ON;
PRINT '======================================================';
PRINT 'PRE-MIGRATION VALIDATION REPORT';
PRINT 'Generated: ' + CONVERT(VARCHAR, GETDATE(), 120);
PRINT '======================================================';

-- ============================================================
-- CHECK 1: Row Counts per Table (save these for comparison)
-- ============================================================
PRINT '';
PRINT '--- [1] TABLE ROW COUNTS ---';

SELECT 
    t.name                                                             AS TableName,
    p.rows                                                             AS RowCount,
    CAST(ROUND(((SUM(a.total_pages) * 8) / 1024.00), 2) AS DECIMAL(18,2)) AS TotalSpaceMB,
    CAST(ROUND(((SUM(a.used_pages)  * 8) / 1024.00), 2) AS DECIMAL(18,2)) AS UsedSpaceMB
FROM sys.tables t
JOIN sys.indexes i        ON t.object_id = i.object_id
JOIN sys.partitions p     ON i.object_id = p.object_id AND i.index_id = p.index_id
JOIN sys.allocation_units a ON p.partition_id = a.container_id
WHERE t.is_ms_shipped = 0
GROUP BY t.name, p.rows
ORDER BY p.rows DESC;

-- ============================================================
-- CHECK 2: Checksum per Table (for data integrity comparison)
-- ============================================================
PRINT '';
PRINT '--- [2] TABLE CHECKSUMS ---';
PRINT 'Use these values to verify data integrity after migration.';

-- Orders checksum
SELECT 
    'Orders' AS TableName,
    CHECKSUM_AGG(CHECKSUM(OrderID, CustomerID, TotalAmount, Status)) AS TableChecksum,
    COUNT(*) AS RowCount,
    SUM(TotalAmount) AS SumTotalAmount,
    MAX(OrderDate) AS MaxOrderDate
FROM dbo.Orders;

-- Customers checksum
SELECT 
    'Customers' AS TableName,
    CHECKSUM_AGG(CHECKSUM(CustomerID, Email, FullName)) AS TableChecksum,
    COUNT(*) AS RowCount,
    COUNT(DISTINCT Country) AS CountryCount
FROM dbo.Customers;

-- Payments checksum
SELECT
    'Payments' AS TableName,
    CHECKSUM_AGG(CHECKSUM(PaymentID, OrderID, Amount, Status)) AS TableChecksum,
    COUNT(*) AS RowCount,
    SUM(CASE WHEN Status = 'Success' THEN 1 ELSE 0 END) AS SuccessfulPayments,
    SUM(Amount) AS TotalPaymentVolume
FROM dbo.Payments;

-- ============================================================
-- CHECK 3: Identify Unsupported Objects for Azure SQL
-- ============================================================
PRINT '';
PRINT '--- [3] AZURE SQL COMPATIBILITY CHECKS ---';

-- Check for Linked Servers (not supported in Azure SQL DB)
SELECT 'Linked Servers' AS CheckName, COUNT(*) AS Count FROM sys.servers WHERE is_linked = 1;

-- Check for CLR objects
SELECT 'CLR Assemblies' AS CheckName, COUNT(*) AS Count FROM sys.assemblies WHERE is_user_defined = 1;

-- Check for SQL Agent Jobs
SELECT 'Agent Jobs' AS CheckName, COUNT(*) AS Count FROM msdb.dbo.sysjobs WHERE enabled = 1;

-- Check for Service Broker
SELECT 'Service Broker Queues' AS CheckName, COUNT(*) AS Count FROM sys.service_queues WHERE is_ms_shipped = 0;

-- Check for deprecated TEXT/NTEXT/IMAGE columns
SELECT 
    'Deprecated Column Types' AS CheckName,
    COUNT(*) AS Count,
    STRING_AGG(CONCAT(TABLE_NAME, '.', COLUMN_NAME, ' (', DATA_TYPE, ')'), ', ') AS Details
FROM INFORMATION_SCHEMA.COLUMNS
WHERE DATA_TYPE IN ('text', 'ntext', 'image');

-- ============================================================
-- CHECK 4: Index Inventory (for post-migration comparison)
-- ============================================================
PRINT '';
PRINT '--- [4] INDEX INVENTORY ---';

SELECT 
    t.name AS TableName,
    i.name AS IndexName,
    i.type_desc AS IndexType,
    i.is_primary_key AS IsPK,
    i.is_unique AS IsUnique,
    STRING_AGG(c.name, ', ') WITHIN GROUP (ORDER BY ic.key_ordinal) AS Columns
FROM sys.tables t
JOIN sys.indexes i ON t.object_id = i.object_id
JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
WHERE t.is_ms_shipped = 0 AND i.type > 0
GROUP BY t.name, i.name, i.type_desc, i.is_primary_key, i.is_unique
ORDER BY t.name, i.name;

-- ============================================================
-- CHECK 5: Database Properties
-- ============================================================
PRINT '';
PRINT '--- [5] SOURCE DATABASE PROPERTIES ---';

SELECT 
    name AS DatabaseName,
    compatibility_level,
    collation_name,
    recovery_model_desc,
    state_desc,
    CAST(SUM(size * 8.0 / 1024) AS DECIMAL(10,2)) AS TotalSizeMB
FROM sys.databases
CROSS JOIN sys.master_files mf ON mf.database_id = DB_ID('SalesDB')
WHERE name = 'SalesDB'
GROUP BY name, compatibility_level, collation_name, recovery_model_desc, state_desc;

PRINT '';
PRINT '======================================================';
PRINT 'PRE-MIGRATION VALIDATION COMPLETE';
PRINT 'Save this output before proceeding with migration!';
PRINT '======================================================';
GO
