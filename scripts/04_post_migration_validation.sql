-- ============================================================
-- Script: 04_post_migration_validation.sql
-- Purpose: Validate data integrity AFTER migration to Azure SQL
-- Author: Aditya Kunwar
-- Run this on TARGET Azure SQL Database
-- ============================================================

USE SalesDB;
GO

SET NOCOUNT ON;
PRINT '======================================================';
PRINT 'POST-MIGRATION VALIDATION REPORT';
PRINT 'Generated: ' + CONVERT(VARCHAR, GETDATE(), 120);
PRINT '======================================================';

-- ============================================================
-- VALIDATION 1: Row Count Match (compare with pre-migration)
-- ============================================================
PRINT '--- [1] ROW COUNT VALIDATION ---';

SELECT 
    'Customers'  AS TableName, COUNT(*) AS TargetRowCount FROM dbo.Customers  UNION ALL
    SELECT 'Products',          COUNT(*) FROM dbo.Products   UNION ALL
    SELECT 'Inventory',         COUNT(*) FROM dbo.Inventory  UNION ALL
    SELECT 'Orders',            COUNT(*) FROM dbo.Orders     UNION ALL
    SELECT 'OrderItems',        COUNT(*) FROM dbo.OrderItems UNION ALL
    SELECT 'Payments',          COUNT(*) FROM dbo.Payments   UNION ALL
    SELECT 'Shipping',          COUNT(*) FROM dbo.Shipping   UNION ALL
    SELECT 'AuditLog',          COUNT(*) FROM dbo.AuditLog
ORDER BY TableName;

-- ============================================================
-- VALIDATION 2: Business Logic Integrity Checks
-- ============================================================
PRINT '';
PRINT '--- [2] BUSINESS LOGIC INTEGRITY CHECKS ---';

-- Check: Every OrderItem has a valid OrderID
SELECT 'Orphaned OrderItems' AS Check_Name,
    COUNT(*) AS ViolationCount
FROM dbo.OrderItems oi
LEFT JOIN dbo.Orders o ON oi.OrderID = o.OrderID
WHERE o.OrderID IS NULL;

-- Check: Every Payment has a valid OrderID
SELECT 'Orphaned Payments' AS Check_Name,
    COUNT(*) AS ViolationCount
FROM dbo.Payments p
LEFT JOIN dbo.Orders o ON p.OrderID = o.OrderID
WHERE o.OrderID IS NULL;

-- Check: TotalAmount consistency
SELECT 'Orders with Zero TotalAmount' AS Check_Name,
    COUNT(*) AS ViolationCount
FROM dbo.Orders WHERE TotalAmount <= 0;

-- Check: Email uniqueness preserved
SELECT 'Duplicate Emails' AS Check_Name,
    COUNT(*) AS ViolationCount
FROM (
    SELECT Email, COUNT(*) AS cnt FROM dbo.Customers GROUP BY Email HAVING COUNT(*) > 1
) dups;

-- ============================================================
-- VALIDATION 3: Checksum Comparison (match with pre-migration)
-- ============================================================
PRINT '';
PRINT '--- [3] CHECKSUMS (compare to pre-migration values) ---';

SELECT 
    'Orders' AS TableName,
    CHECKSUM_AGG(CHECKSUM(OrderID, CustomerID, TotalAmount, Status)) AS TableChecksum,
    COUNT(*) AS RowCount,
    SUM(TotalAmount) AS SumTotalAmount
FROM dbo.Orders;

SELECT 
    'Customers' AS TableName,
    CHECKSUM_AGG(CHECKSUM(CustomerID, Email, FullName)) AS TableChecksum,
    COUNT(*) AS RowCount
FROM dbo.Customers;

-- ============================================================
-- VALIDATION 4: Azure SQL Specific Features
-- ============================================================
PRINT '';
PRINT '--- [4] AZURE SQL FEATURE VERIFICATION ---';

-- Verify Query Store is enabled
SELECT 
    'Query Store Status' AS Feature,
    actual_state_desc AS Status
FROM sys.database_query_store_options;

-- Check compatibility level
SELECT 
    'Compatibility Level' AS Feature,
    compatibility_level AS Value
FROM sys.databases WHERE name = DB_NAME();

-- Verify automatic tuning
SELECT 
    'Automatic Tuning' AS Feature,
    desired_state_desc AS Status
FROM sys.database_automatic_tuning_options
WHERE name = 'FORCE_LAST_GOOD_PLAN';

PRINT '';
PRINT '======================================================';
PRINT 'POST-MIGRATION VALIDATION COMPLETE';
PRINT 'Compare ALL values against pre-migration baseline!';
PRINT '======================================================';
GO
