-- ============================================================
-- Script: 05_performance_indexes.sql
-- Purpose: Post-migration index optimizations for Azure SQL
-- Author: Aditya Kunwar
-- Indexes identified via Query Store + Missing Index DMVs
-- ============================================================

USE SalesDB;
GO

-- ============================================================
-- STEP 1: Check existing indexes first
-- ============================================================
PRINT 'Checking existing indexes...';

SELECT 
    t.name AS TableName,
    i.name AS IndexName,
    i.type_desc AS IndexType,
    (user_seeks + user_scans + user_lookups) AS TotalUsage,
    user_updates AS IndexUpdates
FROM sys.tables t
JOIN sys.indexes i ON t.object_id = i.object_id
LEFT JOIN sys.dm_db_index_usage_stats us 
    ON i.object_id = us.object_id AND i.index_id = us.index_id
WHERE t.is_ms_shipped = 0 AND i.type > 0
ORDER BY TotalUsage DESC;
GO

-- ============================================================
-- STEP 2: Missing Index Recommendations (from Query Store)
-- ============================================================
PRINT '';
PRINT 'Missing index recommendations from DMV...';

SELECT TOP 10
    ROUND(avg_total_user_cost * avg_user_impact * (user_seeks + user_scans), 0) AS IndexBenefit,
    avg_user_impact AS EstimatedImprovement_Pct,
    user_seeks,
    user_scans,
    OBJECT_NAME(mid.object_id) AS TableName,
    mid.equality_columns,
    mid.inequality_columns,
    mid.included_columns
FROM sys.dm_db_missing_index_group_stats migs
JOIN sys.dm_db_missing_index_groups mig ON migs.group_handle = mig.index_group_handle
JOIN sys.dm_db_missing_index_details mid ON mig.index_handle = mid.index_handle
ORDER BY IndexBenefit DESC;
GO

-- ============================================================
-- STEP 3: Apply Optimized Indexes
-- ============================================================

-- Index 1: Orders by CustomerID + OrderDate (covers most join queries)
PRINT 'Creating IX_Orders_CustomerID_OrderDate...';
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes WHERE name = 'IX_Orders_CustomerID_OrderDate'
)
CREATE NONCLUSTERED INDEX IX_Orders_CustomerID_OrderDate
ON dbo.Orders (CustomerID, OrderDate DESC)
INCLUDE (TotalAmount, Status, Channel)
WITH (ONLINE = ON, FILLFACTOR = 85);
PRINT '  ✅ Created.';
GO

-- Index 2: OrderItems lookup by ProductID
PRINT 'Creating IX_OrderItems_ProductID_Include...';
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes WHERE name = 'IX_OrderItems_ProductID_Include'
)
CREATE NONCLUSTERED INDEX IX_OrderItems_ProductID_Include
ON dbo.OrderItems (ProductID)
INCLUDE (OrderID, Quantity, UnitPrice, LineTotal)
WITH (ONLINE = ON, FILLFACTOR = 85);
PRINT '  ✅ Created.';
GO

-- Index 3: Payments status lookup
PRINT 'Creating IX_Payments_OrderID_Status...';
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes WHERE name = 'IX_Payments_OrderID_Status'
)
CREATE NONCLUSTERED INDEX IX_Payments_OrderID_Status
ON dbo.Payments (OrderID, Status)
INCLUDE (Amount, PaymentDate, Method)
WITH (ONLINE = ON, FILLFACTOR = 90);
PRINT '  ✅ Created.';
GO

-- Index 4: Inventory reorder lookup
PRINT 'Creating IX_Inventory_LowStock...';
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes WHERE name = 'IX_Inventory_LowStock'
)
CREATE NONCLUSTERED INDEX IX_Inventory_LowStock
ON dbo.Inventory (ProductID, WarehouseCode)
INCLUDE (Quantity, ReorderLevel)
WITH (ONLINE = ON, FILLFACTOR = 90);
PRINT '  ✅ Created.';
GO

-- ============================================================
-- STEP 4: Update Statistics
-- ============================================================
PRINT '';
PRINT 'Updating statistics...';
EXEC sp_updatestats;
PRINT '  ✅ Statistics updated.';
GO

-- ============================================================
-- Script: 06_query_performance_comparison.sql
-- Purpose: Benchmark key queries before and after optimization
-- Run with: SET STATISTICS TIME ON; SET STATISTICS IO ON;
-- ============================================================

SET STATISTICS TIME ON;
SET STATISTICS IO ON;
GO

-- Query 1: Monthly Sales Rollup
PRINT '=== Query 1: Monthly Sales Rollup ===';
SELECT 
    YEAR(OrderDate) AS Year,
    MONTH(OrderDate) AS Month,
    COUNT(*) AS TotalOrders,
    SUM(TotalAmount) AS TotalRevenue,
    AVG(TotalAmount) AS AvgOrderValue,
    SUM(CASE WHEN Status = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredOrders
FROM dbo.Orders
WHERE OrderDate >= DATEADD(YEAR, -2, GETDATE())
GROUP BY YEAR(OrderDate), MONTH(OrderDate)
ORDER BY Year DESC, Month DESC;
GO

-- Query 2: Customer Order History (parameterized)
PRINT '=== Query 2: Customer Order History ===';
EXEC sp_executesql
    N'SELECT TOP 100
        c.FullName, c.City, c.State,
        o.OrderID, o.OrderDate, o.TotalAmount, o.Status,
        COUNT(oi.OrderItemID) AS ItemCount
      FROM dbo.Customers c
      JOIN dbo.Orders o ON c.CustomerID = o.CustomerID
      JOIN dbo.OrderItems oi ON o.OrderID = oi.OrderID
      WHERE o.Status = @status AND o.OrderDate >= @fromDate
      GROUP BY c.FullName, c.City, c.State, o.OrderID, o.OrderDate, o.TotalAmount, o.Status
      ORDER BY o.OrderDate DESC',
    N'@status NVARCHAR(20), @fromDate DATE',
    @status = N'Delivered', @fromDate = '2024-01-01';
GO

-- Query 3: Product Sales Ranking
PRINT '=== Query 3: Product Sales Ranking ===';
SELECT TOP 20
    p.ProductName,
    p.Category,
    SUM(oi.Quantity) AS TotalUnitsSold,
    SUM(oi.LineTotal) AS TotalRevenue,
    AVG(oi.UnitPrice) AS AvgSellPrice,
    RANK() OVER (PARTITION BY p.Category ORDER BY SUM(oi.Quantity) DESC) AS CategoryRank
FROM dbo.Products p
JOIN dbo.OrderItems oi ON p.ProductID = oi.ProductID
JOIN dbo.Orders o ON oi.OrderID = o.OrderID
WHERE o.Status NOT IN ('Cancelled') AND o.OrderDate >= DATEADD(MONTH, -6, GETDATE())
GROUP BY p.ProductID, p.ProductName, p.Category
ORDER BY TotalRevenue DESC;
GO

SET STATISTICS TIME OFF;
SET STATISTICS IO OFF;
GO

PRINT '=== Performance comparison complete. Compare elapsed times! ===';
